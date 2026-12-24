# Kext 一览与维护须知

> 返回 [主 README](../README.md)

> Language: [English](./Kexts.en.md) | 中文（本页）

## 已集成 Kext（macOS 15 / 26，dGPU-only 主分支）

| 类别 | Kext | 版本 | 用途 / 适用版本 |
|:---|:---|:---|:---|
| 基础 | `Lilu` | 1.7.3 | 补丁引擎，所有插件的前置依赖 |
| | `VirtualSMC` | 1.3.8 | SMC 模拟（含 `SMCBatteryManager` 1.3.8 电池、`SMCLightSensor` 1.3.8 光线传感器） |
| | `SMCProcessorAMD` | 1.0.1 | AMD CPU 传感器 |
| | `ForgedInvariant` | 1.5.0 | TSC 不变量修复 |
| | `AppleMCEReporterDisabler` | 1.2 | 禁用 MCE 报告，避免 AMD 平台 Kernel Panic |
| | `RestrictEvents` | 1.1.6 | CPU 名称显示等修复（配合 `revpatch=sbvmm,cpuname`） |
| 显示 | `AMDXHCIPreflight` | 3.1.1 | [Emilelu/amdxhci-preflight](https://github.com/Emilelu/amdxhci-preflight) 自研 Renoir（1022:1639）xHCI 预初始化，交给 Apple 驱动；调试参数 `-amdxhci_*` |
| | `BrightnessKeys` | 1.0.3 | 亮度快捷键 |
| 音频 | `AppleALC` | 1.9.8 | 声卡编解码（`alcid=101`） |
| | `SimpleHDA` | 1.0.4 | 恢复 Tahoe 移除的 AppleHDA（MinKernel 25.0.0） |
| 有线网 | `RealtekRTL8111` | 3.0.4 | Realtek 网卡驱动 |
| 无线 | `ForbiddenItlwm`（Sequoia / Tahoe） | 0.8.0-alpha.2 | Intel AX200 Wi-Fi + AWDL / AirDrop（基于 AirportItlwm，retropineaple） |
| | `BTLEAdvFixup`（Sequoia / Tahoe） | 0.9.15 | 蓝牙 LE 广播 / IRK 修复（ForbiddenItlwm 配套，`-btleadv*` 参数） |
| 蓝牙 | `IntelBluetoothFirmware` | 2.5.2 | Intel 蓝牙固件（**emulatorchen fork**，勿用官方版） |
| | `BlueToolFixup`（修复版） | 2.7.3 | 含 AirPods A2DP 无声修复 ⚠️ 勿更新，见下文 |
| | `IntelBTPatcher` | — | **已移除**：与 BTLEAdvFixup hook 同一函数，必须保持禁用 |
| USB | `USBMap` | 1.1 | 本机预生成 USB 映射 |
| | `USBWakeFixup` | 1.0 | 配合 `SSDT-USBW.aml` 与 `acpi-wake-type`，USB 唤醒后点亮屏幕 |
| | `GenericUSBXHCI` | — | **已移除**（旧核显分支使用；本分支由 AMDXHCIPreflight 接管 xHCI） |
| 存储 | `NVMeFix` | 1.1.3 | NVMe 电源管理（APST）修复，见下文 |
| | `PC611Probe` | 1.2.9 | SK hynix PC611（1C5C:1639）NVMe MSI-X 兼容修复，见下文 |
| | `CtlnaAHCIPort` | 341.0.2 | AMD AHCI SATA 支持 |
| 输入 | `VoodooPS2Controller` | 2.3.7 | PS/2 键盘（仅 Keyboard 插件启用；Mouse / Trackpad / VoodooInput 插件禁用） |
| | `VoodooI2C` + `VoodooI2CHID` | 2.9.1 / 1.0 | I2C 触摸板（含 VoodooGPIO / VoodooInput / VoodooI2CServices 插件） |
| 其他 | `YogaSMC` | 1.5.3 | 联想 Fn 功能键 |
| | `ECEnabler` | 1.0.6 | 读取 EC 全量字段，修复电池状态 |
| | `AMFIPass` | 1.4.1 | AMFI 放宽（MinKernel 24.0.0，配合 `-amfipassbeta`） |
| | `NMTrust` | 1.0.0 | NullMoth：Tahoe（MinKernel 25.0.0）保持代码签名开启，仅放行 NVIDIA 驱动文件 |

> 本分支已清理不再使用的旧方案 kext：`NootedRed`、`GenericUSBXHCI`、`Innie`、`IntelBTPatcher`、`NMVegaAPU`、`PC611ProbeLegacy`（仅 Big Sur）以及 `ForbiddenItlwm` / `BTLEAdvFixup` 的 Ventura / Sonoma 构建。旧核显方案与对应 kext 见 `legacy-igpu` 分支。

## 不能跟随官方更新的 Kext

以下 kext 为修改版、第三方 fork 或本机定制产物，**更新后会失去修复 / 映射，直接导致功能异常**：

| Kext | 原因 |
|:---|:---|
| `BlueToolFixup.kext` 2.7.3 | 来自 [BlueToolFixup-FixA2DP](https://github.com/hexxyan/BlueToolFixup-FixA2DP) 的修复版，含 A2DP 时钟读取补丁；官方版无此修复，替换后 AirPods 会再度无声（配套 `-btlfxa2dpcheck` 也会失效） |
| `IntelBluetoothFirmware.kext` 2.5.2 | 来自 [emulatorchen/IntelBluetoothFirmware](https://github.com/emulatorchen/IntelBluetoothFirmware) 第三方 fork，修复 HID 设备无法连接；更新只跟该 fork |
| `ForbiddenItlwm-*.kext` / `BTLEAdvFixup-*.kext` 0.8.0-alpha.2 / 0.9.15 | [retropineaple/ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) 按 macOS 版本分别构建的 AWDL / AirDrop 版本；每个系统必须用对应构建，更新请整套换 |
| `PC611Probe.kext` 1.2.9 | [Emilelu/PC611Probe](https://github.com/Emilelu/PC611Probe) 本机自研构建 |
| `AMDXHCIPreflight.kext` 3.1.1 | [Emilelu/amdxhci-preflight](https://github.com/Emilelu/amdxhci-preflight) 本机自研 xHCI 预初始化 kext |
| `NMTrust.kext` 1.0.0 | NullMoth 驱动生态配套（Tahoe 代码签名放行名单），随驱动版本配套更新 |
| `USBWakeFixup.kext` 1.0 | [osy/USBWakeFixup](https://github.com/osy/USBWakeFixup)，与 `SSDT-USBW.aml` 配套 |
| `USBMap.kext` 1.1 | 由 USBToolBox 导出的**本机预生成映射**，不是上游发布物 |
| `CtlnaAHCIPort` / `AppleMCEReporterDisabler` | 无官方 release 渠道的社区维护版，维持现状 |

## 可更新 Kext

其余 kext（Lilu、VirtualSMC 家族、AppleALC、SimpleHDA、AMFIPass、RealtekRTL8111、NVMeFix、VoodooI2C、VoodooPS2Controller、YogaSMC、ECEnabler、BrightnessKeys、ForgedInvariant、SMCProcessorAMD、RestrictEvents 等）可跟随上游 release 更新；更新后请检查 `config.plist` 中的 `BundlePath` 与版本注释是否一致。当前仓库内置版本见上表（2026-12-23 核对）。

## PC611Probe（出厂 PC611 的 MSI-X 修复）

[PC611Probe](https://github.com/Emilelu/PC611Probe)（v1.2.9）针对 SK hynix PC611（`1C5C:1639`，HFS512GD9TNI-L2A0B）在 macOS 上的 MSI-X 中断兼容问题：`IONVMeFamily` 之前先把设备中断配置成 MSI-X，避免 `IOPCIFamily` 提前把中断解析成 legacy / MSI 导致 Identify 超时；失败时清除 `interruptVectorsResolved` 重试，并提供 Lilu 运行时路由作为后备。

- **macOS 15 / 26 使用 `PC611Probe.kext`**（MinKernel 21+，含 Tahoe 25 的延后路径：早期 probe 只移除 built-in，MSI-X 配置推迟到 `IONVMeController::CreateDeviceInterrupt` 路径，避免与共享 `IOPCIMessagedInterruptController` 竞争）。
- 诊断：NVRAM 变量 `PC611ProbeState` / `PC611ProbePrev`（`nvram -p | grep PC611Probe`）；启动参数 `-pc611poff` 关闭、`-pc611pdbg` 打开调试日志；需要 Lilu 先加载。
- 本分支已移除仅用于 Big Sur 的 `PC611ProbeLegacy.kext`。
- 出厂 PC611 无论在哪个硬盘位都由 PC611Probe 处理；更换为 WD、Samsung 等兼容硬盘时无需额外处理。

## NVMeFix 是否需要？

**建议保留**。系统盘 WD SN570 为非 Apple NVMe，NVMeFix 提供其电源管理（APST）修复，可降低睡眠唤醒时 NVMe 掉盘 / panic 的概率；与 PC611Probe 互不冲突，开销可忽略。
