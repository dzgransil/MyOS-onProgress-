#!/bin/bash
# Build the privileged Rust daemon (services/myos-sysd) cleanly offline using Cargo + sd-bus.
set -euo pipefail
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
myos_load_config
need_tools cargo rustc gcc ar

SYSD_DIR="$ROOT/services/myos-sysd"
if [ -n "${CARGO_TARGET_DIR:-}" ]; then
  TARGET_DIR="$CARGO_TARGET_DIR"
elif [ -w "$BUILD_DIR" ] || { [ ! -e "$BUILD_DIR" ] && [ -w "$(dirname "$BUILD_DIR")" ]; }; then
  TARGET_DIR="$BUILD_DIR/cargo-target"
else
  TARGET_DIR="/tmp/myos-cargo-target-$(id -u)"
fi
[ -f "$SYSD_DIR/Cargo.toml" ] || die "missing $SYSD_DIR/Cargo.toml"

info "running myos-sysd unit tests"
CARGO_TARGET_DIR="$TARGET_DIR" cargo test --manifest-path "$SYSD_DIR/Cargo.toml" --offline

info "building myos-sysd (release)"
CARGO_TARGET_DIR="$TARGET_DIR" cargo build --manifest-path "$SYSD_DIR/Cargo.toml" --release --offline

BIN="$TARGET_DIR/release/myos-sysd"
[ -x "$BIN" ] || die "built binary missing: $BIN"
echo "built myos-sysd: $(ls -lh "$BIN" | awk '{print $5, $9}')"
