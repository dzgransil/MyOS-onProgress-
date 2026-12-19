#!/usr/bin/env python3
"""Boot a MyOS ISO to the M3 Wayland desktop session and verify it with automated screenshots.

Boots the 'desktop' GRUB entry (graphical.target + serial console) in a disposable
QEMU VM with no writable disk, waits for 'MYOS-SHELL READY', captures the scanout
framebuffer via QEMU monitor 'screendump', validates visual layout, and (by default)
clicks the MyOS Start launcher and System Info app via usb-tablet pointer events to
verify live Wayland client interaction.

Import-safe; pure parsing/judging/diffing helpers are covered by tests/unit/test_desktop.py.
"""
import argparse
import importlib.util
import json
import os
import re
import shutil
import socket
import struct
import subprocess
import sys
import tempfile
import time
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("boot_test", os.path.join(HERE, "boot_test.py"))
bt = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(bt)


def parse_ppm(data: bytes):
    """Parse binary P6 PPM bytes into (width, height, rgb_bytes)."""
    n = len(data)
    pos = 0
    tokens = []
    while len(tokens) < 4:
        while pos < n and data[pos] in b" \t\r\n":
            pos += 1
        if pos < n and data[pos] == ord("#"):
            while pos < n and data[pos] != ord("\n"):
                pos += 1
            continue
        start = pos
        while pos < n and data[pos] not in b" \t\r\n#":
            pos += 1
        if start == pos:
            raise ValueError("Truncated PPM header")
        tokens.append(data[start:pos].decode("ascii"))
    if tokens[0] != "P6":
        raise ValueError(f"Unsupported PPM format: {tokens[0]!r}")
    width, height, maxval = int(tokens[1]), int(tokens[2]), int(tokens[3])
    if maxval != 255:
        raise ValueError(f"Unsupported PPM maxval: {maxval}")
    if pos >= n or data[pos] not in b" \t\r\n":
        raise ValueError("Missing whitespace after PPM maxval")
    pos += 1
    expected = width * height * 3
    rgb = data[pos : pos + expected]
    if len(rgb) != expected:
        raise ValueError(f"PPM body truncated: got {len(rgb)} bytes, expected {expected}")
    return width, height, rgb


def _png_chunk(tag: bytes, payload: bytes) -> bytes:
    crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
    return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)


def encode_png(width: int, height: int, rgb: bytes) -> bytes:
    """Encode raw 8-bit RGB bytes into a PNG byte stream (pure stdlib)."""
    stride = width * 3
    raw = bytearray((stride + 1) * height)
    for y in range(height):
        src_off = y * stride
        dst_off = y * (stride + 1)
        raw[dst_off] = 0  # filter type 0 (None)
        raw[dst_off + 1 : dst_off + 1 + stride] = rgb[src_off : src_off + stride]
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=6)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _png_chunk(b"IHDR", ihdr)
        + _png_chunk(b"IDAT", idat)
        + _png_chunk(b"IEND", b"")
    )


def _region_stats(width: int, rgb: bytes, y0: int, y1: int, step_x: int = 8, step_y: int = 2):
    r_sum = g_sum = b_sum = count = 0
    max_luma = 0.0
    for y in range(y0, y1, step_y):
        row = y * width * 3
        for x in range(0, width, step_x):
            off = row + x * 3
            r, g, b = rgb[off], rgb[off + 1], rgb[off + 2]
            r_sum += r
            g_sum += g
            b_sum += b
            luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
            if luma > max_luma:
                max_luma = luma
            count += 1
    if count == 0:
        return (0.0, 0.0, 0.0), 0.0, 0.0
    mean = (r_sum / count, g_sum / count, b_sum / count)
    mean_luma = 0.2126 * mean[0] + 0.7152 * mean[1] + 0.0722 * mean[2]
    return mean, mean_luma, max_luma


def judge_desktop_screenshot(width: int, height: int, rgb: bytes):
    """Validate that a captured desktop framebuffer shows a rendered Aero panel + desktop."""
    reasons = []
    if width < 800 or height < 600:
        reasons.append(f"resolution too small: {width}x{height} (expected >= 800x600)")
        return False, reasons

    colors = set()
    sx = max(1, width // 40)
    sy = max(1, height // 30)
    for y in range(0, height, sy):
        row = y * width * 3
        for x in range(0, width, sx):
            off = row + x * 3
            colors.add((rgb[off] >> 3, rgb[off + 1] >> 3, rgb[off + 2] >> 3))
    if len(colors) < 16:
        reasons.append(f"screen appears blank/uniform: only {len(colors)} distinct quantized colors")

    desk_mean, desk_luma, _ = _region_stats(width, rgb, int(height * 0.15), int(height * 0.70), step_x=8, step_y=4)
    if desk_luma < 15.0:
        reasons.append(f"desktop region too dark (mean luma={desk_luma:.1f})")

    panel_y0 = max(0, height - 48)
    panel_mean, _, panel_max_luma = _region_stats(width, rgb, panel_y0, height, step_x=4, step_y=1)
    diff = sum(abs(panel_mean[i] - desk_mean[i]) for i in range(3))
    if diff < 12.0 and panel_max_luma < 150.0:
        reasons.append(
            f"bottom Aero panel not visually distinct from desktop (diff={diff:.1f}, max_luma={panel_max_luma:.1f})"
        )

    return (not reasons), reasons


def ui_click_coords(width: int, height: int, target: str):
    """Return pixel (x, y) coordinates for interactive targets in Stitch Main.qml and ControlCenter.qml."""
    if target == "start_pill":
        # Floating dock (520x56, bottomMargin 16): Start pill center is (+60, -44 from bottom)
        return (width - 520) // 2 + 60, max(0, height - 44)
    if target == "sysinfo_item":
        return 151, max(0, height - 366)
    if target == "terminal_item":
        return 353, max(0, height - 366)
    if target == "control_center_item":
        return 151, max(0, height - 258)
    if target == "cc_apply":
        # ControlCenter.qml is 820x560 centered on screen; Apply Settings pill center is at (+730, +531)
        return (width - 820) // 2 + 730, (height - 560) // 2 + 531
    if target == "install_item":
        # Launcher (x=32, y=H-528) Places rail (x=432, width=204): Install MyOS is 4th item at y=+264
        return 566, max(0, height - 264)
    if target == "software_item":
        # Software Center is 5th item (42px below Install MyOS in Places rail)
        return 566, max(0, height - 222)
    raise ValueError(f"Unknown UI target: {target!r}")


def qemu_abs_coords(px: int, py: int, width: int, height: int):
    """Scale pixel (px, py) to QEMU usb-tablet absolute axis values (0..32767)."""
    qx = max(0, min(32767, round(px * 32767 / max(1, width - 1))))
    qy = max(0, min(32767, round(py * 32767 / max(1, height - 1))))
    return qx, qy


def screenshots_differ(rgb_a: bytes, rgb_b: bytes, min_changed_fraction: float = 0.005, step: int = 8):
    """Return (changed, fraction) verifying two equal-size RGB buffers visibly differ."""
    if len(rgb_a) != len(rgb_b) or len(rgb_a) < 3:
        return False, 0.0
    total = changed = 0
    stride = step * 3
    for off in range(0, len(rgb_a) - 2, stride):
        total += 1
        delta = abs(rgb_a[off] - rgb_b[off]) + abs(rgb_a[off + 1] - rgb_b[off + 1]) + abs(rgb_a[off + 2] - rgb_b[off + 2])
        if delta > 24:
            changed += 1
    frac = changed / max(1, total)
    return frac >= min_changed_fraction, frac


def _qmp_call(qmp_sock: str, execute: str, arguments: dict | None = None):
    with socket.socket(socket.AF_UNIX) as qmp:
        qmp.settimeout(10.0)
        qmp.connect(qmp_sock)
        f = qmp.makefile("rw", encoding="utf-8", buffering=1)
        f.readline()  # greeting
        f.write(json.dumps({"execute": "qmp_capabilities"}) + "\n")
        while True:
            msg = json.loads(f.readline())
            if "return" in msg or "error" in msg:
                break
        req = {"execute": execute}
        if arguments is not None:
            req["arguments"] = arguments
        f.write(json.dumps(req) + "\n")
        while True:
            msg = json.loads(f.readline())
            if "event" in msg:
                continue
            if "error" in msg:
                raise RuntimeError(f"QMP {execute} failed: {msg['error']}")
            return msg.get("return")


def _click_point(qmp_sock: str, px: int, py: int, width: int, height: int):
    qx, qy = qemu_abs_coords(px, py, width, height)
    _qmp_call(qmp_sock, "input-send-event", {"events": [
        {"type": "abs", "data": {"axis": "x", "value": qx}},
        {"type": "abs", "data": {"axis": "y", "value": qy}},
    ]})
    time.sleep(0.4)
    _qmp_call(qmp_sock, "input-send-event", {"events": [
        {"type": "btn", "data": {"down": True, "button": "left"}},
    ]})
    time.sleep(0.2)
    _qmp_call(qmp_sock, "input-send-event", {"events": [
        {"type": "btn", "data": {"down": False, "button": "left"}},
    ]})
    time.sleep(0.3)


def _capture_screendump(qmp_sock: str, ppm_path: str, timeout_s: float = 45.0):
    if os.path.exists(ppm_path):
        os.remove(ppm_path)
    _qmp_call(qmp_sock, "screendump", {"filename": ppm_path})
    deadline = time.time() + timeout_s
    last_size = -1
    stable = 0
    while time.time() < deadline:
        if os.path.exists(ppm_path):
            sz = os.path.getsize(ppm_path)
            if sz > 100 and sz == last_size:
                stable += 1
                if stable >= 2:
                    return
            else:
                stable = 0
                last_size = sz
        time.sleep(0.25)
    raise TimeoutError(f"QEMU screendump did not complete within {timeout_s}s")


def _wait_for_serial(sock, logf, buf_ref, marker: str, timeout_s: float):
    deadline = time.time() + timeout_s
    while time.time() < deadline:
        try:
            d = sock.recv(4096).decode("utf-8", "replace")
        except socket.timeout:
            d = ""
        except OSError:
            return False
        if d:
            buf_ref[0] += d
            logf.write(d)
            logf.flush()
        if marker in bt.ANSI.sub("", buf_ref[0]):
            return True
    return False


def _save_shot(mon_sock: str, ppm_tmp: str, png_path: str):
    _capture_screendump(mon_sock, ppm_tmp)
    ppm_data = open(ppm_tmp, "rb").read()
    w, h, rgb = parse_ppm(ppm_data)
    open(png_path, "wb").write(encode_png(w, h, rgb))
    shutil.copyfile(ppm_tmp, os.path.splitext(png_path)[0] + ".ppm")
    return w, h, rgb


def _verify_interactive(qmp_sock: str, ppm_tmp: str, screenshot_base: str, sock, logf, buf_ref, w: int, h: int, idle_rgb: bytes):
    sx, sy = ui_click_coords(w, h, "start_pill")
    _click_point(qmp_sock, sx, sy, w, h)
    if not _wait_for_serial(sock, logf, buf_ref, "MYOS-SHELL LAUNCHER open=true", 45.0):
        try:
            _save_shot(qmp_sock, ppm_tmp, os.path.splitext(screenshot_base)[0] + "-click-fail.png")
        except Exception:
            pass
        return False, "clicking Start pill did not trigger MYOS-SHELL LAUNCHER open=true"
    time.sleep(1.5)
    launcher_png = os.path.splitext(screenshot_base)[0] + "-launcher.png"
    _, _, launcher_rgb = _save_shot(qmp_sock, ppm_tmp, launcher_png)
    changed, frac = screenshots_differ(idle_rgb, launcher_rgb)
    if not changed:
        return False, f"launcher screenshot unchanged vs idle desktop (diff={frac:.4f})"

    ix, iy = ui_click_coords(w, h, "control_center_item")
    _click_point(qmp_sock, ix, iy, w, h)
    if not _wait_for_serial(sock, logf, buf_ref, "MYOS-APP READY app=myos-control-center", 60.0):
        try:
            _save_shot(qmp_sock, ppm_tmp, os.path.splitext(screenshot_base)[0] + "-app-fail.png")
        except Exception:
            pass
        return False, "clicking Control Center did not launch MYOS-APP READY app=myos-control-center"
    time.sleep(1.5)
    app_png = os.path.splitext(screenshot_base)[0] + "-app.png"
    _, _, app_rgb = _save_shot(qmp_sock, ppm_tmp, app_png)
    changed2, frac2 = screenshots_differ(launcher_rgb, app_rgb)
    if not changed2:
        return False, f"Control Center screenshot unchanged vs launcher (diff={frac2:.4f})"

    ax, ay = ui_click_coords(w, h, "cc_apply")
    _click_point(qmp_sock, ax, ay, w, h)
    if not _wait_for_serial(sock, logf, buf_ref, "MYOS-CC APPLIED", 45.0):
        try:
            _save_shot(qmp_sock, ppm_tmp, os.path.splitext(screenshot_base)[0] + "-cc-apply-fail.png")
        except Exception:
            pass
        return False, "clicking Apply Settings did not trigger MYOS-CC APPLIED via org.myos.System1"
    time.sleep(1.5)
    applied_png = os.path.splitext(screenshot_base)[0] + "-cc-applied.png"
    _, _, applied_rgb = _save_shot(qmp_sock, ppm_tmp, applied_png)
    changed3, frac3 = screenshots_differ(app_rgb, applied_rgb, min_changed_fraction=0.002)
    if not changed3:
        return False, f"Control Center post-apply screenshot unchanged (diff={frac3:.4f})"
    return True, f"interactive launcher ({frac:.3f}) + Control Center ({frac2:.3f}) + Polkit Apply ({frac3:.3f}) verified"


def _verify_installer(qmp_sock: str, ppm_tmp: str, screenshot_base: str, sock, logf, buf_ref, w: int, h: int, idle_rgb: bytes):
    """Click Start pill -> Install MyOS in Places & Actions and verify Calamares renders cleanly."""
    sx, sy = ui_click_coords(w, h, "start_pill")
    _click_point(qmp_sock, sx, sy, w, h)
    if not _wait_for_serial(sock, logf, buf_ref, "MYOS-SHELL LAUNCHER open=true", 45.0):
        return False, "clicking Start pill did not trigger MYOS-SHELL LAUNCHER open=true"
    time.sleep(1.5)
    launcher_png = os.path.splitext(screenshot_base)[0] + "-launcher.png"
    _, _, launcher_rgb = _save_shot(qmp_sock, ppm_tmp, launcher_png)

    ix, iy = ui_click_coords(w, h, "install_item")
    _click_point(qmp_sock, ix, iy, w, h)
    if not _wait_for_serial(sock, logf, buf_ref, "MYOS-SHELL LAUNCH app=myos-install", 45.0):
        try:
            _save_shot(qmp_sock, ppm_tmp, os.path.splitext(screenshot_base)[0] + "-install-fail.png")
        except Exception:
            pass
        return False, "clicking Install MyOS did not trigger MYOS-SHELL LAUNCH app=myos-install"
    inst_png = os.path.splitext(screenshot_base)[0] + "-installer.png"
    # Give Calamares ~28s in TCG (pumping serial cleanly without QMP screendump contention) before polling.
    _wait_for_serial(sock, logf, buf_ref, "CheckerContainer::requirementsComplete", 28.0)
    deadline = time.time() + 30.0
    changed, frac, inst_rgb = False, 0.0, b""
    while True:
        _, _, inst_rgb = _save_shot(qmp_sock, ppm_tmp, inst_png)
        # Compare against idle desktop (not launcher popup) so a closed-launcher fallback cannot pass.
        changed, frac = screenshots_differ(idle_rgb, inst_rgb, min_changed_fraction=0.05)
        if changed or time.time() >= deadline:
            break
        _wait_for_serial(sock, logf, buf_ref, "CheckerContainer::requirementsComplete", 6.0)
    if not changed:
        return False, f"Calamares screenshot unchanged vs idle desktop (diff={frac:.4f})"
    return True, f"Calamares installer launch + render ({frac:.3f} vs idle) verified"


def _verify_software(qmp_sock: str, ppm_tmp: str, screenshot_base: str, sock, logf, buf_ref, w: int, h: int, idle_rgb: bytes):
    """Click Start pill -> Software Center in Places & Actions and verify M6 app renders."""
    sx, sy = ui_click_coords(w, h, "start_pill")
    _click_point(qmp_sock, sx, sy, w, h)
    if not _wait_for_serial(sock, logf, buf_ref, "MYOS-SHELL LAUNCHER open=true", 45.0):
        return False, "clicking Start pill did not trigger MYOS-SHELL LAUNCHER open=true"
    time.sleep(1.5)
    launcher_png = os.path.splitext(screenshot_base)[0] + "-launcher.png"
    _save_shot(qmp_sock, ppm_tmp, launcher_png)

    ix, iy = ui_click_coords(w, h, "software_item")
    _click_point(qmp_sock, ix, iy, w, h)
    if not _wait_for_serial(sock, logf, buf_ref, "MYOS-APP READY app=myos-software", 60.0):
        try:
            _save_shot(qmp_sock, ppm_tmp, os.path.splitext(screenshot_base)[0] + "-software-fail.png")
        except Exception:
            pass
        return False, "clicking Software Center did not trigger MYOS-APP READY app=myos-software"
    time.sleep(2.0)
    sw_png = os.path.splitext(screenshot_base)[0] + "-software.png"
    _, _, sw_rgb = _save_shot(qmp_sock, ppm_tmp, sw_png)
    changed, frac = screenshots_differ(idle_rgb, sw_rgb, min_changed_fraction=0.05)
    if not changed:
        return False, f"Software Center screenshot unchanged vs idle desktop (diff={frac:.4f})"
    return True, f"Software Center launch + render ({frac:.3f} vs idle) verified"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("iso")
    ap.add_argument("--bios", action="store_true")
    ap.add_argument("--no-interactive", action="store_true")
    ap.add_argument("--verify-installer", action="store_true")
    ap.add_argument("--verify-software", action="store_true")
    ap.add_argument("--timeout", type=int, default=1800)
    ap.add_argument("--idle-timeout", type=int, default=600)
    ap.add_argument("--mem", type=int, default=2048)
    ap.add_argument("--log", default="build/out/desktop-test.log")
    ap.add_argument("--screenshot", default="build/out/desktop-screenshot.png")
    a = ap.parse_args()

    class _Args:
        iso = a.iso
        bios = a.bios

    code, vars_src = bt.preflight(_Args())
    kvm = os.access("/dev/kvm", os.R_OK | os.W_OK)
    tmp = tempfile.mkdtemp(prefix="myos-desktop-")
    os.makedirs(os.path.dirname(os.path.abspath(a.log)), exist_ok=True)
    os.makedirs(os.path.dirname(os.path.abspath(a.screenshot)), exist_ok=True)
    sock = os.path.join(tmp, "serial.sock")
    mon_sock = os.path.join(tmp, "mon.sock")
    ppm_tmp = os.path.join(tmp, "shot.ppm")
    qerr_path = a.log + ".qemu-stderr"

    proc = s = logf = qerr = None
    buf = ""
    verdict = 3
    reason = ""
    try:
        cmd = [
            "qemu-system-x86_64", "-m", str(a.mem), "-smp", "1", "-display", "none",
            "-machine", "q35", "-drive", f"file={a.iso},media=cdrom,readonly=on", "-boot", "d",
            "-netdev", "user,id=n0", "-device", "virtio-net-pci,netdev=n0", "-vga", "std",
            "-device", "qemu-xhci", "-device", "usb-tablet",
            "-no-reboot", "-serial", f"unix:{sock},server=on,wait=off",
            "-qmp", f"unix:{mon_sock},server=on,wait=off",
        ]
        if kvm:
            cmd += ["-enable-kvm", "-cpu", "host"]
        if not a.bios:
            v = os.path.join(tmp, "VARS.fd")
            shutil.copy(vars_src, v)
            cmd += ["-drive", f"if=pflash,format=raw,readonly=on,file={code}",
                    "-drive", f"if=pflash,format=raw,file={v}"]
        qerr = open(qerr_path, "w")
        proc = subprocess.Popen(cmd, stderr=qerr, stdout=subprocess.DEVNULL)
        for _ in range(100):
            if (os.path.exists(sock) and os.path.exists(mon_sock)) or proc.poll() is not None:
                break
            time.sleep(0.1)
        if proc.poll() is not None:
            print(f"ERROR: QEMU exited immediately rc={proc.returncode}; see {qerr_path}")
            return 3
        s = socket.socket(socket.AF_UNIX)
        s.connect(sock)
        s.settimeout(2)
        logf = open(a.log, "w")
        t0 = last_rx = time.time()
        sent = False
        want = bt.ENTRIES["desktop"]
        while True:
            now = time.time()
            if now - t0 > a.timeout:
                verdict = 2; reason = f"total timeout {a.timeout}s"; break
            if now - last_rx > a.idle_timeout:
                verdict = 2; reason = f"serial silent {a.idle_timeout}s"; break
            if proc.poll() is not None:
                reason = f"QEMU exited rc={proc.returncode}"; break
            try:
                d = s.recv(4096).decode("utf-8", "replace")
            except socket.timeout:
                d = ""
            except OSError:
                reason = "serial socket closed"; break
            if d:
                buf += d; logf.write(d); logf.flush(); last_rx = now
            clean = bt.ANSI.sub("", buf)
            if not sent and "highlighted entry will be executed" in clean:
                for _ in range(want):
                    s.send(b"\x0e"); time.sleep(0.06)
                time.sleep(0.08)
                s.send(b"\r"); sent = True
                print(f"[{now - t0:.0f}s] GRUB menu seen; selected entry 'desktop'")
            if "Kernel panic - not syncing" in clean:
                reason = "guest kernel panic"; verdict = 1; break
            if "QML ERROR:" in clean:
                reason = "QML shell error"; verdict = 1; break
            if "MYOS-SHELL READY" in clean:
                reason = "MYOS-SHELL READY"; verdict = None; break
        elapsed = time.time() - t0
        if verdict is None:
            time.sleep(2.5)
            w, h, rgb = _save_shot(mon_sock, ppm_tmp, a.screenshot)
            ok, why = judge_desktop_screenshot(w, h, rgb)
            inter_msg = "skipped"
            if ok and a.verify_installer:
                buf_ref = [buf]
                ok, inter_msg = _verify_installer(mon_sock, ppm_tmp, a.screenshot, s, logf, buf_ref, w, h, rgb)
                if not ok:
                    why.append(inter_msg)
            elif ok and a.verify_software:
                buf_ref = [buf]
                ok, inter_msg = _verify_software(mon_sock, ppm_tmp, a.screenshot, s, logf, buf_ref, w, h, rgb)
                if not ok:
                    why.append(inter_msg)
            elif ok and not a.no_interactive:
                buf_ref = [buf]
                ok, inter_msg = _verify_interactive(mon_sock, ppm_tmp, a.screenshot, s, logf, buf_ref, w, h, rgb)
                if not ok:
                    why.append(inter_msg)
            elapsed = time.time() - t0
            print(
                f"elapsed {elapsed:.0f}s ({reason}); mode={'BIOS' if a.bios else 'UEFI'}; "
                f"screenshot={a.screenshot} ({w}x{h}); interactive={inter_msg}"
            )
            print("RESULT:", "PASS" if ok else "FAIL", "" if ok else "- " + "; ".join(why))
            return 0 if ok else 1
        if proc and proc.poll() is None and verdict is not None:
            try:
                fail_ppm = os.path.join(tmp, "fail.ppm")
                _capture_screendump(mon_sock, fail_ppm, timeout_s=10.0)
                fw, fh, frgb = parse_ppm(open(fail_ppm, "rb").read())
                fail_png = os.path.splitext(a.screenshot)[0] + "-fail.png"
                open(fail_png, "wb").write(encode_png(fw, fh, frgb))
                print(f"failure diagnostic screenshot={fail_png} ({fw}x{fh})")
            except Exception as exc:
                print(f"failure screendump skipped: {exc}")
        print(f"elapsed {elapsed:.0f}s ({reason}); stage={bt.last_stage(buf)}")
        print("RESULT: FAIL (no MYOS-SHELL READY marker)")
        return 2 if verdict == 2 else 1
    finally:
        for h in (s, logf):
            try:
                h and h.close()
            except Exception:
                pass
        if proc and proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(10)
            except subprocess.TimeoutExpired:
                proc.kill(); proc.wait()
        if qerr:
            qerr.close()
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
