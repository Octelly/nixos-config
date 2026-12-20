{ pkgs
, lib
, ...
}:
{
  modules = {
    desktop = {
      gaming = {
        eac.enable = true;
        steam.enable = true;
        olympus.enable = false;
        minecraft.enable = true;
        sunshine.enable = true;
        emulation = {
          enable = true;
          arcade = true;
          nce.pc_engine = true;
          nintendo = {
            ds = true;
            gamecube = true;
            gb = true;
            gba = true;
            nes = true;
            snes = true;
            switch = true;
            wii = true;
          };
          sony = {
            ps1 = true;
            ps2 = true;
            ps3 = true;
            ps4 = true;
            psp = true;
          };
        };
        ports.mario.kart.wii = true;
        fangames = {
          ringracers = true;
        };
        utils.overlays.vkbasalt = true;
      };
    };
    system = {
      sound.enable = true;
      xorg = {
        enable = true;
      };
    };
    hardware = {
      bluetooth.enable = true;
      roleFlags.personalComputer = true;
    };
  };

  nix.settings = {
    system-features = [
      "gccarch-znver3"
    ];
  };

  hardware.amdgpu.opencl.enable = true;

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    #package = pkgs.stable.mesa; # FIXME: upstream Mesa is currently broken
    #package32 = pkgs.stable.pkgsi686Linux.mesa;
  };

  programs.corectrl.enable = true;

  virtualisation.waydroid.enable = true;

  virtualisation.vmware.host = {
    #enable = true;
    extraConfig = ''
      # Allow unsupported device's OpenGL and Vulkan acceleration for guest vGPU
      mks.gl.allowUnsupportedDrivers = "TRUE"
      mks.vk.allowUnsupportedDevices = "TRUE"
    '';
  };

  boot.loader.efi.efiSysMountPoint = lib.mkForce "/boot";

  # for dev stuff
  virtualisation.docker = {
    enable = true;
    enableOnBoot = false;
  };

  # VR
  programs.alvr = {
    enable = true;
    openFirewall = true;
  };
  #programs.adb.enable = true; # wired ALVR
  environment.systemPackages = with pkgs; [

    android-tools

    #wayvr-dashboard
    #wlx-overlay-s
    wayvr

    ydotool

    looking-glass-client # good VM video

    ntfs3g
  ];

  #boot.kernelPackages = lib.mkForce pkgs.unstable-znver3.linuxPackages_zen;
  #boot.kernelPackages = lib.mkForce (pkgs.linuxPackages_cachyos-lto.cachyOverride {
  # no LTO, Clang breaks vmware
  #boot.kernelPackages = lib.mkForce (
  #  pkgs.linuxPackages_cachyos.cachyOverride {
  #    mArch = "GENERIC_V3";
  #    ticksHz = 1000;
  #    hugePages = "madvise";
  #  }
  #);
  boot.kernelPackages = lib.mkForce pkgs.cachyosKernels.linuxPackages-cachyos-latest-x86_64-v3;

  services.ananicy = {
    enable = true;
    rulesProvider = pkgs.ananicy-rules-cachyos;
  };

  # NOTE: should not be mixed with ananicy
  modules.desktop.gaming.utils.gamemode = lib.mkForce false;

  # NOTE: apfs breaks very often and is often temporarily disabled
  #boot.extraModulePackages = with config.boot.kernelPackages; [
  #  apfs
  #];

  # FIXME: test what parts of this entire vfio section are necessary
  boot.kernelModules = [
    "kvm-amd"
    "vfio"
    "vfio-pci"
    "vfio_iommu_type1"
  ];
  boot.kernelParams = [
    "iommu=pt"

    # WARN:
    # https://www.reddit.com/r/VFIO/comments/63hr88/why_is_pcie_acs_overridedownstreammultifunction/dfv4n4u/
    "pcie_acs_override=downstream,multifunction"

    #"vfio-pci.ids=1002:67ef,1002:aae0"
    "pci=noats" # AMD-Vi times out without this
  ];
  boot.initrd.kernelModules = [ "vfio_pci" ];
  virtualisation.libvirtd = {
    enable = true;
    qemuRunAsRoot = false;
    onBoot = "ignore";
    onShutdown = "shutdown";
  };
  programs.virt-manager.enable = true;
  systemd.tmpfiles.rules = [
    "f /dev/shm/looking-glass 0660 octelly qemu-libvirtd -"
  ];
  boot.extraModprobeConfig = lib.concatStringsSep "\n" [
    # make vfio-pci a pre-dependency of the usual video modules
    # forcing it to load first
    "softdep amdgpu pre: vfio-pci"
    "softdep drm pre: vfio-pci"

    # have vfio-pci grab the RX 560 on boot
    "options vfio-pci ids=1002:67ef,1002:aae0"
  ];

  #boot.kernelPatches = [
  #];

  boot.kernelPatches = [
    # required for NixOS SteamVR to work
    # https://wiki.nixos.org/wiki/VR/en#SteamVR
    # WARN: requires compiling the kernel
    #  {
    #    name = "amdgpu-ignore-ctx-privileges";
    #    patch = pkgs.fetchpatch {
    #      name = "cap_sys_nice_begone.patch";
    #      url = "https://github.com/Frogging-Family/community-patches/raw/master/linux61-tkg/cap_sys_nice_begone.mypatch";
    #      hash = "sha256-Y3a0+x2xvHsfLax/uwycdJf3xLxvVfkfDVqjkxNaYEo=";
    #    };
    #  }
  ];

  services.flatpak.enable = true;
  fonts.fontDir.enable = true;

  services.tailscale.enable = true;

  services.ollama = {
    enable = true;
    package = pkgs.ollama-rocm;
    rocmOverrideGfx = "10.3.0";
  };

  # useful for kernel compilation
  fileSystems."/tmp" = {
    device = "none";
    fsType = "tmpfs";
    options = [
      "defaults"
      "size=150%"
    ];
  };

  services.btrfs.autoScrub = {
    enable = true;
    interval = "weekly";
  };

  # NOTE: stale, not used in a long while, to be tested and re-enabled if needed
  #networking.firewall.enable = false;

  networking.firewall.allowedTCPPorts = [
    25565 # minecra
    42420 # vintage story
    6500 # MK Retro Rewind
    8001 # cutentr 3DS streaming

    # NOTE: stale, not used in a long while, to be tested and re-enabled if needed
    #3216 # EA App
  ];
  networking.firewall.allowedUDPPorts = [
    25565 # minecra
    42420 # vintage story
    6500 # MK Retro Rewind
    8001 # cutentr 3DS streaming

    # NOTE: stale, not used in a long while, to be tested and re-enabled if needed
    #3216 # EA App
  ];

  networking.firewall.allowedTCPPortRanges = [
    # FTP active mode (KIO + 3DS ftpd)
    # ``cat /proc/sys/net/ipv4/ip_local_port_range``
    {
      from = 32768;
      to = 60999;
    }
  ];

  networking.firewall.allowedUDPPortRanges = [
    {
      from = 22000;
      to = 22999;
    } # Dolphin emulator Wii online
  ];

  # WARN: experimental gaming settings
  #       https://github.com/ryuheechul/dotfiles/blob/b31301b146b8efd33170ffede8861379cb87c62f/nix/nixos/recipes/perf-tweaks.nix#L45
  boot.kernel.sysctl = {
    #"vm.swappiness" = 1;
    # let system reclaim some RAM in the background
    # (we have 32GB, no neeed to be so aggressive)
    "vm.swappiness" = 10;
    "vm.compaction_proactiveness" = 0;
    "vm.page_lock_unfairness" = 1;
  };
  systemd.tmpfiles.settings."10-gaming-hugepages.conf" = {
    "/sys/kernel/mm/transparent_hugepage/enabled".w = {
      #argument = "always";
      # huge advantage for gaming,
      # but no need to force it on everything
      argument = "madvise";
    };
    "/sys/kernel/mm/transparent_hugepage/khugepaged/defrag".w = {
      argument = "0";
    };
    "/sys/kernel/mm/transparent_hugepage/shmem_enabled".w = {
      argument = "advise";
    };
  };

  # more responsive IO (hopefully)
  # partially based on: https://gitlab.com/cscs/maxperfwiz/-/blob/main/maxperfwiz
  boot.kernel.sysctl = {
    #"vm.dirty_background_bytes" = "33554432"; # ~32 MiB
    #"vm.dirty_background_bytes" = "134217728"; # ~128 MiB
    "vm.dirty_background_bytes" = "268435456"; # ~256 MiB
    #"vm.dirty_bytes" = "268435456"; # ~256 MiB
    "vm.dirty_bytes" = "536870912"; # ~512 MiB
    #"vm.dirty_bytes" = "1073741824"; # ~1 GiB
    #"vm.dirty_writeback_centisecs" = "100"; # 1 s
    "vm.dirty_writeback_centisecs" = "1500"; # 15 s
    #"vm.dirty_expire_centisecs" = "100"; # 1 s
    "vm.dirty_expire_centisecs" = "3000"; # 30 s
    "vm.min_free_kbytes" = "118654"; # ~116 MiB
  };

  boot.kernel.sysctl = {
    # unnecessary on a PC
    "kernel.nmi_watchdog" = "0";
  };

  programs.wireshark = {
    enable = true;
    usbmon.enable = true;
  };

  services.udev = {
    extraRules = ''
      SUBSYSTEM=="usbmon", GROUP="wireshark", MODE="0640"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="320f", ATTRS{idProduct}=="5055", MODE="0660"
      ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="33fa", ATTR{idProduct}=="0012", TEST=="power/control", ATTR{power/control}="on"

      # https://github.com/HamzaYslmn/Forza-Horizon-DualSense-Python/blob/3e3c3c966a1ae0fd40f714216151e47e5ca6456e/packaging/linux/70-dualsense.rules
      # udev rules for Sony DualSense (PS5) controllers.
      # Allows non-root users to read/write the HID device, required for adaptive
      # trigger feedback over both USB and Bluetooth.
      #
      # Install:
      #   sudo cp 70-dualsense.rules /etc/udev/rules.d/
      #   sudo udevadm control --reload-rules
      #   sudo udevadm trigger
      # Then unplug/replug (USB) or re-pair (Bluetooth) the controller.

      # DualSense — USB
      # hidapi may use either the hidraw backend (/dev/hidraw*) or the libusb backend
      # (/dev/bus/usb/*), depending on the Python wheel and distro libraries.
      KERNEL=="hidraw*", ATTRS{idVendor}=="054c", ATTRS{idProduct}=="0ce6", MODE="0660", TAG+="uaccess"
      SUBSYSTEM=="usb", ATTR{idVendor}=="054c", ATTR{idProduct}=="0ce6", MODE="0660", TAG+="uaccess"
      # DualSense Edge — USB
      KERNEL=="hidraw*", ATTRS{idVendor}=="054c", ATTRS{idProduct}=="0df2", MODE="0660", TAG+="uaccess"
      SUBSYSTEM=="usb", ATTR{idVendor}=="054c", ATTR{idProduct}=="0df2", MODE="0660", TAG+="uaccess"

      # DualSense — Bluetooth (matched on parent uniq attr is not portable; rely on hid bus)
      KERNELS=="0005:054C:0CE6.*", MODE="0660", TAG+="uaccess"
      KERNELS=="0005:054C:0DF2.*", MODE="0660", TAG+="uaccess"
    '';
  };

  #programs.eden.enable = true;

  imports = [
    ./hermes.nix
    ./ccache.nix
  ];
}
