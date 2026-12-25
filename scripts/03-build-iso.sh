#!/usr/bin/env bash
# 阶段 3：打包 squashfs + GRUB 双引导 + 组装 ISO
set -euo pipefail

BUILD_DIR="${BUILD_DIR:-$HOME/gbos-build}"
ROOTFS="$BUILD_DIR/rootfs"
ISO_DIR="$BUILD_DIR/iso"
ISO_LABEL="${ISO_LABEL:-GBOS_CORE}"

log(){ printf '\033[1;32m[3/3]\033[0m %s\n' "$*"; }
die(){ printf '\033[1;31m[错误]\033[0m %s\n' "$*" >&2; exit 1; }

[ -f "$ROOTFS/etc/debian_version" ] || die "先跑前两个阶段"

log "安装 ISO 构建工具"
export DEBIAN_FRONTEND=noninteractive
apt-get install -y -qq --no-install-recommends \
  squashfs-tools xorriso dosfstools mtools grub-common grub-efi-amd64-bin

log "压缩根文件系统"
mkdir -p "$ISO_DIR/live"
mksquashfs "$ROOTFS" "$ISO_DIR/live/filesystem.squashfs" -noappend -comp xz -quiet

KVER=$(chroot "$ROOTFS" sh -c 'ls /lib/modules | head -1')
cp "$ROOTFS/boot/vmlinuz-$KVER" "$ISO_DIR/live/vmlinuz"
INITRD=$(basename "$(chroot "$ROOTFS" sh -c "ls /boot/initrd.img-$KVER* | head -1")")
cp "$ROOTFS/boot/$INITRD" "$ISO_DIR/live/initrd.img"

log "GRUB 引导（BIOS + UEFI）"
mkdir -p "$ISO_DIR/boot/grub/i386-pc" "$ISO_DIR/EFI/BOOT"
cat > "$BUILD_DIR/grub.cfg" <<'EOF'
set default=0
set timeout=5
menuentry "GB-OS Core (Live)" {
  linux /live/vmlinuz boot=live components console=tty0 quiet splash
  initrd /live/initrd.img
}
menuentry "GB-OS Core (安全模式)" {
  linux /live/vmlinuz boot=live components nomodeset console=tty0
  initrd /live/initrd.img
}
EOF
cp "$BUILD_DIR/grub.cfg" "$ISO_DIR/boot/grub/grub.cfg"

grub-mkimage --format=i386-pc --output="$ISO_DIR/boot/grub/i386-pc/core.img" \
  --prefix=/boot/grub biosdisk iso9660 part_msdos
cat /usr/lib/grub/i386-pc/boot_hybrid.img \
    "$ISO_DIR/boot/grub/i386-pc/core.img" \
    > "$ISO_DIR/boot/grub/i386-pc/eltorito.img"
cp /usr/lib/grub/i386-pc/*.mod "$ISO_DIR/boot/grub/i386-pc/"

grub-mkstandalone --format=x86_64-efi \
  --output="$ISO_DIR/EFI/BOOT/BOOTX64.EFI" \
  --locales= --fonts= \
  "boot/grub/grub.cfg=$BUILD_DIR/grub.cfg"

dd if=/dev/zero of="$BUILD_DIR/efi.img" bs=1M count=16 status=none
mkfs.vfat "$BUILD_DIR/efi.img" >/dev/null 2>&1
mcopy -i "$BUILD_DIR/efi.img" "$ISO_DIR/EFI/BOOT/BOOTX64.EFI" ::/EFI/BOOT/BOOTX64.EFI

log "组装 ISO"
ISO_OUT="$BUILD_DIR/GB-OS-core.iso"
xorriso -as mkisofs \
  -iso-level 3 -full-iso9660-filenames -volid "$ISO_LABEL" \
  -eltorito-boot boot/grub/i386-pc/eltorito.img \
  -no-emul-boot -boot-load-size 4 -boot-info-table \
  --grub2-boot-info --grub2-mbr /usr/lib/grub/i386-pc/boot_hybrid.img \
  -eltorito-alt-boot -e EFI/BOOT/BOOTX64.EFI -no-emul-boot \
  -append_partition 2 0xef "$BUILD_DIR/efi.img" \
  -output "$ISO_OUT" "$ISO_DIR" >/dev/null

echo
log "完成：$ISO_OUT （$(du -h "$ISO_OUT" | cut -f1)）"
echo "用 Ventoy 写 U 盘测试，别直接覆盖装硬盘"
