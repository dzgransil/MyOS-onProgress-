# Building and testing MyOS

## Host requirements
- Ubuntu 22.04/24.04 build host (a VM is fine). Root access for chroot/mount (`sudo`).
- >= 5 GB free disk for a full build, >= 3 GB for an ISO-only rebuild; >= 3 GB RAM recommended.
- Packages: `sudo apt install debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin mtools qemu-system-x86 ovmf rustc cargo libsystemd-dev gcc shellcheck`
- Network access to archive.ubuntu.com / security.ubuntu.com for the first build.
- KVM is optional. Without it QEMU uses software emulation: a self-test boot took ~100-280 s in our
  runs. In VirtualBox, nested virtualization is usually unavailable, so expect software emulation.

Nothing here touches physical disks or the host bootloader. Everything is written under `build/`.
The VMs have no writable disk (the ISO is attached read-only).

## Build
    cd ~/MyOS/myos
    sudo scripts/build-rootfs.sh            # full build, resumable; ~10+ min first time
    sudo scripts/build-rootfs.sh --overlay-only   # fast: re-apply image/overlay only
    sudo scripts/build-iso.sh               # squashfs + ISO; verifies, then replaces the old ISO
Outputs (`build/out/`): `myos-0.1.0-amd64.iso`, `myos-0.1.0-amd64.iso.sha256`, `build-info.json`
(kernel, package list, hash). Verify: `cd build/out && sha256sum -c myos-0.1.0-amd64.iso.sha256`.
A failed or interrupted build leaves the previous ISO untouched. Bind mounts are released on exit/Ctrl-C.
Leftover mounts: `sudo umount -R -l build/rootfs/dev build/rootfs/proc build/rootfs/sys build/rootfs/run`.

## Test
    python3 tests/unit/test_judge.py                                  # offline verdict-logic tests
    python3 tests/vm/boot_test.py build/out/myos-0.1.0-amd64.iso      # UEFI self-test
    python3 tests/vm/boot_test.py build/out/myos-0.1.0-amd64.iso --bios
    python3 tests/vm/boot_test.py build/out/myos-0.1.0-amd64.iso --entry inject-fail   # harness regression
    python3 tests/vm/boot_test.py build/out/myos-0.1.0-amd64.iso --entry diagnostic    # verbose boot, graphical target
    python3 tests/vm/desktop_test.py build/out/myos-0.1.0-amd64.iso --bios             # M3/M4 Wayland shell + Control Center + Polkit screenshots
    python3 tests/vm/desktop_test.py build/out/myos-0.1.0-amd64-sb.iso --bios --verify-installer   # M5 Calamares launch + Wayland render check
    python3 tests/vm/desktop_test.py build/out/myos-0.1.0-amd64-sb.iso --bios --verify-software    # M6 Software Center launch + compat probe check
    python3 tests/vm/boot_test.py --replay build/out/uefi-boot-test.log                # re-judge a saved log
No typing into QEMU is needed: the harness drives GRUB over the serial port. Exit codes:
0 pass, 1 check failed, 2 timeout, 3 environment error. Serial logs are always kept.

### Markers (printed by `/usr/local/lib/myos/selftest.sh`)
`MYOS-TEST <name> <PASS|FAIL|SKIP> <detail>`. Required PASS: os_release, kernel, systemd, live-root,
block-devices, journald, dbus, sysd, compat, graphics-pci, drm-node, net-dhcp, net-gateway, DONE. `gpu-accel` runs
`eglinfo` + `vulkaninfo --summary` (`PASS` on hardware GPU accel, `SKIP` on software fallback such as
`llvmpipe`, `FAIL` if the probe fails or is missing). `DONE` is PASS only if no check failed. A required SKIP or missing marker fails the run.

## Troubleshooting
- **"Timeout ... still progressing at stage X"**: usually just slow emulation. Re-run with `--timeout 1800`.
  The harness prints the furthest boot stage reached and keeps the serial log and QEMU stderr.
- **Log stops after `init-bottom`**: this is the normal quiet period while systemd starts under emulation
  (sysctl/ldconfig/networkd each took 30-75 s in our slowest run). Wait before calling it a hang.
- `touch: /root/var/crash/crash.init` and `overlayfs: null uuid detected` are benign; they appear in passing boots.
- Selected GRUB entry wrong -> harness fails with a message; entry order lives in `scripts/build-iso.sh` (keep in sync with `ENTRIES` in boot_test.py).

## Secure Boot ISO and tests (M2.1)
See docs/SECURE-BOOT.md. Unit tests (import-safe, no VM): `python3 -m unittest discover -s tests/unit -v`.
The self-test also prints an informational `boot-mode` marker (`mode=uefi secureboot=on lockdown=...`); the existing
harness ignores it, `tests/vm/secureboot_test.py` asserts it. Test boot entries no longer power the VM off; the harness stops QEMU.
Test VMs use `-vga std`; do NOT switch to `virtio-vga` (it crashed QEMU 8.2.2 with OVMF in one environment; cause unknown).
