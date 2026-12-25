# GB-OS 构建说明

## 0. 先搞懂"编译"指什么

GB-OS **不是从零编译 Linux 内核**（自己编内核要几小时，且驱动维护是灾难）。它是基于 Debian 官方包的**发行版整合项目**：

| 部分 | 方式 | 说明 |
|---|---|---|
| Linux 内核 | Debian 官方 `.deb` | 直接用官方编译好的包 |
| 基础系统 | `debootstrap` 组装 | 复用 Debian 几万个维护好的软件包 |
| **`uie/pwcheck.c`** | **gcc 真正编译** | 本项目唯一的 C 源码，密码强度估算器 |
| `uie/gb`、构建脚本 | Shell，解释执行 | 无需编译 |

所以 `make` 只干一件事：编译 `pwcheck.c`，然后调用脚本组装 ISO。

## 1. 环境要求

- Linux 或 WSL2（推荐 Ubuntu / Debian）
- **构建目录必须在 Linux 文件系统内**（如 `~/gbos-build`），**不能放在 `/mnt/c/`**，否则 Linux 权限会丢失、dpkg 崩坏
- 磁盘空闲 ≥ 20G
- 网络可用，建议国内镜像源（阿里云 / 腾讯云 / 清华）
- root 权限（`sudo`）

安装宿主构建工具：

```bash
sudo apt-get update
sudo apt-get install -y debootstrap squashfs-tools xorriso \
    mtools dosfstools grub-common grub-efi-amd64-bin gcc make
```

## 2. 编译核心源码

```bash
make pwcheck
# 等价于：gcc -O2 -Wall -std=gnu99 -o uie/pwcheck uie/pwcheck.c -lm
```

`pwcheck` 用来估算密码破解耗时，安装器 `uie/gb` 通过它的输出（弱/中/强）判断密码是否合格。

## 3. 构建核心版 ISO（干净可复现）

三条脚本依次执行：

```bash
# 阶段 1：debootstrap 拉取最小 Debian 根文件系统
SUITE=trixie ARCH=amd64 MIRROR=http://deb.debian.org/debian bash scripts/01-bootstrap.sh

# 阶段 2：chroot 内装包、建 ghg 用户、加固 SSH、安装 pwcheck
GBOS_PW='你的12位以上密码' bash scripts/02-configure.sh

# 阶段 3：mksquashfs 压缩 + GRUB 双引导（BIOS/UEFI）+ 生成 ISO
bash scripts/03-build-iso.sh
```

或者直接一键：

```bash
GBOS_PW='你的12位以上密码' make all
```

产物：`~/gbos-build/GB-OS-core.iso`

## 4. 构建桌面版（amd64，带浏览器 / Python / TurboWarp）

`recipes/` 下是实测成型的脚本，按以下顺序执行。脚本中的 `R=/root/gbos-build/rootfs` 请按实际 `BUILD_DIR` 调整。

```bash
# 4.1 在前述 rootfs 基础上装 Xfce 桌面 + LightDM 自动登录
bash recipes/build-desktop-iso.sh   # 只作参考，见下方说明

# 4.2 装 Chromium / Firefox ESR / ffmpeg / Noto 中文字体
#     装完务必清缓存：apt-get clean && rm -rf /var/lib/apt/lists/*

# 4.3 装无线固件与网络工具（ping/ip/curl/wget/dig）
#     详见 recipes/fix-network-v2.sh 的注释

# 4.4 装 Python 完整环境（pip + IDLE + numpy/PIL/requests）
bash recipes/install-python.sh

# 4.5 装 TurboWarp Desktop（官方 amd64 deb 解包到 /opt/TurboWarp）
#     需要从 https://desktop.turbowarp.org/ 下载 deb，见下方命令
bash recipes/install-turbowarp2.sh

# 4.6 修复网络配置（NetworkManager 全面接管 + dhclient 兜底 + 网络自检）
bash recipes/fix-network-v2.sh

# 4.7 清缓存瘦身、全面验证
bash recipes/final-clean-verify.sh

# 4.8 打包含 5 种启动模式的 ISO
bash recipes/build-desktop-iso.sh
```

TurboWarp 手动安装命令（官方无 i386 Linux 版）：

```bash
curl -fL -o turbowarp.deb \
  https://releases.turbowarp.org/deb/pool/main/turbowarp-desktop_1.17.1_1_amd64.deb
dpkg-deb -x turbowarp.deb "$ROOTFS"
# 桌面快捷方式 Exec 必须带 --no-sandbox（Live ISO 无 sandbox 权限）
```

启动菜单配置见 `recipes/grub-desktop.cfg`（5 个模式：Standard / Old BIOS / Safe VESA / Text mode / Debug）。

## 5. 构建 32 位版（i386，老奔腾）

Debian 13 trixie 已放弃 32 位，所以 32 位版用 **Debian 11 bullseye i386**（内核 `5.10.0-32-686-pae`）：

```bash
# 5.1 debootstrap 32 位根文件系统
bash recipes/build-i386-rootfs.sh

# 5.2 装 Xfce 4.16 + Chromium 120(i386) + Firefox ESR 140(i386)
#     + NetworkManager + 固件 + 中文字体 + 32 位内核
bash recipes/setup-i386-desktop.sh

# 5.3 用户/自动登录/网络/清缓存
bash recipes/config-i386.sh

# 5.4 Python 环境 + 桌面快捷方式 + TurboWarp 网页版入口
bash recipes/install-python.sh
bash recipes/setup-i386-extras.sh

# 5.5 网络修复 v2
bash recipes/fix-network-v2.sh

# 5.6 打包 ISO（4 种兼容启动模式）
bash recipes/build-i386-iso.sh
```

> 注意：`recipes/` 中的脚本保留了实测时的镜像源与路径设定，换机器时按需修改 `MIRROR`、`ROOTFS`、`DESK` 等变量。

## 6. 坑与解法（实测记录）

| 问题 | 原因 | 解法 |
|---|---|---|
| 构建目录放 `/mnt/c/` 导致权限丢失、apt 崩坏 | Windows 盘不支持 Linux 权限/tar 硬链 | 构建目录必须放 `~/` 下 |
| 阿里云 bullseye i386 源奇慢（30 分钟下不完） | 源同步/带宽问题 | 换腾讯云或清华源，速度提升十几倍 |
| HTTPS 报 certificate NOT trusted | 最小 rootfs 无 CA 证书 | 把宿主 `/etc/ssl/certs/ca-certificates.crt` 拷进 rootfs |
| 腾讯云 bullseye-security 包 404 | 索引与池文件不同步 | 去掉 security 源，只用 main + updates |
| 中断 apt 下载后 WSL 命令全部返回空 | dpkg 锁 + 僵尸进程 | `wsl.exe --shutdown` 重启实例 |
| GRUB 只显示四个字母 | 手写 eltorito 失败 | 改用 `grub-mkrescue` 生成 hybrid ISO |
| 进系统反复回登录界面 | live-config 自动登录 `user` 不存在 | 内核参数加 `noautologin`，用 LightDM 配 `ghg` 自动登录 |
| 插网线上不了网 / 浏览器显示恐龙 | interfaces 写死网卡让 NM 跳过 + DNS 写死公网 | 见 `recipes/fix-network-v2.sh`：interfaces 只留 lo、NM `managed=true`、dhclient 兜底、DNS 由 DHCP 下发 |
| `ping: command not found` | 最小系统没装 iputils-ping | 装 `iputils-ping iproute2 curl wget dnsutils` |
| Debian 找不到 `python3-idle` | 包名按版本号命名 | 用 `idle-python3.13` / `idle-python3.9` |
| Electron 应用打不开 | Live ISO 无 user namespace | 桌面快捷方式加 `--no-sandbox` |

## 7. 测试

```bash
# Ventoy 写 U 盘（不要直接覆盖安装到硬盘，避免破坏已有 GRUB）
# 启动后双击桌面「网络自检」，或直接运行：
/usr/local/bin/gbos-netcheck.sh
```

脚本会依次检查网卡、IP、默认路由、DNS、网关连通、外网 IP、域名解析，并在末尾给出故障判断。
