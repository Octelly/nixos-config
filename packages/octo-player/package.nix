# octo 1.15.0 — thin dist, no jpackage, no bundled java runtime
# patches/: desktop-only (carried), nix-updates (updater stands down),
# nix-slf4j (dbus-java logger), sni-tray (SNI over dbus-java),
# nix-dist (gradle thin-dist task + launcher); deps.json is the
# gradle_9.fetchDeps lock
{
  lib
, stdenv
, gradle_9
, makeWrapper
, copyDesktopItems
, makeDesktopItem
, fetchFromGitHub

  # scope-injected; the patchelf the install phase uses
, buildPackages

  # jdk25, not jdk — the scope's jdk alias is 21 and the modules check
  # feature >= 25; no default, callPackage provides it
  # (build itself uses the gradle daemon's jdk — see nix-writing-conventions)
, jdk25

  # audio engine
, rustPlatform
, pkgconf
, alsa-lib

  # runtime libraries the launchers hand their processes
, fontconfig
, glib
, libGL
, libsecret
, libx11
, libxext
, wayland
, libxkbcommon

  # The build number the app shows, obtained with
  # `git rev-list --count v<version>` on a full clone — 2294 for v1.15.0,
  # verified. A release build needs it: -PoctoDesktopVersion without
  # -PoctoBuild is a Gradle error (desktop/build.gradle.kts).
, octoBuild ? 2294

  # The callPackage here feeds in the flake's inputs, so unknown extra args
  # land here.
, ...
}:

let
  # The KDT libraries the Wayland launcher's JVM loads directly (lib/kdt/*.so
  # link against these; the X11 tree must not see them).
  waylandRuntime = [
    alsa-lib # libocto_audio.so (the engine, dlopened by JNA in both variants)
    glib
    libsecret
    libGL # GL/EGL itself comes from /run/opengl-driver on NixOS
    wayland
    libxkbcommon
    stdenv.cc.cc.lib
  ];

  # The app knows itself as app.winters.octo (the id the Flatpak and the
  # desktop registration upstream carry), so the entry keeps that name.
  # Only the X11 entry claims the audio MIME types and octo:// links; the
  # Wayland one stays a manual launcher and never becomes the default.
  desktopItems = [
    (makeDesktopItem {
      name = "app.winters.octo";
      desktopName = "Octo";
      genericName = "Music Player";
      comment = "A music player for Subsonic, Navidrome and Octo servers";
      exec = "octo %U";
      icon = "octo";
      terminal = false;
      categories = [ "AudioVideo" "Audio" "Player" ];
      keywords = [ "music" "player" "subsonic" "navidrome" "octo" ];
      mimeTypes = [
        "audio/mpeg"
        "audio/flac"
        "audio/mp4"
        "audio/aac"
        "audio/ogg"
        "audio/opus"
        "audio/wav"
        "audio/aiff"
        "x-scheme-handler/octo"
      ];
    })
    (makeDesktopItem {
      name = "app.winters.octo.wayland";
      desktopName = "Octo (Wayland)";
      genericName = "Music Player";
      comment = "A music player for Subsonic, Navidrome and Octo servers";
      exec = "octo-wayland %U";
      icon = "octo";
      terminal = false;
      categories = [ "AudioVideo" "Audio" "Player" ];
    })
  ];
in

stdenv.mkDerivation (finalAttrs: {
  pname = "octo-player";
  version = "1.15.0";

  src = fetchFromGitHub {
    owner = "winters27";
    repo = "octo-player";
    tag = "v${finalAttrs.version}";
    hash = "sha256-fpjXj4Jvw1gUY/sNs5sUi0frgDd9Py86ZXGQup3gn6U=";
  };

  patches = [
    ./patches/desktop-only.patch
    ./patches/nix-updates.patch
    ./patches/nix-slf4j.patch
    ./patches/sni-tray.patch
    ./patches/nix-dist.patch
  ];

  nativeBuildInputs = [
    copyDesktopItems
    gradle_9
    makeWrapper
  ];

  buildInputs = [
    fontconfig
    glib
    libGL
    libsecret
    libx11
    libxext
  ];

  mitmCache = gradle_9.fetchDeps {
    pkg = finalAttrs.finalPackage;
    data = ./deps.json;
  };

  octo-audioLib = rustPlatform.buildRustPackage {
    name = "octo-audioLib";
    src = "${finalAttrs.src}/audio-engine";
    cargoHash = "sha256-YSX8UVeIVta/9iR4+spkgzVQh8L7MsQf3iMKZY1sync=";

    nativeBuildInputs = [
      pkgconf
    ];
    buildInputs = [
      alsa-lib
    ];

    # tests cannot be done due to network use
    # making them impure
    doCheck = false;
  };

  gradleFlags = [
    "-Pocto.audioLib=${finalAttrs.octo-audioLib}/lib/libocto_audio.so"
    "-PoctoBuild=${toString octoBuild}"
    "-PoctoDesktopVersion=${finalAttrs.version}"
    "-Poctowayland=true"
    # No -Dorg.gradle.java.home: the gradle daemon's own JDK (25.0.5) serves
    # as the toolchain, as the previous jpackage build did. Probing a nix
    # openjdk home with the property trips Kotlin's JDK check
    # (ROOTS_RESOLUTION_ERROR).
  ];

  # nixDownloadDeps is injected by the Gradle setup hook and resolves every
  # resolvable configuration in every project, so regenerating deps.json with
  # it covers the Wayland module's runtimeClasspath and kdtNative, and the
  # slf4j-nop the patch adds. :desktop:checkRuntime is injected by the
  # Compose Desktop plugin alongside createDistributable and validates the
  # staged image (nixpkgs' own compose-based packages update through the
  # same pair).
  gradleUpdateTask = "nixDownloadDeps :desktop:checkRuntime";

  gradleBuildTask = ":desktop:installNixDist :desktop-wayland:installDist";

  desktopItems = desktopItems;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/share/icons/hicolor/512x512/apps

    # The X11 thin tree: octo.jar, the dependency jars in lib/, the engine
    # both loose in lib/app/resources/common and in the jar, the icon and the
    # launcher. (:desktop:installNixDist checks those on every run.)
    cp -r desktop/build/install/Octo/. $out/share/octo/

    # The Wayland tree: octo-wayland.jar, its (superset) dependency jars, the
    # KDT libraries in lib/kdt and its own launcher.
    cp -r desktop-wayland/build/install/Octo-Wayland/. $out/share/octo/wayland/

    # skiko's native: patched to its libraries at build time, so the run
    # needs no ~/.skiko extraction (a nix store tree brings no libGL,
    # libX11 or fontconfig there).
    ${buildPackages.patchelf}/bin/patchelf --set-rpath ${lib.makeLibraryPath [ libGL fontconfig libx11 libxext stdenv.cc.cc.lib ]} \
      $out/share/octo/lib/app/resources/libskiko-linux-x64.so

    # The two lib/ trees must stay apart. The Wayland classpath is a superset
    # of the X11 one, so the shared jars are identical bytes and hardlink in
    # the store — but kdt-common is Wayland-only and must stay off the X11
    # classpath, hence a separate share/octo/lib and share/octo/wayland/lib.

    # The theme icon the desktop entries name (Icon=octo).
    install -Dm644 $out/share/octo/lib/Octo.png \
      $out/share/icons/hicolor/512x512/apps/octo.png

    ln -s ../share/octo/octo $out/bin/octo
    ln -s ../share/octo/wayland/octo-wayland $out/bin/octo-wayland

    # X11: the launcher resolves JAVA from OCTO_JAVA, then JAVA_HOME, then
    # PATH — the wrapper defaults the first. OCTO_JNA_PATH is where JNA
    # dlopens libsecret AND glib from (LinuxSecretService loads both).
    # On LD_LIBRARY_PATH go alsa (the engine's libasound) and libstdc++ —
    # skiko's native is dlopened from the jar at run time and needs it, and
    # the old autoPatchelfHook no longer gets to patch anything.
    # fontconfig/X11 come from temurin's own rpaths, GL from
    # /run/opengl-driver (verify on the first run; see the report's
    # checklist).
    wrapProgram $out/share/octo/octo \
      --set-default OCTO_JAVA ${jdk25}/bin/java \
      --set-default OCTO_JNA_PATH ${lib.makeLibraryPath [ glib libsecret ]} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ alsa-lib stdenv.cc.cc.lib ]}

    # Wayland: the upstream octo-wayland launcher (not part of the carried
    # patches) resolves JAVA from $ROOT/runtime/bin/java, then JAVA_HOME,
    # then PATH — so here the wrapper defaults JAVA_HOME. It execs java
    # directly, so its KDT libraries need their dependencies on
    # LD_LIBRARY_PATH.
    wrapProgram $out/share/octo/wayland/octo-wayland \
      --set-default JAVA_HOME ${jdk25} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath waylandRuntime}

    runHook postInstall
  '';

  meta = {
    description = "A music player for Subsonic, Navidrome and Octo servers";
    homepage = "https://github.com/winters27/octo-player";
    license = lib.licenses.gpl3Plus;
    mainProgram = "octo";
    # The Wayland build's KDT libraries are linux-x64 only.
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryBytecode # mitm cache
    ];
  };
})
