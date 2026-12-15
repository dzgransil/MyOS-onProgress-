#!/usr/bin/env python3
"""Offline unit tests for MyOS Calamares installer config, branding, and postinstall hook."""
import os
import re
import shutil
import subprocess
import tempfile
import unittest

_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
_CAL_DIR = os.path.join(_ROOT, "image", "overlay", "etc", "calamares")
_SHELL_PATH = os.path.join(_ROOT, "image", "overlay", "usr", "local", "bin", "myos-shell")
_WRAPPER_PATH = os.path.join(_ROOT, "image", "overlay", "usr", "local", "bin", "myos-install")
_POSTINSTALL_PATH = os.path.join(_ROOT, "image", "overlay", "usr", "local", "lib", "myos", "postinstall.sh")
_BUILD_ROOTFS_PATH = os.path.join(_ROOT, "scripts", "build-rootfs.sh")


class InstallerTests(unittest.TestCase):
    def test_settings_and_instance_configs_exist(self):
        settings_path = os.path.join(_CAL_DIR, "settings.conf")
        self.assertTrue(os.path.isfile(settings_path))
        with open(settings_path, encoding="utf-8") as fh:
            text = fh.read()

        self.assertIn("branding: myos", text)
        configs = re.findall(r"^\s*config:\s*([^\s#]+)", text, flags=re.MULTILINE)
        self.assertGreaterEqual(len(configs), 2)
        for cfg in configs:
            self.assertTrue(
                os.path.isfile(os.path.join(_CAL_DIR, "modules", cfg)),
                f"Missing instance module config: {cfg}",
            )

        for mod in (
            "welcome.conf",
            "locale.conf",
            "partition.conf",
            "mount.conf",
            "unpackfs.conf",
            "machineid.conf",
            "fstab.conf",
            "users.conf",
            "grubcfg.conf",
            "bootloader.conf",
            "umount.conf",
            "finished.conf",
        ):
            self.assertTrue(
                os.path.isfile(os.path.join(_CAL_DIR, "modules", mod)),
                f"Missing module config: {mod}",
            )

    def test_unpackfs_and_machineid_contract(self):
        with open(os.path.join(_CAL_DIR, "modules", "unpackfs.conf"), encoding="utf-8") as fh:
            unpack_txt = fh.read()
        self.assertIn("/cdrom/casper/filesystem.squashfs", unpack_txt)
        self.assertIn("squashfs", unpack_txt)

        with open(os.path.join(_CAL_DIR, "modules", "machineid.conf"), encoding="utf-8") as fh:
            mid_txt = fh.read()
        self.assertIn("systemd: true", mid_txt)
        self.assertIn("dbus: true", mid_txt)
        self.assertIn("dbus-symlink: true", mid_txt)

        with open(os.path.join(_CAL_DIR, "modules", "bootloader.conf"), encoding="utf-8") as fh:
            boot_txt = fh.read()
        self.assertIn('efiBootLoader: "grub"', boot_txt)
        self.assertIn('efiBootloaderId: "myos"', boot_txt)

    def test_stitch_branding_assets_exist(self):
        bdir = os.path.join(_CAL_DIR, "branding", "myos")
        bdesc = os.path.join(bdir, "branding.desc")
        self.assertTrue(os.path.isfile(bdesc))
        with open(bdesc, encoding="utf-8") as fh:
            desc_txt = fh.read()
        self.assertIn("componentName: myos", desc_txt)
        self.assertIn('bootloaderEntryName: "MyOS"', desc_txt)
        self.assertIn('slideshow: "show.qml"', desc_txt)
        for asset in (
            "myos-logo.png",
            "myos-welcome.png",
            "show.qml",
            "stylesheet.qss",
            "icon-about.svg",
            "icon-back.svg",
            "icon-next.svg",
            "icon-close.svg",
        ):
            path = os.path.join(bdir, asset)
            self.assertTrue(os.path.isfile(path), f"Missing branding asset: {asset}")
            if asset.endswith(".png"):
                with open(path, "rb") as img:
                    self.assertEqual(img.read(8), b"\x89PNG\r\n\x1a\n")

    def test_stitch_fonts_bundled_and_wired(self):
        fonts_dir = os.path.join(_ROOT, "image", "overlay", "usr", "local", "share", "fonts", "myos")
        for font_file in (
            "SpaceGrotesk-Bold.ttf",
            "Geist-Regular.ttf",
            "GeistMono-Regular.ttf",
            "MaterialSymbolsOutlined-Regular.ttf",
        ):
            path = os.path.join(fonts_dir, font_file)
            self.assertTrue(os.path.isfile(path), f"Missing font file: {font_file}")
            with open(path, "rb") as fh:
                self.assertIn(fh.read(4), (b"\x00\x01\x00\x00", b"OTTO", b"true"))

        theme_path = os.path.join(_ROOT, "image", "overlay", "usr", "local", "share", "myos", "shell", "Theme.qml")
        with open(theme_path, encoding="utf-8") as fh:
            theme_txt = fh.read()
        for fam in ("Space Grotesk", "Geist", "Geist Mono", "Material Symbols Outlined"):
            self.assertIn(fam, theme_txt)

    def test_shell_and_rootfs_wiring(self):
        self.assertTrue(os.path.isfile(_WRAPPER_PATH))
        with open(_SHELL_PATH, encoding="utf-8") as fh:
            shell_txt = fh.read()
        self.assertIn('"myos-install": ["/usr/local/bin/myos-install"]', shell_txt)
        self.assertIn("def liveSession(", shell_txt)

        with open(_BUILD_ROOTFS_PATH, encoding="utf-8") as fh:
            rootfs_txt = fh.read()
        for pkg in ("calamares", "qtwayland5", "grub-efi-amd64-signed", "shim-signed", "efibootmgr"):
            self.assertIn(pkg, rootfs_txt)
        self.assertIn("myos-install", rootfs_txt)
        self.assertIn("postinstall.sh", rootfs_txt)

    def test_postinstall_script_configures_target_user(self):
        bash_bin = shutil.which("bash")
        if not bash_bin or os.name == "nt":
            self.skipTest("POSIX bash environment required to execute postinstall.sh")

        with tempfile.TemporaryDirectory() as tmp:
            os.makedirs(os.path.join(tmp, "etc", "sudoers.d"), exist_ok=True)
            with open(os.path.join(tmp, "etc", "passwd"), "w", encoding="utf-8") as fh:
                fh.write("root:x:0:0:root:/root:/bin/bash\nalice:x:1000:1000:Alice:/home/alice:/bin/bash\n")
            with open(os.path.join(tmp, "etc", "sudoers.d", "casper"), "w", encoding="utf-8") as fh:
                fh.write("ubuntu ALL=(ALL) NOPASSWD: ALL\n")

            res = subprocess.run(
                [bash_bin, _POSTINSTALL_PATH, tmp],
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(res.returncode, 0, res.stderr)
            dropin = os.path.join(tmp, "etc", "systemd", "system", "myos-wayland.service.d", "10-user.conf")
            self.assertTrue(os.path.isfile(dropin))
            with open(dropin, encoding="utf-8") as fh:
                self.assertEqual(fh.read(), "[Service]\nUser=alice\n")
            self.assertFalse(os.path.exists(os.path.join(tmp, "etc", "sudoers.d", "casper")))
            marker = os.path.join(tmp, "etc", "myos-installed")
            with open(marker, encoding="utf-8") as fh:
                self.assertIn("user=alice", fh.read())
            self.assertEqual(
                os.readlink(os.path.join(tmp, "var", "lib", "dbus", "machine-id")),
                "/etc/machine-id",
            )


if __name__ == "__main__":
    unittest.main()
