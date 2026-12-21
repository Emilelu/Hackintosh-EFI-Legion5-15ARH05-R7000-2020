# R7000 睡眠线 · 手机 DSH 接手文档

**更新：2026-12-21 20:05（Asia/Shanghai）** · 位置：`/Volumes/Exchange`（macOS 下）
**读者：在 macOS 里接手的手机 DSH agent。** 先读这一篇，看 §2 做第一步。

> 可直接贴给手机 DSH 的话：
> 「你在 Lenovo Legion R7000 2020 的 macOS 里接手睡眠线。先读 /Volumes/Exchange/SLEEP-HANDOVER.md 全文，照 §2 先跑 /Volumes/Exchange/sleep-diag.command。只读，先不要改 EFI 或 pmset。每步把结果写 /Volumes/Exchange/logs/AGENT_LOG.md。」

## 0. 一分钟状态

- 上一轮（Windows 侧，2026-12-21）做完了睡眠线调研：EFI 仓库新分支 **`feat/sleep-wake`**、commit **`85c60b7`**，含 `docs/Sleep.md` / `docs/Sleep.en.md` / `docs/sleep/check_dsdt_sleep.py` / `docs/sleep/candidates/`。**没有改任何 EFI / config / pmset。**
- 睡眠线**目前是 0 改动**：12-20 的 DSDT/SSDT dump（E: OPENCORE 分区）里没有 `SSDT-PTSWAK` / `SSDT-EXT3` / `SSDT-GPRW` / `SSDT-SLEEP`，当前 config 也没有启用它们。
- 你的第一步：**只读**跑 `sh /Volumes/Exchange/sleep-diag.command`，读 `/Volumes/Exchange/logs/LATEST.txt` 指的 `summary.txt`。先不要改任何设置。
- 完整调查报告的副本在本卷 **`/Volumes/Exchange/Sleep.md`**（§2 来源链接、§3 候选表、§4 下一步）；候选表源在 `/Volumes/Exchange/sleep-candidates/`。

## 1. 本机 / 已知硬数据（不要重复查）

- 机器：Lenovo Legion R7000 2020（82B6，海外 Legion 5 15ARH05）；**AMD Ryzen 7 4800H**（Renoir）；核显 Radeon Graphics；独显 NVIDIA GTX 1650 Mobile（现在实验分支走 dGPU-only）；内屏 LQ156T1JW05 2560×1440@165Hz；网卡 Intel AX200；声卡 Realtek ALC257。
- 系统盘 WD Blue SN570；当前 macOS 版本以 `sw_vers` 为准。
- 上一轮 DSDT 复核（12-20 dump，`DSDT0000.bin` 64,170 B，SHA-256 `c9a78a5d…`）：`_PTS` 方法定义偏移 **0xD6E**（`14 4E 11 5F 50 54 53 01`，全表 1 次）、`_WAK` **0xFA3**（`14 48 66 5F 57 41 4B 01`，1 次）、`GPRW` **0x1B4**（`14 35 47 50 52 57 02`，13 次 = 1 定义 + 12 调用）；`XPRW`/`ZPTS`/`ZWAK` 全表 0 次；`_S3` 是 `If (DAS3 == One)` 条件定义（dsl 745–755，已存在，不要注入）；XHC0/XHC1 无 `_STA`（dsl:2935/3264）；`GPRW(0x19,3)` 在 dsl:2647/2940/3269；`_WAK` 内没有 `Notify(LID0,0x80)`（只在 `_Q15`/`_Q16`，dsl 6461/6476）；LID0 = `\_SB.PCI0.LPC0.EC0.LID0`（dsl:7572）。
- 复核脚本与更细数字见 `/Volumes/Exchange/Sleep.md` 第 1 节 / `/Volumes/Exchange/check_dsdt_sleep.py`。

## 2. 你的第一步（按顺序，逐条做）

1. `ls -la /Volumes/Exchange` —— 应看到 `sleep-diag.command`、`SLEEP-HANDOVER.md`、`Sleep.md`、`logs/`。
2. 跑只读诊断（无需 sudo；报只读权限才用 `sudo sh`）：
   `sh /Volumes/Exchange/sleep-diag.command`
   它自动写 `/Volumes/Exchange/logs/sleep-before-<时间>/diag.txt` 和 `summary.txt`，并把最近目录写进 `/Volumes/Exchange/logs/LATEST.txt`。**不用手动复制日志，脚本已落盘。**
3. 读 `/Volumes/Exchange/logs/LATEST.txt` 指到的 `summary.txt`：`MODE=before`、`BOOTARGS`、`NVRM_PM`、`SLPM`、最近睡眠事件。
4. 给用户**一条**指令（同时写进 `/Volumes/Exchange/NEXT_STEP.txt`）：「现在请点  → 睡眠，等 20 秒；没醒就长按电源键 5 秒关机再开。」
5. 醒来/重启后 1 分钟内跑：
   `sh /Volumes/Exchange/sleep-diag.command --afterwake`
   然后读 `/Volumes/Exchange/logs/LATEST.txt` 指到的 `summary.txt` 和同目录 `diag.txt` 的「睡眠事件」段。
6. 把这次的结果写 `/Volumes/Exchange/logs/AGENT_LOG.md`（追加一行：时间 | MODE | DIR | 一句结论），再按 §3 判型并回复用户：**状态一句 + 证据一句（带文件名）+ 下一步一句**。

## 3. 判型（先读 summary.txt / diag.txt 的睡眠事件）

| 看到的现象 | 判型 → 候选 |
|---|---|
| `pmset -g log` 根本没有 `Entering Sleep`（或 `Sleep aborted` 反复） | 没睡成：看 `pmset -g assertions` 的 `PreventUserIdleSystemSleep`。不是 A/B/C 候选，报告占用；不要乱装表 |
| Sleep→Wake 间隔 **1–3 秒**，`Wake reason` 带 XHC/XDCI/USB | **B**：`SSDT-GPRW.aml` 88 B + `GPRW→XPRW`（`14 35 47 50 52 57 02`→`14 35 58 50 52 57 02`）。main config 已带这些条目（`ACPI.Add[10]`、`ACPI.Patch[8]`），只是 `Enabled=false` |
| 能睡能醒，**Wake 后内屏黑**（系统还活着/风扇转） | **A**：`SSDT-PTSWAK` 374 B 版 + `SSDT-EXT3`；`_PTS→ZPTS`、`_WAK→ZWAK` 两条 DSDT rename（`TableSignature=DSDT`, `Count=1`）；`ACPI.Add` 加 1 条 |
| A、B 都无效、**仍秒醒**，能接受键鼠不能唤醒（只电源键/开盖） | **C**：`SSDT-SLEEP-USBFIX.aml` 227 B，Darwin 下 XHC0/XHC1 `_STA=0` |
| Wake 后 `nvrm-pm = lost (resume failed)` / NVRM 日志 `resume failed` | **GPU 驱动侧**：先别动 ACPI（不加 A/B/C），保 log 报告；记 `debug.nvaccel_vm_sticky`、`debug.nvrm_pm_waited` |
| 醒来整机冻结/时间跳变 | **D（只备案，不先做）**：社区 hoaug 说法要 CpuTscSync，但本机已锁 ForgedInvariant，别换 |

**一次只上一个候选，不能叠加。** 候选细节与回滚见 `Sleep.md` §3；不要照抄 hoaug 的 `SSDT-PTSWAK`（它会 `PEGP._ON/_OFF`，本机 dGPU-only 会黑屏）。改 EFI 前先整盘备份 ESP；用户没明确说 OK 不要动 EFI/pmset（`pmset` 的 `hibernatemode 0` 等也要用户确认再写）。

## 4. 文件与日志约定

- `/Volumes/Exchange/sleep-diag.command` —— 唯一要跑的新脚本。只读。无参数=before 快照；`--afterwake`=唤醒后；`--help`。
- `/Volumes/Exchange/logs/LATEST.txt` —— 最近一次输出目录的一行路径。
- `/Volumes/Exchange/logs/sleep-<mode>-<时间>/diag.txt` —— 全量输出（自动保存，脚本生成）。
- `/Volumes/Exchange/logs/sleep-<mode>-<时间>/summary.txt` —— 先看的 20 行摘要。
- `/Volumes/Exchange/logs/AGENT_LOG.md` —— 接手 agent 追加自己的动作记录。
- `/Volumes/Exchange/NEXT_STEP.txt` —— 给用户的下一步一句话（覆盖式，别追加）。
- `/Volumes/Exchange/Sleep.md` —— 上一轮完整调研（同一份：EFI 仓库 `docs/Sleep.md`）。
- `/Volumes/Exchange/sleep-candidates/` —— 候选 4 个 `.dsl` 源 + 2 个 `.aml` + README（`SSDT-PTSWAK.aml` 374 B、`SSDT-SLEEP-USBFIX.aml` 227 B、`SSDT-EXT3.dsl`、`SSDT-GPRW.dsl`）。
- 根目录的 `90-chromium-gpu-workaround.command`、`mmexport…jpg` 与本线无关，**别动**。

## 5. 红线 / 边界

- 只读取证先。**除用户明确点头，不改 EFI、不改 `pmset`、不装候选、不重启**。
- 所有判断要有日志文件名/命令作证；不猜。没看到证据就说没看到、缺哪条。
- 若 `/Volumes/Exchange` 不在：说「等 R7000 进 macOS」就停，不刷错误。
- 不推 GitHub；不碰三码（SMBIOS）。
- 每步只给用户一条可立即做的指令；写 `NEXT_STEP.txt`（覆盖）并用同措辞回复。
- 完成一次后，把 `logs/AGENT_LOG.md` 留好，下一轮从 `logs/LATEST.txt` 继续。

## 6. 上一轮的出处（要查就用）

`Sleep.md` §2 的链接其中最相关的：[hoaug-tran/Lenovo-Legion-7-16ACHG6-Hackintosh](https://github.com/hoaug-tran/Lenovo-Legion-7-16ACHG6-Hackintosh)（5900HX 的三段式睡眠）、[jimlee2048/Hackintosh-Lenovo-Legion-R7000P2020H](https://github.com/jimlee2048/Hackintosh-Lenovo-Legion-R7000P2020H)（同模 4800H）、[kalkmann/Legion-5600H-Hackintosh](https://github.com/kalkmann/Legion-5600H-Hackintosh)（ForgedInvariant 也能睡的反例）、[Dortania GPRW Instant Wake](https://dortania.github.io/OpenCore-Post-Install/usb/misc/instant-wake.html)、[5T33Z0 OC-Little](https://github.com/5T33Z0/OC-Little-Translated/blob/main/Content/04_Fixing_Sleep_and_Wake_Issues/README.md)。