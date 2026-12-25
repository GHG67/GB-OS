#!/usr/bin/env bash
# 阶段 2：chroot 内配置（用户/SSH/密码策略/安装自研工具）
set -euo pipefail

SUITE="${SUITE:-trixie}"
BUILD_DIR="${BUILD_DIR:-$HOME/gbos-build}"
ROOTFS="$BUILD_DIR/rootfs"
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

log(){ printf '\033[1;32m[2/3]\033[0m %s\n' "$*"; }
die(){ printf '\033[1;31m[错误]\033[0m %s\n' "$*" >&2; exit 1; }

[ -f "$ROOTFS/etc/debian_version" ] || die "先跑 01-bootstrap.sh"

log "挂载伪文件系统"
mkdir -p "$ROOTFS/proc" "$ROOTFS/sys" "$ROOTFS/dev" "$ROOTFS/dev/pts" "$ROOTFS/run" "$ROOTFS/var/run"
mount -t proc proc "$ROOTFS/proc"
mount -t sysfs sysfs "$ROOTFS/sys"
mount --bind /dev "$ROOTFS/dev"
if ! mount -t devpts devpts "$ROOTFS/dev/pts" 2>/dev/null; then
  mount --bind /dev/pts "$ROOTFS/dev/pts" 2>/dev/null || true
fi

cleanup(){ 
  umount "$ROOTFS/dev/pts" 2>/dev/null || true
  umount "$ROOTFS/dev" 2>/dev/null || true
  umount "$ROOTFS/sys" 2>/dev/null || true
  umount "$ROOTFS/proc" 2>/dev/null || true
}
trap cleanup EXIT

log "设置 ghg 密码（两遍 + 12 位）"
# 无人值守构建：通过 GBOS_PW 环境变量提供，避免交互 read 卡住
if [ -n "${GBOS_PW:-}" ]; then
  PW1="$GBOS_PW"
  PW2="$GBOS_PW"
  log "使用环境变量提供的密码（长度 ${#PW1}），跳过交互输入"
else
  while true; do
    read -rsp "  输入密码: " PW1; echo
    read -rsp "  再输一遍: " PW2; echo
    [ "$PW1" = "$PW2" ] || { echo "  两次不一致，重来"; continue; }
    [ "${#PW1}" -ge 12 ] || { echo "  少于 12 位，重来"; continue; }
    break
  done
fi

log "chroot 内安装软件包与配置"
chroot "$ROOTFS" /bin/bash <<'CHROOT'
set -e
export DEBIAN_FRONTEND=noninteractive
echo "gbos" > /etc/hostname
echo "127.0.1.1 gbos" >> /etc/hosts
cat > /etc/apt/sources.list <<'EOF'
deb http://mirrors.aliyun.com/debian trixie main contrib non-free-firmware
deb http://mirrors.aliyun.com/debian trixie-updates main contrib non-free-firmware
deb http://mirrors.aliyun.com/debian-security trixie-security main contrib non-free-firmware
EOF
apt-get update -qq
apt-get install -y -qq --no-install-recommends \
  systemd-sysv linux-image-amd64 firmware-linux-free \
  live-boot live-config openssh-server sudo bash-completion \
  ca-certificates iproute2 isc-dhcp-client nano less

passwd -l root
useradd -m -s /bin/bash -G sudo ghg

mkdir -p /etc/ssh/sshd_config.d
cat > /etc/ssh/sshd_config.d/00-gbos.conf <<'EOF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
UsePAM yes
AllowUsers ghg
MaxAuthTries 3
LoginGraceTime 20
X11Forwarding no
EOF
[ -f /etc/pam.d/common-password ] && sed -i 's/\(pam_unix.so.*\)/\1 minlen=12/' /etc/pam.d/common-password
apt-get clean
rm -rf /var/lib/apt/lists/*
CHROOT

printf '%s\n' "ghg:$PW1" | chroot "$ROOTFS" chpasswd
unset PW1 PW2

log "安装 GB-OS 自研工具（gb / pwcheck）"
if [ -x "$SCRIPT_DIR/uie/pwcheck" ] && [ -f "$SCRIPT_DIR/uie/gb" ]; then
  mkdir -p "$ROOTFS/usr/local/bin"
  cp "$SCRIPT_DIR/uie/gb" "$ROOTFS/usr/local/bin/gb"
  cp "$SCRIPT_DIR/uie/pwcheck" "$ROOTFS/usr/local/bin/pwcheck"
  chmod 755 "$ROOTFS/usr/local/bin/gb" "$ROOTFS/usr/local/bin/pwcheck"
else
  echo "  跳过：先执行 make pwcheck"
fi

log "生成 initrd"
chroot "$ROOTFS" update-initramfs -u -k all >/dev/null 2>&1
log "阶段 2 完成"
