#!/usr/bin/env bash
# 桌面版（家庭版）打包：Xfce rootfs -> squashfs -> ISO
set -uo pipefail
R=/root/gbos-build/rootfs
WORK=/root/mkrescue-src
OUT=/root/GB-OS-desktop.iso

echo "=== 1. 确认桌面组件已装好 ==="
for f in usr/bin/xfce4-session usr/sbin/lightdm usr/lib/xorg/Xorg; do
  [ -e "$R/$f" ] && echo "OK  $f" || echo "MISSING  $f"
done

echo "=== 2. 重新打包 squashfs（含桌面，约 1 分钟）==="
mksquashfs "$R" "$WORK/live/filesystem.squashfs" -noappend -comp xz -quiet 2>&1 | tail -3
ls -lh "$WORK/live/filesystem.squashfs"

echo "=== 3. 写入桌面版启动菜单 ==="
cp /root/GB-OS/grub-desktop.cfg "$WORK/boot/grub/grub.cfg"

echo "=== 4. grub-mkrescue 生成 ISO ==="
grub-mkrescue -o "$OUT" -volid GBOS_DESKTOP "$WORK" 2>&1 | tail -8

echo "======================================"
if [ -s "$OUT" ]; then
  echo "SUCCESS: $OUT ($(du -h "$OUT" | cut -f1))"
  echo "MD5: $(md5sum "$OUT" | cut -d' ' -f1)"
else
  echo "FAIL"
fi
