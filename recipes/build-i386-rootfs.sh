#!/usr/bin/env bash
# 构建 32 位 i386 rootfs（Debian bullseye，trixie 已放弃 32 位）
set -uo pipefail
TARGET=/root/gbos-build/rootfs-i386
MIRROR=http://mirrors.aliyun.com/debian

echo "[1] 清理旧目标"
rm -rf "$TARGET"
mkdir -p "$TARGET"

echo "[2] debootstrap 安装 i386 bullseye 基础系统（几分钟）"
debootstrap --arch=i386 --no-check-gpg bullseye "$TARGET" "$MIRROR" 2>&1 | tail -30
echo "DEBOOTSTRAP_DONE"

echo "[3] 验证架构"
chroot "$TARGET" /bin/bash -c 'dpkg --print-architecture; uname -m; cat /etc/os-release | head -2' 2>&1
echo "架构文件: $(file "$TARGET/bin/bash" 2>/dev/null)"

echo "[4] 配置软件源"
cat > "$TARGET/etc/apt/sources.list" << 'EOF'
deb http://mirrors.aliyun.com/debian bullseye main contrib non-free
deb http://mirrors.aliyun.com/debian bullseye-updates main contrib non-free
deb http://mirrors.aliyun.com/debian-security bullseye-security main contrib non-free
EOF
cat > "$TARGET/etc/resolv.conf" << 'EOF'
nameserver 114.114.114.114
nameserver 223.5.5.5
nameserver 8.8.8.8
EOF
echo "[5] rootfs 大小"
du -sh "$TARGET"
echo "I386_ROOTFS_DONE"
