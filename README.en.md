# Hackintosh-EFI-Legion5-15ARH05-R7000-2020

> Language: English (this page) | [中文](./README.md)

> ⚠️ **Archived branch (`legacy-igpu`, no longer maintained)**: this branch keeps only the old iGPU (NootedRed) setup, supporting macOS 10.15–26. The current mainline is [`main`](https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/tree/main): NVIDIA GTX 1650 discrete-only (dGPU-only), macOS 15 / 26 only, AirDrop working (4K 152Hz 12-bit, internal HiDPI, etc.). BIOS mode, config and kexts are not interchangeable with main.

OpenCore EFI dedicated to the Lenovo Legion R7000 2020 (China model; sold internationally as the Lenovo Legion 5 15ARH05, AMD Ryzen 7 4800H) — OpenCore 1.0.9 dev, deeply tuned from SimpleKaruzi's EFI, aiming to work out of the box.

> The **Ryzen 5 4600H** variant and the **R7000P 2020** differences are covered in [docs/Models.en.md](./docs/Models.en.md).

- **Supported range**: tested Catalina (10.15) – Tahoe (26); Mojave (10.14) is theoretically supported, untested.
- Installation screenshots per macOS version: [Screenshots](./Screenshots).

> ⚠️ **Generate your own SMBIOS with OCAT before first use.** The shipped config has its identity blanked (`SystemSerialNumber` / `MLB` / `SystemUUID` empty, `ROM` zero-length). Booting it as-is makes Setup Assistant crash, then the machine powers off or reboots. Use [OCAT (OCAuxiliaryTools)](https://github.com/ic005k/OCAuxiliaryTools) to generate a fresh set for `MacBookPro16,2` into `PlatformInfo → Generic`, or fill in a valid serial plus a 6-byte ROM (the wired NIC MAC). Keep the identity local and never commit it back.

## Documentation

| Doc | Content |
|:---|:---|
| [docs/Compatibility.en.md](./docs/Compatibility.en.md) | macOS version differences at a glance, Wi-Fi driver matrix, Tahoe audio |
| [docs/Models.en.md](./docs/Models.en.md) | Models and hardware coverage (R7000 4600H / 4800H, R7000P 2020) and the switching tool |
| [docs/KnownIssues.en.md](./docs/KnownIssues.en.md) | Known issues & fixes (Kernel Panic, Bluetooth, stuttering, etc.) |
| [docs/Kexts.en.md](./docs/Kexts.en.md) | Kext overview, maintenance notes (⚠️ includes a must-not-update list), NVMeFix notes |
| [docs/Optional.en.md](./docs/Optional.en.md) | Optional enhancements (HiDPI, built-in microphone, essential scripts, etc.) |
| [docs/Sleep.en.md](./docs/Sleep.en.md) | Sleep & wake: survey, candidates and the verified final solution |
| [docs/Bluetooth.en.md](./docs/Bluetooth.en.md) | Dual-boot Bluetooth: importing Windows pairing keys into macOS (classic + BLE UUID/address sync, troubleshooting; MagicPairing rotation and 0xFC31 address route) |

> All docs exist in both languages; every page carries a language switcher. Links for issue fixes and tools are inlined at the matching doc entries.

## Choosing a config

The repository ships two main configs (Big Sur has been folded into the default one), plus a pre-generated `config-4600H.plist` for the 4600H. **Rename the chosen file to `config.plist` before use**:

| Config | Applies to | Key differences |
|:---|:---|:---|
| `config_Mojave2Catalina.plist` | Mojave (10.14) – Catalina (10.15) | Enables `SSDT-Disable_XHC0.aml` to disable the second XHCI controller; `XhciPortLimit` on, no USB injection kext (AMDXHCIPreflight loads from Catalina); SecureBootModel = `Default`; boot-args omit `itlwm_he=1`, `-btleadv` and `ipc_control_port_options=0` |
| `config.plist` (default) | Big Sur (11.x) – Tahoe (26.x) | Pre-generated `USBMap.kext` injection for all versions; `XhciPortLimit` on; `AMDXHCIPreflight` xHCI pre-initialisation; SecureBootModel = `Disabled` |

> For the 4600H (6-core) use the pre-generated `EFI/OC/config-4600H.plist` (rename it to `config.plist`), or run `python3 tools/set-model.py EFI/OC/config.plist --cpu 4600H`; see [docs/Models.en.md](./docs/Models.en.md).

> Factory drive slot (GPP1): macOS 11 (Big Sur) is handled by the default-enabled `PC611ProbeLegacy.kext`, macOS 12–26 by `PC611Probe.kext` (self-developed MSI-X fix); on 10.14–10.15 the drive is unusable (but does not panic). `SSDT-Disable_NVMe_GPP1.aml` is disabled by default in both configs — enable it manually only if you truly need the slot blocked.

### Installation: temporarily disable NootedRed

**For a fresh system install, disable `NootedRed.kext` first**: set its `Enabled` to `false` under config `Kernel → Add`, then flip it back to `true` and reboot once you reach the desktop.

It must stay enabled in daily use — the iGPU driver depends on it.

## BIOS setup

- **Pure UEFI boot, CSM disabled (i.e. not Legacy Support)**
- **Enable** Switchable Graphics (dual-GPU switching)
- UMA Frame Buffer Size ≥ **1G**
- **Disable** Secure Boot; AMD SVM and TPM may be turned off as well (no impact either way)

## NVMe compatibility

The factory SK hynix PC611 (`1C5C:1639`, HFS512GD9TNI-L2A0B) is not in macOS's native support list: macOS 11–15 hits an Identify-timeout panic, and macOS 26 can also hit an Identify timeout because of MSI-X interrupt configuration ordering. This branch uses the self-developed [Emilelu/PC611Probe](https://github.com/Emilelu/PC611Probe) (v1.2.9).

- macOS 12–26: `PC611Probe.kext` (MinKernel 21.0.0) configures MSI-X before `IONVMeFamily` runs, clears `interruptVectorsResolved` and retries on failure, and installs a Lilu runtime route as fallback (macOS 26 uses the deferred `IONVMeController::CreateDeviceInterrupt` path).
- macOS 11 (Big Sur): `PC611ProbeLegacy.kext` (MinKernel 20.0.0 / MaxKernel 20.99.99) frees and reallocates MSI-X vectors through `IOPCIFamily`; it does not need Lilu. The path is based on the open-source implementation and was not verified on real macOS 11 hardware.
- 10.14–10.15 fall below the minimum kernel (not loaded): the factory drive is unusable there, but does not panic.
- Slot-independent: the factory PC611 is handled by PC611Probe wherever it sits.
- Diagnostics: `nvram -p | grep PC611Probe` (`PC611ProbeState` / `PC611ProbePrev`); boot arguments `-pc611poff` disables, `-pc611pdbg` enables debug logging.
- `SSDT-Disable_NVMe_GPP1.aml` (blocks the GPP1 slot) is disabled by default in both configs — enable it manually only if you truly need the slot blocked.
- Swapping in WD, Samsung or other compatible drives requires no action either.

## boot-args

```
-v debug=0x100 keepsyms=1 ipc_control_port_options=0 -lilubetaall -amfipassbeta -vi2c-force-polling alcid=101 -btlfxa2dpcheck itlwm_he=1 -btleadv
```

| Argument | Purpose |
|:---|:---|
| `-v debug=0x100 keepsyms=1` | Verbose boot log and kernel debug symbols for troubleshooting |
| `ipc_control_port_options=0` | Improves Electron app compatibility |
| `-lilubetaall` | Allows Lilu and its plugins to load on every macOS version |
| `-amfipassbeta` | Allows AMFIPass to load (used with OCLP-MOD) |
| `-vi2c-force-polling` | Forces polling for the I2C trackpad |
| `alcid=101` | Audio layout-id injection |
| `-btlfxa2dpcheck` | Fixes Intel Bluetooth + AirPods no sound (Monterey+) |
| `itlwm_he=1` | Enables Wi-Fi 6 (HE) mode for the Intel AX200 |
| `-btleadv` | ForbiddenItlwm / BTLEAdvFixup: AirDrop and Bluetooth LE advertising (Ventura / Sonoma 14.4+ / Sequoia 15.2+ / Tahoe; BTLEAdvFixup takes over from IntelBTPatcher, keep the fixed BlueToolFixup) |

The two configs' boot-args differ only by `itlwm_he=1`, `-btleadv` and `ipc_control_port_options=0` (useless on older versions, hence omitted); everything else is identical.

## Hardware

Below is the test machine (R7000 2020, 4800H + GTX 1650 + swapped LQ156T1JW05); for the 4600H and R7000P 2020 differences see [docs/Models.en.md](./docs/Models.en.md).

| Component | Model / Name | Notes |
|:---|:---|:---|
| Mainboard | LENOVO LNVNB161216 | AMD-platform laptop (international model: Lenovo Legion 5 15ARH05) |
| BIOS | EUCN41WW (2023-09-20) | UEFI, Secure Boot disabled in BIOS setup |
| CPU | AMD Ryzen 7 4800H (Renoir) | 8 cores / 16 threads |
| Discrete GPU | NVIDIA GeForce GTX 1650 | No official macOS driver; daily use keeps it blocked via `SSDT-Disable_GPU_GPP0.aml`. The community driver lives on the [main branch](https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/tree/main): NVIDIA GTX 1650 discrete-only, macOS 15 / 26 only, AirDrop working (4K 152Hz 12-bit, internal HiDPI, brightness), driver branch `feat/r7000-vram-mode6` |
| iGPU | AMD Radeon(TM) Graphics (Renoir) | Unlocked via UMAF with VRAM set to 4G (NootedRed needs at least 512M, ≥1G recommended) |
| Internal display | LQ156T1JW05 | 2560x1440 @ 165Hz, wired to the iGPU (swapped by the author); EDID removed from the default config — inject your own panel's EDID, see [docs/Models.en.md](./docs/Models.en.md) |
| Ethernet | Realtek RTL8168/8111 | Device ID `10EC-8168` |
| Wi-Fi | Intel Wi-Fi 6 AX200 | Device ID `8086-2723` |
| Bluetooth | Intel Wireless Bluetooth | Device ID `8087-0029`; both the AirPods no-sound and HID connection issues are fixed (see [KnownIssues.en.md](./docs/KnownIssues.en.md#2-intel-bluetooth-airpods-no-sound-fixed)) |
| Audio | Realtek ALC257 | Device ID `10EC-0257`, layout-id = 101 |
| NVMe SSD (factory) | SK hynix HFS512GD9TNI-L2A0B (PC611) | Not natively supported by macOS; handled by `PC611Probe.kext` (12–26) / `PC611ProbeLegacy.kext` (11) by default (see below) |
| NVMe SSD (added) | WD Blue SN570 500GB | System disk |
| Trackpad | SYNA2BA6 | I2C HID, driven by VoodooI2C in polling mode |
| Keyboard | PS/2 (FUJ7401) | Driven by VoodooPS2Controller |

## New driver solutions & sources

| Item | Source |
|:---|:---|
| AirportItlwm 2.3.0 builds (official itlwm, Mojave – Sonoma 14.3) | <https://github.com/OpenIntelWireless/itlwm/releases> |
| ForbiddenItlwm 0.8.0-alpha.2 / BTLEAdvFixup 0.9.15 (Wi-Fi + AWDL / AirDrop and Bluetooth LE advertising for Ventura 13.7.8, Sonoma 14.4+, Sequoia 15.2+ and Tahoe) | <https://github.com/retropineaple/ForbiddenItlwm> |
| SimpleHDA: restores AppleHDA removed in Tahoe (laobamac) | <https://github.com/laobamac/SimpleHDA> |
| PC611Probe: SK hynix PC611 NVMe MSI-X compatibility fix (self-developed) | <https://github.com/Emilelu/PC611Probe> |
| AMDXHCIPreflight: Renoir xHCI pre-initialisation (self-developed) | <https://github.com/Emilelu/amdxhci-preflight> |
| New pre-generated USB mapping idea (win10Q, Bilibili video) | <https://www.bilibili.com/video/BV1YK9XBqEbK/> |
| IntelBluetoothFirmware third-party fork (fixes HID connections; do not use the official build) | <https://github.com/emulatorchen/IntelBluetoothFirmware> |
| nullmoth/nvidia-macos-driver: NVIDIA community driver (Turing and newer; the new main branch uses the dGPU-only setup) | <https://github.com/nullmoth/nvidia-macos-driver> |
| ↳ driver branch `feat/r7000-vram-mode6` and upstream PR #804 (DSC/HBR2, RM vblank fallback, docs) | <https://github.com/Emilelu/nvidia-macos-driver/tree/feat/r7000-vram-mode6> · <https://github.com/nullmoth/nvidia-macos-driver/pull/804> |
| ↳ main branch (NVIDIA GTX 1650 dGPU-only, macOS 15 / 26) | <https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/tree/main> |

## Afterword

From Chameleon to Clover, from Clover to OpenCore.
From Yosemite to Tahoe.

Ten years ago, when I first touched Hackintosh as a primary schooler, the machine I toyed with was a Lenovo IdeaPad Y460N. It did not support UEFI boot, so Chameleon was the only option — or Clover by emulating an EFI. Back then, getting a usable Hackintosh running was already a delight.

The devices kept changing since, from Intel platforms to AMD, always laptops, each one used for Hackintosh experiments and research.

Apple Silicon has gone through several generations now, and the age of Hackintosh is drawing to a close. With macOS Tahoe 26, the puzzle I have been assembling for ten years finally got its last piece.

**This post commemorates ten years of my youth, and marks a perfect full stop.**

Thanks to every open-source developer along the way — without their selfless work, Hackintosh would not be where it is.

Hackintosh may be dying, but tinkering lives forever.

May this EFI help those who are still holding the line.

---

*This EFI covers all known issue fixes so far. With so many macOS version differences, make sure to pick the matching config file. For new problems, Issues & Pull Requests are welcome.*
