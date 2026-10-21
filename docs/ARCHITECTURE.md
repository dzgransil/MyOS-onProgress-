# MyOS Architecture (Milestone 1 decisions)

## Base distribution: Ubuntu 24.04 LTS (noble)
| Criterion | Ubuntu 24.04 | Fedora | Debian 12 |
|---|---|---|---|
| Support window | 5 yr (10 w/ Pro) | ~13 months | ~3 yr (+LTS) |
| Kernel/GPU stack | 6.8 GA, HWE rolling | newest | older |
| NVIDIA driver pipeline | `ubuntu-drivers`, signed modules | via RPM Fusion (3rd party) | non-free, manual |
| Secure Boot | signed shim/GRUB/kernel | yes | yes |
| Live/installer tooling | casper, Calamares | dracut/Anaconda | live-build |
| Flatpak/Snap/DEB | all in archive | no DEB/Snap native | Flatpak ok |

**Chosen: Ubuntu 24.04.** Honest note: a practical tiebreaker was that the dev sandbox can reach only
Ubuntu mirrors. Fedora remains a credible alternative; the base is isolated in `config/myos.conf`
and the build scripts, but only one base is maintained.
Licensing: all packages are redistributable; Ubuntu trademarks must be removed from branding
(MyOS already replaces os-release). Non-free firmware/NVIDIA need a compliance review before release.

## Build pipeline
`debootstrap` -> chroot customization -> overlay (`image/overlay`) -> `mksquashfs` (zstd) ->
`grub-mkrescue` (hybrid BIOS+UEFI ISO). Chosen over live-build/Docker: small, auditable, no KVM/container
requirement. Reproducibility is **partial** so far (fixed SOURCE_DATE_EPOCH; package versions float with the
mirror — snapshot pinning is a roadmap item).

## Planned component choices (not yet implemented)
- Compositor/shell: Wayland, KWin (mature, blur/translucency effects) + Qt6/QML shell; avoids writing a compositor.
- Privileged services: Rust daemons over D-Bus with polkit authorization, JSON-schema validated, audit logged.
- System Control Center: Qt/QML front-end talking only to those daemons.
- Installer: Calamares (mature) with MyOS branding, rather than a new installer.
- Packages: apt + Flatpak (primary), AppImage launcher, optional snapd, Wine optional.
- Snapshots: btrfs/snapper (or timeshift-style) on installed system; to be validated.

## Test strategy
QEMU + OVMF (UEFI) and SeaBIOS (BIOS), serial-console marker protocol (`MYOS-TEST name PASS|FAIL detail`), driven by
`tests/vm/boot_test.py`. No KVM available in current sandbox: tests run under TCG emulation (~5 min boot).

## Test-boot profile
Test GRUB entries add `systemd.unit=multi-user.target` and mask `casper-md5check` and `serial-getty@ttyS0` to avoid
long, uninformative waits under software emulation. The default entry is unchanged. See docs/BUILD-AND-TEST.md.

## Secure Boot (M2.1)
A separate derived ISO (`myos-<ver>-amd64-sb.iso`) boots via Microsoft-signed shim -> Canonical-signed GRUB -> Canonical-signed
kernel. It is derived from the plain ISO by replacing only the EFI image; BIOS boot and the GRUB menu are unchanged.
Details, pitfalls found, and limits: docs/SECURE-BOOT.md. Decision pending: make the SB ISO the default after local validation.
