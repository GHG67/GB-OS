#!/usr/bin/env bash
# 阶段 1：debootstrap 最小根文件系统
set -euo pipefail

SUITE="${SUITE:-trixie}"
ARCH="${ARCH:-amd64}"
MIRROR="${MIRROR:-http://deb.debian.org/debian}"
BUILD_DIR="${BUILD_DIR:-$HOME/gbos-build}"
ROOTFS="$BUILD_DIR/rootfs"

log(){ printf '\033[1;32m[1/3]\033[0m %s\n' "$*"; }
die(){ printf '\033[1;31m[错误]\033[0m %s\n' "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "请用 sudo 运行，或 make iso 内部会处理"
grep -qi microsoft /proc/version 2>/dev/null && echo "WSL2 环境：确保构建目录在 ~ 而非 /mnt/"

case "$BUILD_DIR" in
  /mnt/*) die "构建目录在 /mnt/ Windows 盘，权限会丢" ;;
esac

log "安装依赖"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq --no-install-recommends debootstrap

log "debootstrap $SUITE/$ARCH → $ROOTFS"
mkdir -p "$ROOTFS"
if [ ! -f "$ROOTFS/etc/debian_version" ]; then
  debootstrap --arch="$ARCH" --variant=minbase "$SUITE" "$ROOTFS" "$MIRROR"
else
  echo "已有根文件系统，跳过"
fi
log "阶段 1 完成"
