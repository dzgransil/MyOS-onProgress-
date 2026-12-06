# MyOS Roadmap / Status (updated 2026-12-06)
Legend: [x] verified by running it  [~] done, weakly/partly verified  [ ] not started  [-] not testable in the environment used
"sandbox" = Claude's build/test environment. "local" = results reported by the project owner from their own VM (not independently reproduced).

## M1 Architecture & feasibility
- [x] Environment inspected; base distro chosen and documented (docs/ARCHITECTURE.md)
- [x] Licensing/redistribution audit (docs/LICENSING.md: audited 271 rootfs packages, firmware, microcode, NVIDIA, codecs, Secure Boot, trademark gaps)
- [x] Hardware/app compatibility matrix (docs/COMPATIBILITY.md: boot/GPU/network/app-format status and 1.3 GiB baseline footprint)

## M2 Bootable foundation
- [x] Build scripts: config validation, preflight, bind-mount cleanup, overlay-only fast path, atomic ISO replacement, sha256, build-info.json
- [x] UEFI and BIOS boot -> systemd -> self-test (10 pass + 1 skip at M2; 11 + 1 skip with the boot-mode check)  [local + sandbox, QEMU TCG]
- [x] Harness: full-marker DONE detection, no auto-poweroff in test entries, `-vga std`, fault-injection fixture, import-safe unittest suite, GRUB footer wait before menu keystrokes
- [~] Default "live" entry (quiet splash, no serial): covered only indirectly by the diagnostic entry
- [x] Shared D-Bus machine-id fixed in `build-rootfs.sh` (`/var/lib/dbus/machine-id -> /etc/machine-id`) with required `dbus` boot self-test (UEFI PASS, BIOS PASS, BIOS `inject-fail` PASS; distinct per-boot IDs verified)  [local, QEMU TCG]
- [ ] Package pinning (needs snapshot.ubuntu.com, unreachable from the sandbox)   [ ] Bit-for-bit reproducibility: NOT verified
- [~] GPU acceleration probe (`gpu-accel`): real `eglinfo` + `vulkaninfo --summary` probe installed and verified in UEFI & BIOS (`SKIP` with measured `llvmpipe` software fallback under `-vga std` TCG; `boot_test.py` also rejects `MISSING`; plain ISO grew from 1.0 GiB to 1.3 GiB / 1,365,979,136 bytes; real HW GPU path not yet tested on physical hardware).  [local, QEMU TCG]

## M2.1 Secure Boot boot path   (sandbox only; local validation pending)
- [x] `scripts/build-iso-secureboot.sh` derives `myos-0.1.0-amd64-sb.iso`; plain ISO untouched
- [x] Signer chain verified offline: shim = Microsoft UEFI CA 2011; GRUB and kernel = Canonical
- [x] POSITIVE: SB ISO boots under OVMF with Secure Boot enforced, self-test 11 pass/1 skip, guest reports `secureboot=on`, lockdown `integrity` (214 s)
- [x] NEGATIVE CONTROL: plain ISO (unsigned GRUB) shows no GRUB menu and no kernel for 150 s under the same firmware (run twice).
      Caveat: "refused" is inferred from nothing booting; the firmware's refusal message was not captured.
- [x] Regression on BOTH ISOs: UEFI without Secure Boot PASS, BIOS PASS; fault-injection fixture PASS (sandbox)
- [x] Unit tests: 25 pass (offline)
- [ ] Not tested: real hardware, VirtualBox, custom enrolled keys, third-party (NVIDIA) module signing/MOK
- [ ] The SB ISO is not yet the default artifact; `build-iso.sh` is unchanged (decide after local validation)

## M3..M7 not started (desktop shell, Control Center, installer, compat layers, USB writer)

## Known issues
- Test entries mask serial-getty@ttyS0 and casper-md5check and boot to multi-user.target (test profile only). Unverified whether serial-getty@ttyS0 works on the default entry under slow emulation.
- lsblk shows an unexplained second 1 GB optical device (sr1) in the QEMU configuration.
- `virtio-vga` + OVMF crashed QEMU 8.2.2 (rc -11) in the local environment; cause not established. Keep `-vga std`.
- Under UEFI the first DRM node is the firmware framebuffer or bochs-drm, not an accelerated driver.
- Local timing: a UEFI self-test took 341 s locally (TCG in VirtualBox); use generous timeouts.
- Nested VirtualBox + QEMU TCG intermittently hits an early guest kernel panic (`IO-APIC + timer doesn't work!` at ~0.005-2 s) on UEFI `q35` (`myos-0.1.0-amd64-sb.iso` hit this in 3/3 local UEFI/SB runs alongside VirtualBox CPU soft lockups; SB negative control passed).
