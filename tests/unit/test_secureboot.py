"""Offline tests for the Secure Boot test helpers (no VM needed). Import-safe."""
import importlib.util, os, struct, unittest

def _load(name, rel):
    spec = importlib.util.spec_from_file_location(name, os.path.join(os.path.dirname(__file__), "..", "vm", rel))
    mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod); return mod

sb = _load("secureboot_test", "secureboot_test.py")
esp = _load("check_esp", "check_esp.py")
bt = sb.bt

def log(boot_mode="mode=uefi secureboot=on lockdown=none_[integrity]_confidentiality", **over):
    r = {n: "PASS ok" for n in bt.REQUIRED}; r["gpu-accel"] = "SKIP x"; r.update(over)
    body = "".join(f"MYOS-TEST {n} {v}\n" for n, v in r.items())
    if boot_mode is not None: body += f"MYOS-TEST boot-mode PASS {boot_mode}\n"
    return body + "MYOS-TEST DONE PASS pass=11 skip=1 fail=0\n"

class PositiveVerdict(unittest.TestCase):
    def test_secure_boot_on_passes(self): self.assertTrue(sb.positive_verdict(log())[0])
    def test_secure_boot_off_fails(self):
        ok, why = sb.positive_verdict(log("mode=uefi secureboot=off lockdown=none"))
        self.assertFalse(ok); self.assertIn("secureboot=off", " ".join(why))
    def test_bios_fails(self): self.assertFalse(sb.positive_verdict(log("mode=bios secureboot=n/a lockdown=n/a"))[0])
    def test_unknown_state_fails(self): self.assertFalse(sb.positive_verdict(log("mode=uefi secureboot=unknown lockdown=n/a"))[0])
    def test_missing_marker_fails(self): self.assertFalse(sb.positive_verdict(log(boot_mode=None))[0])
    def test_failed_selftest_fails_even_if_sb_on(self):
        self.assertFalse(sb.positive_verdict(log(**{"net-dhcp": "FAIL no lease"}))[0])
    def test_parse_boot_mode(self):
        self.assertEqual(sb.parse_boot_mode(log())["secureboot"], "on")
        self.assertEqual(sb.parse_boot_mode("nothing here"), {})

class NegativeVerdict(unittest.TestCase):
    def test_silence_for_full_window_is_refusal(self): self.assertTrue(sb.negative_verdict("", 150, 150)[0])
    def test_grub_menu_means_not_refused(self):
        self.assertFalse(sb.negative_verdict("MyOS 0.1.0 (live)\n", 150, 150)[0])
    def test_kernel_start_means_not_refused(self):
        self.assertFalse(sb.negative_verdict("[ 0.0] Linux version 6.8", 150, 150)[0])
    def test_too_short_observation_is_inconclusive(self):
        self.assertFalse(sb.negative_verdict("", 20, 150)[0])      # e.g. QEMU died early: must NOT count as a pass

def make_gpt(entries):
    """LBA0..LBA33 buffer with a GPT header at LBA1 and 128-byte entries at LBA2. entries: [(canonical_guid, first, last)]"""
    blob = bytearray(512 * 40)
    blob[512:520] = b"EFI PART"; struct.pack_into("<QII", blob, 512 + 72, 2, 128, 128)
    for i, (guid, first, last) in enumerate(entries):
        a, b, c, d, e = guid.split("-")
        raw = struct.pack("<IHH", int(a, 16), int(b, 16), int(c, 16)) + bytes.fromhex(d + e)
        off = 1024 + i * 128; blob[off:off + 16] = raw; struct.pack_into("<QQ", blob, off + 32, first, last)
    return bytes(blob)

class EspHelpers(unittest.TestCase):
    ESP = "c12a7328-f81f-11d2-ba4b-00a0c93ec93b"
    def test_guid_roundtrip(self):
        parts = esp.parse_gpt(make_gpt([(self.ESP, 100, 199)]))
        self.assertEqual(parts, [(self.ESP, 100, 199)])
    def test_finds_esp_among_others(self):
        other = "0fc63daf-8483-4772-8e79-3d69d8477de4"
        self.assertEqual(esp.find_esp(esp.parse_gpt(make_gpt([(other, 1, 2), (self.ESP, 300, 399)]))), (300, 399))
    def test_no_gpt_or_no_esp(self):
        self.assertEqual(esp.parse_gpt(b"\0" * 20480), [])
        self.assertIsNone(esp.find_esp([("0fc63daf-8483-4772-8e79-3d69d8477de4", 1, 2)]))
    def test_missing_files_case_insensitive(self):
        listing = "::/EFI/BOOT/BOOTX64.EFI\n::/EFI/BOOT/grubx64.efi\n::/EFI/BOOT/mmx64.efi\n::/EFI/ubuntu/grub.cfg\n"
        self.assertEqual(esp.missing_files(listing), [])
        self.assertEqual(esp.missing_files("::/EFI/BOOT/BOOTX64.EFI\n"), ["EFI/BOOT/grubx64.efi", "EFI/BOOT/mmx64.efi", "EFI/ubuntu/grub.cfg"])

if __name__ == "__main__":
    unittest.main()
