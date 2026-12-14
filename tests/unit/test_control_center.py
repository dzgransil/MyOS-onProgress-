#!/usr/bin/env python3
"""Offline unit tests for MyOS Control Center helpers and sysd JSON schema (no VM needed)."""
import importlib.machinery
import importlib.util
import json
import os
import unittest

_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
_CC_PATH = os.path.join(_ROOT, "image", "overlay", "usr", "local", "bin", "myos-control-center")
_SCHEMA_PATH = os.path.join(_ROOT, "services", "myos-sysd", "schema", "sysd.schema.json")


def _load_cc():
    loader = importlib.machinery.SourceFileLoader("myos_control_center", _CC_PATH)
    spec = importlib.util.spec_from_loader("myos_control_center", loader)
    mod = importlib.util.module_from_spec(spec)
    loader.exec_module(mod)
    return mod


class ControlCenterTests(unittest.TestCase):
    def test_schema_file_contract(self):
        with open(_SCHEMA_PATH, encoding="utf-8") as fh:
            schema = json.load(fh)
        self.assertEqual(schema["type"], "object")
        self.assertFalse(schema["additionalProperties"])
        self.assertEqual(schema["minProperties"], 1)
        self.assertEqual(set(schema["properties"].keys()), {"hostname", "timezone", "power_profile"})
        self.assertEqual(schema["properties"]["power_profile"]["enum"], ["balanced", "performance", "power-saver"])

    def test_build_settings_payload(self):
        try:
            cc = _load_cc()
        except ModuleNotFoundError as exc:
            self.skipTest(f"PyQt6 not installed in test python environment: {exc}")
        raw = cc.build_settings_payload(" myos-lab ", "UTC", "performance")
        self.assertEqual(
            json.loads(raw),
            {"hostname": "myos-lab", "timezone": "UTC", "power_profile": "performance"},
        )

    def test_parse_state_json(self):
        try:
            cc = _load_cc()
        except ModuleNotFoundError as exc:
            self.skipTest(f"PyQt6 not installed in test python environment: {exc}")
        sample = json.dumps({
            "os_name": "MyOS 0.1.0 (alpha)",
            "hostname": "myos",
            "timezone": "UTC",
            "power_profile": "balanced",
            "net_interfaces": [{"name": "enp0s2", "state": "up"}],
            "audit_tail": [{"ts": "2026-12-07T00:00:00Z", "uid": 1000, "verdict": "allowed", "detail": "hostname=myos"}],
        })
        parsed = cc.parse_state_json(sample)
        self.assertEqual(parsed["hostname"], "myos")
        self.assertEqual(parsed["net_summary"], "enp0s2:up")
        self.assertEqual(len(parsed["audit_lines"]), 1)
        self.assertIn("allowed", parsed["audit_lines"][0])
        with self.assertRaises(ValueError):
            cc.parse_state_json("[]")


if __name__ == "__main__":
    unittest.main()
