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

## M3 Wayland desktop shell & interactive session (`feat/m3-wayland-shell` -> `feat/m3-desktop-ux`)
- [x] Wayland + XWayland + audio + Aero shell packages in `scripts/build-rootfs.sh` (`kwin-wayland`, `xwayland`, `foot`, `dbus-user-session`, `libpam-systemd`, `polkitd`, `pipewire`, `pipewire-pulse`, `wireplumber`, `fonts-dejavu-core`, `qt6-wayland`, `qt6-qpa-plugins`, `qml6-module-qtqml*`, `qml6-module-qtquick*`, `python3-pyqt6*`; `592` packages; plain ISO `1,473,746,944` bytes / `1.4G`, SB ISO `1,479,016,448` bytes / `1.4G`)
- [x] Boot path & KWin session: GRUB `desktop` entry (index 4) -> `graphical.target` -> `myos-wayland.service` -> `myos-session.sh` (`kwin_wayland --drm --xwayland`, falling back to `KWIN_COMPOSE=Q`, `KWIN_DRM_NO_AMS=1`, `KWIN_FORCE_SW_CURSOR=1`, `QT_QUICK_BACKEND=software` when `/dev/dri/renderD*` is absent) + `/etc/xdg/kwinrulesrc` (keeps `myos-shell` `below=true`, borderless, skip-taskbar) + `/etc/xdg/kwinrc` (blur config for GL mode)
- [x] Interactive Qt6/QML shell & app: `Main.qml` / `myos-shell` Aero backdrop, clickable `MyOS` Start pill, Applications popup (`System Info`, `Terminal`), quick-launch chips, live tray (`Net`, `Audio`, clock), and standalone `myos-about` (`About.qml`) system-info Wayland client
- [x] Rootfs overlay ownership fix (`cp -a --no-preserve=ownership` + `chown -h root:root` / `chmod go-w`) and `boot_test.py` kernel-panic fast-fail
- [x] Offline verification: `myos-shell` and `myos-about` offscreen QML checks PASS (`800x800` and `680x440`); `33` unit tests PASS (`test_desktop.py`, `test_judge.py`, `test_secureboot.py`); `bash -n`, `py_compile`, and `systemd-analyze verify` PASS (`shellcheck` not installed)
- [~] Automated interactive desktop verification (`tests/vm/desktop_test.py --bios`, QEMU TCG + QMP `usb-tablet`): **PASS** (`616s`, `1280x800` idle desktop + `0.056` launcher popup pixel diff + `MYOS-APP READY app=myos-about` `0.326` diff; all 3 screenshots visually inspected); **UEFI desktop verification** not re-run after M3 UX (earlier static slice hit QEMU/VirtualBox `0.007s` `IO-APIC` panic)
- [~] M2 self-test regression on M3 UX ISO (`tests/vm/boot_test.py --bios`): **PASS** (`608s`, `12 PASS, 1 SKIP, 0 FAIL`); SB ISO (`myos-0.1.0-amd64-sb.iso`) rebuilt cleanly on M3 UX rootfs (`build-iso-secureboot.sh` PASS) but not runtime-booted after M3 additions
- [ ] Remaining M3 work: hardware-accelerated KWin/OpenGL + blur test on a GPU with `/dev/dri/renderD*`, live X11-via-XWayland GUI launch & PipeWire playback test, server-side window decorations (Aurorae Plastik currently logs missing `org.kde.plasma.core`), interactive `foot` input check, and non-sandbox UEFI verification

## M4 Privileged Rust D-Bus Daemon & System Control Center (`feat/m4-control-center`)
- [x] Zero-crates-io Rust daemon (`services/myos-sysd/`, `515K` stripped release binary via `scripts/build-daemon.sh` + `libsystemd` `sd-bus` shim) exposing `org.myos.System1` (`GetState`, `ApplySettings`) under `myos-sysd.service` (`ProtectSystem=yes`, `RuntimeDirectory=myos`, `NoNewPrivileges=yes`, `ProtectHome=yes`, `PrivateTmp=yes`); plain ISO `1,473,988,608` bytes, SB ISO `1,479,213,056` bytes
- [x] Security & auditing: strict JSON parser + schema validator (`services/myos-sysd/schema/sysd.schema.json`, `additionalProperties=false`, RFC-1123 hostname, `/usr/share/zoneinfo` timezone check, `power_profile` enum), Polkit authorization (`org.myos.System1.manage`: `<allow_active>yes</allow_active>`, `<allow_inactive>auth_admin</allow_inactive>`, `<allow_any>auth_admin</allow_any>`), and JSONL audit log (`/var/log/myos-sysd-audit.jsonl`)
- [x] Qt6/QML Control Center (`image/overlay/usr/local/bin/myos-control-center`, `ControlCenter.qml`) wired into `Main.qml` launcher + taskbar; communicates solely via `org.myos.System1` over `PyQt6.QtDBus` (never edits `/etc` directly)
- [~] Verification: `4/4` Cargo unit tests PASS; `37` Python unit tests (`35` PASS + `2` PyQt6-host-skipped on Windows/VM; `test_schema_file_contract` PASS) PASS with `-Wd`; offscreen `myos-shell` (`800x800`) & `myos-control-center` (`760x560`) PASS; **BIOS QEMU TCG `boot_test.py` PASS** (`13 PASS, 1 SKIP, 0 FAIL`; `sysd` verified `GetState`, bogus & injection schema rejection, `nobody` Polkit denial, `3` audit entries); **BIOS QEMU TCG `desktop_test.py` PASS** (`441s`, Start launcher `0.076` diff -> Control Center `0.456` diff -> Apply Settings `MYOS-CC APPLIED` via Polkit `0.008` diff with live audit log row visually verified); UEFI TCG not run on M4 ISOs
- [x] Stitch Aero + Material You UI alignment (`feat/ui-stitch-aero`): shared `Theme.qml` tokens (`#A6C8FF`/`#59DBC7`/`#1D2026` glass surfaces), top status pill bar, right Bento Quick Settings (`Network`, `Audio`, `Aero Glass`, `Night Light`) + System Telemetry (`LOAD`, `RAM`, `UPTIME`), `Start` Launcher drawer with live search filter + Pinned Apps + Places rail, floating bottom pill dock, and split-rail ARGB-transparent rounded `ControlCenter.qml` (`820x560`) + `About.qml` (`720x480`). Verified offscreen (all 3 apps `READY`) and live **BIOS QEMU TCG `desktop_test.py` PASS** (`386s`, launcher `0.154` diff -> Settings `0.362` diff -> Polkit Apply `0.010` diff; all screenshots visually inspected)
- [ ] Remaining M4 work: run `test_control_center.py` PyQt6 tests inside chroot/VM guest without skipping, add more Control Center domains (network/display/audio controls), and UEFI/bare-metal validation

## M5 Installer (`feat/m5-installer`)
- [x] Offline Calamares 3.3.5 integration in `scripts/build-rootfs.sh` (`calamares`, `qtwayland5`, `dosfstools`, `btrfs-progs`, `cryptsetup`, `squashfs-tools`, `efibootmgr`, `grub-pc-bin`, `grub-efi-amd64-bin`, `grub-efi-amd64-signed`, `shim-signed`)
- [x] Declarative Calamares config (`image/overlay/etc/calamares/settings.conf`, `modules/*.conf`): offline `welcome`/`locale`/`partition`/`users`/`summary` -> `unpackfs` (`/cdrom/casper/filesystem.squashfs`) -> `machineid` -> `before_bootloader_mkdirs` -> `initramfs` -> `bootloader` (`grub`, `efiBootloaderId: "myos"`) -> `shellprocess@myos_postinstall` -> `umount` (`emergency: true`)
- [x] Stitch Aero + Material You branding (`image/overlay/etc/calamares/branding/myos/`: `branding.desc`, `stylesheet.qss`, `show.qml`, `icon-{about,back,next,close}.svg`, `myos-logo.png`, `myos-welcome.png`), bundled SIL OFL fonts (`image/overlay/usr/local/share/fonts/myos/`: `Space Grotesk`, `Geist`, `Geist Mono`, `Material Symbols Outlined` via `fc-cache`), Material icons across `Main.qml` / `ControlCenter.qml` / `About.qml` / `show.qml`, + `myos-install` Wayland privilege wrapper + `postinstall.sh` (`myos-wayland.service.d/10-user.conf` drop-in for UID 1000 target user + `/etc/myos-installed`) wired into `myos-shell` / `Main.qml` (Hero button + `Places & Actions`, hidden when `/etc/myos-installed` exists)
- [~] Verification: `tests/unit/test_installer.py` + full `tests/unit` (`43` tests, `2` host-PyQt6 skips on Linux VM) PASS with `-Wd`; `myos-install` + `kwin_wayland --virtual` chroot smoke PASS; **BIOS QEMU TCG `boot_test.py` PASS** (`233s`, `13 PASS, 1 SKIP, 0 FAIL`); **BIOS QEMU TCG `desktop_test.py --verify-installer` PASS** (`827s` w/ TCG retry, Calamares rendered `0.528` pixel diff vs idle desktop; screenshots visually inspected showing Stitch fonts, `#181C21` sidebar, and SVG button icons); **BIOS QEMU TCG `desktop_test.py` regression PASS** (`424s`, launcher `0.145` -> Control Center `0.356` -> Polkit Apply `0.009` diff; screenshots visually inspected)
- [ ] Remaining M5 work: automated end-to-end target disk install + reboot verification (`qcow2`), UEFI/Secure Boot VM install verification, and Calamares C++ spinner label contrast during module probing (`#101319` backdrop)

## M6 App Compatibility Layers & Software Center (`feat/m6-app-compat`)
- [x] Runtime stack added to `scripts/build-rootfs.sh` (`flatpak` 1.14.6, `fuse3`, `libfuse2t64`, `xdg-desktop-portal`, `xdg-desktop-portal-gtk`, `desktop-file-utils`, `mesa-utils`) plus `update-desktop-database` and `update-mime-database` triggers (`rootfs OK: 2.3G`; `1.5G` plain & SB ISOs)
- [x] Flatpak + Flathub repo preconfigured (`image/overlay/etc/flatpak/remotes.d/flathub.flatpakrepo`), portal backend mapping (`image/overlay/etc/xdg/xdg-desktop-portal/MyOS-portals.conf`), and AppImage FUSE2/extract-and-run CLI/MIME handler (`myos-appimage`, `myos-appimage.xml`, `myos-appimage.desktop`)
- [x] Stitch Aero Software Center (`myos-software` + `SoftwareCenter.qml` + `myos-software.desktop`) wired into `myos-shell` (`Main.qml` `Places & Actions`), surfacing live APT/Flatpak/AppImage/XWayland probes (`683` dpkg packages, `flathub` remote, `DISPLAY :0 • glxgears`), category/search filtering, and direct `glxgears`/Control Center/AppImage launch
- [x] Boot & VM verification: `t_compat` required check added to `selftest.sh` & `boot_test.py` (`REQUIRED`); `tests/unit` (`48` tests, `2` host-PyQt6 skips on Linux VM) PASS with `-Wd`; chroot smoke (`flatpak --version`, `flatpak remotes`, `myos-appimage verify`, offscreen `myos-software` & `myos-shell`) PASS; **BIOS QEMU TCG `boot_test.py` PASS** (`434s` w/ early TCG timer retry, `14 PASS, 1 SKIP` [`gpu-accel` llvmpipe], `0 FAIL`); **BIOS QEMU TCG `desktop_test.py --verify-software` PASS** (`439s`, `MYOS-APP READY app=myos-software`, `0.356` pixel diff vs idle; screenshot visually inspected); **BIOS QEMU TCG `desktop_test.py` regression PASS** (`805s`, launcher `0.145` -> Control Center `0.357` -> Polkit Apply `0.010` diff)
- [ ] Remaining M6 work: live online Flatpak app install/launch test, full third-party AppImage GUI execution + desktop-portal file chooser test, optional Wine/Snap layers, and UEFI/bare-metal validation

## M7 not started (USB writer)

## Known issues
- Test entries mask serial-getty@ttyS0 and casper-md5check and boot to multi-user.target (test profile only). Unverified whether serial-getty@ttyS0 works on the default entry under slow emulation.
- lsblk shows an unexplained second 1 GB optical device (sr1) in the QEMU configuration.
- `virtio-vga` + OVMF crashed QEMU 8.2.2 (rc -11) in the local environment; cause not established. Keep `-vga std`.
- Under UEFI the first DRM node is the firmware framebuffer or bochs-drm, not an accelerated driver.
- Local timing: a UEFI self-test took 341 s locally (TCG in VirtualBox); use generous timeouts.
- Nested VirtualBox + QEMU TCG intermittently hits an early guest kernel panic (`IO-APIC + timer doesn't work!` at ~0.005-2 s) on UEFI `q35` (`myos-0.1.0-amd64-sb.iso` hit this in 3/3 local UEFI/SB runs alongside VirtualBox CPU soft lockups; SB negative control passed).
