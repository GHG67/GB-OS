#!/usr/bin/env bash
ISO=/root/GB-OS-32bit.iso
DEST=/mnt/c/Users/Administrator/Desktop/GB-OS-32bit.iso
echo "拷贝 32 位 ISO 到 Windows 桌面..."
cp "$ISO" "$DEST"
echo "目标大小: $(stat -c%s "$DEST" 2>/dev/null) 字节"
echo "完成: $DEST"
