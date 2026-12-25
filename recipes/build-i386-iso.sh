#!/usr/bin/env bash
# 打包 32 位 GB-OS ISO（i386 bullseye + 686-pae 内核）
set -uo pipefail
R=/root/gbos-build/rootfs-i386
WORK=/root/mkrescue-i386
OUT=/root/GB-OS-32bit.iso

echo "[1] 准备构建目录"
rm -rf "$WORK"
mkdir -p "$WORK/live" "$WORK/boot/grub"

echo "[2] 拷贝 32 位内核和 initrd"
VMLINUZ=$(ls "$R"/boot/vmlinuz-* 2>/dev/null | grep -v old | tail -1)
INITRD=$(ls "$R"/boot/initrd.img-* 2>/dev/null | grep -v old | tail -1)
echo "内核: $VMLINUZ"
echo "initrd: $INITRD"
cp "$VMLINUZ" "$WORK/live/vmlinuz"
cp "$INITRD" "$WORK/live/initrd.img"

echo "[3] 打包 squashfs（32位 rootfs）"
mksquashfs "$R" "$WORK/live/filesystem.squashfs" -noappend -comp xz -quiet 2>&1 | tail -3
ls -lh "$WORK/live/filesystem.squashfs"

echo "[4] 写 32 位启动菜单"
cat > "$WORK/boot/grub/grub.cfg" << 'EOF'
set default=0
set timeout=15

menuentry "GB-OS 32bit [1] Standard (Pentium / old PC)" {
  linux /live/vmlinuz boot=live components nomodeset console=tty0 noautologin
  initrd /live/initrd.img
}
menuentry "GB-OS 32bit [2] Old BIOS (ACPI off)" {
  linux /live/vmlinuz boot=live components nomodeset acpi=off noapic nolapic console=tty0 noautologin
  initrd /live/initrd.img
}
menuentry "GB-OS 32bit [3] Safe VESA (video problems)" {
  linux /live/vmlinuz boot=live components nomodeset video=vesa vga=788 console=tty0 noautologin
  initrd /live/initrd.img
}
menuentry "GB-OS 32bit [4] Text mode (no GUI)" {
  linux /live/vmlinuz boot=live components nomodeset systemd.unit=multi-user.target console=tty0
  initrd /live/initrd.img
}
EOF

echo "[5] grub-mkrescue 生成 ISO"
grub-mkrescue -o "$OUT" -volid GBOS_32BIT "$WORK" 2>&1 | tail -6

echo "======================================"
if [ -s "$OUT" ]; then
  echo "SUCCESS: $OUT ($(du -h "$OUT" | cut -f1))"
  echo "MD5: $(md5sum "$OUT" | cut -d' ' -f1)"
else
  echo "FAIL"
fi
