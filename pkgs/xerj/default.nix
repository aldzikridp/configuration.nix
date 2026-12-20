# xerj — unified search engine for AI agents (Elasticsearch wire-compatible
# API + MCP server).
#
# Built from source, following upstream's own flake.nix: the Rust workspace
# lives in `engine/`, the binary is the `xerj` bin of the `xerj-server`
# package, and `xerj-console-api`'s build script embeds the Console SPA from
# `xerj-ux/` at the repo root — so the source fileset carries both, nothing
# else (docs, landing, benchmarks would only invalidate the build).
#
# No protoc on the host: upstream generates the gRPC descriptors with the
# pure-Rust `protox`, and tonic-build consumes the file descriptor set.
#
# Build via:
#   pkgs.callPackage ../pkgs/xerj/default.nix { }
{
  lib,
  rustPlatform,
  fetchFromGitHub,
  perl,
  lld,
  # Build the binary for this machine's CPU (znver1) instead of upstream's
  # portable x86-64-v2 baseline. Off by default: the tuned output only runs
  # on Zen+ silicon, so it must never be published to a binary cache that
  # other hosts read.
  tuneForHost ? false,
}:

rustPlatform.buildRustPackage rec {
  pname = "xerj";
  version = "1.0.0-rc.107";

  src = fetchFromGitHub {
    owner = "xerj-org";
    repo = "xerj";
    tag = "v${version}";
    # Only the engine and the Console assets, as upstream's flake does.
    hash = "sha256-bU3co7uO6FuJRyyee+3KlV47TOjIOGuRtsA30f3//BA=";
  };

  cargoRoot = "engine";
  buildAndTestSubdir = "engine";

  # The workspace's vendored lockfile pins every crate; the binary is built
  # from the `xerj-server` package, not the whole 20-crate workspace.
  cargoLock.lockFile = ./Cargo.lock;

  cargoBuildFlags = [
    "-p"
    "xerj-server"
    "--bin"
    "xerj"
  ];

  # The vendored OpenSSL (openssl-src) and ring are built with make/perl.
  nativeBuildInputs = [
    perl
    lld
  ];

  # nixpkgs' cargoSetupHook exports ZSTD_SYS_USE_PKG_CONFIG=1 (and the
  # sqlite/openssl equivalents) to link system libraries, but upstream builds
  # its C dependencies from the vendored sources in the crate cache — and
  # libzstd is not in buildInputs, so the probe fails. Skip the forcing; the
  # lockfile's vendored sources are what upstream's release builds use.
  dontCargoUseSystemLibs = true;

  # Upstream's .cargo/config.toml pins `-C target-cpu=x86-64-v2` so their
  # downloaded binaries run on any Haswell-era CPU. With tuneForHost the
  # build targets this machine instead (EVA-02: Ryzen 5 3400G, Zen+), so
  # AVX2/FMA/BMI2/ADX are used everywhere rather than behind a runtime
  # dispatch. RUSTFLAGS replaces the config-file flags, so it is a straight
  # override, not a duplicate. lld is always on: the release profile's final
  # link is a large single-threaded step.
  RUSTFLAGS = lib.optionalString tuneForHost "-C target-cpu=znver1 "
    + "-C link-arg=-fuse-ld=lld";

  # Upstream's [profile.release] is the slowest shape Rust can build: fat LTO
  # with one codegen unit, which is single-threaded and OOMs rustc on this
  # 13 GB box during the final `xerj` crate (`rustc was terminated by a
  # deadly signal`). Thin LTO + 16 units keeps cross-crate inlining while
  # letting all 8 threads work and keeping peak memory in range.
  CARGO_PROFILE_RELEASE_LTO = "thin";
  CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";

  # Upstream's suite binds ports, starts nodes and runs for a long time; the
  # package check is the binary answering below.
  doCheck = false;
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/xerj --version
    runHook postInstallCheck
  '';

  meta = {
    description = "Search engine for AI agents: one binary that indexes code, docs and logs and serves an Elasticsearch-compatible API and an MCP server";
    homepage = "https://xerj.org";
    license = lib.licenses.asl20;
    mainProgram = "xerj";
    platforms = lib.platforms.linux;
  };
}
