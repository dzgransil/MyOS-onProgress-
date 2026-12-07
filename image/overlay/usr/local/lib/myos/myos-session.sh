#!/bin/bash
# Launch MyOS Wayland desktop session using KWin and the Qt6/QML Aero shell.
set -euo pipefail

export XDG_SESSION_TYPE=wayland
export XDG_CURRENT_DESKTOP=MyOS
export QT_QPA_PLATFORM=wayland
export QT_WAYLAND_DISABLE_WINDOWDECORATION=1
export MOZ_ENABLE_WAYLAND=1
export DBUS_SESSION_BUS_ADDRESS="unix:path=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/bus"

if ! compgen -G "/dev/dri/renderD*" >/dev/null; then
  # Dumb/non-3D DRM drivers (e.g. QEMU bochs-drm, simpledrm) lack render nodes
  # and AR24/atomic/HW-cursor scanout; fall back to QPainter + Qt software rendering.
  export KWIN_COMPOSE=Q
  export KWIN_DRM_NO_AMS=1
  export KWIN_FORCE_SW_CURSOR=1
  export QT_QUICK_BACKEND=software
  echo "myos-session: no DRM render node; using KWIN_COMPOSE=Q + KWIN_FORCE_SW_CURSOR=1 + QT_QUICK_BACKEND=software"
fi

exec kwin_wayland \
  --drm \
  --xwayland \
  --no-lockscreen \
  --no-kactivities \
  --exit-with-session="/usr/local/bin/myos-shell"
