# GB-OS

> 一个从零定制的轻量 Linux 发行版，支持 32 位与 64 位老机器，自带桌面、浏览器、Python 与 TurboWarp。

GB-OS 由 GHG 与 WorkBuddy 共同设计与构建。基于 Debian 生态，用 `debootstrap` 组装根文件系统，配以自研安装引擎、密码强度估算器和 Live ISO 构建脚本。目标很简单：**插上网线能开机、能上网、能编程、能在学校机房的老电脑上跑起来**。

## 特性

- **双架构交付**：`amd64`（Debian 13 trixie / 内核 6.12）与 `i386`（Debian 11 bullseye / 内核 5.10 686-pae，覆盖真正的 32 位奔腾）
- **老机器兼容启动菜单**：标准 / 关 ACPI / 安全 VESA / 纯文本应急 / 调试，共 5 种模式
- **开箱即用的桌面**：Xfce + LightDM 自动登录，账号 `ghg`，密码 `123456`
- **编程与创作**：Python 3（pip / IDLE / numpy / PIL / requests）+ TurboWarp（加速版 Scratch 编辑器）
- **网络自适应**：NetworkManager 接管全部网卡 + dhclient 开机兜底 + 桌面「网络自检」工具
- **内置全套驱动**：r8169 / vmxnet3 / e1000e / iwlwifi / Realtek / Atheros / Broadcom 固件，均打进 initrd
- **安全基线**：root 锁定，OpenSSH 禁用 root 登录与密码认证，不裁剪 glibc/PAM

## 交付镜像

| 镜像 | 架构 | 体积 | 适用场景 |
|---|---|---|---|
| `GB-OS-desktop.iso` | amd64 | ~1.1G | 奔腾 G350 及所有 64 位机器，含原生 TurboWarp 桌面版 |
| `GB-OS-32bit.iso` | i386 | ~705M | 真正的 32 位老奔腾/赛扬，TurboWarp 走网页版 |

> 64 位版内置 **TurboWarp Desktop 1.17.1**（官方未提供 32 位 Linux 版，故 32 位版用 Chromium 应用模式打开 turbowarp.org 兜底，需联网）。

## 目录结构

```
GB-OS/
├── README.md                 本文件
├── LICENSE                   GPL-3.0 许可证
├── BUILD.md                  完整构建说明（怎么编）
├── Makefile                  构建入口：make pwcheck / make iso / make all
├── config/
│   ├── build.conf            构建参数（版本/架构/镜像源）
│   └── editions.conf         五个版本定义
├── scripts/
│   ├── 01-bootstrap.sh       debootstrap 最小根文件系统
│   ├── 02-configure.sh       chroot 内配置（用户/SSH/密码策略）
│   └── 03-build-iso.sh       打包 squashfs + GRUB 双引导 ISO
├── uie/                      自研安装引擎源码
│   ├── pwcheck.c             密码强度估算器（C 源码，唯一需编译的组件）
│   ├── gb                    UIE 通用安装引擎（六级兜底）
│   └── install.sh            安装自研工具到目标系统
├── recipes/                  实测成品构建脚本（桌面版 / 32 位版 / 网络修复）
└── docs/                     设计稿 v0.6 + 网页交互原型
```

## 快速开始

```bash
# 1. 编译唯一需要编译的 C 源码
make pwcheck

# 2. 组装核心版 ISO（需要 root / sudo）
make iso

# 3. 产物
ls -lh ~/gbos-build/GB-OS-core.iso
```

完整桌面版、32 位版、网络与软件安装流程见 **[BUILD.md](BUILD.md)**。

## 五个设计版本

| 版本 | GUI | 定位 |
|---|---|---|
| core | 无 | 最小系统、服务器、嵌入式 |
| home | Xfce | 家用：办公/学习/轻度游戏，家长控制 |
| game | Xfce | 游戏：官方驱动 + Steam 全套 |
| server-core | 无 | 开服：Podman + Tunnel |
| server-gui | Xfce | 图形化管理服务器 |

## 安全说明

- `root` 锁定无密码，唯一普通用户 `ghg`，sudo 使用 `ghg` 自己的密码
- OpenSSH 配置：`PermitRootLogin no`、`PasswordAuthentication no`、`UsePAM yes`
- 保留完整 glibc + PAM，不手搓认证模块
- 22 端口不直接暴露公网，建议走隧道访问

## 启动测试

用 Ventoy 或 Rufus（DD 模式）把 ISO 写进 U 盘启动测试。**不要直接覆盖安装到硬盘**，以免破坏现有 Windows / Ubuntu 的 GRUB 引导。

进入系统后若网络异常，双击桌面「网络自检」，或在终端运行：

```bash
/usr/local/bin/gbos-netcheck.sh
```

## 许可

本项目采用 **GNU General Public License v3.0** 开源，详见 [LICENSE](LICENSE)。

任何基于本项目的衍生作品在分发时必须同样以 GPL-3.0 开源并公开源代码。

底层 Debian 软件包、Linux 内核、Xfce、Chromium、Firefox、TurboWarp 等各自遵循其原有许可证。

---

Made with ⚡ by GHG × WorkBuddy
