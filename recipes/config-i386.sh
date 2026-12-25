#!/usr/bin/env bash
# 配置 32 位系统：用户/密码/自动登录/网络/桌面快捷方式/锁root
set -uo pipefail
R=/root/gbos-build/rootfs-i386

echo "[1] 挂载伪文件系统"
mkdir -p "$R/proc" "$R/sys" "$R/dev" "$R/dev/pts" "$R/run"
mount -t proc proc "$R/proc" 2>/dev/null
mount -t sysfs sysfs "$R/sys" 2>/dev/null
mount -o bind /dev "$R/dev" 2>/dev/null
mount -t devpts devpts "$R/dev/pts" 2>/dev/null

echo "[2] 创建 ghg 用户 + 锁 root + 密码 123456"
chroot "$R" /bin/bash -c '
passwd -l root 2>/dev/null
if ! id ghg >/dev/null 2>&1; then
  useradd -m -s /bin/bash -G sudo ghg 2>/dev/null
fi
echo "ghg:123456" | chpasswd 2>/dev/null
groupadd -f nopasswdlogin 2>/dev/null
usermod -aG nopasswdlogin ghg 2>/dev/null
echo "用户创建完成: $(id ghg 2>&1)"
' 2>&1

echo "[3] lightdm 自动登录 ghg"
mkdir -p "$R/etc/lightdm/lightdm.conf.d"
cat > "$R/etc/lightdm/lightdm.conf.d/99-gbos.conf" << 'EOF'
[Seat:*]
autologin-user=ghg
autologin-user-timeout=0
user-session=xfce
EOF
chroot "$R" /bin/bash -c 'ln -sf /lib/systemd/system/graphical.target /etc/systemd/system/default.target 2>/dev/null; systemctl enable lightdm 2>/dev/null; systemctl enable NetworkManager 2>/dev/null' 2>&1

echo "[4] 网络配置（修 DNS + DHCP + NetworkManager 开机自启）"
cat > "$R/etc/resolv.conf" << 'EOF'
nameserver 114.114.114.114
nameserver 223.5.5.5
nameserver 8.8.8.8
EOF
cat > "$R/etc/network/interfaces" << 'EOF'
auto lo
iface lo inet loopback
allow-hotplug eth0 ens33 ens160 enp0s3
iface eth0 inet dhcp
iface ens33 inet dhcp
iface ens160 inet dhcp
iface enp0s3 inet dhcp
EOF
cat > "$R/etc/hosts" << 'EOF'
127.0.0.1 localhost
127.0.1.1 gbos32
::1     localhost ip6-localhost ip6-loopback
EOF
echo "gbos32" > "$R/etc/hostname"

echo "[5] 浏览器桌面快捷方式（32位：Chromium + Firefox 都有）"
mkdir -p "$R/home/ghg/Desktop"
cat > "$R/home/ghg/Desktop/Chromium.desktop" << 'EOF'
[Desktop Entry]
Type=Application
Name=Chromium 浏览器
Exec=chromium --no-sandbox --disable-gpu %u
Icon=chromium
Terminal=false
Categories=Network;WebBrowser;
EOF
cat > "$R/home/ghg/Desktop/Firefox.desktop" << 'EOF'
[Desktop Entry]
Type=Application
Name=Firefox 浏览器
Exec=firefox-esr %u
Icon=firefox-esr
Terminal=false
Categories=Network;WebBrowser;
EOF

echo "[6] 终端程序（Xfce 自带 xfce4-terminal，加个 xterm 兜底）"
chroot "$R" /bin/bash -c 'apt-get install -y --no-install-recommends xterm 2>&1 | tail -3' 2>&1

echo "[7] 权限 + 清缓存瘦身"
chroot "$R" /bin/bash -c '
chown -R ghg:ghg /home/ghg 2>/dev/null
chmod +x /home/ghg/Desktop/*.desktop 2>/dev/null
rm -rf /var/cache/apt/archives/*.deb 2>/dev/null
rm -rf /var/lib/apt/lists/* 2>/dev/null
rm -rf /usr/share/doc/* /usr/share/man/* 2>/dev/null
' 2>&1

echo "[8] 验证"
echo "ghg: $(grep '^ghg:' "$R/etc/passwd" | cut -d: -f1)"
echo "root 锁: $(grep '^root:' "$R/etc/shadow" | cut -d: -f2 | head -c 3)"
echo "默认 target: $(readlink "$R/etc/systemd/system/default.target" 2>/dev/null)"
echo "内核: $(ls "$R"/boot/vmlinuz-* 2>/dev/null | tail -1)"
echo "rootfs 大小: $(du -sh "$R" 2>/dev/null | cut -f1)"

echo "[9] 卸载"
umount "$R/dev/pts" 2>/dev/null
umount "$R/dev" 2>/dev/null
umount "$R/sys" 2>/dev/null
umount "$R/proc" 2>/dev/null
echo "I386_CONFIG_DONE"
