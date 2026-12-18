{ pkgs, ... }:
let
  # Chrome Web Store downloads, pinned by hash. The store serves the same bytes
  # for a given version, but `version` and `crxPath` must be kept in sync: the
  # External Extensions JSON pairs them, and a mismatch makes the browser
  # silently drop the extension.
  extensions = {
    gopass-bridge = {
      id = "kkhfnlkhiapbiehimabddjbimfaijdhk";
      version = "2.1.1";
      hash = "sha256-LIBSlO278r2D/UihS2KbfZhzfReFCWvMIoudkIUMtkQ=";
    };
    tab-session-manager = {
      id = "iaiomicjabeggjcfkbimgmglanimpnae";
      version = "7.4.0";
      hash = "sha256-9r9lRHTJ8/jtme/HlcOnVPUkuW2ybaxkn+7Jey2ibSQ=";
    };
    ublock-origin-lite = {
      id = "ddkjiahejlhfcafbddmgiahcphecmpfh";
      version = "2026.1210.1510";
      hash = "sha256-1HW+CZCxlpzFRS0mIf4SYb1NS99KssuHuDr7X2Kp7Lg=";
    };
  };

  # ungoogled-chromium ignores /etc/chromium/policies and the Web Store update
  # URL, so each add-on is handed to it as a local crx next to its version.
  fetchExtension = ext: pkgs.fetchurl {
    url = "https://clients2.google.com/service/update2/crx?response=redirect&prodversion=138.0&acceptformat=crx2,crx3&x=id%3D${ext.id}%26uc";
    inherit (ext) hash;
    name = "${ext.id}-${ext.version}.crx";
  };

  # --ozone-platform below is explicit; the generic wayland hint the wrapper
  # adds on top of it is harmless but pointless.
  commandLineArgs = [
    "--ozone-platform=wayland"
    "--ignore-gpu-blocklist"
    "--enable-gpu-rasterization"
    "--enable-zero-copy"
    "--enable-accelerated-video-decode"
    "--use-gl=egl"
    "--show-avatar-button=never"
  ];
in
{
  programs.chromium = {
    enable = true;
    package = pkgs.ungoogled-chromium;
    inherit commandLineArgs;

    extensions = map (name: {
      inherit (extensions.${name}) id version;
      crxPath = fetchExtension extensions.${name};
    }) (builtins.attrNames extensions);

    nativeMessagingHosts = [
      pkgs.gopass-jsonapi # speaks the gopass protocol the bridge expects
    ];
  };
}
