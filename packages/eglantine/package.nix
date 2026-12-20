{ inputs
, system
, lib
, llvmPackages_23
, stdenv
, eden
, darwin
, runCommandLocal
, llvmPackages
}:
let
  src = inputs.smileytatsu-eglantine;

  march = "znver3";
  pgo = true;
  nixBuildIdentity = true;


  ######

  srcPath = if builtins.isPath src then src else "${src}";
  pgoProfile = builtins.path {
    path = srcPath + "/eglantine.profdata";
    name = "eglantine.profdata";
  };

  version = lib.removeSuffix "\n" (builtins.readFile (builtins.path {
    path = srcPath + "/VERSION";
    name = "eglantine-version";
  }));

  profile = lib.optionalString pgo (toString [
    "-fprofile-use=${pgoProfile}"
    "-Wno-backend-plugin"
    "-Wno-profile-instr-unprofiled"
    "-Wno-profile-instr-out-of-date"
  ]);

  archFlags = lib.optionalString (march != null) "-march=${march} -mtune=${march}";

  isDarwin = stdenv.hostPlatform.isDarwin;

  pgoBintools = lib.optional (pgo && !isDarwin) llvmPackages_23.bintools;
  pgoLinkerFlags = lib.optionals (pgo && !isDarwin) [
    "-DCMAKE_EXE_LINKER_FLAGS=-fuse-ld=lld"
    "-DCMAKE_SHARED_LINKER_FLAGS=-fuse-ld=lld"
    "-DCMAKE_MODULE_LINKER_FLAGS=-fuse-ld=lld"
  ];

  linuxOnlyInputs = [
    "qtwayland"
    "gamemode"
    "sirit"
  ];
in
(inputs.eglantine-flake.lib.${system}.buildEdenEmulator (
  {
    inherit src version;

    pname = "eglantine";

    stdenv = if pgo then llvmPackages_23.stdenv else stdenv;

    extraNativeBuildInputs = pgoBintools;

    cmakeFlags = [
      "-DCMAKE_BUILD_TYPE=Release"
      "-DBUILD_TESTING=OFF"
      "-DYUZU_ROOM=OFF"
      "-DVulkanHeaders_FORCE_BUNDLED=ON"
      "-DVulkanUtilityLibraries_FORCE_BUNDLED=ON"
      "-DENABLE_WERROR=OFF"
    ]
    ++ pgoLinkerFlags
    ++ lib.optionals pgo [
      "-DCMAKE_C_FLAGS=${profile} ${archFlags}"
      "-DCMAKE_CXX_FLAGS=${profile} ${archFlags}"
    ]
    ++ lib.optionals (!pgo && march != null) [
      "-DCMAKE_C_FLAGS=${archFlags}"
      "-DCMAKE_CXX_FLAGS=${archFlags}"
    ];

    env = lib.optionalAttrs nixBuildIdentity {
      TITLEBARFORMATIDLE = "eglantine | ${version} (nix) {}";
      TITLEBARFORMATRUNNING = "eglantine | ${version} (nix) | {}";
    };

    meta = {
      description = "Experimental Nintendo Switch 2 emulator";
      homepage = "https://github.com/Djihads80/Eglantine";
      mainProgram = "eglantine";
      license = lib.licenses.gpl3Plus;
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    };
  }
    // lib.optionalAttrs isDarwin {

    buildInputs = lib.filter
      (
        p: !(builtins.elem (p.pname or "") linuxOnlyInputs)
      )
      eden.buildInputs;

    extraNativeBuildInputs = pgoBintools ++ [
      darwin.bootstrap_cmds # mig
      darwin.DarwinTools # sw_ver
    ];

    extraBuildInputs = [
      (runCommandLocal "libcxx-experimental" { } ''
        mkdir -p $out/lib
        cp ${llvmPackages.libcxx}/lib/libc++experimental.a $out/lib/
      '')
    ];

    postInstall = lib.optionalString isDarwin ''
      mkdir -p $out/Applications $out/bin
      cp -R "$(find . -maxdepth 3 -name 'eglantine.app' -type d | head -1)" $out/Applications/
      install -m755 "$(find . -maxdepth 3 -name 'eden-cli' -type f | head -1)" $out/bin/

      # The same path as on every other platform, so meta.mainProgram and the
      # flake's apps output need no macOS special case.
      ln -s ../Applications/eglantine.app/Contents/MacOS/eglantine $out/bin/eglantine
    '';
  }
))
