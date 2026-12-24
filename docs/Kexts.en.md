# Kext overview and maintenance notes

> Back to the [main README](../README.en.md)

> Language: English (this page) | [中文](./Kexts.md)

## Bundled kexts (macOS 15 / 26, dGPU-only main branch)

| Category | Kext | Version | Purpose / applicability |
|:---|:---|:---|:---|
| Base | `Lilu` | 1.7.3 | Patching engine; prerequisite for all plugins |
| | `VirtualSMC` | 1.3.8 | SMC emulation (with `SMCBatteryManager` 1.3.8 and `SMCLightSensor` 1.3.8) |
| | `SMCProcessorAMD` | 1.0.1 | AMD CPU sensors |
| | `ForgedInvariant` | 1.5.0 | TSC invariant fix |
| | `AppleMCEReporterDisabler` | 1.2 | Disables MCE reporting, avoids AMD-platform kernel panics |
| | `RestrictEvents` | 1.1.6 | CPU name and related fixes (with `revpatch=sbvmm,cpuname`) |
| Display | `AMDXHCIPreflight` | 3.1.1 | [Emilelu/amdxhci-preflight](https://github.com/Emilelu/amdxhci-preflight) self-developed Renoir (1022:1639) xHCI pre-initialisation handed to the Apple driver; debug flags `-amdxhci_*` |
| | `BrightnessKeys` | 1.0.3 | Brightness hotkeys |
| Audio | `AppleALC` | 1.9.8 | Audio codec (`alcid=101`) |
| | `SimpleHDA` | 1.0.4 | Restores AppleHDA removed in Tahoe (MinKernel 25.0.0) |
| Ethernet | `RealtekRTL8111` | 3.0.4 | Realtek NIC driver |
| Wi-Fi | `ForbiddenItlwm` (Sequoia / Tahoe) | 0.8.0-alpha.2 | Intel AX200 Wi-Fi + AWDL / AirDrop (based on AirportItlwm, retropineaple) |
| | `BTLEAdvFixup` (Sequoia / Tahoe) | 0.9.15 | BLE advertising / IRK fix (companion to ForbiddenItlwm, `-btleadv*` flags) |
| Bluetooth | `IntelBluetoothFirmware` | 2.5.2 | Intel Bluetooth firmware (**emulatorchen fork**, not the official build) |
| | `BlueToolFixup` (fix build) | 2.7.3 | AirPods A2DP no-sound fix ⚠️ do not update, see below |
| | `IntelBTPatcher` | — | **Removed**: hooks the same function as BTLEAdvFixup and must stay disabled |
| USB | `USBMap` | 1.1 | Pre-generated USB map for this machine |
| | `USBWakeFixup` | 1.0 | With `SSDT-USBW.aml` and `acpi-wake-type`, lights the display after USB wake |
| | `GenericUSBXHCI` | — | **Removed** (used by the old iGPU branch; this branch uses AMDXHCIPreflight) |
| Storage | `NVMeFix` | 1.1.3 | NVMe power management (APST) fix, see below |
| | `PC611Probe` | 1.2.9 | SK hynix PC611 (1C5C:1639) NVMe MSI-X compatibility fix, see below |
| | `CtlnaAHCIPort` | 341.0.2 | AMD AHCI SATA support |
| Input | `VoodooPS2Controller` | 2.3.7 | PS/2 keyboard (only the Keyboard plugin enabled; Mouse / Trackpad / VoodooInput plugins disabled) |
| | `VoodooI2C` + `VoodooI2CHID` | 2.9.1 / 1.0 | I2C trackpad (with VoodooGPIO / VoodooInput / VoodooI2CServices plugins) |
| Misc | `YogaSMC` | 1.5.3 | Lenovo Fn hotkeys |
| | `ECEnabler` | 1.0.6 | Full EC field reads, battery status fix |
| | `AMFIPass` | 1.4.1 | AMFI relaxer (MinKernel 24.0.0, with `-amfipassbeta`) |
| | `NMTrust` | 1.0.0 | NullMoth: on Tahoe (MinKernel 25.0.0) keeps code signing on and only lets the NVIDIA driver files through |

> Obsolete kexts have been removed from this branch: `NootedRed`, `GenericUSBXHCI`, `Innie`, `IntelBTPatcher`, `NMVegaAPU`, `PC611ProbeLegacy` (Big Sur only), and the Ventura / Sonoma builds of `ForbiddenItlwm` / `BTLEAdvFixup`. The old iGPU setup and its kexts live on `legacy-igpu`.

## Kexts that must NOT follow upstream updates

These kexts are modified, third-party forks or custom builds for this machine; **updating them loses the fix / mapping and breaks functionality**:

| Kext | Reason |
|:---|:---|
| `BlueToolFixup.kext` 2.7.3 | Fix build from [BlueToolFixup-FixA2DP](https://github.com/hexxyan/BlueToolFixup-FixA2DP) with the A2DP clock-read patch; the official build lacks it and AirPods go silent again (the companion `-btlfxa2dpcheck` stops helping) |
| `IntelBluetoothFirmware.kext` 2.5.2 | Third-party fork from [emulatorchen/IntelBluetoothFirmware](https://github.com/emulatorchen/IntelBluetoothFirmware) fixing HID connections; only follow that fork |
| `ForbiddenItlwm-*.kext` / `BTLEAdvFixup-*.kext` 0.8.0-alpha.2 / 0.9.15 | Per-macOS-version AWDL / AirDrop builds from [retropineaple/ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm); each macOS version needs its matching build — update the whole set |
| `PC611Probe.kext` 1.2.9 | custom self-developed build for this machine from [Emilelu/PC611Probe](https://github.com/Emilelu/PC611Probe) |
| `AMDXHCIPreflight.kext` 3.1.1 | self-developed xHCI preflight kext from [Emilelu/amdxhci-preflight](https://github.com/Emilelu/amdxhci-preflight) |
| `NMTrust.kext` 1.0.0 | NullMoth driver-ecosystem companion (Tahoe code-signing allowlist); update together with the driver |
| `USBWakeFixup.kext` 1.0 | [osy/USBWakeFixup](https://github.com/osy/USBWakeFixup), paired with `SSDT-USBW.aml` |
| `USBMap.kext` 1.1 | **pre-generated map for this machine** exported from USBToolBox, not an upstream release |
| `CtlnaAHCIPort` / `AppleMCEReporterDisabler` | community builds with no official release channel; keep as is |

## Updatable kexts

The remaining kexts (Lilu, the VirtualSMC family, AppleALC, SimpleHDA, AMFIPass, RealtekRTL8111, NVMeFix, VoodooI2C, VoodooPS2Controller, YogaSMC, ECEnabler, BrightnessKeys, ForgedInvariant, SMCProcessorAMD, RestrictEvents, etc.) can follow upstream releases; after updating, verify `BundlePath` and version comments in `config.plist`. Versions in this repository are as of 2026-12-23 (see table above).

## PC611Probe (MSI-X fix for the factory PC611)

[PC611Probe](https://github.com/Emilelu/PC611Probe) (v1.2.9) fixes the MSI-X interrupt compatibility issue of the SK hynix PC611 (`1C5C:1639`, HFS512GD9TNI-L2A0B) on macOS: it configures MSI-X before `IONVMeFamily`, so `IOPCIFamily` cannot resolve interrupts as legacy / MSI early and time out the Identify; on failure it clears `interruptVectorsResolved` and retries, with a Lilu runtime route as fallback.

- **macOS 15 / 26 use `PC611Probe.kext`** (MinKernel 21+, including the Tahoe 25 deferred path: the early probe only removes `built-in`, and MSI-X configuration is deferred to `IONVMeController::CreateDeviceInterrupt` to avoid racing the shared `IOPCIMessagedInterruptController`).
- Diagnostics: NVRAM variables `PC611ProbeState` / `PC611ProbePrev` (`nvram -p | grep PC611Probe`); boot flags `-pc611poff` to disable and `-pc611pdbg` for debug logging; requires Lilu to load first.
- The Big Sur-only `PC611ProbeLegacy.kext` has been removed from this branch.
- The factory PC611 is handled in any slot by PC611Probe; swapping to a compatible WD / Samsung drive needs no extra action.

## Is NVMeFix needed?

**Keep it.** The system disk (WD SN570) is a non-Apple NVMe; NVMeFix provides its APST power-management fix and lowers the chance of NVMe drop-outs / panics around sleep and wake. It does not conflict with PC611Probe and costs nothing noticeable.
