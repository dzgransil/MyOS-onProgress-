# MyOS Hardware & Application Compatibility Matrix (M1)

Status definitions match `docs/ROADMAP.md`: **Verified** (observed passing in automated runs), **Partial** (tested with documented caveats), **Planned** (target architecture chosen, not yet built), **Not tested** (present in base distro, not exercised). No unmeasured compatibility guarantees are claimed.

## 1. Hardware & Boot Compatibility

| Area | Target / Configuration | Status | Notes & Measurements |
|---|---|---|---|
| Architecture | `x86_64` (`amd64`) | **Verified** (VM) | Ubuntu `24.04` (`noble`) base; ARM64 is out of scope. |
| Legacy BIOS boot | QEMU `q35` + SeaBIOS, `-vga std` | **Verified** | `boot_test.py --bios` PASS (`12 PASS, 1 SKIP`, `555s` under TCG). |
| UEFI boot (SB off) | QEMU `q35` + OVMF (`OVMF_CODE_4M.fd`), `-vga std` | **Partial** | `boot_test.py` PASS (`12 PASS, 1 SKIP`, `676s` under TCG); intermittent QEMU 8.2.2 TCG `rc=-11` crash observed occasionally in VirtualBox. |
| UEFI Secure Boot | `myos-0.1.0-amd64-sb.iso` (MS shim -> Canonical GRUB/kernel) | **Partial** | Negative control PASS locally (`208s`, unsigned ISO refused). Sandbox positive PASS (`214s`); local VirtualBox+QEMU TCG positive runs hit early `IO-APIC + timer doesn't work!` kernel panic. Bare-metal & VirtualBox native SB not tested. |
| Graphics (QEMU `-vga std`) | `bochs-drm` + Mesa `llvmpipe` | **Verified** | `drm-node` PASS; `gpu-accel` runs `eglinfo` + `vulkaninfo --summary` and honestly reports `SKIP` (`llvmpipe` / `PHYSICAL_DEVICE_TYPE_CPU`). |
| Graphics (QEMU `virtio-vga`) | `virtio-gpu` + OVMF | **Broken in test harness** | Crashed QEMU 8.2.2 (`rc=-11`) with OVMF; harness keeps `-vga std`. |
| Graphics (Intel / AMD GPUs) | `i915`/`xe`, `amdgpu`, Mesa DRI/Vulkan | **Not tested** | Kernel modules, firmware (`linux-firmware-*-graphics`), and Mesa DRI/Vulkan are included; requires bare-metal testing. |
| Graphics (NVIDIA GPUs) | `nouveau` (base) / proprietary `nvidia-driver-*` (opt-in) | **Not tested** | `linux-firmware-nvidia-graphics` + `nouveau` ship in base ISO; `ubuntu-drivers` / `restricted` + Secure Boot MOK signing planned for M4/M5. |
| Networking (wired virtio) | `virtio-net-pci` + `systemd-networkd` + `systemd-resolved` | **Verified** (VM) | `net-dhcp` and `net-gateway` PASS in QEMU user-mode networking. |
| Wi-Fi, Bluetooth, Audio | Intel/Qualcomm/MediaTek/Realtek/Broadcom firmware | **Not tested** | Firmware is present in `build/rootfs`; NetworkManager/BlueZ/PipeWire userland stack not installed yet (planned M3/M4). |
| Bare-metal PCs & Laptops | Physical storage (NVMe/SATA/USB), suspend, battery | **Not tested** | VM tests use read-only optical ISO with no writable disk. |

## 2. Application & Format Compatibility

| Format / Runtime | Role in MyOS | Status | Notes |
|---|---|---|---|
| Ubuntu `24.04` `.deb` (CLI/base) | Core OS & native packages (`apt`) | **Verified** | `683` packages installed and verified via `dpkg-query`. |
| Wayland + Qt6/QML desktop apps | Primary desktop shell, Settings & Software Center | **Verified** (VM) | `kwin-wayland`, `qt6-wayland`, PyQt6/QML desktop + ARGB rounded windows verified in QEMU TCG. |
| XWayland legacy X11 apps | Compatibility for non-Wayland Linux GUI apps | **Partial** (VM) | `xwayland` + `mesa-utils` (`glxgears`) + active `DISPLAY` verified in live desktop & `t_compat`; full interactive X11 GUI render test pending. |
| Flatpak | Primary sandboxed third-party Linux app format | **Partial** (VM) | `flatpak 1.14.6` + `flathub` remote + `xdg-desktop-portal-gtk` verified offline (`t_compat` & `myos-software`); live Flathub app install needs network test. |
| AppImage | Portable single-file Linux apps | **Partial** (VM) | `libfuse2t64` + `fuse3` + `/dev/fuse` + `myos-appimage` ELF/Type-1/Type-2 verifier & `APPIMAGE_EXTRACT_AND_RUN` runner verified (`t_compat`); third-party GUI AppImage runtime test pending. |
| Snap (`snapd`) | Optional package backend | **Deferred (M6+)** | Not installed; optional per architecture spec. |
| Wine / Proton | Optional Windows application compatibility | **Deferred (M6+)** | Not installed; optional per architecture spec. |

## 3. Baseline Image Footprint (M3 Planning Reference)
Measured on `feat/gpu-accel-probe` (`build/rootfs` = `1.7G`, plain ISO = `1,365,979,136` bytes / `1.3 GiB`):
- **Largest space consumers in `build/rootfs`**:
  - `linux-firmware-*` (19 packages): >560 MB unpacked.
  - Kernel packages: `build/rootfs` currently retains both `6.8.0-147` and `6.8.0-155` (~298 MB unpacked combined) because an incremental `apt-get install` upgraded `linux-image-generic` without `apt-get autoremove --purge` (~149 MB reclaimable on clean builds).
  - Mesa + LLVM (`libllvm20` 140 MB, `mesa-vulkan-drivers` 96 MB, `mesa-libgallium` 43 MB): ~280+ MB unpacked, already absorbed into the `1.3 GiB` baseline and reusable by KWin/Qt6 in M3.
