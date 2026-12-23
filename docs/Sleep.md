# 睡眠与唤醒：社区方案调查与本机 DSDT 复核

> 返回 [主 README](../README.md)

> Language: [English](./Sleep.en.md) | 中文（本页）

**状态：已实装并在真机验证（2026-12-21 晚）。** 本页保留 12-20 的 DSDT/SSDT dump 复核与同类 AMD 笔记本的社区调研作为背景；当前生效的最终方案见下方「最终方案」。

## 最终方案（2026-12-21 实机验证）

结论：不需要 `SSDT-GPRW` / `GPRW→XPRW`，也不牺牲键鼠唤醒；最终生效的是纯 S3 + `acpi-wake-type` + `SSDT-USBW` + `USBWakeFixup.kext`：

- `pmset` 纯 S3：`hibernatemode=0 standby=0 powernap=0 womp=0 proximitywake=0 tcpkeepalive=0`（同时下发 `autopoweroff=0`）。
- 键盘唤醒后屏幕不亮 / 需按第二次：给 XHC0/XHC1 加 `acpi-wake-type`（Data `01000000`），并加 `SSDT-USBW.aml`（`_PRW` 指向 `\_SB.PCI0.GP17.XHC1._PRW`）与 `USBWakeFixup.kext`。
  - `DeviceProperties → Add`：
    - `PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x3)` → `acpi-wake-type = 01 00 00 00`
    - `PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x4)` → `acpi-wake-type = 01 00 00 00`
  - `ACPI → Add`：`SSDT-USBW.aml`（Enabled）
  - `Kernel → Add`：`USBWakeFixup.kext`（Enabled）
  - 原理：XHCI 没有 `acpi-wake-type` 时，macOS 把 USB 唤醒当作 DarkWake（屏幕不亮）；声明为 User wake（或由 PNP0D10 假设备接管）后变为 FullWake。
- `SSDT-GPRW.aml` 与 `GPRW→XPRW` 补丁保持禁用（它们会屏蔽共享 GPE 0x19，副作用是键鼠不能唤醒）。
- `USBMap.kext` 保持现状：摄像头（XHC0 HS03）、蓝牙（XHC1 HS03）、ITE Device(8910)（XHC1 HS04）、GenesysLogic Hub 均为 `UsbConnector=255`（内建）。
- 实测：23:37:24 `Entering Sleep state due to 'Software Sleep'` → 23:38:41 `Wake from Normal Sleep [CDNVA] : due to USBW/User`（77 秒，期间无 `DarkWake`）；内建键盘按一次屏幕即亮；`nvrm-pm = running`。
- 注意：Redmi K60 插在电脑 USB 上时约 10 秒会把系统唤醒（同样报 `USBW/User`），拔掉后稳定；Generic Billboard Device（Fresco Logic，XHC0 HS01）挂着不影响。

## 摘要

- 12-20 的 DSDT/SSDT dump（西数 SN570 的 OPENCORE 分区，`E:\`）与 11-18 的 22 条静态证据对上：`_PTS` 0xD6E、`_WAK` 0xFA3、`GPRW` 0x1B4 的字节与唯一性逐条 `count==1`。
- 当前没有任何睡眠表在跑：20 张 SSDT 的 dump 里没有 `SSDT-PTSWAK` / `SSDT-EXT3` / `SSDT-GPRW` / `SSDT-SLEEP`，`ACPI.Add` 里也没有它们。**睡眠线仍是 0 改动。**
- 同类 AMD 笔记本的公开方案按症状分四档：**A** 唤醒后内屏黑；**B** 1–3 秒秒醒；**C** 顽固秒醒；**D** 唤醒冻结。先只读诊断，再按症状只上一个，不叠加。
- **D（CpuTscSync）只记录，不列入**：与本机已锁定的 ForgedInvariant 冲突。

## 1. 12-20 DSDT/SSDT dump

来源：西数 SN570（WD Blue SN570 500GB）的 OPENCORE 分区，盘符 `E:\`；2026-12-20 19:52–19:56 由 `E:\startup.nsh` 的 `acpiview -s DSDT -d` / `acpiview -s SSDT -d` 导出；`E:\list.txt` 是 `acpiview -l` 的 39 张表清单。原始文件：`E:\DSDT0000.bin`、`E:\SSDT0000.bin`–`SSDT0020.bin`。

| 文件 | 大小 | 说明 |
|---|---:|---|
| `DSDT0000.bin` | 64,170 B | `LENOVO` / `CB-01` / rev 1；SHA-256 `c9a78a5dc1a521dbc8bf0f636e0b07d785d181b52a37ee8b71a79e008238a931` |
| `SSDT0000.bin`–`SSDT0013.bin` | 14 张 | 固件 SSDT，全是 `LENOVO` / `CB-01`；没有 `_PTS` / `_WAK` / `GPRW` / `_S3` |
| `SSDT0014.bin`–`SSDT0020.bin` | 7 张 | OC 注入：ALS0、EC、CpuPlugA、PNLF、UsbReset、USBX、XOSI（与 E: config 的 7 条 Enabled ACPI.Add 对上） |

### 关键事实（对 11-18 EVIDENCE 的复核，全部命中）

| # | 检查 | 12-20 结果 |
|---|---|---|
| 1 | `_PTS` 方法定义 | 偏移 **0xD6E**，`14 4E 11 5F 50 54 53 01`，`_PTS` 全表 1 次 |
| 2 | `_WAK` 方法定义 | 偏移 **0xFA3**，`14 48 66 5F 57 41 4B 01`，`_WAK` 全表 1 次 |
| 3 | `GPRW` 方法定义 | 偏移 **0x1B4**，`14 35 47 50 52 57 02`；`GPRW` 全表 13 次 = 1 定义 + 12 调用 |
| 4 | rename 安全 | `XPRW`=0、`ZPTS`=0、`ZWAK`=0，改名不会撞名 |
| 5 | `_S3` | dsl:745 `If (DAS3 == One)` → dsl:747 `Name (_S3, Package(4){3,3,0,0})`；已存在，**不要注入 `_S3`** |
| 6 | xHCI | `\_SB.PCI0.GP17.XHC0` dsl:2935、`XHC1` dsl:3264，均无 `_STA` → C 的 `_STA=0` 可覆盖 |
| 7 | GPE 0x19 | `GPRW (0x19, 3)` → dsl:2647 (GP17)、2940 (XHC0)、3269 (XHC1) |
| 8 | LID 通知 | `Notify (LID0, 0x80)` 只在 `_Q15`(dsl:6449) / `_Q16`(dsl:6464) 里（6461/6476）；`_WAK` 内没有 → A 的依据 |
| 9 | LID0 路径 | `\_SB.PCI0.LPC0.EC0.LID0`（dsl:7572） |

行号用本次 iasl 20250404 反编译的 `DSDT0000.dsl`（旧表行号差 ±1）。

## 2. 同类机型 / 同 CPU 的公开方案

### 2.1 最完整的参考：hoaug-tran / Legion 7 16ACHG6（5900HX，Vega 8）

[hoaug-tran/Lenovo-Legion-7-16ACHG6-Hackintosh](https://github.com/hoaug-tran/Lenovo-Legion-7-16ACHG6-Hackintosh) 的 README「Fixing Sleep」把过程分三段：

1. **Wake Freeze**：睡眠能睡、唤醒后系统冻结 → 把 `ForgedInvariant.kext` 换成 `CpuTscSync.kext`。v1.0.6-rev2 的 release notes 说 ForgedInvariant 在 5900HX 上唤醒时 TSC 没同步，换 CpuTscSync 后 Sleep/Wake is now reliable。
2. **Instant Wake**：内部 USB hub 的 GPE 0x19 噪声 → `GPRW`、`USBWakeFixup` 等软件过滤 failed to consistently block。
3. **SSDT-SLEEP**：Darwin 下把 XHC0/XHC1 的 `_STA` 置 0 → 稳定睡眠、不耗电。代价是键盘/鼠标不能唤醒，只能**电源键/开盖**。配套 `SSDT-PTSWAK`（醒后关 dGPU）和 `SSDT-EXT3-WSC`（唤醒黑屏）。

**不能照抄**：它的 `SSDT-PTSWAK` 顶层调 `\_SB.PCI0.GPP0.PEGP._ON/_OFF`（它的内屏方案是核显）。NVIDIA 独显直连（main 分支）下调 `PEGP._OFF` 会直接黑屏 → 只借思路，表按本机命名空间重写。

### 2.2 同模同 CPU 的其它 R7000 2020 帖子

| 来源 | 机型 / CPU | 睡眠相关 |
|---|---|---|
| [jimlee2048/Hackintosh-Lenovo-Legion-R7000P2020H](https://github.com/jimlee2048/Hackintosh-Lenovo-Legion-R7000P2020H) | R7000P 2020 / 4800H | 睡眠 🟡；改版 CpuTscSync「改善睡死」、BIOS FSCN28WW、关深度睡眠：`sudo pmset -a hibernatemode 0 autopoweroff 0 standby 0`；已知「长时间睡眠后黑屏，系统还在」 |
| [thoai112/Hackintosh-Legion-15ARH05H-R74800H](https://github.com/thoai112/Hackintosh-Legion-15ARH05H-R74800H) | 15ARH05H / 4800H | 同上（同文） |
| [wushuo894/Lenovo-R7000P-2020-Hackintosh](https://github.com/wushuo894/Lenovo-R7000P-2020-Hackintosh) | R7000P/R7000 2020 / 4800H | 睡眠：有时会睡死 |
| [weng1277/LEGION-R7000_2020_4600H-hackintosh](https://github.com/weng1277/LEGION-R7000_2020_4600H-hackintosh) | R7000 2020 / 4600H | 短时间睡眠 ok，长时间黑屏 |
| [long-zuyang/Lenovo-R9000P2021H-Hackintosh](https://github.com/long-zuyang/Lenovo-R9000P2021H-Hackintosh) | R9000P 2021 / 5800H | 睡眠会系统崩溃，建议关闭睡眠 |
| [kalkmann/Legion-5600H-Hackintosh](https://github.com/kalkmann/Legion-5600H-Hackintosh) | Legion 5600H | Sleep/Wake ✅：ForgedInvariant + USB Port Mapping + Sequoia 的 Disable RTC Wake Scheduling patch（**反例**：CpuTscSync 非普遍必需） |
| [远景帖 1983125](https://bbs.pcbeta.com/viewthread-1983125-1-1.html) | 拯救者 2020 / 4800H / Sonoma | 「EFI分享-睡眠唤醒」，作者自述可能不太稳定，供参考（仅搜索摘要） |

### 2.3 通用资料

- [5T33Z0/OC-Little-Translated — Fixing Sleep/Wake issues](https://github.com/5T33Z0/OC-Little-Translated/blob/main/Content/04_Fixing_Sleep_and_Wake_Issues/README.md)：`PTSWAKTTS` 综合修眠、`0D/6D` 秒醒补丁、AOAC、Hibernation、ASPM。
- [Dortania — GPRW/UPRW/LANC Instant Wake Patch](https://dortania.github.io/OpenCore-Post-Install/usb/misc/instant-wake.html)：`GPRW→XPRW` + `SSDT-GPRW` 标准写法。
- [Dortania — Fixing Sleep](https://dortania.github.io/OpenCore-Post-Install/universal/sleep.html)：睡眠排查总表（先查 USB / 电源管理）。
- [amd-osx 6501](https://forum.amd-osx.com/threads/sleep-function-broken-on-legion-5-pro-2021-black-screen.6501/)：Legion 5 Pro 2021 黑屏帖；答复「最常见是 USB 配置 / 没有 USB kext」。
- [NootedRed #267](https://github.com/ChefKissInc/NootedRed/issues/267)（唤醒后亮 1 秒黑屏，系统还在）、[#228](https://github.com/ChefKissInc/NootedRed/issues/228)（唤醒超时 panic）、[discussion #231](https://github.com/ChefKissInc/NootedRed/discussions/231)（长时间睡后黑屏）—— 都是 NootedRed 的已知报告，没有官方修法。

### 2.4 NVIDIA 驱动侧（主分支 main 是 dGPU-only）

[nullmoth/nvidia-macos-driver — docs/SLEEP-WAKE.md](https://github.com/nullmoth/nvidia-macos-driver/blob/main/docs/SLEEP-WAKE.md)：系统睡眠支持从 2.0.3 起，测试平台是 RTX 5050 + macOS 15.8.1 + MacPro7,1（**不是本机**）。判据：`nvrm-pm` 应 `running` → `suspended` → `running`，`lost (resume failed)` = GPU 侧 resume 失败；`debug.nvaccel_vm_sticky` 默认 1 必须保；不要 `-nvrmnopm`。该文也提「每分钟 DarkWake 是固件 USB wake GPE（他们板子是 0x6D）→ GPRW→XPRW + SSDT-GPRW」。

## 3. 按症状选候选（一次只上一个，不叠加）

| 症状 | 候选 | 动作 |
|---|---|---|
| 能睡能醒，**唤醒后内屏黑**（系统还活着） | **A** | `SSDT-PTSWAK` 374 B 版 + `SSDT-EXT3`；`_PTS→ZPTS`、`_WAK→ZWAK` 两条 DSDT rename（`TableSignature=DSDT`，`Count=1`）；ACPI.Add 1 条 |
| 睡下 **1–3 秒自己醒** / 每分钟 DarkWake | **B** | `SSDT-GPRW.aml`（88 B）+ `GPRW→XPRW`（`14 35 47 50 52 57 02`→`14 35 58 50 52 57 02`）1 条 |
| 以上都无效、**仍秒醒**，能接受键鼠不能唤醒 | **C** | `SSDT-SLEEP-USBFIX.aml` 227 B：Darwin 下 XHC0/XHC1 `_STA=0`；只能电源键/开盖 |
| 醒来**整机冻结** / 时间跳变 | **D（只备案，不先做）** | 社区 hoaug 的 CpuTscSync 说法 vs 本机决策 #2 锁 ForgedInvariant；不做 |

**A 的具体差异（相对现行 config）**：ACPI.Add 末位加 `SSDT-PTSWAK.aml`（Enabled），ACPI.Patch 加两条 rename 且限定 DSDT。`SSDT-EXT3.aml` 已在本分支的 ACPI 目录里（133 B，当前禁用）。旧 `docs/sleep/candidates` 的 374 B `SSDT-PTSWAK` ≠ 本分支 ACPI 里的 118 B 占位表（那个只 `ZPTS(Arg0)` + `EXT3(3)`，没探针/没 LID 兜底）；用旧 kit `docs/sleep/candidates/SSDT-PTSWAK.aml` 的 v2。

**B 的现状**：本分支的 `SSDT-GPRW.aml` 88 B、`ACPI.Patch[8]` 的 `GPRW→XPRW`、`ACPI.Add[10]` 的条目都在，只是 `Enabled=false`。该表对 Arg0==0x19 返回 `{0x6D,0}`，其余转 `XPRW`。这同时会把 GPE 0x19 哑掉 → 键鼠不能唤醒，只电源键/开盖。旧 `docs/sleep/candidates` 说 B「不可交付」是指它那份 12-07 baseline 没有该表；**本分支仓库本来就自带** 88 B 表，直接启用可用。

**C** 用 `docs/sleep/candidates/SSDT-SLEEP-USBFIX.aml`（227 B），Darwin 下 XHC0/XHC1 `_STA=0`；注意 `SSDT-USB-Reset.aml` 已对 XHC0.RHUB/XHC1.RHUB 做 Darwin `_STA=0`（启用中），C 是否真拔掉设备未真机验。

**不要做**：`_S3` 注入（已有）；`PEGP _ON/_OFF`（本机内屏在 NVIDIA）；`SSDT-AWAC`/`RTC0`/`SBUS`；`HibernationFixup` 等；`-nvrmnopm`。`pmset` 的 `hibernatemode=0` 等已可作一次性准备（需用户确认再写）。

## 4. 下一步

1. 跑 `docs/sleep/sleep-diag.command` 只读诊断（`pmset -g log` 的 Sleep/Wake/DarkWake、`nvrm-pm`、`debug.nvaccel_vm_sticky`、`SLPM` 探针、kext 版本）。
2. 按输出定症状，只装对应候选 A/B/C；一次只动一个变量。
3. 没有症状数据前，不做任何改动。

## 5. 复现

`docs/sleep/check_dsdt_sleep.py DSDT0000.bin` 输出上述 1–4、6–8 的计数；把相邻的 `DSDT0000.dsl` 用 iasl 20250404 反编译即可看到行号（`iasl -e SSDT*.bin -d DSDT0000.bin`）。