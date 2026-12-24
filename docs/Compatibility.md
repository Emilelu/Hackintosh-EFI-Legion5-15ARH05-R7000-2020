# 版本兼容性与 Wi-Fi / AirDrop

> 返回 [主 README](../README.md)

> Language: [English](./Compatibility.en.md) | 中文（本页）

## 支持范围

本分支（`main`）**只支持 macOS 15 Sequoia 与 macOS 26 Tahoe**，且必须使用 **NVIDIA 独显直连**（GTX 1650 / GTX 1650Ti / RTX 2060，BIOS 关闭 Switchable Graphics）。4600H 与 R7000P 2020 的差异见 [Models.md](./Models.md)；macOS 10.15–14 与旧核显（NootedRed）方案请使用已归档的 [`legacy-igpu`](https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/tree/legacy-igpu) 分支。

## 各版本差异速查

| 项目 | Sequoia (15.x) | Tahoe (26.x) |
|:---|:---|:---|
| Wi-Fi / AirDrop | `ForbiddenItlwm-Sequoia` 0.8.0-alpha.2（MinKernel 24.2.0–24.99.99） | `ForbiddenItlwm-Tahoe` 0.8.0-alpha.2（MinKernel 25.0.0–25.99.99） |
| 蓝牙 LE 广播 / IRK | `BTLEAdvFixup-Sequoia` 0.9.15 | `BTLEAdvFixup-Tahoe` 0.9.15 |
| 音频 | 原生 AppleHDA + `AppleALC` 1.9.8 | `SimpleHDA` 1.0.4（MinKernel 25）恢复 AppleHDA + `AppleALC` |
| 代码签名 / AMFI | `AMFIPass` 1.4.1（MinKernel 24.0.0） | `AMFIPass` + `NMTrust` 1.0.0（MinKernel 25.0.0，仅放行驱动文件） |
| NVMe（出厂 PC611） | `PC611Probe` 1.2.9（MinKernel 21.0.0） | `PC611Probe` 1.2.9（Tahoe MSI-X 延后到 CreateDeviceInterrupt 路径） |
| 其余 kext | 相同（USBMap、AMDXHCIPreflight、VoodooI2C、NVMeFix 等） | 相同 |

> 本分支已移除 Ventura / Sonoma 版本的 ForbiddenItlwm、BTLEAdvFixup 以及仅用于 Big Sur 的 `PC611ProbeLegacy`；在 macOS 15 / 26 上不会加载旧版本 kext。

## Wi-Fi / AirDrop

- **ForbiddenItlwm 0.8.0-alpha.2**（[retropineaple/ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm)）：在 AirportItlwm 基础上加入 AWDL，使 Intel AX200 支持 **AirDrop**（实测可用），普通 Wi-Fi 可同时保持连接。
- **BTLEAdvFixup 0.9.15**：与 ForbiddenItlwm 配套的蓝牙 LE 广播 / IRK 修复（AirDrop 发现、Instant Hotspot 等）。
- 当前 boot-args（config 已带）：
  - `-btleadv -btleadvnodupfilter -btleadvlocalkeys -btleadvirklist`
  - `-itlawdlamsdurx -itlawdlamsdutx -itlwmwpa3`
  - `-itlawdlnocoexmulti -itlawdlnollw -itlawdlnortgshare -itlawdlnosearch6 itlawdlsched=0`（AWDL 与普通 Wi-Fi 共存调优：普通 Wi-Fi 保持信道 149，AirDrop 保持可用）
  - `itlwm_he=1`（AX200 Wi-Fi 6 HE 模式）
- **升级 macOS 前**：按上游 README 警告，先在不带 `-btleadv` 及其它 `-btleadv*` 参数的情况下启动一次，否则增量更新可能失败。
- 每个 macOS 版本使用对应构建的 kext，切勿混用；更新 Wi-Fi / 蓝牙 kext 时请从上游 release 按版本取用。

## Tahoe 音频

Tahoe 移除了 AppleHDA.kext。本 EFI 集成 [laobamac/SimpleHDA](https://github.com/laobamac/SimpleHDA) 的 `SimpleHDA.kext` 1.0.4（MinKernel 25.0.0）恢复 AppleHDA，`AppleALC` 1.9.8 继续负责编解码（`alcid=101`）。

## 其他

- `csr-active-config = 0x77`（Data `77000000`）：当前实测配置，会降低 SIP 保护；详见 [README](../README.md)。
- 详见 [KnownIssues.md](./KnownIssues.md)、[Kexts.md](./Kexts.md)、[NVIDIA-GTX1650-4K152.md](./NVIDIA-GTX1650-4K152.md)。
