# MyOS Roadmap / Status (updated 2026-10-21)
Legend: [x] verified by running it  [~] done, weakly/partly verified  [ ] not started  [-] skipped/not testable here

## M1 Architecture & feasibility
- [x] Environment inspected; base distro chosen and documented (docs/ARCHITECTURE.md)
- [ ] Licensing/redistribution audit (firmware, NVIDIA, codecs)
- [ ] Hardware/app compatibility matrix

## M2 Bootable foundation
- [x] Boot "hang" investigated: NOT a hang in the tested ISO (see below)
- [x] Build scripts: config validation, preflight (root/tools/disk), bind-mount cleanup on exit/INT/TERM,
      overlay-only fast path, atomic ISO replacement, ISO structure checks, sha256 verify, build-info.json
- [x] UEFI boot -> systemd -> self-test PASS (10 pass, 1 skip)   [QEMU/OVMF, no KVM]
- [x] Legacy BIOS boot -> systemd -> self-test PASS (10 pass, 1 skip)   [QEMU/SeaBIOS, no KVM]
- [x] Harness fault-injection fixture: forced failure is judged FAIL; offline unit tests (9 cases) pass
- [x] Diagnostic boot entry (default graphical.target, no masks, no self-test) reaches multi-user.target
- [~] Default "live" entry (quiet splash, no serial) : not machine-verifiable over serial; covered indirectly by the diagnostic entry (same rootfs/target)
- [ ] Secure Boot (ISO uses unsigned GRUB; needs shim-signed)  [ ] VirtualBox as the VM under test  [ ] Package pinning
- [ ] Bit-for-bit reproducibility: NOT verified (two clean builds not compared; packages float with mirror)
- [ ] GPU acceleration: NOT tested (gpu-accel is SKIP). DRM node presence only.

## M3..M7 not started (desktop shell, Control Center, installer, compat layers, USB writer)
## Known issues
- The test entries mask serial-getty@ttyS0 and casper-md5check and boot to multi-user.target (test profile only).
  Not verified: whether serial-getty@ttyS0 works on the default entry under slow emulation (it hit systemd's 90 s device timeout once).
- lsblk shows an unexplained second 1 GB optical device (sr1) in the QEMU configuration.
- Under UEFI, card0 is firmware-framebuffer simpledrm; virtio_gpu is loaded but test does not identify which node it owns.
