# cc-proxy — OpenAI-compatible HTTP proxy 

# Build via:
#   pkgs.callPackage ../pkgs/cc-proxy/default.nix { }
#
# The repo is private, so the fetch needs the git credentials exposed to the
# nix daemon by configuration.nix ->
#   systemd.services.nix-daemon.serviceConfig.EnvironmentFile =
#     "/etc/nixos/nix-daemon-environment";
# which supplies NIX_GITHUB_PRIVATE_USERNAME / NIX_GITHUB_PRIVATE_PASSWORD.
{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage rec {
  pname = "cc-proxy";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "aldzikridp";
    repo = "cc-proxy";
    rev = "8cc3a8a0094ff5301cc8b8f8f0b10ee17cf3a522";
    private = true;
    hash = "sha256-s7fp5ll2LsBjrFdBmbKR17Oe/g87qsiNeLoyDkKSG7Y=";
  };

  # Cargo.lock is committed; this pins every crate in it.
  cargoHash = "sha256-UOqKySy3NBmrH9+lP0C83Bu/6c6LVXEWa2imTmoaERQ=";

  # Upstream forbids unsafe code and denies clippy in CI; the suite is the unit
  # tests plus wiremock-backed integration tests (no real upstream call —
  # tests/live_image.rs is #[ignore]d and needs a subscription).
  doCheck = true;

  # Run the tests in the dev profile instead of inheriting buildType=release.
  # They are I/O-bound (wiremock over loopback), so they do not need LTO'd
  # code, and `--profile release` with lto=fat made checkPhase 4m12s against
  # 1m49s here: the whole build drops from 6m37s to 4m13s.
  checkType = "debug";

  # stdenv strips bin/ with `-S -p` (drop debug info, keep .symtab/.strtab),
  # which leaves 881 KB of symbols in this binary. Opting bin/ into stripAllList
  # switches it to `-s -p`: 6.23 MB -> 5.35 MB. The `.dep-v0` section that
  # cargo-auditable writes is untouched, so dependency auditing still works.
  stripAllList = [ "bin" ];

  meta = {
    description = "OpenAI-compatible proxy";
    homepage = "https://github.com/aldzikridp/cc-proxy";
    # Upstream ships no LICENSE file and no license field, so none is declared
    # here (its own flake omits it too). Treat it as personal-use only.
    mainProgram = "cc-proxy";
    platforms = lib.platforms.unix;
  };
}
