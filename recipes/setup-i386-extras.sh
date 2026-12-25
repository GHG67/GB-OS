#!/bin/bash
# 32 位版：Python IDLE 快捷方式 + TurboWarp 网页版快捷方式（无原生32位桌面版）
set -u
R=/root/gbos-build/rootfs-i386
DESK="$R/home/ghg/Desktop"

echo "============== 32 位版补充快捷方式 =============="

echo "[1] Python IDLE 快捷方式..."
cat > "$DESK/Python IDLE.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Python IDLE
Comment=Python 3.9 编程环境
Exec=idle-python3.9
Icon=utilities-terminal
Terminal=false
Categories=Development;
EOF
chmod +x "$DESK/Python IDLE.desktop"

echo "[2] TurboWarp 网页版快捷方式（32位无原生桌面版，用浏览器应用模式）..."
cat > "$DESK/TurboWarp(desktop-web).desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=TurboWarp (网页版)
Comment=加速版 Scratch 图形化编程（需联网，32位系统用网页版）
Exec=chromium --no-sandbox --app=https://turbowarp.org/editor
Icon=applications-education
Terminal=false
Categories=Education;Development;
EOF
chmod +x "$DESK/TurboWarp(desktop-web).desktop"

chown -R 1000:1000 "$DESK" 2>/dev/null

echo "[3] 桌面所有图标:"
ls "$DESK/" | grep '\.desktop$'
echo "===== 完成 ====="
