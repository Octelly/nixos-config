{ config, lib, pkgs, ... }:
let cfg = config.modules.desktop.gaming.eac;
in {
  options.modules.desktop.gaming.eac = {
    enable = lib.mkEnableOption "Set up a separate EAC-compatible boot Grub entry.";
    sbctlDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/sbctl";
      description = ''
        The directory where sbctl stores its keys. This is the same path
        lanzaboote hardcodes; there is no NixOS option for it.
      '';
    };
  };

  config =
    let
      mkEACOverride = lib.mkOverride 40;
      # mkForce is 50, mkVMOverride is 10

      esp = config.boot.loader.efi.efiSysMountPoint;
      # Replicates the bootloaderId derivation in nixos' grub.nix
      # (boot/loader/grub/grub.nix): mirroredBoots.*.efiBootloaderId, or by
      # default <distroName> + efiSysMountPoint with "/" → "-". With your
      # efiSysMountPoint = "/boot" that is "NixOS-boot".
      grubImg =
        let
          id = "${config.system.nixos.distroName}"
            + lib.strings.replaceStrings [ "/" ] [ "-" ] esp;
        in
        "${esp}/EFI/${id}/grubx64.efi";

      cachyosEacCa = "${pkgs.cachyosKernels.cachyos-eac-signing-key}/cachyos-eac-ca.crt";

      eacBootHook = pkgs.writeShellApplication {
        name = "eac-boot-hook";
        runtimeInputs = with pkgs; [
          coreutils
          gnugrep
          gnused
          efibootmgr
          util-linux
          sbctl
          sbsigntool
        ];
        text = builtins.readFile ./eac-hook.sh;
      };

      # The host's final kernelParams. Read at the parent level — reading it
      # inside the specialisation would recurse into our own definition.
      parentKernelParams = config.boot.kernelParams;

      # The EAC boot inherits the parent's kernelParams wholesale (generated
      # boot entries use exactly config.boot.kernelParams, so root=,
      # loglevel=, pstate, … all ride along), with only EAC-incompatible
      # entries filtered out:
      #   iommu= / pcie_acs_override= / pci=noats — VFIO tuning; EAC rejects
      #     passthrough/identity IOMMU groups
      #   lsm= — replaced wholesale by the EAC set
      #   security= — nixos' lsm module forbids it next to security.lsm
      isEacIncompatible =
        p:
        lib.hasPrefix "iommu=" p
        || lib.hasPrefix "pcie_acs_override=" p
        || lib.hasPrefix "pci=" p
        || lib.hasPrefix "lsm=" p
        || lib.hasPrefix "security=" p;
      eacRequired = [
        "lockdown=integrity"
        "lsm=landlock,lockdown,yama,integrity,bpf"
        "iommu.passthrough=0"
        "intel_iommu=on"
        "module.sig_enforce=1"
        "sysctl.kernel.kexec_load_disabled=1"
      ];
      eacKernelParams = lib.unique (
        eacRequired ++ lib.filter (p: !isEacIncompatible p) parentKernelParams
      );

    in
    lib.mkIf cfg.enable {
      assertions = [
        {
          assertion =
            config.boot.loader.grub.enable
            && config.boot.loader.grub.efiSupport
            && config.boot.loader.grub.device == "nodev";
          message = "modules.desktop.gaming.eac: needs GRUB with EFI support (device = \"nodev\") as the bootloader.";
        }
        {
          assertion = lib.all (b: b.efiBootloaderId == null) config.boot.loader.grub.mirroredBoots;
          message = "modules.desktop.gaming.eac: mirroredBoots.*.efiBootloaderId is set — the grubImg derivation must be updated to use it.";
        }
      ];

      boot.loader.grub.extraGrubInstallArgs = [
        "--disable-shim-lock"
        "--modules=tpm"
      ];

      system.activationScripts.cachyosEacCa = ''
        mkdir -p ${cfg.sbctlDir}/custom/db ${cfg.sbctlDir}/keys/custom/db
        install -m0644 ${cachyosEacCa} \
          ${cfg.sbctlDir}/custom/db/cachyos-eac-ca.crt
        install -m0644 ${cachyosEacCa} \
          ${cfg.sbctlDir}/keys/custom/db/cachyos-eac-ca.crt
      '';

      boot.loader.grub.extraInstallCommands = (lib.concatStringsSep " " [
        (lib.getExe eacBootHook)
        "${esp}"
        "${grubImg}"
        "${cachyosEacCa}"
        "${cfg.sbctlDir}"
        (lib.strings.escapeShellArg (lib.concatStringsSep " " eacKernelParams))
      ]);

      specialisation.eac.configuration = {
        boot.kernelPackages = mkEACOverride pkgs.cachyosKernels.linuxPackages-cachyos-eac;
        # A rebuilt/patched kernel would lose the CachyOS signature — refuse any.
        boot.kernelPatches = mkEACOverride [ ];
        boot.extraModulePackages = mkEACOverride [ ];

        systemd.services.systemd-sysext = {
          description = "Merge System Extension Images into /usr/ and /opt/";
          wantedBy = [ "sysinit.target" ];
          after = [ "local-fs.target" ];
          before = [ "sysinit.target" "systemd-tmpfiles-setup.service" "shutdown.target" ];
          conflicts = [ "shutdown.target" ];
          unitConfig = {
            DefaultDependencies = false;
            ConditionCapability = "CAP_SYS_ADMIN";
            ConditionDirectoryNotEmpty = [ "|/etc/extensions" "|/run/extensions" "|/var/lib/extensions" "|/var/lib/extensions.mutable" ];
            ConditionPathExists = "!/etc/initrd-release";
            ConditionKernelCommandLine = "!systemd.sysext=0";
          };
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = "${pkgs.systemd}/bin/systemd-sysext refresh";
            ExecReload = "${pkgs.systemd}/bin/systemd-sysext refresh";
            ExecStop = "${pkgs.systemd}/bin/systemd-sysext unmerge";
          };
        };

        # EAC's LSM/kernel-param set (CachyOS eac-setup's exact list, minus
        # intel_iommu=on — that's an Intel-ism; AMD's IOMMU is on by default).
        security.lsm = mkEACOverride [ "landlock" "lockdown" "yama" "integrity" "bpf" ];
        boot.kernelParams = mkEACOverride eacKernelParams;
        boot.kernel.sysctl."kernel.kexec_load_disabled" = 1;

        # EAC's installer drops easyanticheat_eos into /usr/local/bin and its
        # units into /usr/lib/systemd/system (NixOS's systemd searches there);
        # the binary is FHS-linked and runs through nix-ld.
        programs.nix-ld.enable = true;
        programs.nix-ld.libraries = with pkgs; [ systemdMinimal ];
        systemd.tmpfiles.rules = [
          "d /usr/local/bin 0755 root root -"
          "d /usr/lib/systemd/system/sockets.target.d 0755 root root -"
        ];
      };

      boot.loader.grub.extraFiles."EFI/cachyos-eac/systemd-bootx64.efi" =
        "${pkgs.cachyosKernels.systemd-boot-cachyos-signed}/systemd-bootx64.efi";

      environment.systemPackages = [
        #(pkgs.buildFHSEnv {
        #  name = "epic-run";
        #  targetPkgs = pkgs: with pkgs; [
        #    python3 # GE-Proton
        #    libgpg-error
        #    libgcrypt
        #    e2fsprogs
        #    gmp
        #  ];
        #  extraBwrapArgs = [
        #    "--ro-bind ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt /etc/ssl/ca-certificates.crt"
        #  ];
        #})

        (
          let
            runtimeLibraries = with pkgs; [
              gnutls
              libgpg-error
              libgcrypt
              e2fsprogs
              gmp
            ];
          in
          (pkgs.steam.override {
            privateTmp = false; # so EAC install works

            extraPkgs = ps: with ps; [
              python3 # GE-Proton
            ];

            extraLibraries = ps: with ps; [
              gnutls
              libgpg-error
              libgcrypt
              e2fsprogs
              gmp
            ];
            extraProfile = ''
              export PATH="${pkgs.python3}/bin:$PATH"
              export LD_LIBRARY_PATH="${lib.makeLibraryPath runtimeLibraries}:$LD_LIBRARY_PATH"
            '';

            extraBwrapArgs = [
              "--ro-bind /etc/ssl/ca-certificates.crt /etc/ssl/ca-certificates.crt"
              "--ro-bind /run/wrappers /run/wrappers"
            ];
          }).run.override {
            executableName = "epic-run";
          }
        )
      ];
    };
}
