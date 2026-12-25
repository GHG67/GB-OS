#!/bin/bash
# 安装 TurboWarp Desktop 到 64 位 rootfs
set -u
R=/root/gbos-build/rootfs
DEB=/root/gbos-build/turbowarp.deb

echo "============== 安装 TurboWarp Desktop (amd64) =============="
[ -f "$DEB" ] || { echo "ERROR: deb 不存在"; exit 1; }
cp /mnt/c/Users/Administrator/WorkBuddy/2026-12-05-14-27-34/GB-OS/turbowarp.deb "$DEB"

echo "[1] 补依赖库..."
chroot "$R" /bin/bash -c '
  export DEBIAN_FRONTEND=noninteractive
  apt-get install -y --no-install-recommends \
    libnotify4 libxss1 libxtst6 libatspi2.0-0 libsecret-1-0 xdg-utils \
    libgtk-3-0 libnss3 2>&1 | tail -12
' 2>&1

echo "[2] 解包 TurboWarp 到 rootfs..."
dpkg-deb -x "$DEB" "$R" 2>&1 | tail -3
echo "    完成"

# 主程序权限
chmod +x "$R/opt/TurboWarp/turbowarp-desktop" 2>/dev/null
# chrome-sandbox 在 Live 无 root 环境下需要设 suid 或用 --no-sandbox，这里用后者（快捷方式里加参数）

echo "[3] 建桌面快捷方式（带 --no-sandbox，Live 系统必需）..."
DESK="$R/home/ghg/Desktop"
cat > "$DESK/TurboWarp.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=TurboWarp (Scratch)
Comment=加速版 Scratch 图形化编程
Exec=/opt/TurboWarp/turbowarp-desktop --no-sandbox
Icon=turbowarp-desktop
Terminal=false
Categories=Education;Development;
EOF
chmod +x "$DESK/TurboWarp.desktop"
chown 1000:1000 "$DESK/TurboWarp.desktop" 2>/dev/null

echo "[4] 建 Python IDLE 快捷方式..."
cat > "$DESK/Python IDLE.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Python IDLE
Comment=Python 编程环境
Exec=idle-python3.13
Icon=utilities-terminal
Terminal=false
Categories=Development;
EOF
chmod +x "$DESK/Python IDLE.desktop"
chown 1000:1000 "$DESK/Python IDLE.desktop" 2>/dev/null

echo "[5] 验证..."
ls -lh "$R/opt/TurboWarp/turbowarp-desktop" 2>/dev/null
echo "桌面图标:"
ls "$DESK/" | grep -iE 'turbo|python|网络|chrom|firefox' 2>/dev/null
echo "===== TurboWarp 安装完成 ====="
