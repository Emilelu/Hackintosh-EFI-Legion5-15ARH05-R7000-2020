# Hackintosh-EFI-Legion5-15ARH05-R7000-2020

> Language: [English](./README.en.md) | 中文（本页）

Lenovo 拯救者 R7000 2020（海外版：Legion 5 15ARH05，AMD Ryzen 7 4800H）专用 OpenCore EFI（OpenCore 1.0.9 dev），**NVIDIA GTX 1650 独显直连（dGPU-only）主分支**，两块屏均由 GTX 1650 驱动。

> 同代 **Ryzen 5 4600H** 与 **R7000P 2020**（RTX 2060 / GTX 1650Ti）共用本 EFI，差异与切换方法见 [docs/Models.md](./docs/Models.md)。

- **支持范围**：**macOS 15 Sequoia 与 macOS 26 Tahoe**（仅这两个大版本；不支持 10.15–14，也不使用核显 / NootedRed）。
- **AirDrop 可用**：Wi-Fi 使用 ForbiddenItlwm（AWDL）+ BTLEAdvFixup，当前 boot-args 已包含 AWDL 共存调优。
- **已知遗留问题**：偶发 kernel panic，**疑似与 PCIe 设备中断相关，尚未确认**，仍在长期排查中，见 [docs/KnownIssues.md](./docs/KnownIssues.md)。
- **已知限制**：关闭 SIP 后无法完成系统更新；要更新必须恢复 SIP，但恢复后 NVIDIA 显卡驱动会失效，详见 [docs/KnownIssues.md](./docs/KnownIssues.md)。
- 旧核显（NootedRed）方案保留在 [`legacy-igpu`](https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/tree/legacy-igpu) 分支，支持 macOS 10.15–26，**已归档、不再维护**。
- 安装成果截图见 [Screenshots](./Screenshots)（Sequoia / Tahoe）。

> ⚠️ **首次使用必须用 OCAT 生成三码。** 仓库内的 config 已清空 SMBIOS 身份（`SystemSerialNumber` / `MLB` / `SystemUUID` 为空，`ROM` 为 0 字节）。直接这样启动，首次进入设置助理时会闪退，随后自动关机或重启。请用 [OCAT（OCAuxiliaryTools）](https://github.com/ic005k/OCAuxiliaryTools) 为 `MacBookPro16,2` 生成一套新三码写入 `PlatformInfo → Generic`，或自行填入合法序列号与 6 字节 ROM（通常取有线网卡 MAC）。三码只保留在本地，不要提交回仓库。

## 文档导航

| 文档 | 内容 |
|:---|:---|
| [docs/Compatibility.md](./docs/Compatibility.md) | macOS 15 / 26 差异、ForbiddenItlwm（AirDrop）驱动矩阵、Tahoe 音频 |
| [docs/Models.md](./docs/Models.md) | 机型与硬件适配（R7000 4600H / 4800H、R7000P 2020）与切换工具 |
| [docs/KnownIssues.md](./docs/KnownIssues.md) | 已知问题与修复（偶发 panic 排查中、蓝牙、卡顿等） |
| [docs/Kexts.md](./docs/Kexts.md) | Kext 一览、版本与维护须知（含不可更新清单）、PC611Probe 说明 |
| [docs/Optional.md](./docs/Optional.md) | 可选优化与增强（HiDPI、启动菜单、内建麦克风、常用脚本等） |
| [docs/NVIDIA-GTX1650-4K152.md](./docs/NVIDIA-GTX1650-4K152.md) | NVIDIA 驱动、外接 4K 152Hz 12bit、内屏 HiDPI、亮度、已知限制 |
| [docs/NVIDIA-INSTALL.md](./docs/NVIDIA-INSTALL.md) | NVIDIA 驱动安装指南（Actions 自动构建包、手动安装、验证、卸载与更新） |
| [docs/hidpi/README.md](./docs/hidpi/README.md) | 内屏隐藏 HiDPI 模式（override plist + FineDisplay） |
| [docs/Sleep.md](./docs/Sleep.md) | 睡眠与唤醒：已验证的最终方案与调查记录 |
| [docs/Bluetooth.md](./docs/Bluetooth.md) | 双系统蓝牙：Windows 配对密钥导入 macOS（经典蓝牙 + BLE 的 UUID/地址同步、排错；MagicPairing 轮换与 0xFC31 改地址） |

> 核心文档均有英文版：[README.en.md](./README.en.md) 与 `docs/*.en.md`，各页顶部可互切；NVIDIA 与 HiDPI 说明目前为中文。

## 分支与回滚

| 分支 | 方案 | 支持系统 | 状态 |
|:---|:---|:---|:---|
| `main`（本分支） | NVIDIA GTX 1650 独显直连（dGPU-only） | macOS 15 / 26 | 维护中 |
| `legacy-igpu` | 核显 + NootedRed（混合模式） | macOS 10.15–26 | 已归档，不再维护 |

整理前的两个分支头保存在 tag：`backup/2026-12-23-main`、`backup/2026-12-23-experimental-nvidia-gtx1650`，可随时恢复。

## 驱动要求（NVIDIA）

本 EFI 只负责 OpenCore 侧配置（boot-args、SIP、`IONDRVSupport` block、`NMTrust` 等），NVIDIA 驱动本体需另外安装：

- 驱动仓库：[Emilelu/nvidia-macos-driver](https://github.com/Emilelu/nvidia-macos-driver) 分支 `feat/r7000-vram-mode6`（基于 [nullmoth/nvidia-macos-driver](https://github.com/nullmoth/nvidia-macos-driver)，上游 PR [#804](https://github.com/nullmoth/nvidia-macos-driver/pull/804)），改动与测量见 [docs/NVIDIA-GTX1650-4K152.md](./docs/NVIDIA-GTX1650-4K152.md)；完整安装步骤见 [docs/NVIDIA-INSTALL.md](./docs/NVIDIA-INSTALL.md)，自动构建见驱动仓库 [Actions workflow](https://github.com/Emilelu/nvidia-macos-driver/blob/feat/r7000-vram-mode6/.github/workflows/build-r7000-package.yml)。
- 相关项目：[GeekAudio/nvidia-macos-driver](https://github.com/GeekAudio/nvidia-macos-driver)（基于 NullMoth 的 GeekAudio 整合版，含完整安装包与更新 App，支持 macOS 15 / 26 x86_64）；[GeekAudio/NVControl](https://github.com/GeekAudio/NVControl)（面向 `nvidia-macos-driver-nvk` 的原生 macOS 控制面板、菜单栏 GPU 监控与 RTX 基准测试）。
- 驱动 kext 安装到 `/Library/Extensions`（由 1401 app 或驱动仓库 `install.sh` 完成，**不要**从 `EFI/OC/Kexts` 注入）；`NMTrust.kext` 在 Tahoe 上保持代码签名开启，仅放行驱动文件。
- 引导菜单中的 `1401: Remove NVIDIA driver`、`1401: Start once without NVIDIA driver`（`NullMothSafe.efi`）用于卸载驱动或单次不加载驱动启动；`OpenShell.efi` + `startup.nsh` 可导出 ACPIVIEW dump。
- `nvrmfb_vram_sysmem=6` 由 macOS 侧 LaunchDaemon `com.emilelu.nvaccel-wait.plist` 设置（不在本 EFI 仓库内）。

## BIOS 设置

- **纯 UEFI 启动，关闭 CSM（即非 Legacy Support）**
- **关闭 Switchable Graphics / 设为独显直连（Discrete Graphics）**
- **关闭 Secure Boot**；AMD SVM 与 TPM 可选关闭（不影响使用）

## 配置说明

主配置为一份 `config.plist`（适用于 macOS 15 / 26；旧版 `config_Mojave2Catalina.plist` 在 `legacy-igpu` 分支），另附 4600H 预生成的 `config-4600H.plist`。

- 4600H（6 核）请使用预生成的 `EFI/OC/config-4600H.plist`（重命名为 `config.plist`），或运行 `python3 tools/set-model.py EFI/OC/config.plist --cpu 4600H` 修改核数补丁与 `revcpuname`，详见 [docs/Models.md](./docs/Models.md)。
- SMBIOS 已清空，首次使用请用 OCAT 生成。
- `csr-active-config = 0x77`（Data `77000000`）：当前实测配置，会降低 SIP 保护并导致系统无法更新；更新前需恢复 SIP（此时显卡驱动失效），更新后再切回，详见 [docs/KnownIssues.md](./docs/KnownIssues.md)。
- `Kernel → Block` 启用 `com.apple.iokit.IONDRVSupport`（Exclude），避免固件帧缓冲占用 display index 0。
- `Misc → Security → ScanPolicy = 0`（不限制文件系统，Windows/Linux 也会出现在菜单）；`Timeout = 5`，`ShowPicker = true`，`AllowSetDefault = true`（选择器中 `Ctrl+Enter` 设为默认项）。
- 引导器：OpenCanopy（`PickerMode = External`）+ `HfsPlus` / `OpenRuntime` / `btrfs_x64` / `OpenLinuxBoot` / `ResetNvramEntry` / `ToggleSipEntry`。

## boot-args

当前 `config.plist` 中的完整 boot-args（以 config 为准）：

```
-v debug=0x100 keepsyms=1 ipc_control_port_options=0 -lilubetaall -amfipassbeta -vi2c-force-polling alcid=101 -btlfxa2dpcheck itlwm_he=1 -ibtcompatbeta revpatch=sbvmm,cpuname nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 nvrmsettle=10000 -btleadv -btleadvnodupfilter -itlawdlamsdurx -itlawdlamsdutx -btleadvlocalkeys -btleadvirklist nvrmacpibl=1 nvmaxbpc=12 -itllog nvfbhidpi=1 -itlawdlnocoexmulti -itlawdlnollw -itlawdlnortgshare -itlawdlnosearch6 itlawdlsched=0
```

| 参数 | 作用 |
|:---|:---|
| `-v debug=0x100 keepsyms=1` | 详细启动日志与内核符号，便于排查偶发 panic |
| `ipc_control_port_options=0` | 改善 Electron 应用兼容性（NVIDIA 驱动也要求） |
| `-lilubetaall` | 允许 Lilu 及插件在所有系统版本加载 |
| `-amfipassbeta` | 允许 AMFIPass 加载 |
| `-vi2c-force-polling` | I2C 触摸板强制轮询 |
| `alcid=101` | 声卡 layout-id |
| `-btlfxa2dpcheck` | 修复 Intel 蓝牙 + AirPods 无声 |
| `itlwm_he=1` | Intel AX200 Wi-Fi 6（HE）模式 |
| `-ibtcompatbeta` | IntelBluetoothFirmware（emulatorchen fork）兼容开关 |
| `revpatch=sbvmm,cpuname` | RestrictEvents：CPU 名称等修复 |
| `nvfb=1 nvaccel=1 nvfbheads=4` | NVIDIA 帧缓冲 / 加速器 / 4 个显示头 |
| `-nvkmsnosmooth` | NVIDIA 驱动行为参数（见驱动仓库） |
| `amfi_get_out_of_my_way=0x1 amfi=0x80` | 放宽 AMFI，让 WindowServer 加载 NVMTLDriver.bundle |
| `nvrmsettle=10000` | NVIDIA 驱动启动等待参数 |
| `nvrmacpibl=1` | 启用 ACPI NBCI 背光补丁，内屏亮度可调并持久化 |
| `nvmaxbpc=12` | 允许 12 bpc，外屏 4K 152Hz 12bit 所需 |
| `nvfbhidpi=1` | 生成内屏隐藏 HiDPI 模式 |
| `-btleadv -btleadvnodupfilter -btleadvlocalkeys -btleadvirklist` | ForbiddenItlwm / BTLEAdvFixup：AirDrop 与蓝牙 LE 广播 / Instant Hotspot 相关修复 |
| `-itlawdlamsdurx -itlawdlamsdutx` | ForbiddenItlwm：AWDL 调度参数 |
| `-itlawdlnocoexmulti -itlawdlnollw -itlawdlnortgshare -itlawdlnosearch6 itlawdlsched=0` | Wi-Fi / AWDL 共存调优：普通 Wi-Fi 保持信道 149 的同时保持 AirDrop 可用 |
| `-itllog` | itlwm 调试日志（排查时可留） |

> 不要添加 `nvfbhotplugpoll`（每 2 秒重设模式会导致内屏黑）。更新 macOS 前按 ForbiddenItlwm 上游建议先不带 `-btleadv` 等参数启动一次，否则增量更新可能失败。

## AirDrop 与 Wi-Fi

- 无线网卡 Intel AX200 由 ForbiddenItlwm 0.8.0-alpha.2（Sequoia / Tahoe 各一份构建）驱动；它基于 AirportItlwm 增加 AWDL，因此 **AirDrop 可用**，同时普通 Wi-Fi 保持连接。
- 配套 `BTLEAdvFixup` 0.9.15（Sequoia / Tahoe）处理蓝牙 LE 广播 / IRK，用于 AirDrop 发现与 Instant Hotspot。
- 共存调优来自 12-22 的同步提交：AirDrop 保持可用，普通 Wi-Fi 保持信道 149，单流约 240 Mbps / 8 流约 344 Mbps / ping 约 2 ms；`itlwm_he=1` 保留（11ax 约 720 Mbps）。

## 硬件配置

以下为实测机（R7000 2020，4800H + GTX 1650 + 换屏 LQ156T1JW05）；4600H 与 R7000P 2020 的差异见 [docs/Models.md](./docs/Models.md)。

| 组件 | 型号 / 名称 | 备注 |
|:---|:---|:---|
| 主板 | LENOVO LNVNB161216 | AMD 平台笔记本（海外对应机型：Lenovo Legion 5 15ARH05） |
| BIOS | EUCN41WW (2023-09-20) | UEFI，Secure Boot 已在 BIOS 内禁用 |
| CPU | AMD Ryzen 7 4800H (Renoir) | 8 核心 16 线程 |
| 独立显卡 | NVIDIA GeForce GTX 1650 | 本分支唯一显示 GPU，由 [Emilelu/nvidia-macos-driver](https://github.com/Emilelu/nvidia-macos-driver) `feat/r7000-vram-mode6` 驱动 |
| 核显 | AMD Radeon(TM) Graphics (Renoir) | 独显直连模式下不使用；本分支不加载 NootedRed |
| 内建显示器 | LQ156T1JW05 | 2560x1440 @ 165Hz（自行更换）；内屏直连 GTX 1650 |
| 有线网卡 | Realtek RTL8168/8111 | 设备 ID `10EC-8168` |
| 无线网卡 | Intel Wi-Fi 6 AX200 | 设备 ID `8086-2723`，ForbiddenItlwm + BTLEAdvFixup |
| 蓝牙 | Intel Wireless Bluetooth | 设备 ID `8087-0029`；AirPods 无声与 HID 问题均已修复（见 KnownIssues） |
| 声卡 | Realtek ALC257 | 设备 ID `10EC-0257`，layout-id = 101 |
| NVMe SSD（出厂） | SK hynix HFS512GD9TNI-L2A0B (PC611) | 由 `PC611Probe.kext` 1.2.9 处理 MSI-X 兼容 |
| NVMe SSD（加装） | WD Blue SN570 500GB | 系统盘 |
| 触摸板 | SYNA2BA6 | I2C HID，VoodooI2C 轮询模式驱动 |
| 键盘 | PS/2 (FUJ7401) | VoodooPS2Controller 驱动 |

## 实测状态（macOS 26.7.4，驱动 3.4.1 + `feat/r7000-vram-mode6`）

| 场景 | 结果 |
|:---|:---|
| 内屏 2560x1440@165 | 正常；亮度可调并跨重启保存（`nvrmacpibl=1` + NBCI ACPI patch） |
| 内屏 HiDPI | 可用：隐藏 WindowServer 模式 + 12 字节 desktop-size override + `nvfbhidpi=1`，FineDisplay CLI 切换，见 [docs/hidpi](./docs/hidpi/README.md) |
| 外接 HKC G28XR 3840x2160@152 | 正常，12bit RGB（HBR2 + DSC 199 bpp，`nvmaxbpc=12`） |
| 热插拔 | 正常 |
| AirDrop | 可用（ForbiddenItlwm AWDL + BTLEAdvFixup） |
| 睡眠 / 唤醒 | 已实装并验证 S3 唤醒方案（SSDT-USBW + USBWakeFixup + acpi-wake-type），见 [docs/Sleep.md](./docs/Sleep.md) |
| 已知问题 | 偶发 kernel panic，疑似 PCIe 设备中断相关，未确认，排查中 |

已知限制：开机后两屏有时回到 60Hz 默认，需要重选一次 165/152；HiDPI 是 2x backing 再缩放（1152x648 ~152fps、1920x1080 ~146、2560x1440 ~135）；Safari 外接 testufo 需关闭「Prefer Page Rendering Updates near 60fps」功能标志；**不要加 `nvfbhotplugpoll`**。

## 驱动来源与致谢

| 项 | 出处 |
|:---|:---|
| NVIDIA 驱动（Turing+，Metal） | [nullmoth/nvidia-macos-driver](https://github.com/nullmoth/nvidia-macos-driver) · 本机分支 [Emilelu/nvidia-macos-driver `feat/r7000-vram-mode6`](https://github.com/Emilelu/nvidia-macos-driver/tree/feat/r7000-vram-mode6) · 上游 PR [#804](https://github.com/nullmoth/nvidia-macos-driver/pull/804) |
| ForbiddenItlwm（AirDrop / AWDL for Intel Wi-Fi） | [retropineaple/ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) |
| BTLEAdvFixup | 随 ForbiddenItlwm 发布（`com.retropineaple.BTLEAdvFixup` 0.9.15） |
| PC611Probe（SK hynix PC611 NVMe MSI-X 修复） | [Emilelu/PC611Probe](https://github.com/Emilelu/PC611Probe) |
| USBWakeFixup | [osy/USBWakeFixup](https://github.com/osy/USBWakeFixup) |
| SimpleHDA（恢复 Tahoe AppleHDA） | [laobamac/SimpleHDA](https://github.com/laobamac/SimpleHDA) |
| IntelBluetoothFirmware 第三方 fork（修复 HID） | [emulatorchen/IntelBluetoothFirmware](https://github.com/emulatorchen/IntelBluetoothFirmware) |
| BlueToolFixup 修复版（AirPods A2DP） | [hexxyan/BlueToolFixup-FixA2DP](https://github.com/hexxyan/BlueToolFixup-FixA2DP) |
| USB 预生成映射思路（win10Q） | <https://www.bilibili.com/video/BV1YK9XBqEbK/> |
| AMDXHCIPreflight（Renoir xHCI 预初始化） | [Emilelu/amdxhci-preflight](https://github.com/Emilelu/amdxhci-preflight) |
| NMTrust | NullMoth 驱动生态（Tahoe 代码签名放行） |

## 后记

从 Chameleon 到 Clover，从 Clover 到 OpenCore。
从 Yosemite 到 Tahoe。

十年前初次接触黑苹果时，笔者尚在小学阶段，折腾的第一台机器是联想 IdeaPad Y460N。该机型不支持 UEFI 引导，只能依靠 Chameleon，或通过模拟 EFI 的方式使用 Clover。彼时若能成功装上一个可用的 Hackintosh，便足以欣喜许久。

日后设备几经更迭，从 Intel 平台到 AMD 平台，始终以笔记本为主，每一台都曾用于黑苹果的尝试与研究。

如今 Apple Silicon 已迭代数代，黑苹果的时代行将落幕。这块拼了十年的拼图，终于在 macOS Tahoe 26 上拼完了最后一块。

**谨以此帖，纪念十年青春，画上完美的终止符。**

感谢一路上所有开源开发者的付出，没有前辈们的无私奉献，黑苹果不会有今天的高度。

黑果将死，但折腾永存。

愿这份 EFI 能帮助到仍在坚守黑苹果的各位。

---

*本 EFI 已涵盖目前所有已知问题的修复；当前仍有一个偶发 kernel panic 在排查中（见 [docs/KnownIssues.md](./docs/KnownIssues.md)）。如遇到新问题，欢迎提交 Issue & Pull Request。*
