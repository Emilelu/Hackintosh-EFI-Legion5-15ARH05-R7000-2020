# Hackintosh-EFI-Legion5-15ARH05-R7000-2020

> Language: English (this page) | [中文](./README.md)

OpenCore EFI dedicated to the Lenovo Legion R7000 2020 (China model; sold internationally as the Lenovo Legion 5 15ARH05, AMD Ryzen 7 4800H) — **main branch, NVIDIA GTX 1650 discrete-only (dGPU-only)**, both displays driven by the GTX 1650. OpenCore 1.0.9 dev.

> The **Ryzen 5 4600H** variant and the **R7000P 2020** (RTX 2060 / GTX 1650Ti) share this EFI; differences and the switching tool are covered in [docs/Models.en.md](./docs/Models.en.md).

- **Supported range**: **macOS 15 Sequoia and macOS 26 Tahoe only** (these two major versions only; no 10.15–14, no iGPU / NootedRed).
- **AirDrop works**: Wi-Fi uses ForbiddenItlwm (AWDL) + BTLEAdvFixup, with the current AWDL coexistence boot-args.
- **Known remaining issue**: intermittent kernel panic, **suspected to be related to PCIe device interrupts, not confirmed yet**, still under long-term investigation — see [docs/KnownIssues.en.md](./docs/KnownIssues.en.md).
- **Known limitation**: with SIP disabled macOS system updates cannot complete; updating requires re-enabling SIP, but then the NVIDIA GPU driver stops working — see [docs/KnownIssues.en.md](./docs/KnownIssues.en.md).
- The old iGPU (NootedRed) setup lives on the [`legacy-igpu`](https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/tree/legacy-igpu) branch, supporting macOS 10.15–26, **archived and no longer maintained**.
- Installation screenshots: [Screenshots](./Screenshots) (Sequoia / Tahoe).

> ⚠️ **Generate your own SMBIOS with OCAT before first use.** The shipped config has its identity blanked (`SystemSerialNumber` / `MLB` / `SystemUUID` empty, `ROM` zero-length). Booting it as-is makes Setup Assistant crash, then the machine powers off or reboots. Use [OCAT (OCAuxiliaryTools)](https://github.com/ic005k/OCAuxiliaryTools) to generate a fresh set for `MacBookPro16,2` into `PlatformInfo → Generic`, or fill in a valid serial plus a 6-byte ROM (the wired NIC MAC). Keep the identity local and never commit it back.

## Documentation

| Doc | Content |
|:---|:---|
| [docs/Compatibility.en.md](./docs/Compatibility.en.md) | macOS 15 / 26 differences, ForbiddenItlwm (AirDrop) matrix, Tahoe audio |
| [docs/Models.en.md](./docs/Models.en.md) | Models and hardware coverage (R7000 4600H / 4800H, R7000P 2020) and the switching tool |
| [docs/KnownIssues.en.md](./docs/KnownIssues.en.md) | Known issues & fixes (intermittent panic under investigation, Bluetooth, stutter, etc.) |
| [docs/Kexts.en.md](./docs/Kexts.en.md) | Kext overview, versions, maintenance notes (must-not-update list), PC611Probe notes |
| [docs/Optional.en.md](./docs/Optional.en.md) | Optional enhancements (HiDPI, boot menu, built-in microphone, scripts, etc.) |
| [docs/NVIDIA-GTX1650-4K152.md](./docs/NVIDIA-GTX1650-4K152.md) | NVIDIA driver, external 4K 152Hz 12-bit, internal HiDPI, brightness, known limits (Chinese) |
| [docs/NVIDIA-INSTALL.md](./docs/NVIDIA-INSTALL.md) | NVIDIA driver installation guide (GitHub Actions package, manual install, verify, uninstall, updates; Chinese) |
| [docs/hidpi/README.md](./docs/hidpi/README.md) | Internal hidden HiDPI modes (override plist + FineDisplay, Chinese) |
| [docs/Sleep.en.md](./docs/Sleep.en.md) | Sleep & wake: verified final solution and survey |
| [docs/Bluetooth.en.md](./docs/Bluetooth.en.md) | Dual-boot Bluetooth: importing Windows pairing keys into macOS (classic + BLE UUID/address sync, troubleshooting; MagicPairing rotation and 0xFC31 address route) |

> Core docs exist in both languages: [README.md](./README.md) and `docs/*.en.md`, with a language switcher on each page; the NVIDIA and HiDPI docs are currently Chinese only.

## Branches and rollback

| Branch | Setup | Supported macOS | Status |
|:---|:---|:---|:---|
| `main` (this branch) | NVIDIA GTX 1650 discrete-only (dGPU-only) | macOS 15 / 26 | Maintained |
| `legacy-igpu` | iGPU + NootedRed (hybrid mode) | macOS 10.15–26 | Archived, unmaintained |

The two pre-reorganisation branch heads are kept as tags: `backup/2026-12-23-main` and `backup/2026-12-23-experimental-nvidia-gtx1650`, so you can roll back at any time.

## Driver requirements (NVIDIA)

This EFI only provides the OpenCore side (boot-args, SIP, `IONDRVSupport` block, `NMTrust`, etc.); the NVIDIA driver itself is installed separately:

- Driver repo: [Emilelu/nvidia-macos-driver](https://github.com/Emilelu/nvidia-macos-driver) branch `feat/r7000-vram-mode6` (based on [nullmoth/nvidia-macos-driver](https://github.com/nullmoth/nvidia-macos-driver), upstream PR [#804](https://github.com/nullmoth/nvidia-macos-driver/pull/804)); changes and measurements: [docs/NVIDIA-GTX1650-4K152.md](./docs/NVIDIA-GTX1650-4K152.md); full installation steps: [docs/NVIDIA-INSTALL.md](./docs/NVIDIA-INSTALL.md); automated build: driver repo [Actions workflow](https://github.com/Emilelu/nvidia-macos-driver/blob/feat/r7000-vram-mode6/.github/workflows/build-r7000-package.yml).
- Related projects: [GeekAudio/nvidia-macos-driver](https://github.com/GeekAudio/nvidia-macos-driver) (GeekAudio's integrated build based on NullMoth, with a full installer package and update app, for macOS 15 / 26 x86_64); [GeekAudio/NVControl](https://github.com/GeekAudio/NVControl) (native macOS control panel, menu-bar GPU monitor and RTX benchmark for `nvidia-macos-driver-nvk`).
- The driver kexts are installed to `/Library/Extensions` (by the 1401 app or the driver repo's `install.sh`) — **do not** inject them from `EFI/OC/Kexts`; `NMTrust.kext` keeps code signing on under Tahoe and only lets the driver files through.
- The boot-picker entries `1401: Remove NVIDIA driver` and `1401: Start once without NVIDIA driver` (`NullMothSafe.efi`) remove the driver or boot once without it; `OpenShell.efi` + `startup.nsh` dump ACPIVIEW tables.
- `nvrmfb_vram_sysmem=6` is set by the macOS-side LaunchDaemon `com.emilelu.nvaccel-wait.plist` (not part of this EFI repository).

## BIOS setup

- **Pure UEFI boot, CSM disabled (i.e. not Legacy Support)**
- **Disable Switchable Graphics / set Discrete Graphics only (dGPU-only)**
- **Disable Secure Boot**; AMD SVM and TPM may be left off (no impact)

## Configuration

The main config is a single `config.plist` (for macOS 15 / 26; the old `config_Mojave2Catalina.plist` lives on `legacy-igpu`), plus a pre-generated `config-4600H.plist` for the 4600H.

- For the 4600H (6-core) use the pre-generated `EFI/OC/config-4600H.plist` (rename it to `config.plist`), or run `python3 tools/set-model.py EFI/OC/config.plist --cpu 4600H` to switch the core-count patches and `revcpuname`; see [docs/Models.en.md](./docs/Models.en.md).
- SMBIOS identity is blanked; generate your own with OCAT first.
- `csr-active-config = 0x77` (Data `77000000`): the currently tested value; it lowers SIP protection and prevents macOS system updates. Updating requires re-enabling SIP (the GPU driver stops working then); switch back afterwards — see [docs/KnownIssues.en.md](./docs/KnownIssues.en.md).
- `Kernel → Block` enables `com.apple.iokit.IONDRVSupport` (Exclude) so the firmware framebuffer does not take display index 0.
- `Misc → Security → ScanPolicy = 0` (all filesystems, Windows/Linux entries appear too); `Timeout = 5`, `ShowPicker = true`, `AllowSetDefault = true` (`Ctrl+Enter` in the picker sets the default).
- Boot UI: OpenCanopy (`PickerMode = External`) + `HfsPlus` / `OpenRuntime` / `btrfs_x64` / `OpenLinuxBoot` / `ResetNvramEntry` / `ToggleSipEntry`.

## boot-args

The full boot-args in the current `config.plist` (the config is authoritative):

```
-v debug=0x100 keepsyms=1 ipc_control_port_options=0 -lilubetaall -amfipassbeta -vi2c-force-polling alcid=101 -btlfxa2dpcheck itlwm_he=1 -ibtcompatbeta revpatch=sbvmm,cpuname nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 nvrmsettle=10000 -btleadv -btleadvnodupfilter -itlawdlamsdurx -itlawdlamsdutx -btleadvlocalkeys -btleadvirklist nvrmacpibl=1 nvmaxbpc=12 -itllog nvfbhidpi=1 -itlawdlnocoexmulti -itlawdlnollw -itlawdlnortgshare -itlawdlnosearch6 itlawdlsched=0
```

| Argument | Purpose |
|:---|:---|
| `-v debug=0x100 keepsyms=1` | Verbose log and kernel symbols for panic debugging |
| `ipc_control_port_options=0` | Improves Electron compatibility (also required by the NVIDIA driver) |
| `-lilubetaall` | Allows Lilu and plugins to load on every macOS version |
| `-amfipassbeta` | Allows AMFIPass to load |
| `-vi2c-force-polling` | Forces polling for the I2C trackpad |
| `alcid=101` | Audio layout-id |
| `-btlfxa2dpcheck` | Fixes Intel Bluetooth + AirPods no sound |
| `itlwm_he=1` | Enables Wi-Fi 6 (HE) mode on the Intel AX200 |
| `-ibtcompatbeta` | IntelBluetoothFirmware (emulatorchen fork) compatibility flag |
| `revpatch=sbvmm,cpuname` | RestrictEvents: CPU name and related fixes |
| `nvfb=1 nvaccel=1 nvfbheads=4` | NVIDIA framebuffer / accelerator / 4 display heads |
| `-nvkmsnosmooth` | NVIDIA driver behaviour parameter (see driver repo) |
| `amfi_get_out_of_my_way=0x1 amfi=0x80` | Relaxes AMFI so WindowServer can load NVMTLDriver.bundle |
| `nvrmsettle=10000` | NVIDIA driver start-up settle parameter |
| `nvrmacpibl=1` | Enables the ACPI NBCI backlight patch; internal brightness works and persists |
| `nvmaxbpc=12` | Allows 12 bpc for external 4K 152Hz 12-bit |
| `nvfbhidpi=1` | Generates the hidden internal HiDPI modes |
| `-btleadv -btleadvnodupfilter -btleadvlocalkeys -btleadvirklist` | ForbiddenItlwm / BTLEAdvFixup: AirDrop, BLE advertising and Instant Hotspot fixes |
| `-itlawdlamsdurx -itlawdlamsdutx` | ForbiddenItlwm: AWDL scheduling parameters |
| `-itlawdlnocoexmulti -itlawdlnollw -itlawdlnortgshare -itlawdlnosearch6 itlawdlsched=0` | Wi-Fi / AWDL coexistence tuning: keeps AirDrop usable while normal Wi-Fi stays on channel 149 |
| `-itllog` | itlwm debug logging (can stay for troubleshooting) |

> Do not add `nvfbhotplugpoll` (it re-sets the mode every 2 s and blacks out the internal panel). Before updating macOS, follow the ForbiddenItlwm upstream advice: boot once without `-btleadv` and its other flags, or an incremental update may fail.

## AirDrop and Wi-Fi

- The Intel AX200 is driven by ForbiddenItlwm 0.8.0-alpha.2 (one build each for Sequoia and Tahoe). It adds AWDL on top of AirportItlwm, so **AirDrop works** while normal Wi-Fi stays connected.
- The companion `BTLEAdvFixup` 0.9.15 (Sequoia / Tahoe) handles BLE advertising / IRK for AirDrop discovery and Instant Hotspot.
- Coexistence tuning comes from the 12-22 sync commit: AirDrop stays enabled while normal Wi-Fi stays on channel 149 (single stream ≈240 Mbps, 8 streams ≈344 Mbps, ping ≈2 ms); `itlwm_he=1` is kept (11ax ≈720 Mbps).

## Hardware

Below is the test machine (R7000 2020, 4800H + GTX 1650 + swapped LQ156T1JW05); for the 4600H and R7000P 2020 differences see [docs/Models.en.md](./docs/Models.en.md).

| Component | Model / Name | Notes |
|:---|:---|:---|
| Mainboard | LENOVO LNVNB161216 | AMD-platform laptop (international model: Lenovo Legion 5 15ARH05) |
| BIOS | EUCN41WW (2023-09-20) | UEFI, Secure Boot disabled in BIOS setup |
| CPU | AMD Ryzen 7 4800H (Renoir) | 8 cores / 16 threads |
| Discrete GPU | NVIDIA GeForce GTX 1650 | The only display GPU on this branch, driven by [Emilelu/nvidia-macos-driver](https://github.com/Emilelu/nvidia-macos-driver) `feat/r7000-vram-mode6` |
| iGPU | AMD Radeon(TM) Graphics (Renoir) | Unused in discrete-only mode; NootedRed is not loaded on this branch |
| Internal display | LQ156T1JW05 | 2560x1440 @ 165Hz (swapped by the author); wired directly to the GTX 1650 |
| Ethernet | Realtek RTL8168/8111 | Device ID `10EC-8168` |
| Wi-Fi | Intel Wi-Fi 6 AX200 | Device ID `8086-2723`, ForbiddenItlwm + BTLEAdvFixup |
| Bluetooth | Intel Wireless Bluetooth | Device ID `8087-0029`; AirPods no-sound and HID issues fixed (see KnownIssues) |
| Audio | Realtek ALC257 | Device ID `10EC-0257`, layout-id = 101 |
| NVMe SSD (factory) | SK hynix HFS512GD9TNI-L2A0B (PC611) | MSI-X compatibility handled by `PC611Probe.kext` 1.2.9 |
| NVMe SSD (added) | WD Blue SN570 500GB | System disk |
| Trackpad | SYNA2BA6 | I2C HID, VoodooI2C polling mode |
| Keyboard | PS/2 (FUJ7401) | VoodooPS2Controller |

## Test status (macOS 26.7.4, driver 3.4.1 + `feat/r7000-vram-mode6`)

| Scenario | Result |
|:---|:---|
| Internal 2560x1440@165 | Works; brightness adjustable and persisted (`nvrmacpibl=1` + NBCI ACPI patch) |
| Internal HiDPI | Works: hidden WindowServer modes via the 12-byte desktop-size override + `nvfbhidpi=1`, switched with the FineDisplay CLI — see [docs/hidpi](./docs/hidpi/README.md) |
| External HKC G28XR 3840x2160@152 | Works, 12-bit RGB (HBR2 + DSC 199 bpp, `nvmaxbpc=12`) |
| Hot-plug | Works |
| AirDrop | Works (ForbiddenItlwm AWDL + BTLEAdvFixup) |
| Sleep / wake | Verified S3 wake solution installed (SSDT-USBW + USBWakeFixup + acpi-wake-type), see [docs/Sleep.en.md](./docs/Sleep.en.md) |
| Known issue | Intermittent kernel panic, suspected PCIe device interrupt related, unconfirmed, under investigation |

Known limits: after boot both panels sometimes fall back to 60 Hz and need 165/152 selected again; HiDPI is 2x backing then scaled (1152x648 ~152 fps, 1920x1080 ~146, 2560x1440 ~135); for Safari testufo on the external display turn off the "Prefer Page Rendering Updates near 60fps" feature flag; **do not add `nvfbhotplugpoll`**.

## Sources and credits

| Item | Source |
|:---|:---|
| NVIDIA driver (Turing+, Metal) | [nullmoth/nvidia-macos-driver](https://github.com/nullmoth/nvidia-macos-driver) · this machine's branch [Emilelu/nvidia-macos-driver `feat/r7000-vram-mode6`](https://github.com/Emilelu/nvidia-macos-driver/tree/feat/r7000-vram-mode6) · upstream PR [#804](https://github.com/nullmoth/nvidia-macos-driver/pull/804) |
| ForbiddenItlwm (AirDrop / AWDL for Intel Wi-Fi) | [retropineaple/ForbiddenItlwm](https://github.com/retropineaple/ForbiddenItlwm) |
| BTLEAdvFixup | shipped with ForbiddenItlwm (`com.retropineaple.BTLEAdvFixup` 0.9.15) |
| PC611Probe (SK hynix PC611 NVMe MSI-X fix) | [Emilelu/PC611Probe](https://github.com/Emilelu/PC611Probe) |
| USBWakeFixup | [osy/USBWakeFixup](https://github.com/osy/USBWakeFixup) |
| SimpleHDA (restores AppleHDA on Tahoe) | [laobamac/SimpleHDA](https://github.com/laobamac/SimpleHDA) |
| IntelBluetoothFirmware third-party fork (HID fix) | [emulatorchen/IntelBluetoothFirmware](https://github.com/emulatorchen/IntelBluetoothFirmware) |
| BlueToolFixup fix build (AirPods A2DP) | [hexxyan/BlueToolFixup-FixA2DP](https://github.com/hexxyan/BlueToolFixup-FixA2DP) |
| Pre-generated USB mapping idea (win10Q) | <https://www.bilibili.com/video/BV1YK9XBqEbK/> |
| AMDXHCIPreflight (Renoir xHCI preflight) | [Emilelu/amdxhci-preflight](https://github.com/Emilelu/amdxhci-preflight) |
| NMTrust | NullMoth driver ecosystem (Tahoe code-signing allowlist) |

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

*This EFI covers all known issue fixes so far; one intermittent kernel panic is still under investigation (see [docs/KnownIssues.en.md](./docs/KnownIssues.en.md)). For new problems, Issues & Pull Requests are welcome.*
