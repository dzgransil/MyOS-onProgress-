# MyOS Licensing & Redistribution Audit (M1)

Audited against the actual `build/rootfs` package database (`271` packages, Ubuntu `24.04` / `noble`) and `build/sb/x` Secure Boot packages in `MyOS-Build` on `2026-12-06`.

## 1. Repository & Package Inventory
- `build/rootfs/etc/apt/sources.list` enables only `noble`, `noble-updates`, and `noble-security` with components **`main` and `universe`**.
- `restricted` and `multiverse` are **not enabled** in the base image build.
- Section breakdown of the `271` installed packages in `build/rootfs`:
  - `269` packages across standard `main`/`universe` sections (`libs`, `utils`, `admin`, `misc`, `kernel`, `python`, `net`, `x11`, `shells`, `localization`, `devel`, `text`, `perl`, `otherosfs`, `graphics`, `editors`).
  - `2` packages in `non-free-firmware/admin`: `amd64-microcode` and `intel-microcode`.

## 2. Open-Source Userland, Kernel, and Graphics Stack
- The Linux kernel (`linux-image-generic` / `6.8.0-155-generic`), systemd, D-Bus, GNU coreutils, GRUB, Mesa (`libgl1-mesa-dri`, `libegl-mesa0`, `mesa-vulkan-drivers`), and LLVM (`libllvm20`) carry standard OSI-approved licenses (GPL-2, GPL-3+, LGPL-2.1+, MIT, BSD, Apache-2.0 with LLVM Exception).
- **Redistribution obligation**: Distributing a MyOS ISO publicly triggers GPL/LGPL source-offer obligations for copyleft binaries (especially kernel, systemd, coreutils, and `grub-efi-amd64-signed` / `GPL-3+`). To satisfy this cleanly, every release build must retain the exact `dpkg-query` manifest (`build-info.json`) and corresponding source packages (planned via `MYOS_SNAPSHOT` / package locking).

## 3. Binary Firmware & CPU Microcode
- **CPU Microcode (`non-free-firmware/admin`)**:
  - `intel-microcode` (`3.20260210.0ubuntu0.24.04.1`): Intel binary redistribution license (`Copyright Intel Corporation`). Permits unmodified binary redistribution with copyright notice and disclaimer; prohibits reverse engineering/decompilation.
  - `amd64-microcode` (`3.20251202.1ubuntu0.24.04.1`): AMD-UCODE / AMD_SEV / AMD_PMF redistribution license. Permits unmodified binary redistribution free of license fees.
- **Hardware Firmware (`linux-firmware` meta-package + 19 subpackages, >560 MB unpacked)**:
  - Includes `linux-firmware-intel-wireless`, `linux-firmware-nvidia-graphics`, `linux-firmware-mellanox-spectrum`, `linux-firmware-marvell-prestera`, `linux-firmware-qualcomm-*`, `linux-firmware-amd-graphics`, `linux-firmware-mediatek`, `linux-firmware-intel-graphics`, `linux-firmware-qlogic`, `linux-firmware-broadcom-wireless`, `linux-firmware-realtek`, `linux-firmware-netronome`, and `linux-firmware-misc`.
  - Upstream Debian packaging (`debian/*`) is `GPL-2` / `GPL-2+`, while the firmware blobs carry per-vendor binary redistribution terms (for example, `Redistributable-nvidia` in `linux-firmware-nvidia-graphics`, permitting unmodified redistribution for use with NVIDIA hardware).
  - **Audit finding in `linux-firmware-misc`**: `/usr/share/doc/linux-firmware-misc/copyright` lists `acenic/*` (`Alteon Networks`) as `License: Unknown`. Before any public or commercial ISO release, either verify redistribution rights for `acenic/*` or prune unneeded legacy server/NIC firmware blobs (which would also reduce ISO size substantially).

## 4. Proprietary NVIDIA Drivers (Not Included)
- `nvidia-driver-*` packages reside in Ubuntu `restricted` (not enabled in `build/rootfs`).
- Proprietary NVIDIA drivers are governed by NVIDIA's Customer License and are **not** bundled into the base ISO.
- Under Secure Boot (`myos-0.1.0-amd64-sb.iso`), out-of-tree or `restricted` kernel modules additionally require MOK enrollment or Canonical-signed prebuilt modules (`linux-modules-nvidia-*`).
- **Decision**: Keep open-source `nouveau` + Mesa in the base ISO; defer proprietary NVIDIA driver installation to an explicit, user-confirmed GUI flow (`ubuntu-drivers-common` from `main` enabling `restricted` on demand) in M4/M5.

## 5. Multimedia Codecs & Patent-Encumbered Formats (Not Included)
- No `multiverse` packages or patent-encumbered codecs (`libdvd-pkg`, `ubuntu-restricted-extras`) are installed in the base ISO.
- `gstreamer1.0-libav` is available in `universe` (`main`/`universe` only) if needed later.
- **Decision**: Keep patent-encumbered codecs out of the default ISO. Support opt-in codec installation post-install or via user-installed Flatpak runtimes (M7).

## 6. Secure Boot Signed Boot Chain (`myos-0.1.0-amd64-sb.iso`)
- `scripts/build-iso-secureboot.sh` downloads and repacks unmodified binaries from:
  - `shim-signed` (`BSD-2-Clause`, signed by Microsoft Corporation UEFI CA 2011)
  - `grub-efi-amd64-signed` (`GPL-3+`, signed by Canonical Ltd. Secure Boot Signing)
  - `linux-image-generic` kernel (signed by Canonical Ltd. Secure Boot Signing)
- **Compliance note**: Because `grub-efi-amd64-signed` is `GPL-3+`, the corresponding `grub2` source version must be preserved alongside release ISOs. Repackaging Canonical's signed shim/GRUB avoids shipping private signing keys (none are stored in this repository), while custom MyOS-owned keys remain a future release-engineering decision (M7).

## 7. Trademarks & Branding Gaps Found in `build/rootfs`
- `scripts/build-rootfs.sh` replaces `/etc/os-release` (`ID=myos`, `ID_LIKE="ubuntu debian"`) and `/etc/hostname`.
- **Gap observed in `build/rootfs`**: `/etc/issue` (`Ubuntu 24.04 LTS \n \l`) and `/etc/lsb-release` (`DISTRIB_ID=Ubuntu`, `DISTRIB_DESCRIPTION="Ubuntu 24.04 LTS"`) still contain Ubuntu trademarks. Both must be overwritten in `build-rootfs.sh` / `image/overlay` before public redistribution, alongside any future Plymouth, GRUB, or Calamares strings. `ubuntu-keyring` (`main`) is retained solely for APT archive signature verification.
