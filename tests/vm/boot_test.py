#!/usr/bin/env python3
"""Boot the MyOS ISO in QEMU (UEFI or BIOS) and assert on serial-console markers.
Never touches host disks: the VM has no writable disk unless --disk is given.
Usage: boot_test.py ISO [--bios|--uefi] [--timeout SEC] [--mem MB] [--log FILE]
"""
import argparse, os, shutil, socket, subprocess, sys, tempfile, time, re

REQUIRED = ["os-release", "kernel", "live-squashfs", "block-devices", "journald",
            "graphics-device", "net-dhcp", "net-gateway", "DONE"]

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("iso"); ap.add_argument("--bios", action="store_true")
    ap.add_argument("--timeout", type=int, default=900); ap.add_argument("--mem", type=int, default=2048)
    ap.add_argument("--log", default="build/vmtest-serial.log")
    a = ap.parse_args()
    tmp = tempfile.mkdtemp(prefix="myos-vmtest-")
    sock = os.path.join(tmp, "serial.sock")
    cmd = ["qemu-system-x86_64", "-m", str(a.mem), "-smp", "1", "-display", "none",
           "-machine", "q35", "-cdrom", a.iso, "-boot", "d",
           "-netdev", "user,id=n0", "-device", "virtio-net-pci,netdev=n0",
           "-device", "virtio-vga", "-no-reboot",
           "-serial", f"unix:{sock},server=on,wait=off"]
    if shutil.which("qemu-system-x86_64") and os.path.exists("/dev/kvm"): cmd += ["-enable-kvm", "-cpu", "host"]
    if not a.bios:
        vars_ = os.path.join(tmp, "VARS.fd"); shutil.copy("/usr/share/OVMF/OVMF_VARS_4M.fd", vars_)
        cmd += ["-drive", "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd",
                "-drive", f"if=pflash,format=raw,file={vars_}"]
    proc = subprocess.Popen(cmd, stderr=subprocess.PIPE)
    for _ in range(50):
        if os.path.exists(sock): break
        time.sleep(0.2)
    s = socket.socket(socket.AF_UNIX); s.connect(sock); s.settimeout(2)
    buf = ""; sent = False; t0 = time.time(); os.makedirs(os.path.dirname(a.log), exist_ok=True)
    logf = open(a.log, "w")
    while time.time() - t0 < a.timeout and proc.poll() is None:
        try: d = s.recv(4096).decode("utf-8", "replace")
        except socket.timeout: d = ""
        except OSError: break
        if d: buf += d; logf.write(d); logf.flush()
        if not sent and "self-test" in buf:   # GRUB menu drawn: pick entry 2
            time.sleep(0.5); s.send(b"\x1b[B"); time.sleep(0.5); s.send(b"\r"); sent = True
            print(f"[{time.time()-t0:.0f}s] GRUB menu seen, selected self-test entry")
        if "MYOS-TEST DONE" in buf: break
    elapsed = time.time() - t0
    proc.terminate()
    try: proc.wait(10)
    except subprocess.TimeoutExpired: proc.kill()
    res = dict((m.group(1), (m.group(2), m.group(3).strip())) for m in
               re.finditer(r"MYOS-TEST (\S+) (PASS|FAIL) (.*)", buf))
    print(f"elapsed {elapsed:.0f}s, GRUB menu seen: {sent}")
    ok = True
    for name in REQUIRED:
        st, det = res.get(name, ("MISSING", ""))
        print(f"  {st:8} {name:16} {det}"); ok &= (st == "PASS")
    shutil.rmtree(tmp, ignore_errors=True)
    print("RESULT:", "PASS" if ok else "FAIL"); sys.exit(0 if ok else 1)
main()
