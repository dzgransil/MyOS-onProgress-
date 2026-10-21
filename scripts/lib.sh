#!/bin/bash
# Shared helpers for MyOS build scripts. Source, don't execute.
# shellcheck shell=bash

die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }

# shellcheck disable=SC2034  # globals below are consumed by the scripts that source this file
myos_load_config() {
  ROOT="$(cd "$(dirname "${BASH_SOURCE[1]}")/.." && pwd)"
  # shellcheck source=../config/myos.conf
  . "$ROOT/config/myos.conf"
  local v
  for v in MYOS_NAME MYOS_VERSION MYOS_CODENAME MYOS_BASE_SUITE MYOS_MIRROR MYOS_HOSTNAME \
           MYOS_ISO_LABEL MYOS_SQUASH_COMP SOURCE_DATE_EPOCH; do
    [ -n "${!v:-}" ] || die "config/myos.conf: $v is empty or unset"
  done
  [[ "$MYOS_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "MYOS_VERSION '$MYOS_VERSION' must look like 1.2.3"
  [[ "$MYOS_ISO_LABEL" =~ ^[A-Z0-9_]{1,32}$ ]] || die "MYOS_ISO_LABEL must be 1-32 chars of A-Z 0-9 _"
  [[ "$SOURCE_DATE_EPOCH" =~ ^[0-9]+$ ]] || die "SOURCE_DATE_EPOCH must be an integer"
  case "$MYOS_SQUASH_COMP" in zstd|xz|gzip|lz4) ;; *) die "MYOS_SQUASH_COMP must be zstd|xz|gzip|lz4";; esac
  BUILD_DIR="${BUILD_DIR:-$ROOT/build}"
  case "$BUILD_DIR" in "$ROOT"/*|/tmp/*) ;; *) die "BUILD_DIR '$BUILD_DIR' must be inside the project or /tmp";; esac
  RFS="$BUILD_DIR/rootfs"; OUT="$BUILD_DIR/out"; STAGE="$BUILD_DIR/iso"
  export SOURCE_DATE_EPOCH
}

need_tools() {
  local missing=() t
  for t in "$@"; do command -v "$t" >/dev/null || missing+=("$t"); done
  [ ${#missing[@]} -eq 0 ] || die "missing tools: ${missing[*]}  (try: sudo apt install debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin mtools qemu-system-x86 ovmf)"
}

need_root() { [ "$(id -u)" -eq 0 ] || die "must run as root (chroot/mount); run with sudo. Only touches $BUILD_DIR."; }

need_space_gb() {  # need_space_gb <dir> <GB>
  local avail; avail=$(df -BG --output=avail "$1" | tail -1 | tr -dc 0-9)
  [ "$avail" -ge "$2" ] || die "only ${avail}G free under $1; need >= ${2}G"
}

# Unmount every mount at or below $1, deepest first. Safe to call repeatedly.
# Refuses to act on anything outside the given directory.
umount_tree() {
  local base; base="$(readlink -f "$1")"
  [ -n "$base" ] && [ "$base" != "/" ] || return 0
  local m
  while IFS= read -r m; do
    umount -l "$m" 2>/dev/null || true
  done < <(findmnt -rn -o TARGET | awk -v b="$base/" 'index($0, b)==1' | sort -r)
}
