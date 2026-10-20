# MyOS Roadmap / Status (updated 2026-10-20)
Legend: [x] verified  [~] done but weakly verified  [ ] not started  [!] blocked

## M1 Architecture & feasibility
- [x] Environment inspected (1 vCPU, 3.9 GB RAM, ~9 GB free, no /dev/kvm, root, Ubuntu mirrors only)
- [x] Base distro selected + documented (docs/ARCHITECTURE.md)
- [ ] Licensing/redistribution audit (firmware, NVIDIA, codecs)
- [ ] Hardware/app compatibility matrix

## M2 Bootable foundation
- [x] Reproducible-ish build scripts (rootfs, ISO)
- [x] ISO builds (1009 MB, sha256 recorded)
- [x] Boots under QEMU **UEFI/OVMF**, TCG, systemd reaches multi-user
- [x] DHCP network + gateway ping; virtio GPU + DRM node detected
- [~] live-squashfs / journald checks are weak (pipe exit status) — tighten
- [ ] Legacy BIOS boot test (ISO is hybrid; untested)
- [ ] Secure Boot boot test (needs shim-signed in ISO; currently unsigned GRUB)
- [ ] VirtualBox test
- [ ] Package-version pinning for true reproducibility

## M3..M7  — not started (desktop shell, Control Center, installer, compat layers, USB writer)
## Blockers
- No KVM: boots take ~5 min; GPU acceleration (virgl/real GPU) cannot be tested here.
- 1 vCPU / ~9 GB disk: a full desktop image (KDE+Qt dev) will strain squashfs build time and space.
