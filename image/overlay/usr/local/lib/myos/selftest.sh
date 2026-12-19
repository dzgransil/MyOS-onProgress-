#!/bin/bash
# MyOS boot self-test (runs only with kernel cmdline myos.selftest=1).
# Output protocol, one line per check on stdout (journal+console):
#   MYOS-TEST <name> <PASS|FAIL|SKIP> <detail>
# DONE is PASS only if no check failed. Each check function must return non-zero on
# failure and print a detail line; there are no unchecked pipelines (pipefail is on).
set -u -o pipefail
FAILS=0; PASSES=0; SKIPS=0
INJECT=""
for w in $(cat /proc/cmdline); do case $w in myos.selftest.fail=*) INJECT=${w#*=};; esac; done

run() {  # run <name> <function>
  local name=$1 fn=$2 detail rc
  detail=$("$fn" 2>&1); rc=$?
  detail=$(printf '%s' "$detail" | tr '\n' ' ' | cut -c1-200)
  if [ "$INJECT" = "$name" ]; then rc=1; detail="injected failure (myos.selftest.fail=$name)"; fi
  if [ $rc -eq 0 ]; then echo "MYOS-TEST $name PASS ${detail:-ok}"; PASSES=$((PASSES+1))
  elif [ $rc -eq 77 ]; then echo "MYOS-TEST $name SKIP ${detail:-skipped}"; SKIPS=$((SKIPS+1))
  else echo "MYOS-TEST $name FAIL ${detail:-failed}"; FAILS=$((FAILS+1)); fi
}

t_os_release() { . /etc/os-release && [ "$ID" = myos ] && echo "$PRETTY_NAME"; }
t_kernel()     { uname -r; }
t_systemd()    { [ "$(ps -p 1 -o comm=)" = systemd ] && systemctl --version | head -1; }
t_live_root()  {  # root must be an overlay whose lower layer is the squashfs from casper
  local fs; fs=$(findmnt -n -o FSTYPE /) || return 1
  [ "$fs" = overlay ] || { echo "root fstype is '$fs', expected overlay"; return 1; }
  grep -q ' squashfs ' /proc/mounts || { echo "no squashfs mount found"; return 1; }
  echo "root=overlay, $(awk '$3=="squashfs"{print $2; exit}' /proc/mounts)=squashfs"
}
t_block()      { local o; o=$(lsblk -dn -o NAME,SIZE,TYPE) || return 1; [ -n "$o" ] || return 1; echo "$o" | tr '\n' ';'; }
t_journald()   { systemctl is-active --quiet systemd-journald && journalctl -b --no-pager -q -n 1 >/dev/null && echo "active, journal readable"; }
t_dbus() {
  local etc_id dbus_link dbus_id bus_id
  [ -r /etc/machine-id ] && [ -s /etc/machine-id ] || { echo "/etc/machine-id missing or empty"; return 1; }
  etc_id=$(tr -d ' \t\n\r' < /etc/machine-id)
  if ! [[ "$etc_id" =~ ^[0-9a-f]{32}$ ]] || [ "$etc_id" = "00000000000000000000000000000000" ]; then
    echo "invalid /etc/machine-id: '$etc_id'"; return 1
  fi
  [ -L /var/lib/dbus/machine-id ] || { echo "/var/lib/dbus/machine-id is not a symlink"; return 1; }
  dbus_link=$(readlink /var/lib/dbus/machine-id) || { echo "cannot readlink /var/lib/dbus/machine-id"; return 1; }
  [ "$dbus_link" = "/etc/machine-id" ] || { echo "/var/lib/dbus/machine-id -> '$dbus_link', expected /etc/machine-id"; return 1; }
  dbus_id=$(dbus-uuidgen --get 2>&1) || { echo "dbus-uuidgen --get failed: $dbus_id"; return 1; }
  [ "$dbus_id" = "$etc_id" ] || { echo "dbus-uuidgen ($dbus_id) != /etc/machine-id ($etc_id)"; return 1; }
  bus_id=$(busctl --system call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetId 2>&1) || {
    echo "D-Bus system bus GetId failed: $bus_id"; return 1
  }
  systemctl is-active --quiet dbus || { echo "dbus service is not active"; return 1; }
  echo "machine-id=${etc_id:0:8}.. symlink=/etc/machine-id dbus-getid=${bus_id}"
}
t_gpu_pci()    { local o; o=$(lspci) || return 1; echo "$o" | grep -iE 'vga|3d controller|display controller'; }
t_drm_node()   {  # wait for udev (module autoload) then require a DRM card; report which driver backs it
  udevadm settle --timeout=60 >/dev/null 2>&1 || true
  local i drv
  for i in $(seq 1 20); do  # i: retry counter
    if compgen -G '/dev/dri/card*' >/dev/null; then
      drv=$(basename "$(readlink -f /sys/class/drm/card0/device/driver 2>/dev/null)")
      # parent bus driver is NOT the DRM driver; report both facts separately
      echo "card0 parent-bus-driver=${drv:-unknown}; virtio_gpu module loaded=$(lsmod | grep -c '^virtio_gpu')" \
           "(parent simple-framebuffer = firmware framebuffer only; this is DRM node presence, not acceleration)"; return 0
    fi
    sleep 1
  done
  echo "no /dev/dri/card*; virtio_gpu loaded=$(lsmod | grep -c '^virtio_gpu'); dmesg drm: $(dmesg | grep -i drm | tail -3 | tr '\n' '|')"
  return 1
}
t_boot_mode()  {  # informational (always passes): firmware mode, Secure Boot state, kernel lockdown. Asserted by secureboot_test.py
  local sb="n/a" ld="n/a" mode=bios v
  if [ -d /sys/firmware/efi ]; then
    mode=uefi
    v=$(od -An -t u1 -j4 -N1 /sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c 2>/dev/null | tr -d ' ')
    case "$v" in 1) sb=on;; 0) sb=off;; *) sb=unknown;; esac
  fi
  [ -r /sys/kernel/security/lockdown ] && ld=$(tr -d '\n' < /sys/kernel/security/lockdown)
  echo "mode=$mode secureboot=$sb lockdown=${ld// /_}"
}
t_accel() {
  local egl_bin vk_bin egl_plat egl_out="" egl_rend="" egl_rc=0 vk_out vk_rc=0 vk_summary egl_hw=0 vk_hw=0
  egl_bin=$(command -v eglinfo || command -v eglinfo.x86_64-linux-gnu || true)
  [ -n "$egl_bin" ] || { echo "eglinfo binary not found"; return 1; }
  vk_bin=$(command -v vulkaninfo || true)
  [ -n "$vk_bin" ] || { echo "vulkaninfo binary not found"; return 1; }

  for egl_plat in gbm surfaceless; do
    egl_rc=0
    egl_out=$(timeout 60 env -u DISPLAY -u WAYLAND_DISPLAY "$egl_bin" -p "$egl_plat" -B 2>&1) || egl_rc=$?
    egl_rend=$(printf '%s\n' "$egl_out" | awk '/OpenGL .*renderer:/{sub(/^[^:]*:[[:space:]]*/, ""); print; exit}')
    [ -n "$egl_rend" ] && break
  done
  [ -n "$egl_rend" ] || { echo "EGL probe failed (rc=$egl_rc on gbm/surfaceless): $egl_out"; return 1; }

  vk_out=$(timeout 60 env -u DISPLAY -u WAYLAND_DISPLAY "$vk_bin" --summary 2>&1) || vk_rc=$?
  # Pick the first hardware GPU if present; otherwise report the first Vulkan device.
  vk_summary=$(printf '%s\n' "$vk_out" | awk '
    /^GPU[0-9]+:/ {
      if (dn != "") {
        if (first == "") first = dn " (" dt ")"
        if (dt ~ /_(INTEGRATED|DISCRETE|VIRTUAL)_GPU$/ && hw == "") hw = dn " (" dt ")"
      }
      dt=""; dn=""
    }
    /deviceType[[:space:]]*=/ { sub(/^.*=[[:space:]]*/, ""); dt=$0 }
    /deviceName[[:space:]]*=/ { sub(/^.*=[[:space:]]*/, ""); dn=$0 }
    END {
      if (dn != "") {
        if (first == "") first = dn " (" dt ")"
        if (dt ~ /_(INTEGRATED|DISCRETE|VIRTUAL)_GPU$/ && hw == "") hw = dn " (" dt ")"
      }
      if (hw != "") print "HW:" hw; else if (first != "") print "SW:" first;
    }
  ')
  [ -n "$vk_summary" ] || { echo "Vulkan probe failed (rc=$vk_rc, no device): $vk_out"; return 1; }

  if ! printf '%s' "$egl_rend" | grep -qiE 'llvmpipe|softpipe|swrast|swiftshader'; then
    egl_hw=1
  fi
  case "$vk_summary" in HW:*) vk_hw=1 ;; esac
  vk_summary=${vk_summary#*:}

  if [ "$egl_hw" -eq 1 ] || [ "$vk_hw" -eq 1 ]; then
    echo "hardware accel: egl($egl_plat)=$egl_rend; vulkan=$vk_summary"
    return 0
  fi
  echo "software fallback only (no HW accel): egl($egl_plat)=$egl_rend; vulkan=$vk_summary"
  return 77
}
# shellcheck disable=SC2034  # i is only a retry counter
t_net_lease()  { local i; for i in $(seq 1 30); do
                   ip -4 -o addr show scope global | grep -q inet && { ip -4 -o addr show scope global | awk '{print $2,$4}' | head -1; return 0; }
                   sleep 1; done; echo "no IPv4 lease after 30s"; return 1; }
t_net_gw()     { local gw; gw=$(ip -4 route show default | awk '{print $3; exit}'); [ -n "$gw" ] || { echo "no default route"; return 1; }
                 ping -c1 -W3 "$gw" >/dev/null && echo "gateway $gw reachable"; }
t_sysd()       {
  local state
  state=$(busctl --system call org.myos.System1 /org/myos/System1 org.myos.System1 GetState 2>&1) || { echo "GetState failed: $state"; return 1; }
  printf '%s' "$state" | grep -q 'hostname' || { echo "GetState missing hostname: $state"; return 1; }
  if busctl --system call org.myos.System1 /org/myos/System1 org.myos.System1 ApplySettings s '{"bogus":1}' >/dev/null 2>&1; then
    echo "schema accepted unknown property"; return 1
  fi
  if busctl --system call org.myos.System1 /org/myos/System1 org.myos.System1 ApplySettings s '{"hostname":"bad;id"}' >/dev/null 2>&1; then
    echo "schema accepted invalid hostname"; return 1
  fi
  if su -s /bin/sh nobody -c 'busctl --system call org.myos.System1 /org/myos/System1 org.myos.System1 ApplySettings s "{\"power_profile\":\"performance\"}"' >/dev/null 2>&1; then
    echo "polkit allowed unprivileged non-seat caller"; return 1
  fi
  local audit_n=0
  [ -f /var/log/myos-sysd-audit.jsonl ] && audit_n=$(wc -l < /var/log/myos-sysd-audit.jsonl)
  [ "$audit_n" -ge 3 ] || { echo "expected >=3 audit events, got $audit_n"; return 1; }
  echo "GetState ok, schema rejection ok, unpriv polkit denial ok (audit=$audit_n)"
}
t_compat()     {
  local fp_ver remotes xw_bin fuse_ok=0 tmp
  command -v flatpak >/dev/null 2>&1 || { echo "flatpak binary missing"; return 1; }
  fp_ver=$(flatpak --version 2>&1) || { echo "flatpak --version failed"; return 1; }
  remotes=$(flatpak remotes --columns=name 2>&1) || { echo "flatpak remotes failed: $remotes"; return 1; }
  printf '%s\n' "$remotes" | grep -qx 'flathub' || { echo "flathub remote missing ($remotes)"; return 1; }
  command -v bwrap >/dev/null 2>&1 || { echo "bubblewrap missing"; return 1; }
  command -v fusermount3 >/dev/null 2>&1 || { echo "fusermount3 missing"; return 1; }
  ldconfig -p | grep -q 'libfuse\.so\.2' || { echo "libfuse.so.2 missing"; return 1; }
  [ -e /dev/fuse ] && fuse_ok=1
  xw_bin=$(command -v Xwayland || true)
  [ -n "$xw_bin" ] || { echo "Xwayland missing"; return 1; }
  command -v glxgears >/dev/null 2>&1 || { echo "glxgears missing"; return 1; }
  [ -x /usr/local/bin/myos-appimage ] && [ -x /usr/local/bin/myos-software ] || { echo "myos-appimage/myos-software missing"; return 1; }
  tmp=$(mktemp -d /tmp/myos-compat-test.XXXXXX)
  printf '\x7fELF\x02\x01\x01\x00AI\x02\x00\x00\x00\x00\x00' > "$tmp/demo.AppImage"
  /usr/local/bin/myos-appimage verify "$tmp/demo.AppImage" >/dev/null || { rm -rf "$tmp"; echo "myos-appimage verify failed"; return 1; }
  rm -rf "$tmp"
  echo "$fp_ver (flathub ok), libfuse2+devfuse=$fuse_ok, Xwayland+glxgears ok"
}

for t in os_release:t_os_release kernel:t_kernel boot-mode:t_boot_mode systemd:t_systemd live-root:t_live_root \
         block-devices:t_block journald:t_journald dbus:t_dbus sysd:t_sysd compat:t_compat graphics-pci:t_gpu_pci drm-node:t_drm_node \
         gpu-accel:t_accel net-dhcp:t_net_lease net-gateway:t_net_gw; do
  run "${t%%:*}" "${t#*:}"
done

if [ $FAILS -eq 0 ]; then echo "MYOS-TEST DONE PASS pass=$PASSES skip=$SKIPS fail=0"
else echo "MYOS-TEST DONE FAIL pass=$PASSES skip=$SKIPS fail=$FAILS"; fi
if grep -q myos.poweroff=1 /proc/cmdline; then sleep 1; systemctl poweroff; fi
exit $(( FAILS > 0 ))
