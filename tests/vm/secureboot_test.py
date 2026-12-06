#!/usr/bin/env python3
"""Secure Boot boot tests for MyOS ISOs, in a disposable QEMU VM (no writable disk, nothing on the host touched).

Two modes, which MUST be run as a pair (the second proves the first is meaningful):

  secureboot_test.py ISO-sb                 POSITIVE: the Secure Boot ISO boots under firmware that
                                            ENFORCES Secure Boot, passes the full self-test, and the
                                            guest itself reports secureboot=on.
  secureboot_test.py ISO-plain --negative   NEGATIVE CONTROL: the plain ISO (unsigned GRUB) must be
                                            REFUSED by the same firmware. If it boots, Secure Boot is
                                            not actually being enforced and the positive result means nothing.

Firmware: OVMF_CODE_4M.secboot.fd + OVMF_VARS_4M.ms.fd (Microsoft keys enrolled), q35 with SMM, which
Secure Boot variable protection requires. Exit codes: 0 pass, 1 fail, 2 timeout, 3 environment error.
Import-safe; the pure functions are covered by tests/unit/test_secureboot.py.
"""
import argparse, importlib.util, os, re, shutil, socket, subprocess, sys, tempfile, time

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("boot_test", os.path.join(HERE, "boot_test.py"))
bt = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(bt)   # reuse judge()/ANSI only

CODE = "/usr/share/OVMF/OVMF_CODE_4M.secboot.fd"
VARS = "/usr/share/OVMF/OVMF_VARS_4M.ms.fd"
SELFTEST_ENTRY_DOWNS = 1            # menu position of the self-test entry (see scripts/build-iso.sh)


def parse_boot_mode(text):
    """Extract {'mode','secureboot','lockdown'} from the self-test's boot-mode line; {} if absent."""
    m = re.search(r"MYOS-TEST boot-mode PASS (.*)", bt.ANSI.sub("", text).replace("\r", ""))
    return dict(kv.split("=", 1) for kv in m.group(1).split() if "=" in kv) if m else {}


def positive_verdict(text):
    """(ok, reasons). Requires: full self-test PASS, firmware mode UEFI, guest says Secure Boot ON."""
    ok, _, _ = bt.judge(text)
    reasons = []
    if not ok:
        reasons.append("self-test did not pass (see per-check lines)")
    mode = parse_boot_mode(text)
    if not mode:
        reasons.append("no boot-mode marker (old image without the boot-mode check?)")
    else:
        if mode.get("mode") != "uefi": reasons.append(f"expected uefi, guest reports mode={mode.get('mode')}")
        if mode.get("secureboot") != "on": reasons.append(f"guest reports secureboot={mode.get('secureboot')}, expected on")
    return (not reasons), reasons


def negative_verdict(text, elapsed, window):
    """(ok, reasons). The unsigned ISO is 'refused' if, for the whole window, GRUB never drew its menu and the
    kernel never started. Observing the menu or kernel means Secure Boot let unsigned code run -> FAIL."""
    clean = bt.ANSI.sub("", text)
    reasons = []
    if re.search(r"MyOS .* \(live", clean): reasons.append("GRUB menu appeared: unsigned GRUB was allowed to run")
    if re.search(r"Linux version|Run /init as init|MYOS-TEST ", clean): reasons.append("kernel/userspace started")
    if elapsed < window: reasons.append(f"observed only {elapsed:.0f}s of the required {window}s")
    return (not reasons), reasons


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("iso"); ap.add_argument("--negative", action="store_true")
    ap.add_argument("--timeout", type=int, default=1200); ap.add_argument("--idle-timeout", type=int, default=300)
    ap.add_argument("--refuse-window", type=int, default=150, help="negative mode: seconds to watch for a boot")
    ap.add_argument("--mem", type=int, default=2048); ap.add_argument("--log", default="build/out/secureboot-test.log")
    a = ap.parse_args()
    if not shutil.which("qemu-system-x86_64"): sys.exit("ERROR: qemu-system-x86_64 not installed (sudo apt install qemu-system-x86)")
    if not os.path.isfile(a.iso): sys.exit(f"ERROR: ISO not found: {a.iso}")
    for f in (CODE, VARS):
        if not os.path.exists(f): sys.exit(f"ERROR: missing {f} (sudo apt install ovmf)")
    kvm = os.access("/dev/kvm", os.R_OK | os.W_OK)
    tmp = tempfile.mkdtemp(prefix="myos-sbtest-"); proc = s = logf = qerr = None; buf = ""; reason = ""
    sock = os.path.join(tmp, "serial.sock"); os.makedirs(os.path.dirname(os.path.abspath(a.log)), exist_ok=True)
    qerr_path = a.log + ".qemu-stderr"
    try:
        v = os.path.join(tmp, "VARS.fd"); shutil.copy(VARS, v)
        cmd = ["qemu-system-x86_64", "-m", str(a.mem), "-smp", "1", "-display", "none",
               "-machine", "q35,smm=on", "-global", "driver=cfi.pflash01,property=secure,value=on",
               "-drive", f"file={a.iso},media=cdrom,readonly=on", "-boot", "d",
               "-netdev", "user,id=n0", "-device", "virtio-net-pci,netdev=n0", "-vga", "std", "-no-reboot",
               "-drive", f"if=pflash,format=raw,readonly=on,file={CODE}", "-drive", f"if=pflash,format=raw,file={v}",
               "-serial", f"unix:{sock},server=on,wait=off"]
        if kvm: cmd += ["-enable-kvm", "-cpu", "host"]
        qerr = open(qerr_path, "w"); proc = subprocess.Popen(cmd, stderr=qerr, stdout=subprocess.DEVNULL)
        for _ in range(100):
            if os.path.exists(sock) or proc.poll() is not None: break
            time.sleep(0.1)
        if proc.poll() is not None: print(f"ERROR: QEMU exited immediately rc={proc.returncode}; see {qerr_path}"); return 3
        s = socket.socket(socket.AF_UNIX); s.connect(sock); s.settimeout(2)
        logf = open(a.log, "w"); t0 = last = time.time(); sent = False
        print(f"mode={'NEGATIVE control' if a.negative else 'POSITIVE'}; firmware=OVMF secboot+MS keys; KVM={'yes' if kvm else 'no (TCG)'}")
        while True:
            now = time.time()
            if a.negative and now - t0 >= a.refuse_window: reason = f"watched {a.refuse_window}s"; break
            if now - t0 > a.timeout: reason = f"total timeout {a.timeout}s"; break
            if now - last > a.idle_timeout and not a.negative: reason = f"serial silent {a.idle_timeout}s"; break
            if proc.poll() is not None: reason = f"QEMU exited rc={proc.returncode}"; break
            try: d = s.recv(4096).decode("utf-8", "replace")
            except socket.timeout: d = ""
            except OSError: reason = "serial closed"; break
            if d: buf += d; logf.write(d); logf.flush(); last = now
            clean = bt.ANSI.sub("", buf)
            if not a.negative:
                if not sent and "highlighted entry will be executed" in clean:
                    time.sleep(0.7)
                    for _ in range(SELFTEST_ENTRY_DOWNS): s.send(b"\x1b[B"); time.sleep(0.4)
                    s.send(b"\r"); sent = True; print(f"[{now - t0:.0f}s] GRUB menu seen; selected self-test entry")
                if re.search(r"MYOS-TEST DONE (?:PASS|FAIL)\b", clean): reason = "DONE marker"; break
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
    print(f"elapsed {elapsed:.0f}s ({reason}); furthest stage: {bt.last_stage(buf)}")
    if a.negative:
        ok, why = negative_verdict(buf, elapsed, a.refuse_window)
        print("RESULT:", "PASS" if ok else "FAIL", "(unsigned ISO was refused by Secure Boot firmware)" if ok else "- " + "; ".join(why))
        return 0 if ok else 1
    _, lines, _ = bt.judge(buf); print("\n".join(lines))
    mode = parse_boot_mode(buf); print(f"  guest boot-mode: {mode or 'MISSING'}")
    if reason.startswith(("total timeout", "serial silent")):
        print(f"TIMEOUT: {reason}; raise --timeout (software emulation is slow). Log: {a.log}"); print("RESULT: FAIL (timeout)"); return 2
    ok, why = positive_verdict(buf)
    print("RESULT:", "PASS" if ok else "FAIL", "" if ok else "- " + "; ".join(why)); return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
