# LearnHarness — an agent harness for learning (adaptive teaching, practice,
# and a persistent knowledge graph).
#
# Why the upstream `.deb` and not a source build: `npm run build` is only half
# the payload. It runs `next build` (output: "standalone") and THEN
# scripts/build-server.mjs curates the result (copies public/ + .next/static,
# rebuilds the Core plugin bundles from five separate plugin projects,
# refuses to package the repo's data/ + auth.json, prunes build-only paths).
# Reproducing that inside a Nix sandbox means a fixed-output `npm ci` over
# ~3500 traced packages per plugin project, plus Next's file tracer, which
# resolves paths at build time. The released .deb is the same artifact the
# app's own payload tests cover, and 0.7.0 is tagged.
#
# What the package has to fix up (verified against 0.7.0 on NixOS 26.05):
#   - autoPatchelf: the bundled Electron, chrome-sandbox, libffmpeg.so and the
#     three native server modules (sharp, @napi-rs/canvas, @resvg/resvg-js)
#     all link against FHS paths ($ORIGIN rpath + libvips in-tree).
#   - EGL: the venv ships libvk_swiftshader.so but no libEGL.so.1, so ANGLE
#     falls back to no GL context ("GLDisplayEGL::Initialize failed"). libglvnd
#     on the runpath supplies the entry points; the vendor driver still comes
#     from the host's hardware.graphics.
#   - chrome-sandbox: left 0755, so Electron uses the kernel's unprivileged
#     user namespaces. This host allows them (user.max_user_namespaces > 0);
#     a setuid helper cannot be produced from the store anyway.
#   - auto-update: the baked app-update.yml points at GitHub Releases, where
#     electron-updater would download a .deb it can never install into
#     /nix/store. Rewritten to a generic feed pinned at THIS release, so the
#     updater reports "not available" instead of failing or half-installing.
#
# Build via:
#   pkgs.callPackage ../pkgs/learnharness/default.nix { }
#
# Runtime data: $XDG_CONFIG_HOME/LearnHarness/{data,auth.json} (model keys are
# read and written there by the app; nothing is declared through Nix).
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  # Electron's own NEEDED list (see readelf -d on the bundled binary).
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  gdk-pixbuf,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libnotify,
  libpulseaudio,
  libsecret,
  libxkbcommon,
  nspr,
  nss,
  pango,
  systemd,
  libX11,
  libXcomposite,
  libXdamage,
  libXext,
  libXfixes,
  libXrandr,
  libxcb,
  libxshmfence,
  # libglvnd supplies the libEGL.so.1 / libGLX.so.0 ANGLE dlopens; the vendor
  # driver itself comes from the host (hardware.graphics). xdg-utils backs the
  # links the app opens in a real browser.
  libglvnd,
  libGL,
  xdg-utils,
}:

let
  pname = "learnharness";
  version = "0.7.0";

  # Downloading the .deb rather than Extracting the AppImage: the AppImage
  # route only works through appimageTools' FHS bwrap env, which pulls a
  # second Electron-sized closure (1.9 GiB vs 0.9 GiB on disk here) and
  # leaves the app without the AppImage env its updater expects.
  src = fetchurl {
    url = "https://github.com/amosblomqvist/learnharness/releases/download/v${version}/LearnHarness-${version}-amd64.deb";
    hash = "sha256-NlUJsznG0ZGRtvj8wwv2HdO0yHQhT7BIbu3h7hBTJtY=";
  };
in
stdenv.mkDerivation {
  inherit pname version src;

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    cairo
    cups
    dbus
    expat
    gdk-pixbuf
    glib
    gtk3
    libdrm
    libgbm
    libnotify
    libpulseaudio
    libsecret
    libxkbcommon
    nspr
    nss
    pango
    systemd
    libX11
    libXcomposite
    libXdamage
    libXext
    libXfixes
    libXrandr
    libxcb
    libxshmfence
    libGL
    libglvnd
  ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb --fsys-tarfile $src | tar -x --no-same-owner
    runHook postUnpack
  '';

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    # /opt/LearnHarness → $out/opt/learnharness: the layout the app expects
    # (server.js resolves resources/ relatively), minus the FHS path.
    mkdir -p $out/opt/learnharness $out/bin
    cp -r opt/LearnHarness/. $out/opt/learnharness/

    mkdir -p $out/share/applications $out/share/icons/hicolor/512x512/apps
    cp usr/share/applications/learnharness.desktop $out/share/applications/
    cp usr/share/icons/hicolor/512x512/apps/learnharness.png \
      $out/share/icons/hicolor/512x512/apps/
    substituteInPlace $out/share/applications/learnharness.desktop \
      --replace-quiet '/opt/LearnHarness/learnharness' 'learnharness'

    # `makeWrapper --add-flags` is not enough here: the binary must stay on
    # its own $ORIGIN rpath for libffmpeg.so, so only PATH and the wrapper
    # are added.
    makeWrapper $out/opt/learnharness/learnharness $out/bin/learnharness \
      --prefix PATH : ${lib.makeBinPath [ xdg-utils ]}

    # Pin the update feed to the release we packaged; electron-updater then
    # answers "not available" instead of downloading an uninstallable .deb.
    cat > $out/opt/learnharness/resources/app-update.yml <<EOF
    provider: generic
    url: https://github.com/amosblomqvist/learnharness/releases/download/v${version}
    updaterCacheDirName: learnharness-updater
    EOF

    runHook postInstall
  '';

  # $ORIGIN keeps the bundled libffmpeg.so resolvable; libglvnd supplies
  # libEGL.so.1 so ANGLE initializes without falling back to the host paths.
  appendRunpaths = [ "$ORIGIN" (lib.makeLibraryPath [ libglvnd ]) ];

  meta = {
    description = "Agent harness for learning: adaptive teaching, practice, and a persistent knowledge graph";
    homepage = "https://github.com/amosblomqvist/learnharness";
    license = lib.licenses.agpl3Only;
    mainProgram = "learnharness";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
