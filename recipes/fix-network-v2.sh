#!/bin/bash
# 网络修复 v2：让 NetworkManager 真正接管所有网卡，DNS 用 DHCP 自动下发 + 公共兜底
# 关键：/etc/network/interfaces 只留 lo，把网卡全交给 NetworkManager（防止 NM 因 interfaces 里写了网卡而跳过）
set -u

fix_one() {
  local R="$1"
  local ARCH="$2"
  echo "============== 修复 $R ($ARCH) =============="

  # 1) interfaces 只留 lo —— NetworkManager 才会接管所有网卡（关键修复）
  cat > "$R/etc/network/interfaces" <<'EOF'
# GB-OS v2: 网卡全部交给 NetworkManager 自动管理
auto lo
iface lo inet loopback
EOF
  echo "[1] interfaces 已清空网卡，只留 lo（NM 全面接管）"

  # 2) NetworkManager 配置：确保接管一切、DNS 由 DHCP 下发
  mkdir -p "$R/etc/NetworkManager/conf.d"
  cat > "$R/etc/NetworkManager/conf.d/gbos.conf" <<'EOF'
[main]
plugins=ifupdown,keyfile

[ifupdown]
managed=true

[device]
wifi.scan-rand-mac-address=no
EOF
  echo "[2] NetworkManager managed=true 已写入"

  # 3) 开机兜底脚本：NM 没拿到 IP 时，用 dhclient 强制 DHCP 所有网卡
  cat > "$R/usr/local/bin/gbos-net-fallback.sh" <<'EOF'
#!/bin/bash
# 开机 20 秒后检查：没有任何默认路由就 dhclient 兜底
sleep 20
if ! ip route 2>/dev/null | grep -q '^default'; then
  echo "[gbos-net] 无默认路由，执行 dhclient 兜底" >> /var/log/gbos-net.log
  for n in $(ls /sys/class/net/ 2>/dev/null | grep -v '^lo$'); do
    dhclient -nw "$n" 2>/dev/null && echo "[gbos-net] dhclient $n OK" >> /var/log/gbos-net.log
  done
else
  echo "[gbos-net] 已有默认路由，跳过兜底 $(date)" >> /var/log/gbos-net.log
fi
EOF
  chmod +x "$R/usr/local/bin/gbos-net-fallback.sh"

  # systemd oneshot 服务（启用，开机跑一次）
  cat > "$R/etc/systemd/system/gbos-net-fallback.service" <<'EOF'
[Unit]
Description=GB-OS network DHCP fallback
After=network-online.target NetworkManager.service
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/gbos-net-fallback.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
  mkdir -p "$R/etc/systemd/system/multi-user.target.wants"
  ln -sf /etc/systemd/system/gbos-net-fallback.service \
    "$R/etc/systemd/system/multi-user.target.wants/gbos-net-fallback.service" 2>/dev/null
  echo "[3] dhclient 开机兜底服务已启用"

  # 4) resolv.conf：DNS 交给 DHCP 下发，但保留公共 DNS 作兜底（NM 会用 DHCP 的覆盖）
  #    关键改动：不再只依赖写死的公共 DNS（学校可能拦截），DHCP 下发的校内 DNS 优先
  cat > "$R/etc/resolv.conf" <<'EOF'
# 由 NetworkManager/DHCP 自动下发为主，以下为兜底
nameserver 114.114.114.114
nameserver 223.5.5.5
options timeout:2 attempts:3
EOF
  echo "[4] resolv.conf 改为 DHCP 优先 + 公共兜底"

  # 5) 内置网络自检工具（桌面可执行）
  cat > "$R/usr/local/bin/gbos-netcheck.sh" <<'EOF'
#!/bin/bash
echo "========== GB-OS 网络自检 =========="
echo "[1] 网卡列表:"
ip -br link 2>/dev/null || ifconfig -a 2>/dev/null | grep -E '^[a-z]'
echo ""
echo "[2] 已获取的 IP:"
ip -br addr 2>/dev/null | grep -v lo || echo "  (没有任何网卡拿到 IP → DHCP 没成功)"
echo ""
echo "[3] 默认路由(网关):"
ip route 2>/dev/null | grep '^default' || echo "  (没有默认路由 → 上不了网)"
echo ""
echo "[4] 当前 DNS:"
grep nameserver /etc/resolv.conf 2>/dev/null
echo ""
echo "[5] 测试网关连通(需要IP):"
GW=$(ip route 2>/dev/null | grep '^default' | awk '{print $3}' | head -1)
if [ -n "$GW" ]; then
  ping -c 2 -W 2 "$GW" 2>/dev/null | tail -2
else
  echo "  跳过(无网关)"
fi
echo ""
echo "[6] 测试外网 IP(114DNS):"
ping -c 2 -W 2 114.114.114.114 2>/dev/null | tail -2 || echo "  不通"
echo ""
echo "[7] 测试域名解析:"
getent hosts baidu.com 2>/dev/null | head -2 || echo "  解析失败(DNS问题)"
echo ""
echo "========== 判断 =========="
if ! ip route 2>/dev/null | grep -q '^default'; then
  echo ">>> 没有IP/网关：DHCP失败。执行 sudo dhclient -v 手动获取，或检查网线/VMware网卡模式"
elif ! ping -c 1 -W 2 114.114.114.114 >/dev/null 2>&1; then
  echo ">>> 有IP但外网不通：可能是校园网需认证，或网关限制。检查是否要网页登录"
elif ! getent hosts baidu.com >/dev/null 2>&1; then
  echo ">>> 能连外网IP但域名解析失败：DNS问题。执行 sudo dhclient -v 刷新DNS"
else
  echo ">>> 网络正常！可以上网了"
fi
EOF
  chmod +x "$R/usr/local/bin/gbos-netcheck.sh"

  # 桌面图标
  DESK="$R/home/ghg/Desktop"
  mkdir -p "$DESK"
  cat > "$DESK/网络自检.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=网络自检
Comment=检查网卡/IP/网关/DNS，定位上不了网的原因
Exec=xfce4-terminal -e 'bash -c "/usr/local/bin/gbos-netcheck.sh; exec bash"'
Icon=network-workgroup
Terminal=false
Categories=System;
EOF
  chmod +x "$DESK/网络自检.desktop"
  chown -R 1000:1000 "$DESK" 2>/dev/null
  echo "[5] 网络自检工具 + 桌面图标已就位"

  # 6) 确保 NetworkManager 开机自启（多目标都放一份）
  mkdir -p "$R/etc/systemd/system/multi-user.target.wants" "$R/etc/systemd/system/graphical.target.wants"
  ln -sf /lib/systemd/system/NetworkManager.service "$R/etc/systemd/system/multi-user.target.wants/NetworkManager.service" 2>/dev/null
  ln -sf /lib/systemd/system/NetworkManager.service "$R/etc/systemd/system/graphical.target.wants/NetworkManager.service" 2>/dev/null
  echo "[6] NetworkManager 自启已确保"
  echo ""
}

fix_one /root/gbos-build/rootfs amd64
fix_one /root/gbos-build/rootfs-i386 i386
echo "===== 网络修复 v2 完成 ====="
