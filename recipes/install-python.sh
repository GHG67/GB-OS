#!/bin/bash
# 给两个系统装完整 Python 环境：pip + idle + 常用库
set -u
install_py() {
  local R="$1"
  local ARCH="$2"
  local IDLEPKG="$3"
  echo "============== Python 环境 $R ($ARCH) =============="
  chroot "$R" /bin/bash -c "
    export DEBIAN_FRONTEND=noninteractive
    echo '[1] apt update...'
    apt-get update -qq 2>&1 | tail -3
    echo '[2] 安装 pip + idle + 常用库...'
    apt-get install -y --no-install-recommends \\
      python3-pip $IDLEPKG python3-tk \\
      python3-numpy python3-pil python3-requests \\
      python3-setuptools python3-wheel 2>&1 | tail -25
    echo 'PY_INSTALL_DONE'
  " 2>&1
  echo "--- 验证 ---"
  chroot "$R" /bin/bash -c '
    python3 --version
    python3 -m pip --version 2>&1 | head -1
    python3 -c "import numpy, PIL, requests; print(\"numpy/PIL/requests OK\")" 2>&1 | head -1
    ls /usr/bin/idle3* 2>/dev/null | head -2
  ' 2>&1
  echo ""
}

install_py /root/gbos-build/rootfs amd64 idle-python3.13
install_py /root/gbos-build/rootfs-i386 i386 idle-python3.9
echo "===== Python 环境安装完成 ====="
