# Secure Boot (M2.1)

## What this is
`scripts/build-iso-secureboot.sh` derives `myos-<ver>-amd64-sb.iso` from the plain ISO. Only the EFI boot path
changes; the squashfs, kernel, initrd, GRUB menu and BIOS boot are the same bytes. The plain ISO is never modified.

Boot chain on a Secure Boot machine (all components are Canonical's, repackaged unmodified):

    firmware --(Microsoft UEFI CA 2011)--> shim --(Canonical key embedded in shim)--> GRUB --(shim lock)--> kernel

- shim: `shimx64.efi.signed.latest` from `shim-signed`, signed by Microsoft.
- GRUB: `grubx64.efi.signed` from `grub-efi-amd64-signed`, signed by Canonical.
- Kernel: the `linux-image-generic` kernel already in the rootfs, signed by Canonical.
The build script verifies these signer names (offline, with `sbverify --list`) and refuses to build on a surprise.

## Facts established the hard way (keep these true in future changes)
1. **No `fbx64.efi` in the ESP.** shim starts it first when run from the removable path; it tries to create boot
   entries and RESETS the machine, so the ISO never reaches GRUB (observed: `Reset System` within 4 s).
2. **Signed GRUB looks for its config on the ISO9660 filesystem when booted from optical media.** Its device is `cd0`
   and its prefix is the baked-in `(cd0)/EFI/ubuntu`. The stub `grub.cfg` therefore exists both at ISO9660
   `/EFI/ubuntu/grub.cfg` (optical boot) and inside the ESP image (USB/disk boot). Without it GRUB drops to a bare `grub>` prompt.
3. **Do not use `xorriso -boot_image any keep` when changing `/efi.img`.** It preserves the OLD El Torito size and GPT layout,
   truncating the new 8 MiB image to the old 2.9 MiB. Using only `efi_path=` instead silently drops the BIOS entry. The script
   declares both boot images explicitly and then checks the El Torito catalog and the appended GPT ESP (`tests/vm/check_esp.py`).
4. Signed GRUB cannot `insmod` extra modules under Secure Boot; its stub uses only built-in commands. Its built-in `serial`
   support is what lets the serial-driven test harness work.

## Build and test
    sudo scripts/build-iso.sh                       # plain ISO first (unchanged workflow)
    sudo scripts/build-iso-secureboot.sh            # -> build/out/myos-0.1.0-amd64-sb.iso (+ .sha256, build-info-sb.json)
    python3 tests/vm/secureboot_test.py build/out/myos-0.1.0-amd64-sb.iso                    # POSITIVE
    python3 tests/vm/secureboot_test.py build/out/myos-0.1.0-amd64.iso --negative            # NEGATIVE CONTROL
Run BOTH. The negative control proves the firmware really enforces Secure Boot; without it a positive pass could simply mean
Secure Boot was off. The positive test additionally requires the guest's own `boot-mode` marker to say `secureboot=on`.
Firmware used: `OVMF_CODE_4M.secboot.fd` + `OVMF_VARS_4M.ms.fd` (Microsoft keys), q35 with SMM.

## Limits (not claimed)
- Tested only in QEMU/OVMF. Not tested on real hardware, in VirtualBox, or with custom enrolled keys.
- Relies on Microsoft's CA 2011 chain; Canonical's shim may move to newer CAs. Re-run the signer check after package updates.
- The signed packages are downloaded at build time and float with the archive (see package pinning, still open).
- Third-party modules (e.g. proprietary NVIDIA) would need signing/MOK enrollment; not addressed.
- The ISO is still not the default artifact; `build-iso.sh` is untouched.
