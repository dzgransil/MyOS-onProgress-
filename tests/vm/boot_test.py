#!/usr/bin/env python3
"""Boot a MyOS ISO in a disposable QEMU VM and judge it from serial-console markers.

Safety: the VM has NO writable disk (ISO is attached read-only as a CD-ROM); nothing on
the host is modified. Temp files live in a private temp dir that is always removed;
the serial log is always kept.

Verdicts: PASS only if every REQUIRED check is PASS, no check is FAIL, and DONE is PASS.
SKIP is reported as SKIP and never counted as PASS. Exit codes: 0 pass, 1 test failure,
2 timeout/boot stall, 3 environment/usage error.

Examples:
  boot_test.py build/out/myos-0.1.0-amd64.iso                 # UEFI
  boot_test.py build/out/myos-0.1.0-amd64.iso --bios          # legacy BIOS
  boot_test.py ISO --entry diagnostic                         # verbose systemd entry
  boot_test.py --replay some-serial.log                       # re-judge a saved log offline
"""
import argparse, os, re, shutil, socket, subprocess, sys, tempfile, time

REQUIRED = ["os_release", "kernel", "systemd", "live-root", "block-devices", "journald",
            "dbus", "sysd", "graphics-pci", "drm-node", "net-dhcp", "net-gateway"]
OPTIONAL = ["gpu-accel"]            # allowed to SKIP; must not FAIL
ENTRIES = {"live": 0, "selftest": 1, "diagnostic": 2, "inject-fail": 3, "desktop": 4}   # order in grub.cfg
ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]")
# Boot stages in order; used to say how far boot got when we time out.
STAGES = [("GRUB menu", r"MyOS .* \(live"), ("kernel start", r"Linux version|Command line:"),
          ("initramfs /init", r"Run /init as init"), ("casper premount", r"casper-premount"),
          ("init-bottom (handoff to systemd)", r"Running /scripts/init-bottom"),
          ("systemd running", r"systemd\[1\]: systemd \d+"), ("multi-user.target", r"Reached target .*multi-user"),
          ("self-test started", r"Starting .*myos-selftest|MYOS-TEST ")]

def judge(text):
    """Return (ok, lines, results) from raw serial text. Pure function (unit-testable)."""
    text = ANSI.sub("", text).replace("\r", "")
    results = {}
    for m in re.finditer(r"MYOS-TEST (\S+) (PASS|FAIL|SKIP)\b ?(.*)", text):
        results.setdefault(m.group(1), (m.group(2), m.group(3).strip()))  # first occurrence wins
    lines, ok = [], True
    for name in REQUIRED + OPTIONAL + ["DONE"]:
        st, det = results.get(name, ("MISSING", ""))
        required = name in REQUIRED or name == "DONE"
        good = st == "PASS" or (not required and st == "SKIP")
        if not good:
            ok = False
        lines.append(f"  {st:8} {name:15} {det}")
    for name, (st, det) in results.items():           # unexpected extra FAILs also fail the run
        if name not in REQUIRED + OPTIONAL + ["DONE"] and st == "FAIL":
            ok = False; lines.append(f"  FAIL     {name:15} {det} (unlisted check)")
    return ok, lines, results

def last_stage(text):
    text = ANSI.sub("", text); reached = None
    for name, rx in STAGES:
        if re.search(rx, text): reached = name
    return reached

def preflight(a):
    miss = [t for t in ("qemu-system-x86_64",) if not shutil.which(t)]
    if miss: sys.exit(f"ERROR: missing tools: {miss}. Install: sudo apt install qemu-system-x86 ovmf")
    if not os.path.isfile(a.iso): sys.exit(f"ERROR: ISO not found: {a.iso}")
    code = "/usr/share/OVMF/OVMF_CODE_4M.fd"; vars_ = "/usr/share/OVMF/OVMF_VARS_4M.fd"
    if not a.bios and not (os.path.exists(code) and os.path.exists(vars_)):
        sys.exit("ERROR: OVMF firmware missing (sudo apt install ovmf). Use --bios or install it.")
    return code, vars_

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("iso", nargs="?"); ap.add_argument("--bios", action="store_true")
    ap.add_argument("--entry", choices=ENTRIES, default="selftest")
    ap.add_argument("--timeout", type=int, default=900, help="total seconds (default 900)")
    ap.add_argument("--idle-timeout", type=int, default=240, help="abort if serial is silent this long")
    ap.add_argument("--mem", type=int, default=2048)
    ap.add_argument("--log", default="build/out/boot-test.log")
    ap.add_argument("--replay", help="judge an existing serial log instead of booting")
    a = ap.parse_args()
    if a.replay:
        ok, lines, _ = judge(open(a.replay, errors="replace").read()); print("\n".join(lines))
        print("RESULT:", "PASS" if ok else "FAIL"); sys.exit(0 if ok else 1)
    if not a.iso: ap.error("ISO required")
    code, vars_src = preflight(a)
    kvm = os.access("/dev/kvm", os.R_OK | os.W_OK)
    if not kvm:
        print("NOTE: /dev/kvm unavailable -> software emulation (TCG). Boot to self-test can take 2-6+ minutes; "
              f"timeout is {a.timeout}s.")
    tmp = tempfile.mkdtemp(prefix="myos-vmtest-"); proc = None; s = None; logf = None; qerr = None
    os.makedirs(os.path.dirname(os.path.abspath(a.log)), exist_ok=True)
    sock = os.path.join(tmp, "serial.sock"); qerr_path = a.log + ".qemu-stderr"
    verdict = 3; buf = ""
    try:
        cmd = ["qemu-system-x86_64", "-m", str(a.mem), "-smp", "1", "-display", "none", "-machine", "q35",
               "-drive", f"file={a.iso},media=cdrom,readonly=on", "-boot", "d",
               "-netdev", "user,id=n0", "-device", "virtio-net-pci,netdev=n0", "-vga", "std",
               "-no-reboot", "-serial", f"unix:{sock},server=on,wait=off"]
        if kvm: cmd += ["-enable-kvm", "-cpu", "host"]
        if not a.bios:
            v = os.path.join(tmp, "VARS.fd"); shutil.copy(vars_src, v)
            cmd += ["-drive", f"if=pflash,format=raw,readonly=on,file={code}",
                    "-drive", f"if=pflash,format=raw,file={v}"]
        qerr = open(qerr_path, "w")                      # stderr to a file: can't deadlock a pipe
        proc = subprocess.Popen(cmd, stderr=qerr, stdout=subprocess.DEVNULL)
        for _ in range(100):
            if os.path.exists(sock) or proc.poll() is not None: break
            time.sleep(0.1)
        if proc.poll() is not None:
            print(f"ERROR: QEMU exited immediately (rc={proc.returncode}); see {qerr_path}"); return 3
        s = socket.socket(socket.AF_UNIX); s.connect(sock); s.settimeout(2)
        logf = open(a.log, "w"); t0 = time.time(); last_rx = t0; sent = False; menu_at = None
        want = ENTRIES[a.entry]
        while True:
            now = time.time()
            if now - t0 > a.timeout: verdict = 2; reason = f"total timeout {a.timeout}s"; break
            if now - last_rx > a.idle_timeout: verdict = 2; reason = f"serial silent for {a.idle_timeout}s"; break
            if proc.poll() is not None: reason = f"QEMU exited rc={proc.returncode}"; break
            try: d = s.recv(4096).decode("utf-8", "replace")
            except socket.timeout: d = ""
            except OSError: reason = "serial socket closed"; break
            if d: buf += d; logf.write(d); logf.flush(); last_rx = now
            clean = ANSI.sub("", buf)
            if not sent and ("highlighted entry will be executed" in clean or "desktop test: Wayland shell" in clean):
                menu_at = now - t0
                for _ in range(want): s.send(b"\x0e"); time.sleep(0.06)   # Ctrl-N x N (single-byte, fast)
                time.sleep(0.08); s.send(b"\r"); sent = True
                print(f"[{menu_at:.0f}s] GRUB menu seen; selected entry '{a.entry}'")
            if "Kernel panic - not syncing" in clean: reason = "guest kernel panic"; verdict = 1; break
            if re.search(r"MYOS-TEST DONE (?:PASS|FAIL)\b", clean): reason = "complete DONE marker"; verdict = None; break
            if a.entry not in ("selftest", "inject-fail") and re.search(r"Reached target .*multi-user", clean):
                reason = "multi-user reached (non-selftest entry)"; verdict = None; break
        elapsed = time.time() - t0
    finally:
        for h in (s, logf):
            try: h and h.close()
            except Exception: pass
        if proc and proc.poll() is None:
            proc.terminate()
            try: proc.wait(10)
            except subprocess.TimeoutExpired: proc.kill(); proc.wait()
        if qerr: qerr.close()
        shutil.rmtree(tmp, ignore_errors=True)
    clean = ANSI.sub("", buf)
    print(f"elapsed {elapsed:.0f}s ({reason}); KVM={'yes' if kvm else 'no (TCG)'}; mode={'BIOS' if a.bios else 'UEFI'}; entry={a.entry}")
    SELFTEST_ENTRIES = ("selftest", "inject-fail")
    if sent and a.entry in SELFTEST_ENTRIES and "myos.selftest=1" not in clean:
        print("FAIL: selected GRUB entry did not carry myos.selftest=1 (menu selection went wrong)"); return 1
    stage = last_stage(buf); print(f"furthest boot stage observed: {stage}")
    if a.entry not in SELFTEST_ENTRIES:
        ok = verdict is None and bool(re.search(r"Reached target .*multi-user", clean))
        print("RESULT:", "PASS" if ok else "FAIL", f"(boot to multi-user.target, entry={a.entry})")
        return 0 if ok else 2
    ok, lines, _ = judge(buf); print("\n".join(lines))
    if verdict == 2:
        print(f"TIMEOUT: {reason}. Boot was still progressing at stage '{stage}'. This is NOT proof of a hang: "
              f"under software emulation raise --timeout (try 1200). Serial log: {a.log}; QEMU stderr: {qerr_path}")
        print("RESULT: FAIL (timeout)"); return 2
    if a.entry == "inject-fail":   # fixture: harness must judge FAIL, for exactly the injected check
        inj = results_inj = judge(buf)[2]
        good = (not ok and inj.get("net-gateway", ("",))[0] == "FAIL"
                and inj.get("DONE", ("",))[0] == "FAIL" and inj.get("kernel", ("",))[0] == "PASS")
        print("RESULT:", "PASS" if good else "FAIL",
              "(fixture: forced net-gateway failure must be judged FAIL while other checks still PASS)")
        return 0 if good else 1
    print("RESULT:", "PASS" if ok else "FAIL"); return 0 if ok else 1

if __name__ == "__main__":
    sys.exit(main())
