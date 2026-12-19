#!/usr/bin/env python3
"""Offline regression tests for the harness verdict logic (no VM needed)."""
import importlib.util
import os
import unittest

spec = importlib.util.spec_from_file_location(
    "bt",
    os.path.join(os.path.dirname(__file__), "../vm/boot_test.py"),
)
bt = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bt)


def make_log(over=None, drop=(), done="PASS"):
    results = {name: "PASS ok" for name in bt.REQUIRED}
    results["gpu-accel"] = "SKIP not tested"
    results.update(over or {})
    for name in drop:
        results.pop(name, None)

    output = "".join(
        f"[   1.0] selftest.sh[7]: MYOS-TEST {name} {value}\n"
        for name, value in results.items()
    )
    return output + (f"MYOS-TEST DONE {done} x\n" if done else "")


class JudgeTests(unittest.TestCase):
    def test_all_pass_accel_skip_ok(self):
        self.assertTrue(bt.judge(make_log())[0])

    def test_one_required_fail(self):
        self.assertFalse(
            bt.judge(make_log({"net-dhcp": "FAIL no lease"}, done="FAIL"))[0]
        )

    def test_done_pass_cannot_hide_failed_check(self):
        self.assertFalse(bt.judge(make_log({"kernel": "FAIL x"}))[0])

    def test_missing_required_marker(self):
        self.assertFalse(bt.judge(make_log(drop=["drm-node"]))[0])

    def test_missing_done(self):
        self.assertFalse(bt.judge(make_log(done=None))[0])

    def test_required_check_skip_fails(self):
        self.assertFalse(bt.judge(make_log({"live-root": "SKIP no"}))[0])

    def test_optional_check_fail_fails_run(self):
        self.assertFalse(bt.judge(make_log({"gpu-accel": "FAIL broken"}))[0])

    def test_empty_log(self):
        self.assertFalse(bt.judge("")[0])

    def test_ansi_and_carriage_returns_tolerated(self):
        noisy = make_log().replace("\n", "\r\n").replace(
            "MYOS", "\x1b[0;1mMYOS"
        )
        self.assertTrue(bt.judge(noisy)[0])

    def test_dbus_marker_is_required(self):
        self.assertIn("dbus", bt.REQUIRED)
        self.assertFalse(bt.judge(make_log(drop=["dbus"]))[0])
        self.assertFalse(bt.judge(make_log({"dbus": "SKIP skipped"}))[0])
        self.assertFalse(bt.judge(make_log({"dbus": "FAIL broken"}, done="FAIL"))[0])

    def test_sysd_marker_is_required(self):
        self.assertIn("sysd", bt.REQUIRED)
        self.assertFalse(bt.judge(make_log(drop=["sysd"]))[0])
        self.assertFalse(bt.judge(make_log({"sysd": "SKIP skipped"}))[0])
        self.assertFalse(bt.judge(make_log({"sysd": "FAIL broken"}, done="FAIL"))[0])

    def test_compat_marker_is_required(self):
        self.assertIn("compat", bt.REQUIRED)
        self.assertFalse(bt.judge(make_log(drop=["compat"]))[0])
        self.assertFalse(bt.judge(make_log({"compat": "SKIP skipped"}))[0])
        self.assertFalse(bt.judge(make_log({"compat": "FAIL broken"}, done="FAIL"))[0])

    def test_optional_pass_ok(self):
        self.assertTrue(bt.judge(make_log({"gpu-accel": "PASS hw accel"}))[0])

    def test_missing_optional_marker_fails(self):
        self.assertFalse(bt.judge(make_log(drop=["gpu-accel"]))[0])


if __name__ == "__main__":
    unittest.main()
