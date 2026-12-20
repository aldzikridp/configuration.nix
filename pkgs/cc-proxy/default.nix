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
  lld,
  # Build the binary for this machine's CPU (znver1) instead of a portable
  # baseline. Off by default so the output stays runnable on other hosts and
  # safe to publish to a binary cache; see home.nix, which turns it on for
  # EVA-02 only.
  tuneForHost ? false,
}:

rustPlatform.buildRustPackage rec {
  pname = "cc-proxy";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "aldzikridp";
    repo = "cc-proxy";
    rev = "563f928b6fb099edaad1a4cae15ac536a0f3a754";
    private = true;
    hash = "sha256-YjJSJCLB8QeCuE3jGRyWPvdMskHxkr2wSadM6ZBdxOs=";
  };

  # Cargo.lock is committed; this pins every crate in it.
  cargoHash = "sha256-UOqKySy3NBmrH9+lP0C83Bu/6c6LVXEWa2imTmoaERQ=";

  # Upstream's [profile.release] is fat LTO with one codegen unit: single-
  # threaded, and it OOM-killed rustc during the xerj build on this 13 GB box.
  # Thin LTO + 16 units keeps cross-crate inlining while using all 8 threads.
  CARGO_PROFILE_RELEASE_LTO = "thin";
  CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";

  # lld shortens the final link, which fat/thin LTO makes the largest
  # single-threaded step. target-cpu=native is gated on tuneForHost because
  # the tuned binary only runs on this machine's CPU.
  RUSTFLAGS = lib.optionalString tuneForHost "-C target-cpu=znver1 "
    + "-C link-arg=-fuse-ld=lld";

  # lld is found on PATH at link time; the C deps here are all pure Rust
  # (rustls+ring), so it is the only toolchain addition.
  nativeBuildInputs = [ lld ];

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
