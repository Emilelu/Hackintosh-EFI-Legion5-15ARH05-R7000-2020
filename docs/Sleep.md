# 睡眠与唤醒：已验证方案与调查记录

> 返回 [主 README](../README.md)

> Language: [English](./Sleep.en.md) | 中文（本页）

**状态：最终方案已内置于 `config.plist`，并于 2026-12-21 在真机验证（macOS 26.7.4 + `feat/r7000-vram-mode6`）。**

## 最终方案（已实装）

结论：不需要 `SSDT-GPRW` / `GPRW→XPRW`，也不牺牲键鼠唤醒；生效的是纯 S3 + `acpi-wake-type` + `SSDT-USBW` + `USBWakeFixup.kext`：

- **`pmset` 纯 S3**（系统设置，不在 EFI 中；需自行执行一次）：
  `sudo pmset -a hibernatemode 0 standby 0 powernap 0 womp 0 proximitywake 0 tcpkeepalive 0 autopoweroff 0`
- **键盘唤醒后屏幕不亮 / 需按第二次**：给 XHC0/XHC1 加 `acpi-wake-type`（Data `01000000`），并加 `SSDT-USBW.aml`（`_PRW` 指向 `\_SB.PCI0.GP17.XHC1._PRW`）与 `USBWakeFixup.kext`。
  - `DeviceProperties → Add`（config 已带）：
    - `PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x3)` → `acpi-wake-type = 01 00 00 00`
    - `PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x4)` → `acpi-wake-type = 01 00 00 00`
  - `ACPI → Add`：`SSDT-USBW.aml`（Enabled）
  - `Kernel → Add`：`USBWakeFixup.kext`（Enabled）
  - 原理：XHCI 没有 `acpi-wake-type` 时，macOS 把 USB 唤醒当作 DarkWake（屏幕不亮）；声明为 User wake（或由 PNP0D10 假设备接管）后变为 FullWake。
- `SSDT-GPRW.aml` 与 `GPRW→XPRW` 补丁保持禁用（它们会屏蔽共享 GPE 0x19，副作用是键鼠不能唤醒）。
- `USBMap.kext` 保持现状：摄像头（XHC0 HS03）、蓝牙（XHC1 HS03）、ITE Device(8910)（XHC1 HS04）、GenesysLogic Hub 均为 `UsbConnector=255`（内建）。
- **实测**：23:37:24 `Entering Sleep state due to 'Software Sleep'` → 23:38:41 `Wake from Normal Sleep [CDNVA] : due to USBW/User`（77 秒，期间无 `DarkWake`）；内建键盘按一次屏幕即亮；`nvrm-pm = running`。
- **注意**：Redmi K60 插在电脑 USB 上时约 10 秒会把系统唤醒（同样报 `USBW/User`），拔掉后稳定；Generic Billboard Device（Fresco Logic，XHC0 HS01）挂着不影响。

## 背景：DSDT/SSDT 复核与社区调研

- 12-20 的 DSDT/SSDT dump 复核（`docs/sleep/check_dsdt_sleep.py DSDT0000.bin` 可复算计数）：`_PTS` 偏移 0xD6E、`_WAK` 0xFA3、`GPRW` 0x1B4（13 次 = 1 定义 + 12 调用）；`XPRW`/`ZPTS`/`ZWAK` 均为 0；`_S3` 已存在（`If (DAS3 == One)`，不要注入）；`\_SB.PCI0.GP17.XHC0` / `XHC1` 无 `_STA`；`GPRW(0x19,3)` 在 GP17/XHC0/XHC1；`_WAK` 内没有 `Notify(LID0,0x80)`；LID0 = `\_SB.PCI0.LPC0.EC0.LID0`。
- 12-20 调查时没有任何睡眠表在跑；最终方案是随后按症状表选出的结果，候选表源文件保存在 `docs/sleep/candidates/`（仅作资料，当前 config 未启用）。
- 同类 AMD 笔记本公开方案按症状分四档（**一次只上一个，不叠加**）：

| 症状 | 候选 | 动作 |
|---|---|---|
| 能睡能醒，**唤醒后内屏黑**（系统还活着） | **A** | `SSDT-PTSWAK.aml` 374 B v2 + `SSDT-EXT3`（`docs/sleep/candidates/`）；`_PTS→ZPTS`、`_WAK→ZWAK` 两条 DSDT rename |
| 睡下 **1–3 秒自己醒** / 每分钟 DarkWake | **B** | `SSDT-GPRW.aml` 88 B + `GPRW→XPRW`（本分支 config 已带，默认禁用） |
| 以上都无效、**仍秒醒**，能接受键鼠不能唤醒 | **C** | `docs/sleep/candidates/SSDT-SLEEP-USBFIX.aml`（227 B，Darwin 下 XHC0/XHC1 `_STA=0`；只能电源键/开盖） |
| 醒来**整机冻结** / 时间跳变 | **D（只备案，不先做）** | 社区 hoaug 的 CpuTscSync 说法 vs 本机已锁 ForgedInvariant；不做 |

**不要做**：`_S3` 注入（已有）；`PEGP _ON/_OFF`（本机内屏在 NVIDIA 上，dGPU-only 下调用会黑屏）；`SSDT-AWAC`/`RTC0`/`SBUS`；`HibernationFixup` 等；`-nvrmnopm`。

## NVIDIA 驱动侧

[nullmoth/nvidia-macos-driver — docs/SLEEP-WAKE.md](https://github.com/nullmoth/nvidia-macos-driver/blob/main/docs/SLEEP-WAKE.md)：系统睡眠支持从 2.0.3 起。判据：`nvrm-pm` 应 `running` → `suspended` → `running`，`lost (resume failed)` = GPU 侧 resume 失败；`debug.nvaccel_vm_sticky` 默认 1 必须保；不要 `-nvrmnopm`。

## 诊断与复现

- 只读诊断脚本：`docs/sleep/sleep-diag.command`（`pmset -g log` 的 Sleep/Wake/DarkWake、`nvrm-pm`、`debug.nvaccel_vm_sticky`、`SLPM` 探针、kext 版本）。
- DSDT 复核：`docs/sleep/check_dsdt_sleep.py DSDT0000.bin` 输出计数；用 iasl 20250404 反编译 `DSDT0000.dsl` 可看行号（`iasl -e SSDT*.bin -d DSDT0000.bin`）。
- 如遇到新症状，按上表只选对应候选验证一次，并保留日志；不要与当前已启用的最终方案叠加。
