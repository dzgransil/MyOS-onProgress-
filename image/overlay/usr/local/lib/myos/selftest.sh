#!/bin/bash
# MyOS boot self-test. Runs only when kernel cmdline has myos.selftest=1.
# Prints machine-parsable lines "MYOS-TEST <name> <PASS|FAIL> <detail>" to the console.
out() { echo "MYOS-TEST $1 $2 $3" | tee /dev/console; }
chk() { local n=$1; shift; local d; if d=$("$@" 2>&1); then out "$n" PASS "$(echo "$d" | head -1)"; else out "$n" FAIL "$(echo "$d" | head -1)"; fi; }

. /etc/os-release
out os-release PASS "$PRETTY_NAME"
chk kernel uname -r
chk live-squashfs bash -c 'grep -q " / .*overlay\| / .*casper\|overlay / " /proc/mounts && grep -E "^(overlay|aufs)" /proc/mounts | head -1'
chk block-devices bash -c 'lsblk -dn -o NAME,SIZE,TYPE | grep -q . && lsblk -dn -o NAME,SIZE,TYPE | tr "\n" ";"'
chk journald bash -c 'journalctl -b --no-pager -n 1 -q | grep -q .'
chk graphics-device bash -c 'lspci | grep -iE "vga|3d|display" || ls /sys/class/drm | head -3'
chk drm-nodes bash -c 'ls /dev/dri 2>/dev/null | tr "\n" " " | grep .'
# Network: wait up to 20s for DHCP lease from QEMU user-mode networking
ok=1; for i in $(seq 1 20); do ip -4 addr show scope global | grep -q inet && ok=0 && break; sleep 1; done
if [ $ok -eq 0 ]; then out net-dhcp PASS "$(ip -4 -o addr show scope global | awk '{print $2,$4}' | head -1)"; else out net-dhcp FAIL "no IPv4 lease"; fi
chk net-gateway bash -c 'ping -c1 -W3 10.0.2.2'
out DONE PASS "selftest complete"
if grep -q myos.poweroff=1 /proc/cmdline; then sleep 1; systemctl poweroff; fi
