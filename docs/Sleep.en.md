# Sleep and wake: verified solution and survey notes

> Back to the [main README](../README.en.md)

> Language: English (this page) | [中文](./Sleep.md)

**Status: the final solution is built into `config.plist` and was verified on the machine on 2026-12-21 (macOS 26.7.4 + `feat/r7000-vram-mode6`).**

## Final solution (already installed)

Conclusion: neither `SSDT-GPRW` / `GPRW→XPRW` nor losing keyboard/mouse wake is needed. The working setup is pure S3 + `acpi-wake-type` + `SSDT-USBW` + `USBWakeFixup.kext`:

- **`pmset` pure S3** (macOS side, not in the EFI; run once):
  `sudo pmset -a hibernatemode 0 standby 0 powernap 0 womp 0 proximitywake 0 tcpkeepalive 0 autopoweroff 0`
- **Display stays dark after the first keyboard press / needs a second press**: add `acpi-wake-type` (Data `01000000`) to XHC0/XHC1, plus `SSDT-USBW.aml` (`_PRW` pointing to `\_SB.PCI0.GP17.XHC1._PRW`) and `USBWakeFixup.kext`.
  - `DeviceProperties → Add` (already in config):
    - `PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x3)` → `acpi-wake-type = 01 00 00 00`
    - `PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x4)` → `acpi-wake-type = 01 00 00 00`
  - `ACPI → Add`: `SSDT-USBW.aml` (Enabled)
  - `Kernel → Add`: `USBWakeFixup.kext` (Enabled)
  - Mechanism: without `acpi-wake-type` on the XHCI controller macOS treats a USB wake as DarkWake (display off); marking it as a User wake (or letting the fake PNP0D10 device carry it) makes it a FullWake.
- Keep `SSDT-GPRW.aml` and the `GPRW→XPRW` patch disabled (they mask the shared GPE 0x19, at the cost of losing keyboard/mouse wake).
- `USBMap.kext` is unchanged: camera (XHC0 HS03), Bluetooth (XHC1 HS03), ITE Device(8910) (XHC1 HS04) and the GenesysLogic Hub are all `UsbConnector=255` (internal).
- **Measured**: 23:37:24 `Entering Sleep state due to 'Software Sleep'` → 23:38:41 `Wake from Normal Sleep [CDNVA] : due to USBW/User` (77 s, no `DarkWake`); one press on the built-in keyboard lights the screen; `nvrm-pm = running`.
- **Note**: with the Redmi K60 plugged into USB, the machine wakes after ~10 s (also reported as `USBW/User`); unplugged it is stable. The Generic Billboard Device (Fresco Logic, XHC0 HS01) does not cause wakeups.

## Background: DSDT/SSDT review and community survey

- The 12-20 DSDT/SSDT dump review (`docs/sleep/check_dsdt_sleep.py DSDT0000.bin` reproduces the counts): `_PTS` at 0xD6E, `_WAK` at 0xFA3, `GPRW` at 0x1B4 (13 occurrences = 1 definition + 12 calls); `XPRW`/`ZPTS`/`ZWAK` are 0; `_S3` already exists (`If (DAS3 == One)` — do not inject); `\_SB.PCI0.GP17.XHC0` / `XHC1` have no `_STA`; `GPRW(0x19,3)` is used in GP17/XHC0/XHC1; `_WAK` has no `Notify(LID0,0x80)`; LID0 = `\_SB.PCI0.LPC0.EC0.LID0`.
- At the time of the 12-20 review no sleep SSDT was active; the final solution above was chosen afterwards from the symptom table. Candidate sources live in `docs/sleep/candidates/` for reference only (not enabled in the current config).
- Public solutions for similar AMD laptops fall into four symptom classes (**apply one at a time, never stack**):

| Symptom | Candidate | Action |
|---|---|---|
| Sleeps and wakes, **internal panel black after wake** (system alive) | **A** | `SSDT-PTSWAK.aml` 374 B v2 + `SSDT-EXT3` (`docs/sleep/candidates/`); two DSDT renames `_PTS→ZPTS`, `_WAK→ZWAK` |
| Wakes **1–3 s after sleeping** / DarkWake every minute | **B** | `SSDT-GPRW.aml` 88 B + `GPRW→XPRW` (already in this branch's config, disabled by default) |
| Still instant-wakes, keyboard/mouse wake can be sacrificed | **C** | `docs/sleep/candidates/SSDT-SLEEP-USBFIX.aml` (227 B, XHC0/XHC1 `_STA=0` under Darwin; power button / lid only) |
| **Whole system frozen** after wake / time jumps | **D (record only)** | Community CpuTscSync claim vs this machine's locked ForgedInvariant; do not switch |

**Do not do**: `_S3` injection (already present); `PEGP _ON/_OFF` (this machine's internal panel is on the NVIDIA GPU; calling it in dGPU-only mode blacks the screen); `SSDT-AWAC`/`RTC0`/`SBUS`; `HibernationFixup` etc.; `-nvrmnopm`.

## NVIDIA driver side

[nullmoth/nvidia-macos-driver — docs/SLEEP-WAKE.md](https://github.com/nullmoth/nvidia-macos-driver/blob/main/docs/SLEEP-WAKE.md): system sleep has been supported since 2.0.3. Check `nvrm-pm` goes `running` → `suspended` → `running`; `lost (resume failed)` means GPU-side resume failed; keep `debug.nvaccel_vm_sticky` at its default 1; do not use `-nvrmnopm`.

## Diagnostics and reproduction

- Read-only diagnostics: `docs/sleep/sleep-diag.command` (`pmset -g log` Sleep/Wake/DarkWake, `nvrm-pm`, `debug.nvaccel_vm_sticky`, the `SLPM` probe, kext versions).
- DSDT re-check: `docs/sleep/check_dsdt_sleep.py DSDT0000.bin` prints the counts; disassemble `DSDT0000.dsl` with iasl 20250404 for line numbers (`iasl -e SSDT*.bin -d DSDT0000.bin`).
- If a new symptom appears, try only the matching candidate once and keep the logs; do not stack it on top of the active final solution.
