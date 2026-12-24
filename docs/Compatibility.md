# 版本兼容性与 Wi-Fi 驱动

> 返回 [主 README](../README.md)

> Language: [English](./Compatibility.en.md) | 中文（本页）

## 各版本差异速查

| macOS | USB 方案 | 蓝牙 | Wi-Fi | 其他 |
|:---|:---|:---|:---|:---|
| Mojave (10.14) ～ Catalina (10.15) | 禁用 XHC0 + `XhciPortLimit`（无 USB 注入 kext；AMDXHCIPreflight 自 Catalina 起加载） | IntelBluetoothInjector | AirportItlwmMojave / Catalina | SecureBootModel = `Default` |
| Big Sur (11.x) ～ Tahoe (26.x) | 预生成 `USBMap.kext` + `XhciPortLimit` + `AMDXHCIPreflight` | ≤ Big Sur：IntelBluetoothInjector；Monterey：IntelBluetoothFirmware + IntelBTPatcher + BlueToolFixup；Ventura 13.7.8 / Sonoma 14.4+ / Sequoia 15.2+ / Tahoe：IntelBluetoothFirmware + BTLEAdvFixup + BlueToolFixup | AirportItlwm / ForbiddenItlwm 按版本自动匹配（见下表） | SecureBootModel = `Disabled` |

> **Catalina 及以下的代价**：低版本 config 仍保留 `SSDT-Disable_XHC0.aml` 禁用其中一个 XHCI 控制器，左侧 USB-A、后侧 Type-C 及内置摄像头不可用。`GenericUSBXHCI.kext` 已移除，xHCI 方案与主分支统一为 `AMDXHCIPreflight`（MinKernel 19.0.0：Catalina 10.15 起加载，Mojave 10.14 不加载）。

## Wi-Fi 驱动矩阵

Wi-Fi 驱动通过 MinKernel / MaxKernel 自动匹配版本：Ventura 13.7.8、Sonoma 14.4+、Sequoia 15.2+ 与 Tahoe 改用 ForbiddenItlwm；**Sonoma 14.0–14.3 与 14.4+ 的驱动互不通用，切勿混用**：

| macOS | Kext | 内核版本 |
|:---|:---|:---|
| Mojave (10.14) | AirportItlwmMojave | 18.x |
| Catalina (10.15) | AirportItlwmCatalina | 19.x |
| Big Sur (11.x) | AirportItlwmBigSur | 20.x |
| Monterey (12.x) | AirportItlwmMonterey | 21.x |
| Ventura（13.x，实验性；仅 13.7.8 验证） | ForbiddenItlwm-Ventura + BTLEAdvFixup-Ventura | 22.x |
| Sonoma 14.0–14.3 | AirportItlwmSonomaUpTo14dot3 | 23.0.0–23.3.99 |
| Sonoma 14.4+ | ForbiddenItlwm-Sonoma + BTLEAdvFixup-Sonoma | 23.4.0–23.99.99 |
| Sequoia 15.2+ | ForbiddenItlwm-Sequoia + BTLEAdvFixup-Sequoia | 24.2.0–24.99.99 |
| Tahoe (26.x) | ForbiddenItlwm-Tahoe + BTLEAdvFixup-Tahoe | 25.0.0–25.99.99 |

> **Ventura / Sonoma 14.4+ / Sequoia / Tahoe 构建来源**：改用 [retropineaple/ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) 的 `ForbiddenItlwm` 0.8.0-alpha.2（AWDL / AirDrop）与配套 `BTLEAdvFixup` 0.9.15（蓝牙 LE 广播，需 `-btleadv`）。Ventura 构建为实验性（仅 13.7.8）；Sonoma 构建为测试构建（14.8.x），要求 Darwin 23.4.0+（14.4+）；Sequoia 构建要求 Darwin 24.2.0+（15.2+）；Tahoe 构建要求 Darwin 25.x。每个系统必须使用对应构建。

> **Sonoma 14.0–14.3 说明**：上游 ForbiddenItlwm-Sonoma 的 `startDriver` 检查 `version_major != 23 || version_minor < 4` 时直接不启动（“this kext is for macOS Sonoma 14.4 or later”），只支持 14.4+，因此 14.0–14.3 继续使用 AirportItlwmSonomaUpTo14dot3。
>
> **IntelBTPatcher 与 BTLEAdvFixup 的冲突**：两者 hook 同一函数，同时加载会触发 Lilu panic，因此用 MinKernel / MaxKernel 错开：`IntelBTPatcher.kext` 限制为 `MaxKernel` 21.99.99（≤ Monterey）；`BTLEAdvFixup-Ventura` 为 22.0.0–22.99.99，`BTLEAdvFixup-Sonoma` 为 23.4.0–23.99.99，`BTLEAdvFixup-Sequoia` 为 24.2.0–24.99.99，`BTLEAdvFixup-Tahoe` 为 25.0.0–25.99.99。Sonoma 14.0–14.3（23.0.0–23.3.99）与 Sequoia 15.0–15.1（24.0.0–24.1.99）不加载 `IntelBTPatcher`，也不加载 `BTLEAdvFixup`。

## Tahoe 音频

Tahoe 移除了 AppleHDA.kext。本 EFI 集成 [laobamac/SimpleHDA](https://github.com/laobamac/SimpleHDA) 的 `SimpleHDA.kext`（Lilu 插件，MinKernel 25.0.0）恢复 AppleHDA，AppleALC 继续负责编解码（`alcid=101`）。
