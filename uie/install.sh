#!/usr/bin/env bash
# 把 UIE 自研工具装进已构建的根文件系统
set -euo pipefail
BUILD_DIR="${BUILD_DIR:-$HOME/gbos-build}"
ROOTFS="$BUILD_DIR/rootfs"
HERE="$(cd "$(dirname "$0")" && pwd)"

[ -f "$ROOTFS/etc/debian_version" ] || { echo "根文件系统不存在" >&2; exit 1; }

mkdir -p "$ROOTFS/usr/local/bin"
install -m 755 "$HERE/gb" "$ROOTFS/usr/local/bin/gb"
if [ -x "$HERE/pwcheck" ]; then
  install -m 755 "$HERE/pwcheck" "$ROOTFS/usr/local/bin/pwcheck"
else
  echo "pwcheck 未编译，先运行 make pwcheck" >&2
  exit 1
fi
echo "已安装 gb 和 pwcheck 到 $ROOTFS/usr/local/bin"
