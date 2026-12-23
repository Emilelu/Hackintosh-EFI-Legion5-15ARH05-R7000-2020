# NVIDIA GTX 1650 驱动安装指南（R7000 / macOS 15 / 26）

> 返回 [主 README](../README.md) · 相关：[NVIDIA 驱动、外接 4K 152Hz 12bit 与内屏 HiDPI](./NVIDIA-GTX1650-4K152.md) · [已知问题](./KnownIssues.md)

本指南对应 `main` 分支：**GTX 1650 独显直连（dGPU-only），macOS 15 / 26**。NVIDIA 驱动本体不在 EFI 仓库内，需要单独获取、安装与维护。

## 1. 前置条件

- macOS **15.5+（Sequoia）** 或 **26（Tahoe）**，x86_64。
- 使用本仓库 `main` 分支的 EFI 与 `config.plist`，BIOS 已关闭 Switchable Graphics（设为独显直连）、关闭 Secure Boot。
- 首次使用请先用 OCAT 生成 SMBIOS 三码（仓库中的身份字段已清空）。
- `config.plist` 已包含驱动要求的 OpenCore 侧设置，安装驱动时**不要改动**这些项：
  - `boot-args` 含 `nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0` 等（完整值以 config 为准）；
  - `NVRAM → Add → csr-active-config = 77000000`（0x77，本机实测值；关闭 SIP 会导致系统更新失败，见 [KnownIssues.md](./KnownIssues.md)）；
  - `Kernel → Block` 启用 `com.apple.iokit.IONDRVSupport`（Strategy `Exclude`）；
  - `Misc → Security → SecureBootModel = Disabled`；
  - `Lilu.kext`、`AMFIPass.kext` 与 `NMTrust.kext`（Tahoe）已启用；
  - `UEFI → Quirks → ResizeGpuBars = -1`、`Booter → Quirks → ResizeAppleGpuBars = -1`（与仓库 config 一致）。
- 驱动 kext 安装到 `/Library/Extensions`，由 `install.sh` 重建 Auxiliary Kernel Collection。**不要**把 `NVRM` / `NVAccel` / `NVRMFB` / `NVRMAGDC` 放进 `EFI/OC/Kexts`。
- 恢复入口 `NullMothSafe.efi`（`1401: Remove NVIDIA driver` / `1401: Start once without NVIDIA driver`）已在 EFI 中。

## 2. 获取驱动安装包

### 方式 A：GitHub Actions 自动构建（推荐）

修改版驱动仓库 [Emilelu/nvidia-macos-driver](https://github.com/Emilelu/nvidia-macos-driver) 的 `feat/r7000-vram-mode6` 分支带有自动打包 workflow：[build-r7000-package.yml](https://github.com/Emilelu/nvidia-macos-driver/blob/feat/r7000-vram-mode6/.github/workflows/build-r7000-package.yml)。

1. 打开仓库 **Actions → Build R7000 driver package**；
2. 等待一次成功运行（向 `feat/r7000-vram-mode6` 推送或手动 `Run workflow` 均可触发，推送 `v*` tag 还会创建 Release）；
3. 在该次运行的 **Artifacts** 下载 `nullmoth-nvidia-3.4.1-r7000`，解压得到 `nullmoth-nvidia-3.4.1-r7000.tar.gz` 和 `.sha256`。

该 workflow 从源码编译本机修改的 `NVRM`、`NVRMFB`、`NVRMAGDC`、`NVAccel`（macOS 15 与 26）与 `NMSMN`，并重建隔离导出的 AIR runtime（LLVM 21.1.8），覆盖到固定校验的 v3.4.1 基础包（未修改的插件 / 翻译器 / NVK 沿用上游基础包），重新签名、刷新 `SHA256SUMS`、执行 `package/check_package.sh` 后打包。

### 方式 B：本地自行构建

在 macOS 15+ 且装有 Xcode（含 Kernel SDK）的机器上：

```bash
git clone -b feat/r7000-vram-mode6 https://github.com/Emilelu/nvidia-macos-driver.git
cd nvidia-macos-driver
bash build/ci_build_r7000_package.sh /path/to/work /path/to/out
```

脚本会下载 NVIDIA `open-gpu-kernel-modules 620.70.06`、LLVM 21.1.8 源码与上游 v3.4.1 基础包（后两者固定校验 SHA-256），编译所需 kext 与 AIR runtime 并生成同样的安装包。需要 `cmake`、`ninja`、`zstd`（可 `brew install cmake ninja zstd`；脚本会自动取 Homebrew 的 zstd，也可用 `ZSTD_INCLUDE`/`ZSTD_LIB` 指定）。再次构建可复用同一个 work 目录。

### 方式 C：上游 1401 安装器

上游的 `1401-Mac-<version>.dmg` 与通用包也可用于对照，但它不包含本分支的 R7000 修复（DSC/HBR2 握手、Turing RM vblank fallback、VRAM mode 6 等）；在本机请使用方式 A 或 B 的安装包。

## 3. 安装步骤

```bash
shasum -a 256 -c nullmoth-nvidia-3.4.1-r7000.tar.gz.sha256
tar -xzf nullmoth-nvidia-3.4.1-r7000.tar.gz
cd pkgroot
shasum -a 256 -c SHA256SUMS
sudo ./install.sh
sudo reboot
```

- `shasum -c` 的每一行都必须是 `OK`；`install.sh` 会校验整个包、备份旧驱动并重建 Auxiliary Kernel Collection。
- 首次安装后，macOS 可能要求到 **系统设置 → 隐私与安全性** 允许 NVIDIA 的系统扩展；允许后**再重启一次**。
- 首次以驱动启动时，可能停在 `PCI configuration end` 最多约 1 分钟，属于正常现象。
- 安装过程中保持供电，不要强制关机。

## 4. 验证

重启进入系统后执行：

```bash
kmutil showloaded --list-only | grep -E 'nullmoth|NVRM|NVAccel|NVRMFB|NVRMAGDC'
system_profiler SPDisplaysDataType | grep -E -A8 'NVIDIA|GeForce'
sysctl debug.nvrmfb_vram_sysmem
```

- 应能看到 `com.nullmoth.NVRM`、`com.nullmoth.NVRMFB`、`com.nullmoth.NVAccel`、`com.nullmoth.NVRMAGDC` 已加载；`system_profiler` 应显示 GTX 1650；`debug.nvrmfb_vram_sysmem` 应为 `6`（由 macOS 侧 LaunchDaemon `com.emilelu.nvaccel-wait.plist` 设置，不在本 EFI 仓库内）。
- 外接 4K 152Hz 12bit 与内屏 HiDPI 的显示模式配置见 [NVIDIA-GTX1650-4K152.md](./NVIDIA-GTX1650-4K152.md) 与 [hidpi/README.md](./hidpi/README.md)。

## 5. 更新、卸载与恢复

- **卸载**：

  ```bash
  cd pkgroot
  sudo ./uninstall.sh
  sudo reboot
  ```

- **引导菜单兜底**（`NullMothSafe.efi`）：
  - `1401: Start once without NVIDIA driver`：本次启动不加载驱动，便于排查黑屏 / panic；
  - `1401: Remove NVIDIA driver`：下一次启动移除驱动并恢复安装前状态。
- **更新驱动**：下载新的安装包，重复第 3 节；`install.sh` 会备份现有驱动并保留 `nvrm610.conf` 中的用户设置。
- **系统更新与 SIP**：当前 `csr-active-config = 0x77` 关闭了 SIP，macOS 系统更新会失败；要更新需先恢复 SIP（此时 NVIDIA 驱动失效），更新完成后再切回 `0x77` 并确认驱动恢复，详见 [KnownIssues.md](./KnownIssues.md)。

## 6. 已知限制

- 偶发 kernel panic，疑似与 PCIe 设备中断相关，尚未定位（见 [KnownIssues.md](./KnownIssues.md)）。
- 关闭 SIP 与系统更新互斥（见 [KnownIssues.md](./KnownIssues.md)）。
- 修改版驱动面向 R7000 / R7000P 2020 的 Turing 独显（GTX 1650 / GTX 1650Ti / RTX 2060）与 macOS 15 / 26；R7000P 2020 的 RTX 2060（`10de:1f11`）走通用 Turing 路径，未实机验证，本机专属调优（`nvfbhidpi=1`、`nvmaxbpc=12`）不适用于其原厂面板；见 [Models.md](./Models.md)。其他机型或系统版本请使用上游驱动。
- 驱动安装包与 `install.sh` 以本仓库 Actions 产物为准；编译过程中的 `NVRM` / `NVRMFB` / `NVAccel` / `NVRMAGDC` / `NMSMN` 来源于本分支源码，其余组件来源于固定 SHA-256 的上游 v3.4.1 基础包。

## 7. 相关项目

- [GeekAudio/nvidia-macos-driver](https://github.com/GeekAudio/nvidia-macos-driver)：基于 NullMoth 官方驱动的 GeekAudio 整合版，提供完整安装包与更新 App，适用于 macOS 15 / 26（x86_64）；不是本机 R7000 修改版，适合作为通用/对照方案。
- [GeekAudio/NVControl](https://github.com/GeekAudio/NVControl)：面向 `nvidia-macos-driver-nvk` 的原生 macOS 控制面板、菜单栏 GPU 监控与 RTX（DLSS 4 + Metal BVH）基准测试；与本仓库修改版驱动的兼容性未验证。
