#!/bin/bash
# 最终清理缓存 + 全面验证
for R in /root/gbos-build/rootfs /root/gbos-build/rootfs-i386; do
  echo "================ $R ================"
  echo "--- 清理前 ---"
  du -sh "$R" 2>/dev/null
  chroot "$R" /bin/bash -c '
    apt-get clean 2>/dev/null
    rm -rf /var/lib/apt/lists/* 2>/dev/null
    rm -rf /usr/share/doc/* /usr/share/man/* /usr/share/info/* 2>/dev/null
    find /var/cache/apt/archives -name "*.deb" -delete 2>/dev/null
  ' 2>/dev/null
  echo "--- 清理后 ---"
  du -sh "$R" 2>/dev/null

  echo "--- 关键组件验证 ---"
  chroot "$R" /bin/bash -c '
    echo -n "python3: "; python3 --version 2>&1
    echo -n "pip: "; python3 -m pip --version 2>&1 | head -1
    echo -n "idle: "; which idle3 idle-python3.13 idle-python3.9 2>/dev/null | head -1
    echo -n "numpy/PIL/requests: "; python3 -c "import numpy,PIL,requests;print(\"OK\")" 2>&1 | head -1
    echo -n "NetworkManager: "; nmcli --version 2>&1 | head -1
    echo -n "dhclient: "; which dhclient 2>/dev/null
    echo -n "网络自检: "; [ -x /usr/local/bin/gbos-netcheck.sh ] && echo OK || echo MISSING
  ' 2>&1

  if [ -d "$R/opt/TurboWarp" ]; then
    echo "TurboWarp: $(ls -lh $R/opt/TurboWarp/turbowarp-desktop 2>/dev/null | awk '{print $5}')"
  else
    echo "TurboWarp: 网页版(32位)"
  fi
  echo ""
done
echo "===== 清理验证完成 ====="
