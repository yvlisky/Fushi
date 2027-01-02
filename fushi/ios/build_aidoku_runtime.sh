#!/bin/sh
# Build the Aidoku Rust runtime as a static library for the current Xcode
# SDK/architecture and copy it to $TARGET_BUILD_DIR for Runner to link.
#
# This script is invoked from Runner's "Build Aidoku Runtime" shell phase.
# It intentionally never downloads toolchains or Simulator components: the
# required Rust target must already be installed. Physical-device builds use
# aarch64-apple-ios; Simulator builds use the matching *-apple-ios-sim target.
#
# Xcode's build environment does not reliably include ~/.cargo/bin, so add it
# here and resolve cargo from PATH, $CARGO, or the standard rustup location.
set -eu

export PATH="$HOME/.cargo/bin:$PATH"

if [ -n "${CARGO:-}" ]; then
  cargo_bin="$CARGO"
elif command -v cargo >/dev/null 2>&1; then
  cargo_bin="$(command -v cargo)"
elif [ -x "$HOME/.cargo/bin/cargo" ]; then
  cargo_bin="$HOME/.cargo/bin/cargo"
else
  echo "error: cargo not found; install Rust with rustup before building Fushi for iOS." >&2
  exit 1
fi

# Xcode exports SRCROOT=<repo>/fushi/ios. The Rust crate lives at
# <repo>/native/aidoku_runtime, two levels above fushi/ios.
repo_root="$(cd "$SRCROOT/../.." && pwd)"
crate_dir="$repo_root/native/aidoku_runtime"
if [ ! -f "$crate_dir/Cargo.toml" ]; then
  echo "error: Aidoku runtime crate not found at $crate_dir" >&2
  exit 1
fi

case "${PLATFORM_NAME:-iphoneos}" in
  iphoneos)
    rust_target="aarch64-apple-ios"
    ;;
  iphonesimulator)
    case "${ARCHS:-arm64}" in
      *arm64*)
        rust_target="aarch64-apple-ios-sim"
        ;;
      *x86_64*)
        rust_target="x86_64-apple-ios"
        ;;
      *)
        echo "error: unsupported Simulator ARCHS=${ARCHS:-} (expected arm64 or x86_64)." >&2
        exit 1
        ;;
    esac
    ;;
  *)
    echo "error: unsupported PLATFORM_NAME=${PLATFORM_NAME:-} (expected iphoneos or iphonesimulator)." >&2
    exit 1
    ;;
esac

# rustup owns the sysroot; ask it where the target stdlib should live and
# fail with an actionable message instead of letting cargo emit a cryptic
# "can't find crate for std" error.
if command -v rustc >/dev/null 2>&1; then
  rustc_bin="$(command -v rustc)"
elif [ -x "$HOME/.cargo/bin/rustc" ]; then
  rustc_bin="$HOME/.cargo/bin/rustc"
else
  echo "error: rustc not found; install Rust with rustup before building Fushi for iOS." >&2
  exit 1
fi

sysroot="$("$rustc_bin" --print sysroot)"
if [ ! -d "$sysroot/lib/rustlib/$rust_target" ]; then
  echo "error: Rust target $rust_target is not installed (PLATFORM_NAME=${PLATFORM_NAME:-iphoneos}, ARCHS=${ARCHS:-arm64}). Install it explicitly with `rustup target add $rust_target`; this build script never downloads toolchains or Simulator components." >&2
  exit 1
fi

# Keep Cargo's build artifacts inside the Xcode build directory so clean
# builds are actually clean and parallel configurations do not collide.
# Fall back to a crate-local target dir when run outside Xcode.
if [ -n "${TARGET_TEMP_DIR:-}" ]; then
  cargo_target_dir="$TARGET_TEMP_DIR/aidoku-runtime-target"
else
  cargo_target_dir="$crate_dir/target"
fi

# Match the app's minimum deployment target so the static library does not
# reference symbols newer than the Runner binary allows.
export IPHONEOS_DEPLOYMENT_TARGET="${IPHONEOS_DEPLOYMENT_TARGET:-15.0}"

"$cargo_bin" build \
  --manifest-path "$crate_dir/Cargo.toml" \
  --release \
  --target "$rust_target" \
  --target-dir "$cargo_target_dir"

built_library="$cargo_target_dir/$rust_target/release/libfushi_aidoku_runtime.a"
if [ ! -f "$built_library" ]; then
  echo "error: expected Aidoku runtime library was not produced at $built_library" >&2
  exit 1
fi

mkdir -p "$TARGET_BUILD_DIR"
cp "$built_library" "$TARGET_BUILD_DIR/libfushi_aidoku_runtime.a"
