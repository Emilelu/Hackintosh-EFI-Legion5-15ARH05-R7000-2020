# Version compatibility and Wi-Fi / AirDrop

> Back to the [main README](../README.en.md)

> Language: English (this page) | [中文](./Compatibility.md)

## Supported range

This branch (`main`) **supports macOS 15 Sequoia and macOS 26 Tahoe only**, and requires **NVIDIA discrete-only mode** (GTX 1650 / GTX 1650Ti / RTX 2060, Switchable Graphics disabled in BIOS). For the 4600H and R7000P 2020 differences see [Models.en.md](./Models.en.md); for macOS 10.15–14 and the old iGPU (NootedRed) setup, use the archived [`legacy-igpu`](https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/tree/legacy-igpu) branch.

## Version differences at a glance

| Item | Sequoia (15.x) | Tahoe (26.x) |
|:---|:---|:---|
| Wi-Fi / AirDrop | `ForbiddenItlwm-Sequoia` 0.8.0-alpha.2 (MinKernel 24.2.0–24.99.99) | `ForbiddenItlwm-Tahoe` 0.8.0-alpha.2 (MinKernel 25.0.0–25.99.99) |
| Bluetooth LE advertising / IRK | `BTLEAdvFixup-Sequoia` 0.9.15 | `BTLEAdvFixup-Tahoe` 0.9.15 |
| Audio | native AppleHDA + `AppleALC` 1.9.8 | `SimpleHDA` 1.0.4 (MinKernel 25) restores AppleHDA + `AppleALC` |
| Code signing / AMFI | `AMFIPass` 1.4.1 (MinKernel 24.0.0) | `AMFIPass` + `NMTrust` 1.0.0 (MinKernel 25.0.0, driver files only) |
| NVMe (factory PC611) | `PC611Probe` 1.2.9 (MinKernel 21.0.0) | `PC611Probe` 1.2.9 (Tahoe defers MSI-X to the CreateDeviceInterrupt route) |
| Other kexts | same (USBMap, AMDXHCIPreflight, VoodooI2C, NVMeFix, etc.) | same |

> Ventura / Sonoma builds of ForbiddenItlwm and BTLEAdvFixup, and the Big Sur-only `PC611ProbeLegacy`, have been removed from this branch; no old-version kexts are loaded on macOS 15 / 26.

## Wi-Fi / AirDrop

- **ForbiddenItlwm 0.8.0-alpha.2** ([retropineaple/ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm)): adds AWDL on top of AirportItlwm so the Intel AX200 supports **AirDrop** (verified working) while normal Wi-Fi stays connected.
- **BTLEAdvFixup 0.9.15**: companion BLE advertising / IRK fix (AirDrop discovery, Instant Hotspot, etc.).
- Current boot-args (already in config):
  - `-btleadv -btleadvnodupfilter -btleadvlocalkeys -btleadvirklist`
  - `-itlawdlamsdurx -itlawdlamsdutx -itlwmwpa3`
  - `-itlawdlnocoexmulti -itlawdlnollw -itlawdlnortgshare -itlawdlnosearch6 itlawdlsched=0` (AWDL / normal Wi-Fi coexistence tuning: normal Wi-Fi stays on channel 149 while AirDrop stays enabled)
  - `itlwm_he=1` (AX200 Wi-Fi 6 HE mode)
- **Before updating macOS**: per the upstream README, boot once without `-btleadv` and its other `-btleadv*` flags, otherwise an incremental update may fail.
- Use the matching kext build for each macOS version; never mix them. When updating Wi-Fi / Bluetooth kexts, take the versioned release from upstream.

## Tahoe audio

Tahoe removed AppleHDA.kext. This EFI bundles `SimpleHDA.kext` 1.0.4 from [laobamac/SimpleHDA](https://github.com/laobamac/SimpleHDA) (MinKernel 25.0.0) to restore AppleHDA; `AppleALC` 1.9.8 keeps handling the codec (`alcid=101`).

## Misc

- `csr-active-config = 0x77` (Data `77000000`): the currently tested value; it lowers SIP protection — see [README](../README.en.md).
- See also [KnownIssues.en.md](./KnownIssues.en.md), [Kexts.en.md](./Kexts.en.md), [NVIDIA-GTX1650-4K152.md](./NVIDIA-GTX1650-4K152.md).
