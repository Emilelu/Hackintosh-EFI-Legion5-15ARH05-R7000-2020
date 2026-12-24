# Kext overview & maintenance notes

> Back to the [main README](../README.en.md)

> Language: English (this page) | [中文](./Kexts.md)

## Integrated kexts

| Category | Kext | Version | Purpose / applicability |
|:---|:---|:---|:---|
| Base | `Lilu` | 1.7.3 | Patch engine, prerequisite of every plugin |
| | `VirtualSMC` | 1.3.9 | SMC emulation (with `SMCBatteryManager` battery, `SMCLightSensor` light sensor) |
| | `SMCProcessorAMD` | 1.0.1 | VirtualSMC plugin, AMD CPU sensors |
| | `ForgedInvariant` | 1.5.0 | TSC invariant fix |
| | `AppleMCEReporterDisabler` | 1.2 | Disables MCE reporting, avoids AMD-platform Kernel Panics |
| | `RestrictEvents` | 1.1.7 | Fixes CPU name display, etc. |
| iGPU | `NootedRed` | 0.9.0 | Renoir iGPU driver (Mojave+) |
| | `BrightnessKeys` | 1.0.4 | Brightness hotkeys |
| Audio | `AppleALC` | 1.9.9 | Codec driver (`alcid=101`) |
| | `SimpleHDA` | 1.0.1 | by laobamac, restores AppleHDA removed in Tahoe (MinKernel 25.0.0) |
| Ethernet | `RealtekRTL8111` | 3.0.0 | Realtek NIC driver |
| Wi-Fi | `AirportItlwm` (7 builds) | 2.3.0 / 2.4.0 | Matched per macOS version: ≤ Sonoma 14.3 is official 2.3.0, Sequoia/Tahoe are [laobamac](https://github.com/laobamac/itlwm/releases) 2.4.0 — see [Compatibility.en.md](./Compatibility.en.md#wi-fi-driver-matrix) |
| | `ForbiddenItlwm` (Ventura / Sonoma) | 0.8.0-alpha.2 | [retropineaple/ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm): Intel AX200 Wi-Fi + AWDL / AirDrop for Ventura 13.7.8 and Sonoma 14.4+ |
| | `BTLEAdvFixup` (Ventura / Sonoma) | 0.9.15 | Bluetooth LE advertising / IRK fix shipped with ForbiddenItlwm (`-btleadv`); replaces `IntelBTPatcher` on Ventura 13.7.8 and Sonoma 14.4+ |
| Bluetooth | `IntelBluetoothFirmware` / `IntelBTPatcher` | 2.5.2 | Intel Bluetooth firmware & patcher (**emulatorchen fork**, do not use the official build); `IntelBTPatcher` only up to Monterey (MaxKernel 21.99.99), taken over by `BTLEAdvFixup` on Ventura 13.7.8 / Sonoma 14.4+ |
| | `IntelBluetoothInjector` | 2.5.2 | ≤ Big Sur (MaxKernel 20.99.99) |
| | `BlueToolFixup` (fixed build) | 2.7.3 | Monterey+, includes the AirPods no-sound fix ⚠️ do not update, see below |
| USB | `AMDXHCIPreflight` | 3.1.1 | self-developed Renoir (1022:1639) xHCI pre-initialisation handed to the Apple driver ([Emilelu/amdxhci-preflight](https://github.com/Emilelu/amdxhci-preflight), MinKernel 19.0.0) |
| | `USBMap` | 1.1 | Pre-generated USB map (all versions; idea from win10Q), used by the default config |
| | `USBWakeFixup` | 1.0 | With `SSDT-USBW.aml` and `acpi-wake-type`, fixes the display staying dark after USB wake |
| Storage | `NVMeFix` | 1.1.4 | NVMe power management & compatibility fixes (see below) |
| | `PC611Probe` | 1.2.9 | self-developed SK hynix PC611 NVMe MSI-X compatibility fix (macOS 12–26), enabled by default, see below |
| | `PC611ProbeLegacy` | 1.2.9 | self-developed Big Sur (11) MSI-X reallocation build for PC611 (MinKernel 20 / MaxKernel 20.99.99) |
| | `CtlnaAHCIPort` / `SATA-unsupported` | 341.0.2 / 0.9.2 | SATA controller support (Big Sur+ / Catalina and below) |
| Input | `VoodooPS2Controller` | 2.3.8 | PS/2 keyboard |
| | `VoodooI2C` + `VoodooI2CHID` | 2.9.1 | I2C trackpad |
| Misc | `YogaSMC` | 1.5.3 | Lenovo Fn hotkeys |
| | `ECEnabler` | 1.0.6 | Reads full EC fields, fixes battery status |
| | `Innie` | 1.3.1 | Marks PCIe devices as internal |
| | `AMFIPass` | 1.4.1 | Allows OCLP-MOD patching (Sequoia+ with `-amfipassbeta`) |
| | `HoRNDIS` | 9.2 | Android USB tethering |

## Kexts that must NOT follow official updates

These kexts are modified builds, third-party forks or local custom products. **Updating them loses the fix / mapping and breaks functionality directly**:

| Kext | Reason |
|:---|:---|
| `BlueToolFixup.kext` 2.7.3 | Fixed build from [BlueToolFixup-FixA2DP](https://github.com/hexxyan/BlueToolFixup-FixA2DP) with the A2DP clock-read patch; the official build lacks it — replacing it makes AirPods silent again (and `-btlfxa2dpcheck` becomes useless) |
| `IntelBluetoothFirmware` / `IntelBTPatcher` / `IntelBluetoothInjector` 2.5.2 | From the [emulatorchen/IntelBluetoothFirmware](https://github.com/emulatorchen/IntelBluetoothFirmware) third-party fork, fixes HID devices failing to connect; the official build lacks the fix. Follow that fork for updates |
| `AMDXHCIPreflight.kext` 3.1.1 | self-developed xHCI preflight kext from [Emilelu/amdxhci-preflight](https://github.com/Emilelu/amdxhci-preflight) |
| `PC611Probe.kext` / `PC611ProbeLegacy.kext` 1.2.9 | self-developed PC611 NVMe MSI-X fix from [Emilelu/PC611Probe](https://github.com/Emilelu/PC611Probe) |
| `USBMap.kext` 1.1 | A **locally pre-generated USB map** exported by USBToolBox, not an upstream release (idea from win10Q) |
| `CtlnaAHCIPort` / `SATA-unsupported` / `AppleMCEReporterDisabler` | Community-maintained builds with no official release channel; keep as-is |

## Updatable kext status (checked 2026-11)

All other kexts can follow official updates. Findings:

- **Already latest**: ForgedInvariant 1.5.0, YogaSMC 1.5.3, ECEnabler 1.0.6, Innie 1.3.1, SMCProcessorAMD 1.0.1, SimpleHDA 1.0.1, HoRNDIS 9.2 (upstream dead long ago), RealtekRTL8111 3.0.4, AirportItlwm ≤ Sonoma 14.3 (= itlwm official v2.3.0, the latest release), Sequoia/Tahoe (= laobamac 2.4.0), and ForbiddenItlwm 0.8.0-alpha.2 / BTLEAdvFixup 0.9.15 (retropineaple's latest release).
- **Local is ahead of the official release** (CI builds, no downgrade needed): Lilu 1.7.3 (official 1.7.2; dortania CI is also 1.7.3), NootedRed 0.9.0 (official 0.8.10), RestrictEvents 1.1.7 (official 1.1.6), BrightnessKeys 1.0.4 (official 1.0.3), NVMeFix 1.1.4 (official 1.1.3), VoodooPS2Controller 2.3.8.
- **Updated this round**: VirtualSMC family 1.3.8 → **1.3.9** (dortania CI b5c62c2); in 2026-11 AppleALC 1.9.8 → **1.9.9** and SimpleHDA 1.0.0 → **1.0.1**, and VoodooI2C (incl. VoodooGPIO) / VoodooI2CHID / ForgedInvariant / Lilu were switched to the builds verified on the machine (version numbers unchanged).
- **OpenCore itself**: updated to **1.0.9 dev** (dortania 78d5ff8, 2026-10-23), replacing `BOOTx64.efi`, `OpenCore.efi`, `OpenRuntime.efi`, `OpenCanopy.efi`, `ResetNvramEntry.efi`; `HfsPlus.efi` stays at the OcBinaryData version. Both configs pass ocvalidate (1.0.9) — since 1.0.9 every Drivers entry requires the `HideVerbose` key, which has been added.

Update method: download from each official repository release and replace the whole `EFI/OC/Kexts/<name>.kext` directory; the config needs no change (BundlePath unchanged; if the version changes, update the Comment version stamp too). Special channels: Bluetooth follows the [emulatorchen fork](https://github.com/emulatorchen/IntelBluetoothFirmware), Sequoia/Tahoe Wi-Fi follows [laobamac/itlwm](https://github.com/laobamac/itlwm/releases), Ventura / Sonoma 14.4+ Wi-Fi and BTLEAdvFixup follow [retropineaple/ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm), NootedRed follows ChefKiss CI.

## PC611Probe / PC611ProbeLegacy (factory PC611 MSI-X fix, enabled by default)

[PC611Probe](https://github.com/Emilelu/PC611Probe) (v1.2.9) is a self-developed SK hynix PC611 (`1C5C:1639`) NVMe MSI-X interrupt compatibility fix:

- `PC611Probe.kext` (MinKernel 21.0.0, macOS 12–26): configures MSI-X before `IONVMeFamily`; on failure it clears `interruptVectorsResolved` and retries, with a Lilu runtime route as fallback. macOS 26 uses the deferred `IONVMeController::CreateDeviceInterrupt` path. Diagnostics: `nvram -p | grep PC611Probe`; `-pc611poff` disables, `-pc611pdbg` enables debug logging; needs Lilu loaded first.
- `PC611ProbeLegacy.kext` (MinKernel 20.0.0 / MaxKernel 20.99.99, macOS 11 Big Sur): frees and reallocates MSI-X vectors through `IOPCIMessagedInterruptController`; does not need Lilu. This path has not been verified on real macOS 11 hardware.
- 10.14–10.15 fall below the minimum kernel (not loaded): the factory drive is unusable there, but does not panic.
- Slot-independent: the factory PC611 is handled by PC611Probe wherever it sits.
- Update channel: [Emilelu/PC611Probe](https://github.com/Emilelu/PC611Probe).

## Is NVMeFix needed?

**Keep it**. The system disk (WD SN570) is a non-Apple NVMe; NVMeFix provides its power-management (APST) fix and lowers the chance of NVMe dropouts / panics around sleep-wake. It does not conflict with PC611Probe (enabled by default) and its overhead is negligible.
