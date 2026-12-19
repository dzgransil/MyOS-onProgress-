#!/usr/bin/env python3
"""Offline unit tests for M6 app compatibility, Flatpak/portal config, AppImage runner, and Software Center."""
import importlib.machinery
import importlib.util
import os
import tempfile
import unittest

_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
_APPIMAGE_PATH = os.path.join(_ROOT, "image", "overlay", "usr", "local", "bin", "myos-appimage")
_SOFTWARE_PATH = os.path.join(_ROOT, "image", "overlay", "usr", "local", "bin", "myos-software")
_SHELL_PATH = os.path.join(_ROOT, "image", "overlay", "usr", "local", "bin", "myos-shell")
_SELFTEST_PATH = os.path.join(_ROOT, "image", "overlay", "usr", "local", "lib", "myos", "selftest.sh")
_BUILD_ROOTFS_PATH = os.path.join(_ROOT, "scripts", "build-rootfs.sh")
_FLATHUB_REPO = os.path.join(_ROOT, "image", "overlay", "etc", "flatpak", "remotes.d", "flathub.flatpakrepo")
_PORTAL_CONF = os.path.join(_ROOT, "image", "overlay", "etc", "xdg", "xdg-desktop-portal", "MyOS-portals.conf")


def _load_script(name: str, path: str):
    loader = importlib.machinery.SourceFileLoader(name, path)
    spec = importlib.util.spec_from_loader(name, loader)
    mod = importlib.util.module_from_spec(spec)
    loader.exec_module(mod)
    return mod


class CompatTests(unittest.TestCase):
    def test_rootfs_packages_and_config_files_exist(self):
        with open(_BUILD_ROOTFS_PATH, encoding="utf-8") as fh:
            txt = fh.read()
        for pkg in ("flatpak", "fuse3", "libfuse2t64", "xdg-desktop-portal", "xdg-desktop-portal-gtk", "desktop-file-utils", "mesa-utils"):
            self.assertIn(pkg, txt)
        self.assertIn("myos-appimage", txt)
        self.assertIn("myos-software", txt)

        self.assertTrue(os.path.isfile(_FLATHUB_REPO))
        with open(_FLATHUB_REPO, encoding="utf-8") as fh:
            repo_txt = fh.read()
        self.assertIn("[Flatpak Repo]", repo_txt)
        self.assertIn("https://dl.flathub.org/repo/", repo_txt)

        self.assertTrue(os.path.isfile(_PORTAL_CONF))
        with open(_PORTAL_CONF, encoding="utf-8") as fh:
            portal_txt = fh.read()
        self.assertIn("default=gtk", portal_txt)

        for rel in (
            os.path.join("image", "overlay", "usr", "share", "mime", "packages", "myos-appimage.xml"),
            os.path.join("image", "overlay", "usr", "share", "applications", "myos-appimage.desktop"),
            os.path.join("image", "overlay", "usr", "share", "applications", "myos-software.desktop"),
            os.path.join("image", "overlay", "usr", "local", "share", "myos", "shell", "SoftwareCenter.qml"),
        ):
            self.assertTrue(os.path.isfile(os.path.join(_ROOT, rel)), f"Missing {rel}")

    def test_shell_and_selftest_wiring(self):
        with open(_SHELL_PATH, encoding="utf-8") as fh:
            self.assertIn('"myos-software": ["/usr/local/bin/myos-software"]', fh.read())
        with open(_SELFTEST_PATH, encoding="utf-8") as fh:
            st = fh.read()
        self.assertIn("t_compat()", st)
        self.assertIn("compat:t_compat", st)

    def test_appimage_inspect_and_discover(self):
        mod = _load_script("myos_appimage", _APPIMAGE_PATH)
        with tempfile.TemporaryDirectory() as tmp:
            app_t2 = os.path.join(tmp, "Demo.AppImage")
            with open(app_t2, "wb") as fh:
                fh.write(b"\x7fELF\x02\x01\x01\x00AI\x02\x00\x00\x00\x00\x00extra")
            info = mod.inspect_appimage(app_t2)
            self.assertEqual(info["kind"], "appimage-type2")

            bad = os.path.join(tmp, "bad.AppImage")
            with open(bad, "wb") as fh:
                fh.write(b"NOT_AN_ELF_FILE_123456")
            with self.assertRaises(ValueError):
                mod.inspect_appimage(bad)

            found = mod.discover_appimages([tmp])
            self.assertEqual(len(found), 2)

    def test_software_center_parsers_and_filters(self):
        mod = _load_script("myos_software", _SOFTWARE_PATH)
        pkgs = mod.parse_dpkg_lines("flatpak\t1.14.6\t4096\tSandboxed desktop apps\nbogus\n")
        self.assertEqual(len(pkgs), 1)
        self.assertEqual(pkgs[0]["name"], "flatpak")
        self.assertEqual(pkgs[0]["meta"], "apt • 4 MB")

        self.assertEqual(mod.parse_flatpak_remotes("flathub\tsystem\n"), ["flathub"])
        fp_apps = mod.parse_flatpak_apps("Blender\torg.blender.Blender\t4.3\n")
        self.assertEqual(fp_apps[0]["summary"], "org.blender.Blender")

        filtered = mod.filter_catalog(pkgs + fp_apps, query="blender", category="Flatpak")
        self.assertEqual([x["name"] for x in filtered], ["Blender"])


if __name__ == "__main__":
    unittest.main()
