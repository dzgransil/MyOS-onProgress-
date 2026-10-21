#!/usr/bin/env python3
"""Check that the EFI System Partition inside a (hybrid) ISO holds the expected boot files.

UEFI firmware boots from the ESP listed in the ISO's partition table, not from /efi.img in the
ISO9660 filesystem, so both must be right. Usage: check_esp.py ISO   (exit 0 = ok, 1 = problem)
Import-safe: the functions below can be unit tested; nothing runs at import time.
"""
import os, struct, subprocess, sys, tempfile

ESP_GUID = "c12a7328-f81f-11d2-ba4b-00a0c93ec93b"   # EFI System Partition type (canonical form, as guid_str() returns)
SECTOR = 512
EXPECTED = ["EFI/BOOT/BOOTX64.EFI", "EFI/BOOT/grubx64.efi", "EFI/BOOT/mmx64.efi", "EFI/ubuntu/grub.cfg"]


def guid_str(raw16):
    """Decode a 16-byte on-disk GPT GUID to its canonical lowercase string."""
    a, b, c = struct.unpack("<IHH", raw16[:8])
    return f"{a:08x}-{b:04x}-{c:04x}-{raw16[8:10].hex()}-{raw16[10:].hex()}"


def parse_gpt(blob):
    """Return [(type_guid, first_lba, last_lba)] from a buffer holding LBA0..LBA33. [] if no GPT."""
    hdr = blob[SECTOR:SECTOR * 2]
    if hdr[:8] != b"EFI PART":
        return []
    entries_lba, n, size = struct.unpack("<QII", hdr[72:88])
    out = []
    for i in range(min(n, 128)):
        off = entries_lba * SECTOR + i * size
        e = blob[off:off + size]
        if len(e) < 48 or e[:16] == b"\x00" * 16:
            continue
        out.append((guid_str(e[:16]), *struct.unpack("<QQ", e[32:48])))
    return out


def find_esp(partitions):
    """First partition whose type GUID is the EFI System Partition, as (first_lba, last_lba)."""
    for guid, first, last in partitions:
        if guid == ESP_GUID:
            return first, last
    return None


def missing_files(listing, expected=EXPECTED):
    """Case-insensitive check (FAT is case-insensitive) of expected paths against an mdir -/ -b listing."""
    have = {line.strip().lstrip(":").lstrip("/").lower() for line in listing.splitlines()}
    return [p for p in expected if p.lower() not in have]


def main(argv):
    if len(argv) != 2:
        print("usage: check_esp.py ISO"); return 1
    iso = argv[1]
    with open(iso, "rb") as f:
        parts = parse_gpt(f.read(SECTOR * 40))
        esp = find_esp(parts)
        if not esp:
            print(f"FAIL: no EFI System Partition in the partition table of {iso}"); return 1
        first, last = esp
        f.seek(first * SECTOR)
        data = f.read((last - first + 1) * SECTOR)
    with tempfile.TemporaryDirectory() as d:
        img = os.path.join(d, "esp.img")
        open(img, "wb").write(data)
        r = subprocess.run(["mdir", "-i", img, "-/", "-b", "::"], capture_output=True, text=True)
    if r.returncode != 0:
        print(f"FAIL: ESP at LBA {first}-{last} is not a readable FAT filesystem: {r.stderr.strip()[:120]}"); return 1
    miss = missing_files(r.stdout)
    if miss:
        print(f"FAIL: ESP is missing {miss}"); return 1
    print(f"ESP partition OK: LBA {first}-{last} ({len(data) // 1024} KiB), contains {len(EXPECTED)} expected boot files")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
