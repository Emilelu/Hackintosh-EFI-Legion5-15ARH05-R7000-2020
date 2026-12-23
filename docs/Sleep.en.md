# Sleep and Wake: Community Survey and Local DSDT Review

> Back to [main README](../README.md)

> Language: English (this page) | [中文](./Sleep.md)

**Status: installed and verified on the machine (2026-12-21 evening).** The 12-20 DSDT/SSDT review and community survey below remain as background; the active solution is in "Final solution" below.

## Final solution (verified on the machine, 2026-12-21)

Conclusion: neither `SSDT-GPRW` / `GPRW→XPRW` nor losing keyboard/mouse wake is needed. The working setup is pure S3 + `acpi-wake-type` + `SSDT-USBW` + `USBWakeFixup.kext`:

- `pmset` pure S3: `hibernatemode=0 standby=0 powernap=0 womp=0 proximitywake=0 tcpkeepalive=0` (`autopoweroff=0` also set).
- Display stays dark after the first keyboard press / needs a second press: add `acpi-wake-type` (Data `01000000`) to XHC0/XHC1, plus `SSDT-USBW.aml` (`_PRW` pointing to `\_SB.PCI0.GP17.XHC1._PRW`) and `USBWakeFixup.kext`.
  - `DeviceProperties → Add`:
    - `PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x3)` → `acpi-wake-type = 01 00 00 00`
    - `PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x4)` → `acpi-wake-type = 01 00 00 00`
  - `ACPI → Add`: `SSDT-USBW.aml` (Enabled)
  - `Kernel → Add`: `USBWakeFixup.kext` (Enabled)
  - Mechanism: without `acpi-wake-type` on the XHCI controller macOS treats a USB wake as DarkWake (display off); marking it as a User wake (or letting the fake PNP0D10 device carry it) makes it a FullWake.
- Keep `SSDT-GPRW.aml` and the `GPRW→XPRW` patch disabled (they mask the shared GPE 0x19, at the cost of losing keyboard/mouse wake).
- `USBMap.kext` is unchanged: camera (XHC0 HS03), Bluetooth (XHC1 HS03), ITE Device(8910) (XHC1 HS04) and the GenesysLogic Hub are all `UsbConnector=255` (internal).
- Measured: 23:37:24 `Entering Sleep state due to 'Software Sleep'` → 23:38:41 `Wake from Normal Sleep [CDNVA] : due to USBW/User` (77 s, no `DarkWake`); one press on the built-in keyboard lights the screen; `nvrm-pm = running`.
- Note: with the Redmi K60 plugged into USB, the machine wakes after ~10 s (also reported as `USBW/User`); unplugged it is stable. The Generic Billboard Device (Fresco Logic, XHC0 HS01) does not cause wakeups.

## Summary

- The 12-20 DSDT/SSDT dump (from the OPENCORE partition of the WD SN570, `E:\`) matches the 22 static-evidence items from 11-18: the bytes and uniqueness at `_PTS` 0xD6E, `_WAK` 0xFA3 and `GPRW` 0x1B4 are reproduced item by item, `count == 1`.
- No sleep SSDT is active: the dump of 20 SSDTs contains no `SSDT-PTSWAK` / `SSDT-EXT3` / `SSDT-GPRW` / `SSDT-SLEEP`, and no such entry in `ACPI.Add`. **The sleep line is still 0 changes.**
- Public solutions for similar AMD laptops fall into four symptom classes: **A** black screen after wake; **B** instant wake in 1–3 s; **C** stubborn instant wake; **D** freeze after wake. Run the read-only diagnostics first, then apply exactly one candidate matching the symptom — never stack them.
- **D (CpuTscSync) is recorded only, not included**: it conflicts with the locked ForgedInvariant decision on this machine.

## 1. The 12-20 DSDT/SSDT dump

Source: the OPENCORE partition of the WD SN570 (WD Blue SN570 500GB), drive letter `E:\`; exported 2026-12-20 19:52–19:56 by `E:\startup.nsh` using `acpiview -s DSDT -d` / `acpiview -s SSDT -d`; `E:\list.txt` is the `acpiview -l` list of 39 installed tables. Raw files: `E:\DSDT0000.bin`, `E:\SSDT0000.bin`–`SSDT0020.bin`.

| File | Size | Notes |
|---|---:|---|
| `DSDT0000.bin` | 64,170 B | `LENOVO` / `CB-01` / rev 1; SHA-256 `c9a78a5dc1a521dbc8bf0f636e0b07d785d181b52a37ee8b71a79e008238a931` |
| `SSDT0000.bin`–`SSDT0013.bin` | 14 tables | Firmware SSDTs, all `LENOVO` / `CB-01`; no `_PTS` / `_WAK` / `GPRW` / `_S3` |
| `SSDT0014.bin`–`SSDT0020.bin` | 7 tables | OpenCore-injected: ALS0, EC, CpuPlugA, PNLF, UsbReset, USBX, XOSI (match the 7 Enabled ACPI.Add entries of the E: config) |

### Key facts (re-check of the 11-18 evidence — all hit)

| # | Check | 12-20 result |
|---|---|---|
| 1 | `_PTS` method definition | offset **0xD6E**, `14 4E 11 5F 50 54 53 01`, `_PTS` appears once in the whole table |
| 2 | `_WAK` method definition | offset **0xFA3**, `14 48 66 5F 57 41 4B 01`, `_WAK` appears once |
| 3 | `GPRW` method definition | offset **0x1B4**, `14 35 47 50 52 57 02`; `GPRW` appears 13 times = 1 definition + 12 calls |
| 4 | rename safety | `XPRW`=0, `ZPTS`=0, `ZWAK`=0 — no name collision |
| 5 | `_S3` | dsl:745 `If (DAS3 == One)` → dsl:747 `Name (_S3, Package(4){3,3,0,0})`; already present — **do not inject `_S3`** |
| 6 | xHCI | `\_SB.PCI0.GP17.XHC0` dsl:2935, `XHC1` dsl:3264, neither has `_STA` → candidate C's `_STA=0` can override |
| 7 | GPE 0x19 | `GPRW (0x19, 3)` → dsl:2647 (GP17), 2940 (XHC0), 3269 (XHC1) |
| 8 | LID notify | `Notify (LID0, 0x80)` only in `_Q15`(dsl:6449) / `_Q16`(dsl:6464) (6461/6476); none inside `_WAK` → basis for A |
| 9 | LID0 path | `\_SB.PCI0.LPC0.EC0.LID0` (dsl:7572) |

Line numbers are from the `DSDT0000.dsl` disassembled with iasl 20250404 (old table line numbers differ by ±1).

## 2. Public solutions from similar models / same CPU

### 2.1 The fullest reference: hoaug-tran / Legion 7 16ACHG6 (5900HX, Vega 8)

The README "Fixing Sleep" of [hoaug-tran/Lenovo-Legion-7-16ACHG6-Hackintosh](https://github.com/hoaug-tran/Lenovo-Legion-7-16ACHG6-Hackintosh) splits the process in three phases:

1. **Wake Freeze**: sleep works but the machine freezes after wake → replace `ForgedInvariant.kext` with `CpuTscSync.kext`. Release notes v1.0.6-rev2 say ForgedInvariant failed to sync the TSC on 5900HX at wake; with CpuTscSync "Sleep/Wake is now reliable".
2. **Instant Wake**: GPE 0x19 noise from the internal USB hub → software filters (`GPRW`, `USBWakeFixup`) "failed to consistently block" it.
3. **SSDT-SLEEP**: set `_STA=0` on XHC0/XHC1 under Darwin → stable sleep, no drain. The cost: keyboard/mouse cannot wake, only **power button / lid open**. Helpers: `SSDT-PTSWAK` (dGPU off after wake) and `SSDT-EXT3-WSC` (black‑screen‑after‑wake fix).

**Do not copy**: its `SSDT-PTSWAK` calls `\_SB.PCI0.GPP0.PEGP._ON/_OFF` (its display is on the iGPU). On this machine the panel hangs on the NVIDIA GPU (dGPU-only), so `PEGP._OFF` would black the screen → borrow the idea only, rewrite the table for this machine's namespace.

### 2.2 Other R7000 2020 posts — same chassis / same CPU

| Source | Model / CPU | Sleep notes |
|---|---|---|
| [jimlee2048/Hackintosh-Lenovo-Legion-R7000P2020H](https://github.com/jimlee2048/Hackintosh-Lenovo-Legion-R7000P2020H) | R7000P 2020 / 4800H | Sleep 🟡; modified CpuTscSync "improves sleep-death", BIOS FSCN28WW, turn off deep sleep: `sudo pmset -a hibernatemode 0 autopoweroff 0 standby 0`; known "after a long sleep, screen black but system alive" |
| [thoai112/Hackintosh-Legion-15ARH05H-R74800H](https://github.com/thoai112/Hackintosh-Legion-15ARH05H-R74800H) | 15ARH05H / 4800H | Same text as above |
| [wushuo894/Lenovo-R7000P-2020-Hackintosh](https://github.com/wushuo894/Lenovo-R7000P-2020-Hackintosh) | R7000P/R7000 2020 / 4800H | Sleep: sometimes sleeps to death |
| [weng1277/LEGION-R7000_2020_4600H-hackintosh](https://github.com/weng1277/LEGION-R7000_2020_4600H-hackintosh) | R7000 2020 / 4600H | Short sleep OK, long sleep → black screen |
| [long-zuyang/Lenovo-R9000P2021H-Hackintosh](https://github.com/long-zuyang/Lenovo-R9000P2021H-Hackintosh) | R9000P 2021 / 5800H | Sleep crashes the system; advises turning sleep off |
| [kalkmann/Legion-5600H-Hackintosh](https://github.com/kalkmann/Legion-5600H-Hackintosh) | Legion 5600H | Sleep/Wake ✅: ForgedInvariant + USB Port Mapping + Sequoia's Disable RTC Wake Scheduling patch (**counterexample**: CpuTscSync is not universally required) |
| [PCbeta thread 1983125](https://bbs.pcbeta.com/viewthread-1983125-1-1.html) | Legion 2020 / 4800H / Sonoma | "EFI share — sleep/wake"; the author says it may not be very stable, for reference (search snippet only) |

### 2.3 General material

- [5T33Z0/OC-Little-Translated — Fixing Sleep/Wake issues](https://github.com/5T33Z0/OC-Little-Translated/blob/main/Content/04_Fixing_Sleep_and_Wake_Issues/README.md): `PTSWAKTTS` comprehensive sleep fix, `0D/6D` instant wake patch, AOAC, Hibernation, ASPM.
- [Dortania — GPRW/UPRW/LANC Instant Wake Patch](https://dortania.github.io/OpenCore-Post-Install/usb/misc/instant-wake.html): the standard `GPRW→XPRW` + `SSDT-GPRW` recipe.
- [Dortania — Fixing Sleep](https://dortania.github.io/OpenCore-Post-Install/universal/sleep.html): general sleep troubleshooting (USB / power management first).
- [amd-osx 6501](https://forum.amd-osx.com/threads/sleep-function-broken-on-legion-5-pro-2021-black-screen.6501/): Legion 5 Pro 2021 black screen thread; reply says "the commonest cause is a defective USB configuration or no USB kext".
- [NootedRed #267](https://github.com/ChefKissInc/NootedRed/issues/267) (screen lights for 1 s then black after wake, system alive), [#228](https://github.com/ChefKissInc/NootedRed/issues/228) (wake timeout panic), [discussion #231](https://github.com/ChefKissInc/NootedRed/discussions/231) (black screen after long sleep) — known NootedRed reports with no official fix.

### 2.4 NVIDIA driver side (the main branch is dGPU-only)

[nullmoth/nvidia-macos-driver — docs/SLEEP-WAKE.md](https://github.com/nullmoth/nvidia-macos-driver/blob/main/docs/SLEEP-WAKE.md): system sleep support starts at 2.0.3; tested on an RTX 5050 + macOS 15.8.1 + MacPro7,1 (**not this machine**). Check `nvrm-pm`: `running` → `suspended` → `running`; `lost (resume failed)` = GPU-side resume failed. Keep `debug.nvaccel_vm_sticky` at its default 1; do not add `-nvrmnopm`. The doc also notes that a minutely DarkWake is the firmware USB wake GPE (0x6D on their board) → `GPRW→XPRW` + `SSDT-GPRW`.

## 3. Pick a candidate by symptom (one at a time, never stack)

| Symptom | Candidate | Action |
|---|---|---|
| Sleeps and wakes, **internal screen black after wake** (system alive) | **A** | `SSDT-PTSWAK` 374 B edition + `SSDT-EXT3`; two DSDT renames `_PTS→ZPTS`, `_WAK→ZWAK` (`TableSignature=DSDT`, `Count=1`); 1 ACPI.Add entry |
| **Wakes by itself after 1–3 s** / DarkWake every minute | **B** | `SSDT-GPRW.aml` (88 B) + `GPRW→XPRW` (`14 35 47 50 52 57 02`→`14 35 58 50 52 57 02`) 1 entry |
| A and B both fail, still **instant wake**, keyboard/mouse wake acceptable to lose | **C** | `SSDT-SLEEP-USBFIX.aml` 227 B: XHC0/XHC1 `_STA=0` under Darwin; power button/lid only |
| **Whole system freezes** after wake / clock jumps | **D (record only, do not do yet)** | hoaug's CpuTscSync story vs the locked ForgedInvariant decision #2; skip |

**A in detail (against the current config)**: append `SSDT-PTSWAK.aml` (Enabled) to ACPI.Add, add two DSDT-only renames to ACPI.Patch. `SSDT-EXT3.aml` is already in this branch's ACPI dir (133 B, disabled). The old `docs/sleep/candidates` 374 B `SSDT-PTSWAK` is not the 118 B placeholder in this branch (that one is only `ZPTS(Arg0)` + `EXT3(3)`, no probe / no LID fallback); use the old kit's v2 `docs/sleep/candidates/SSDT-PTSWAK.aml`.

**B status**: this branch already has `SSDT-GPRW.aml` 88 B, `ACPI.Patch[8]` (`GPRW→XPRW`) and `ACPI.Add[10]` — all `Enabled=false`. The table returns `{0x6D,0}` for Arg0==0x19 and forwards the rest to `XPRW`. This also mutes GPE 0x19 → keyboard/mouse cannot wake, power button only. The old `docs/sleep/candidates` calling B "not deliverable" referred to its 12-07 baseline lacking the table; **this branch already ships** the 88 B table, enabling it works.

**C** uses `docs/sleep/candidates/SSDT-SLEEP-USBFIX.aml` (227 B): XHC0/XHC1 `_STA=0` under Darwin; note `SSDT-USB-Reset.aml` already sets `_STA=0` on XHC0.RHUB/XHC1.RHUB under Darwin (enabled) — whether C really removes devices is untested on hardware.

**Do not do**: `_S3` injection (already there); `PEGP _ON/_OFF` (this panel is on NVIDIA); `SSDT-AWAC`/`RTC0`/`SBUS`; `HibernationFixup` etc.; `-nvrmnopm`. `pmset` items such as `hibernatemode=0` are one-time prep only (ask the user before writing).

## 4. Next steps

1. Run the read-only `docs/sleep/sleep-diag.command` diagnosis (`pmset -g log` Sleep/Wake/DarkWake, `nvrm-pm`, `debug.nvaccel_vm_sticky`, the `SLPM` probe, kext versions).
2. Pick the candidate by the output — A / B / C — one variable at a time.
3. No change before there is symptom data.

## 5. Reproduction

`docs/sleep/check_dsdt_sleep.py DSDT0000.bin` prints the counts for facts 1–4 and 6–8 above; disassemble the neighbouring `DSDT0000.dsl` with iasl 20250404 for the line numbers (`iasl -e SSDT*.bin -d DSDT0000.bin`).