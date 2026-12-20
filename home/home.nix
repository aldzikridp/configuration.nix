{ pkgs, osConfig, ... }:
{
  imports = [
    ./foot.nix
    ./sway
    ./lf
    #./yazi.nix
    ./mpv.nix
    ./mpd.nix
    ./ncmpcpp
    ./zathura.nix
    ./bash.nix
    ./fzf.nix
    ./firefox
    ./neovim
    ./ungoogle-chromium
  ];
  home.packages = with pkgs;[
    gopass
    pwgen
    ffmpeg-full
    glow
    ffmpegthumbnailer # video thumbnail
    kopia
    ripgrep
    rmpc
    rsync
    rclone
    (pkgs.callPackage ../pkgs/fzf-tab/default.nix { })
    (pkgs.callPackage ../pkgs/vnote/default.nix { })
    #(libsForQt5.callPackage ../pkgs/qqsp/default.nix { })
    pamixer
    unrar-wrapper
    unzip
    whois
    zbar #for QR
    zip
    parallel
    bat 
    fd
    imagemagick
    lazygit
    nixd
    buku
    p7zip
    btop
    chezmoi
    jq
    brightnessctl
    pavucontrol
    grim
    openttd
    thunderbird
    telegram-desktop
    tor-browser
    ayugram-desktop
    liferea
    xournalpp
    #(pkgs.callPackage ../pkgs/rifle/default.nix { })
    #(transmission_4.override { enableCli = false; })
    transmission_4
    unstable.obscura
    unstable.codebase-memory-mcp
    unstable.pi-coding-agent
    context7-mcp
    rtk
    # Standalone `semsearch` CLI. Built against the SAME extended package
    # set as the llm env (home/python-package-extensions.nix) so it shares
    # one openai 3.3.1 derivation — semsearch passes httpx2 clients into
    # the OpenAI SDK, which hard-fails on an openai version mismatch.
    #((pkgs.unstable.extend (import ./python-package-extensions.nix)).python3Packages.callPackage ../pkgs/semsearch/default.nix { })
    (pkgs.callPackage ../pkgs/hax/default.nix { })
    (pkgs.callPackage ../pkgs/cc-proxy/default.nix {
      # Same gate as xerj below: the tuned build only runs on EVA-02's CPU.
      tuneForHost = osConfig.networking.hostName == "EVA-02";
    })
    (pkgs.callPackage ../pkgs/xerj/default.nix {
      # Only EVA-02's CPU (Zen+) understands the AVX2/FMA code this build
      # produces, so gate the host-tuned build on the host name.
      tuneForHost = osConfig.networking.hostName == "EVA-02";
    })
    (pkgs.python3Packages.callPackage ../pkgs/mcpc/default.nix { })
    # Desktop app; wraps upstream's .deb. Writes ~/.config/LearnHarness at
    # runtime (its own settings UI owns the model keys).
    (pkgs.callPackage ../pkgs/learnharness/default.nix { })
  ];
  programs = {
    lazygit.enable = true;
    gpg.enable = true;
  };
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    setSessionVariables = false;
  };
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "text/html" = [ "firefox.desktop" ];
      "x-scheme-handler/http" = [ "firefox.desktop" ];
      "x-scheme-handler/https" = [ "firefox.desktop" ];
    };
  };
  # Optional, hint Electron apps to use Wayland:

  fonts.fontconfig.enable = true;
  services.gpg-agent = {
    enable = true;
    defaultCacheTtl = 43200;
    maxCacheTtl = 43200;
  };
  services.udiskie.enable = true;
  home.sessionVariables.NIXOS_OZONE_WL = "1";
  home.stateVersion = "24.05";
}
