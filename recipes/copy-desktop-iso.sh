#!/usr/bin/env bash
ISO=/root/GB-OS-desktop.iso
DEST=/mnt/c/Users/Administrator/Desktop/GB-OS-desktop.iso
echo "拷贝桌面版 ISO（含浏览器）到 Windows 桌面..."
cp "$ISO" "$DEST"
echo "目标大小: $(stat -c%s "$DEST" 2>/dev/null) 字节"
echo "MD5: $(md5sum "$DEST" | awk '{print $1}')"
echo "完成: $DEST"
