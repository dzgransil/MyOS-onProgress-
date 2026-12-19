#!/usr/bin/env python3
"""Offline tests for the M3 Wayland desktop screenshot verifier (no VM needed)."""
import importlib.util
import os
import struct
import unittest
import zlib

_VM_PATH = os.path.join(os.path.dirname(__file__), "..", "vm", "desktop_test.py")


def _load_desktop():
    spec = importlib.util.spec_from_file_location("desktop_test", _VM_PATH)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _make_ppm(width, height, pixel_fn):
    header = f"P6\n# QEMU screendump\n{width} {height}\n255\n".encode("ascii")
    body = bytearray(width * height * 3)
    for y in range(height):
        for x in range(width):
            r, g, b = pixel_fn(x, y)
            off = (y * width + x) * 3
            body[off : off + 3] = bytes((r, g, b))
    return header + bytes(body)


def _aero_pixel(x, y, width=800, height=600):
    if y >= height - 48:
        if y == height - 48:
            return (180, 210, 235)  # top specular highlight
        if 16 <= x <= 110 and height - 38 <= y <= height - 10:
            return (56, 189, 248)  # Start pill
        return (13, 32, 51)  # translucent dark glass panel
    # Blue Aero gradient backdrop
    t = y / max(1, height - 48)
    return (int(12 + 12 * t), int(35 + 45 * t), int(65 + 65 * t))


class DesktopScreenshotTests(unittest.TestCase):
    def test_parse_ppm_and_png_roundtrip(self):
        dt = _load_desktop()
        ppm = _make_ppm(16, 12, lambda x, y: (x * 10, y * 15, 120))
        w, h, rgb = dt.parse_ppm(ppm)
        self.assertEqual((w, h), (16, 12))
        self.assertEqual(len(rgb), 16 * 12 * 3)
        png = dt.encode_png(w, h, rgb)
        self.assertTrue(png.startswith(b"\x89PNG\r\n\x1a\n"))
        # Verify IHDR width/height inside PNG
        ihdr_w, ihdr_h = struct.unpack(">II", png[16:24])
        self.assertEqual((ihdr_w, ihdr_h), (16, 12))
        self.assertIn(b"IEND", png[-12:])

    def test_valid_aero_desktop_passes(self):
        dt = _load_desktop()
        w, h, rgb = dt.parse_ppm(_make_ppm(800, 600, _aero_pixel))
        ok, reasons = dt.judge_desktop_screenshot(w, h, rgb)
        self.assertTrue(ok, reasons)

    def test_blank_black_screen_fails(self):
        dt = _load_desktop()
        w, h, rgb = dt.parse_ppm(_make_ppm(800, 600, lambda x, y: (0, 0, 0)))
        ok, reasons = dt.judge_desktop_screenshot(w, h, rgb)
        self.assertFalse(ok)
        self.assertTrue(any("color" in r or "dark" in r for r in reasons))

    def test_small_resolution_fails(self):
        dt = _load_desktop()
        w, h, rgb = dt.parse_ppm(_make_ppm(320, 240, lambda x, y: _aero_pixel(x, y, 320, 240)))
        ok, reasons = dt.judge_desktop_screenshot(w, h, rgb)
        self.assertFalse(ok)
        self.assertTrue(any("resolution" in r for r in reasons))

    def test_uniform_blue_without_panel_fails(self):
        dt = _load_desktop()
        w, h, rgb = dt.parse_ppm(
            _make_ppm(800, 600, lambda x, y: (15, 45 + (y % 40), 100 + (x % 30)))
        )
        ok, reasons = dt.judge_desktop_screenshot(w, h, rgb)
        self.assertFalse(ok)
        self.assertTrue(any("panel" in r for r in reasons))

    def test_screenshots_differ_and_click_coords(self):
        dt = _load_desktop()
        _, _, base = dt.parse_ppm(_make_ppm(800, 600, _aero_pixel))
        # Identical frames must not pass diff check
        changed_same, frac_same = dt.screenshots_differ(base, base)
        self.assertFalse(changed_same)
        self.assertEqual(frac_same, 0.0)

        # Draw a launcher box at bottom-left like Main.qml popup
        def _with_popup(x, y):
            if 12 <= x <= 322 and 332 <= y <= 542:
                return (240, 245, 250)
            return _aero_pixel(x, y)

        _, _, popup = dt.parse_ppm(_make_ppm(800, 600, _with_popup))
        changed_open, frac_open = dt.screenshots_differ(base, popup)
        self.assertTrue(changed_open)
        self.assertGreater(frac_open, 0.05)

        sx, sy = dt.ui_click_coords(1280, 800, "start_pill")
        self.assertEqual((sx, sy), (440, 756))
        cx, cy = dt.ui_click_coords(1280, 800, "control_center_item")
        self.assertEqual((cx, cy), (151, 542))
        ax, ay = dt.ui_click_coords(1280, 800, "cc_apply")
        self.assertEqual((ax, ay), (960, 651))
        ix, iy = dt.ui_click_coords(1280, 800, "install_item")
        self.assertEqual((ix, iy), (566, 536))
        swx, swy = dt.ui_click_coords(1280, 800, "software_item")
        self.assertEqual((swx, swy), (566, 578))
        qx, qy = dt.qemu_abs_coords(sx, sy, 1280, 800)
        self.assertTrue(0 < qx < 32767 and 0 < qy < 32767)


if __name__ == "__main__":
    unittest.main()
