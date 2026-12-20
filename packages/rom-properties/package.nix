{ stdenv
, fetchFromGitHub
, cmake
, pkg-config
, gettext
, qt6
, kdePackages
, autoPatchelfHook
, zlib
, libpng
, libjpeg
, nettle
, pugixml
, fmt
, libseccomp
, zstd
, curl
, lz4
, lzo
, libwebp
, libsixel
, ...
}:
let
  patchesSrc = fetchFromGitHub {
    owner = "Whovian9369";
    repo = "rom-properties-nix-flake";
    rev = "c2e0c99db7ca8c60e7a17db9773dfd0200a47efc";
    hash = "sha256-1t6TGDKTB3LY+2tdaMdOwxbkDM8BuXszLk0O97AUl5g=";
  };
in
stdenv.mkDerivation rec {
  name = "rom-properties";
  version = "2.9";

  src = fetchFromGitHub {
    owner = "GerbilSoft";
    repo = "rom-properties";
    rev = "v${version}";
    hash = "sha256-nOqCmtESYjPRpEa6vkBLK+dhnGXBkAXAclRBpPkffSM=";
  };

  nativeBuildInputs = [
    cmake
    pkg-config
    gettext
    kdePackages.extra-cmake-modules

    qt6.qttools

    qt6.wrapQtAppsHook
    autoPatchelfHook
  ];

  buildInputs = [
    # Core dependencies
    zlib
    libpng
    libjpeg
    nettle
    pugixml
    fmt
    libseccomp
    zstd

    # Qt 6
    qt6.qtbase

    # KDE Frameworks 6
    kdePackages.kio
    kdePackages.kwidgetsaddons
    kdePackages.kfilemetadata
    kdePackages.kcrash

    # Runtime-loaded libraries
    curl
    lz4
    lzo
    libwebp
    libsixel
  ];

  runtimeDependencies = [
    curl
    #lz4
    #lzo
    #libwebp
  ];

  cmakeFlags = [
    "-DENABLE_NIXOS=ON"

    # KDE Frameworks 6 only
    "-DBUILD_KF6=ON"
    "-DBUILD_KF5=OFF"
    "-DBUILD_KDE4=OFF"

    # No other desktop integrations
    "-DBUILD_XFCE=OFF"
    "-DBUILD_GTK3=OFF"
    "-DBUILD_GTK4=OFF"

    # Avoid installing AppArmor profiles into /etc.
    "-DINSTALL_APPARMOR=OFF"

    # Let Nix handle debug information.
    "-DSPLIT_DEBUG=OFF"
    "-DINSTALL_DEBUG=OFF"

    "-DBUILD_TESTING=OFF"

    "-DENABLE_DECRYPTION=ON"
    "-DENABLE_EXTRA_SECURITY=ON"
    "-DENABLE_JPEG=ON"
    "-DENABLE_XML=ON"
    "-DENABLE_UNICE68=ON"
    "-DENABLE_LIBMSPACK=ON"
    "-DENABLE_PVRTC=ON"
    "-DENABLE_ZSTD=ON"
    "-DENABLE_ASTC=ON"
    "-DENABLE_LZ4=ON"
    "-DENABLE_LZO=ON"
    "-DENABLE_NLS=ON"
    "-DENABLE_OPENMP=ON"

    "-DUI_FRONTENDS=KF6"
    "-DQT_MAJOR_VERSION=6"
  ];

  patches = [
    "${patchesSrc}/patches/fix_libexec.diff"
    "${patchesSrc}/patches/fix_kf6_plugindir.diff"
  ];
}
