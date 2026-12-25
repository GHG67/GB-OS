#!/usr/bin/env bash
# 给 32 位 rootfs 装桌面 + 浏览器 + 网络 + 固件
set -uo pipefail
R=/root/gbos-build/rootfs-i386
echo "[1] 挂载伪文件系统"
mkdir -p "$R/proc" "$R/sys" "$R/dev" "$R/dev/pts" "$R/run"
mount -t proc proc "$R/proc" 2>/dev/null
mount -t sysfs sysfs "$R/sys" 2>/dev/null
mount -o bind /dev "$R/dev" 2>/dev/null
mount -t devpts devpts "$R/dev/pts" 2>/dev/null

echo "[2] 装桌面 + 浏览器 + 网络 + 固件（包多，可能 20 分钟）"
chroot "$R" /bin/bash -c '
export DEBIAN_FRONTEND=noninteractive
echo "--- apt update ---"
apt-get update -qq 2>&1 | tail -2
echo "--- 装核心包 ---"
apt-get install -y --no-install-recommends \
  xfce4 lightdm lightdm-gtk-greeter xorg \
  linux-image-686-pae \
  firefox-esr chromium \
  fonts-noto-cjk fonts-noto-color-emoji fonts-liberation \
  ffmpeg xdg-utils \
  iputils-ping iproute2 net-tools curl wget dnsutils \
  network-manager \
  wireless-tools wpasupplicant \
  firmware-linux firmware-iwlwifi firmware-realtek firmware-atheros firmware-brcm80211 \
  2>&1 | tail -60
echo "APT_DONE"
' 2>&1

echo "[3] 验证关键组件"
for f in usr/bin/startxfce4 usr/sbin/lightdm usr/lib/xorg/Xorg \
         usr/bin/firefox-esr usr/bin/chromium usr/bin/ping \
         usr/sbin/NetworkManager; do
  [ -e "$R/$f" ] && echo "OK  $f" || echo "MISSING  $f"
done
echo "内核: $(ls "$R"/boot/vmlinuz-* 2>/dev/null | tail -1)"
echo "initrd: $(ls "$R"/boot/initrd.img-* 2>/dev/null | tail -1)"

echo "[4] 卸载伪文件系统"
umount "$R/dev/pts" 2>/dev/null
umount "$R/dev" 2>/dev/null
umount "$R/sys" 2>/dev/null
umount "$R/proc" 2>/dev/null
echo "I386_DESKTOP_DONE"
