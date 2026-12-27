# 已知问题与修复

> 返回 [主 README](../README.md)

> Language: [English](./KnownIssues.en.md) | 中文（本页）

## 未解决

### 1. 偶发 Kernel Panic（排查中；疑似 PCIe 设备中断相关，未确认）

- **现象**：日常使用中偶发 kernel panic，目前没有稳定复现步骤。
- **当前怀疑**：与 PCIe 设备中断相关，但**尚未确认**，仍在长期排查中。相关线索：`PC611Probe` 1.2.9 在 Tahoe 上把 MSI-X 配置推迟到 `IONVMeController::CreateDeviceInterrupt` 路径，以避开共享 `IOPCIMessagedInterruptController` 与其他 PCI 设备解析中断时的竞争；这是排查方向之一，是否与 panic 直接相关仍需验证。
- **排查辅助**：config 已保留 `-v debug=0x100 keepsyms=1`；遇到 panic 请保留 `/Library/Logs/DiagnosticReports/` 下的 panic 报告（或重启后的 panic 日志）；可用 `nvram -p | grep PC611Probe` 查看 PC611Probe 诊断状态。
- **无法开机时**：引导菜单中的 `1401: Start once without NVIDIA driver`（单次不加载 NVIDIA 驱动启动）或 `1401: Remove NVIDIA driver`（移除驱动）可帮助恢复系统；详见 [README](../README.md) 的「驱动要求」。

> 如果你遇到 panic，欢迎带上 panic 报告与触发场景提交 Issue；目前不宣称任何“已修复”结论。

### 2. 关闭 SIP 后无法更新系统（与 NVIDIA 驱动互斥，暂无解）

- **现象**：为加载 NVIDIA 驱动，当前 `csr-active-config = 0x77`（关闭 / 放宽 SIP）。在该状态下 macOS 系统更新无法完成。
- **要更新系统**：必须先把 SIP 恢复开启（把 `csr-active-config` 改回开启 SIP 的配置，并确保更新时不加载 NVIDIA 驱动）；但**恢复 SIP 后 NVIDIA 显卡驱动会失效**（驱动无法加载）。
- **更新完成后**：需要再改回关闭 SIP 的配置（`77000000`）并重新启用 NVIDIA 驱动，显卡功能才会恢复。
- 也就是说目前「系统更新」与「NVIDIA 驱动可用」不能同时满足；这是驱动依赖关闭 SIP 带来的已知限制，待上游驱动改进。

## 已修复 / 历史问题

### 3. macOS Tahoe 26.4+ 启动 Kernel Panic（已修复）

正常关机或重启后首次引导大概率触发 Kernel Panic，需强制重启一次。根因：Darwin 25.4.0 中内核线程 TSC 检查指令的偏移量由 0x488 移至 0x490，旧版 AMD 内核补丁的匹配掩码无法命中，补丁未生效。更新 AMD 内核补丁后彻底解决。
> 详情：[AMD_Vanilla PR #215](https://github.com/AMD-OSX/AMD_Vanilla/pull/215)

### 4. Intel 蓝牙连接 AirPods 无声（已修复）

macOS 的 `bluetoothd` 在建立 A2DP 通道时会读取蓝牙硬件时钟（HCI Read Clock），Intel 网卡无法支持或响应缓慢，超时后系统直接切断音频通道，表现为“已连接但无声音”。本 EFI 已集成修复版 `BlueToolFixup.kext` (v2.7.3) 并添加 `-btlfxa2dpcheck` 启动参数。
> 已在 Tahoe 26.4.1 + AX200 + AirPods Pro 2 上验证。详情：[远景论坛帖子](https://bbs.pcbeta.com/viewthread-2068319-1-1.html)、[BlueToolFixup-FixA2DP](https://github.com/hexxyan/BlueToolFixup-FixA2DP)
>
> ⚠️ 本 EFI 内置的 BlueToolFixup 为**修改版**，请勿替换为官方版本，详见 [Kexts.md](./Kexts.md#不能跟随官方更新的-kext)。

### 5. Intel 蓝牙 HID 设备无法连接（已解决）

蓝牙 HID 设备（鼠标、键盘等）配对后无法连接。随 Intel 蓝牙驱动整体换用 [emulatorchen/IntelBluetoothFirmware](https://github.com/emulatorchen/IntelBluetoothFirmware) 第三方 fork 的 2.5.2 解决，配合修复版 BlueToolFixup 2.7.3 与 `-btlfxa2dpcheck`。
> 本分支的蓝牙 LE 广播 / IRK 由 `BTLEAdvFixup` 0.9.15 处理；`IntelBTPatcher.kext` 与 BTLEAdvFixup hook 同一函数，**已移除**（不得再启用）。
>
> ⚠️ IntelBluetoothFirmware 为**第三方 fork**，请勿替换为官方版本，详见 [Kexts.md](./Kexts.md#不能跟随官方更新的-kext)。

### 6. 引导加载偶发卡住（旧方案历史问题）

旧核显方案全版本偶发：系统加载过程中偶尔卡住，可先按键盘任意键恢复引导，无效则强制重启。旧分支普遍怀疑与 AMD 双 XHCI 控制器的不稳定有关，已改用预生成 USB 映射（`USBMap.kext`）。本分支进一步启用 `AMDXHCIPreflight` 3.1.1（Renoir xHCI 预初始化）；如仍遇到，按上述方式恢复并保留日志。

### 7. macOS Tahoe 系统卡顿（Spotlight 索引）

Tahoe 上 Finder、右键菜单、打开应用卡顿的常见主因是 Spotlight 索引进程（`mds`）。缓解方法：

- 临时：`sudo mdutil -a -i off`，并在「聚焦」设置中将 `/Applications` 加入隐私排除。
- 永久（需在 Recovery 中关闭 SIP）：
  ```bash
  sudo launchctl unload -w /System/Library/LaunchDaemons/com.apple.metadata.mds.plist
  sudo rm -rf /.Spotlight-V100
  ```
- 代价：失去系统级搜索，可改用 Raycast 等第三方工具。
> 详情：[远景论坛帖子](https://bbs.pcbeta.com/viewthread-2073020-1-1.html)

## NVIDIA 驱动已知限制

- **重启后刷新率**：两屏有时回到 60Hz（`0x10000`），需在「显示器」设置里重新选择 165 / 152。
- **内屏 HiDPI**：是 2x backing 再缩放，性能低于原生 1x；实测 1152×648 ~152 fps、1920×1080 ~146 fps、2560×1440 ~135 fps。详见 [docs/hidpi](./hidpi/README.md)。
- **Safari 外接屏高刷**：需关闭 Safari 的「Prefer Page Rendering Updates near 60fps」功能标志，testufo 才能到 152；另外 WebKit 的 GPU 进程沙盒可能阻止加载 `/Library/GPUBundles/NVMTLDriver.bundle`（Safari 的 WebGL / GPU 合成可能受限，属 WebKit 侧问题）。
- **Chrome / Chromium**：2D canvas 走软件渲染（`chrome://gpu` 显示 Canvas: Software only），4K 全屏约 60fps；**Firefox** 使用 NVK / WebRender，可达 152fps，但刷新率跟随主显示器（Mozilla bug 1759232，per-monitor 设置暂无效）。
- **不要添加 `nvfbhotplugpoll`**：会导致 WindowServer 每 2 秒重设模式，内屏黑屏。
- **睡眠 / 唤醒**：已验证 S3 方案（`SSDT-USBW.aml` + `USBWakeFixup.kext` + `acpi-wake-type`），见 [Sleep.md](./Sleep.md)。插着 Redmi K60 时约 10 秒会被 USB 唤醒（拔掉后稳定）。
- **驱动与 EFI 分离**：NVIDIA kext 装在 `/Library/Extensions`，升级驱动后需重建 AuxKC 并重启；`nvrmfb_vram_sysmem=6` 由 macOS 侧 LaunchDaemon `com.emilelu.nvaccel-wait.plist` 设置（不在本仓库内）。
- **偶发：开机后外屏（有时内屏）只剩光标**：WindowServer 重配显示管线时，NVRMFB 的 BAR1 预算看似仍有空间，但 RM 的 BAR1 映射表返回 `NV_ERR_NO_MEMORY`（`dmaAllocMapping_GM107: can't alloc VA space for mapping`）；旧驱动只在预算超限时才走 mode 6 GPU-VA 分配，导致 `mapMemory(KERNEL)` 被拒、`Fallback GPU Display Pipe transaction submission failed`，屏幕只剩硬件光标。驱动分支 `feat/r7000-vram-mode6` commit [`ab97d4c`](https://github.com/Emilelu/nvidia-macos-driver/commit/ab97d4c769101ede1375179ae7fb40109ba7369c) 已修复（常规分配/映射失败路径也会回退 mode 6 GPU-VA）。重启可临时恢复；安装该提交构建的 NVRMFB 后不再出现。
- **偶发：长时间运行后画面卡死、`NVKMS-rm: ALLOC class 0x40 ... status 0x51` 大量刷屏**：NVRMFB 的 mode 6 GPU-VA 分配在释放时按 `r->phys` 识别，但 NVAccel 的释放请求不携带 `phys`，GPU-VA 映射和 `gMode6Bytes` 永不回收（4 GB 卡上约 1.5 小时涨到 7.1 GB），RM 资源耗尽后 NVDEC 会话创建失败（`nvdecvt: startSession: NVDEC session failed`）、Mirrorcord 画面卡死。驱动分支 `feat/r7000-vram-mode6` commit [`e210241b`](https://github.com/Emilelu/nvidia-macos-driver/commit/e210241bdffbfe9fd7a620bcfc5ad6cbcca3b221) 已修复（按 allocation cookie 查 VA 记录、用 map 返回的 RM memory handle 先 unmap 再释放 VA、按记录大小递减计数，并注册 `nvrmfb_vram_mode6_count/_fail/_va`）。安装该提交构建的 NVRMFB 并重启后，Mirrorcord + `NVMTL_NVENCVT=Mirrorcord` 连续 12 分钟 60fps，`debug.nvrmfb_vram_mode6` 稳定在 606 MB，无 `ALLOC class 0x40` 失败。
- **双系统：从 macOS 重启进 Windows 后 AX200 报 Code 10、Windows 启动转圈很久**：macOS（ForbiddenItlwm）热重启后网卡停在低功耗/未复位状态，Windows 快速启动再从休眠文件恢复旧设备状态，PnP 初始化失败（Code 10）；开机转圈是 Windows 在反复超时重试。根治要让切换时两边都不把网卡留在低功耗状态，Windows 侧：① 管理员 cmd 执行 `powercfg /h off` 关闭快速启动/休眠（`powercfg /a` 里不应再有「休眠」）；② 控制面板 → 电源选项 → 更改高级电源设置 → PCI Express → 链接状态电源管理 → 关闭（电池/接通电源都设）；③ 设备管理器 → Intel Wi‑Fi 6 AX200 → 属性 → 电源管理：取消「允许计算机关闭此设备以节约电源」；高级 → MIMO Power Save Mode 设为 No SMPS（若有）；④ 更新 Intel 官方最新 AX200 驱动；BIOS 的 Fast Boot 设为 Disabled/Thorough。切换系统用「关机」（Shift + 开始菜单「关机」）再开机，别用「重启」。已卡在 Code 10：设备管理器卸载 AX200（不勾「删除驱动程序软件」）→ 操作 → 扫描检测硬件改动；仍不行就拔电长按电源 60 秒放电再开。彻底换 macOS 原生 Broadcom 网卡（如 BCM94360NG）可绕开 macOS 侧驱动，但不保证 Windows 侧不复发。参考：[AX201/Linux 双系统 Code 10 分析](https://syed-anwar-uddin.github.io/posts/intel-ax201-code-10-dual-boot/)、[itlwm #329](https://github.com/OpenIntelWireless/itlwm/issues/329)。
