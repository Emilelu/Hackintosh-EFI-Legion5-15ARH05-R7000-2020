# Known issues and fixes

> Back to the [main README](../README.en.md)

> Language: English (this page) | [中文](./KnownIssues.md)

## Open issue

### 1. Intermittent kernel panic (under investigation; suspected PCIe device interrupt related, unconfirmed)

- **Symptom**: occasional kernel panics during normal use; no reliable reproduction steps yet.
- **Current suspicion**: related to PCIe device interrupts, but **not confirmed**; long-term investigation is ongoing. Related lead: `PC611Probe` 1.2.9 defers MSI-X configuration on Tahoe to the `IONVMeController::CreateDeviceInterrupt` route, avoiding a possible race with the shared `IOPCIMessagedInterruptController` while other PCI devices are resolving interrupts. This is one line of investigation; whether it is directly related to the panic still needs verification.
- **Diagnostics**: the config keeps `-v debug=0x100 keepsyms=1`; on a panic, keep the report under `/Library/Logs/DiagnosticReports/` (or the panic log after reboot); `nvram -p | grep PC611Probe` shows the PC611Probe state.
- **If the machine cannot boot**: the picker entries `1401: Start once without NVIDIA driver` (boot once without the NVIDIA driver) or `1401: Remove NVIDIA driver` help recover; see "Driver requirements" in the [README](../README.en.md).

> If you hit a panic, please attach the panic report and the scenario in an Issue. Nothing here is claimed as "fixed" yet.

### 2. System updates fail with SIP disabled (mutually exclusive with the NVIDIA driver; unresolved)

- **Symptom**: to load the NVIDIA driver, `csr-active-config = 0x77` (SIP disabled / relaxed) is used. In this state macOS system updates cannot complete.
- **To update**: SIP must be re-enabled first (set `csr-active-config` back to an SIP-enabled value and make sure the NVIDIA driver is not loaded during the update); however, **once SIP is re-enabled the NVIDIA GPU driver stops working** (the driver cannot load).
- **After the update**: switch back to the SIP-disabled configuration (`77000000`) and re-enable the NVIDIA driver to get graphics back.
- In short, system updates and a working NVIDIA driver are currently mutually exclusive; this is a known limitation of the driver's SIP-disabled requirement, pending an upstream fix.

## Fixed / historical issues

### 3. macOS Tahoe 26.4+ boot kernel panic (fixed)

The first boot after a normal shutdown or restart very likely panics and needs one forced reboot. Root cause: in Darwin 25.4.0 the offset of the kernel-thread TSC check instruction moved from 0x488 to 0x490, so the old AMD kernel patch mask missed it and the patch did not apply. Updating the AMD kernel patch fixes it completely.
> Details: [AMD_Vanilla PR #215](https://github.com/AMD-OSX/AMD_Vanilla/pull/215)

### 4. Intel Bluetooth + AirPods no sound (fixed)

When macOS `bluetoothd` sets up the A2DP channel it reads the Bluetooth hardware clock (HCI Read Clock); Intel cards cannot answer or answer slowly, and after a timeout macOS drops the audio channel — "connected but silent". This EFI bundles the fixed `BlueToolFixup.kext` (v2.7.3) and adds `-btlfxa2dpcheck`.
> Verified on Tahoe 26.4.1 + AX200 + AirPods Pro 2. Details: [pcbeta thread](https://bbs.pcbeta.com/viewthread-2068319-1-1.html), [BlueToolFixup-FixA2DP](https://github.com/hexxyan/BlueToolFixup-FixA2DP)
>
> ⚠️ The bundled BlueToolFixup is a **modified build**; do not replace it with the official one — see [Kexts.en.md](./Kexts.en.md#kexts-that-must-not-follow-upstream-updates).

### 5. Intel Bluetooth HID devices cannot connect (fixed)

Bluetooth HID devices (mouse, keyboard, etc.) pair but fail to connect. Switching the Intel Bluetooth drivers to the 2.5.2 third-party fork of [emulatorchen/IntelBluetoothFirmware](https://github.com/emulatorchen/IntelBluetoothFirmware), with the fixed BlueToolFixup 2.7.3 and `-btlfxa2dpcheck`, fixes it.
> BLE advertising / IRK on this branch is handled by `BTLEAdvFixup` 0.9.15; `IntelBTPatcher.kext` hooks the same function as BTLEAdvFixup and has been **removed** (do not re-enable it).
>
> ⚠️ IntelBluetoothFirmware is a **third-party fork**; do not replace it with the official build — see [Kexts.en.md](./Kexts.en.md#kexts-that-must-not-follow-upstream-updates).

### 6. Occasional boot hang (historical issue of the old setup)

An occasional hang during boot on the old iGPU setup: press any key to resume, or force a reboot. The old branch suspected the AMD dual XHCI controller; it used a pre-generated USB map (`USBMap.kext`). This branch additionally uses `AMDXHCIPreflight` 3.1.1 (Renoir xHCI pre-initialisation). If it still happens, recover as above and keep the logs.

### 7. macOS Tahoe stutter (Spotlight indexing)

A common cause of Finder / context-menu / app-launch stutter on Tahoe is the Spotlight indexer (`mds`). Mitigations:

- Temporary: `sudo mdutil -a -i off`, and add `/Applications` to the Privacy exclusions in Spotlight settings.
- Permanent (disable SIP in Recovery first):
  ```bash
  sudo launchctl unload -w /System/Library/LaunchDaemons/com.apple.metadata.mds.plist
  sudo rm -rf /.Spotlight-V100
  ```
- Cost: no system-wide search; use a third-party tool such as Raycast instead.
> Details: [pcbeta thread](https://bbs.pcbeta.com/viewthread-2073020-1-1.html)

## NVIDIA driver known limits

- **Refresh rate after reboot**: both panels sometimes fall back to 60Hz (`0x10000`); select 165 / 152 again in Displays settings.
- **Internal HiDPI**: 2x backing then scaled, slower than native 1x; measured 1152×648 ~152 fps, 1920×1080 ~146 fps, 2560×1440 ~135 fps. See [docs/hidpi](./hidpi/README.md).
- **Safari high refresh on the external display**: turn off Safari's "Prefer Page Rendering Updates near 60fps" feature flag so testufo reaches 152; also the WebKit GPU-process sandbox may block `/Library/GPUBundles/NVMTLDriver.bundle` (Safari WebGL / GPU compositing may be limited — a WebKit-side issue).
- **Chrome / Chromium**: 2D canvas falls back to software rendering (`chrome://gpu`: Canvas: Software only), ~60fps full-screen at 4K; **Firefox** uses NVK / WebRender and reaches 152fps, but follows the main display's refresh rate (Mozilla bug 1759232; the per-monitor pref has no effect yet).
- **Do not add `nvfbhotplugpoll`**: it makes WindowServer re-set the mode every 2 seconds and blacks out the internal panel.
- **Sleep / wake**: the S3 solution is verified (`SSDT-USBW.aml` + `USBWakeFixup.kext` + `acpi-wake-type`), see [Sleep.en.md](./Sleep.en.md). With a Redmi K60 plugged in via USB the machine wakes after ~10 s (stable once unplugged).
- **Driver vs EFI**: the NVIDIA kexts live in `/Library/Extensions`; after updating the driver, rebuild the AuxKC and reboot; `nvrmfb_vram_sysmem=6` is set by the macOS-side LaunchDaemon `com.emilelu.nvaccel-wait.plist` (not in this repository).
- **Intermittent: only the cursor on the external (sometimes internal) display after boot**: while WindowServer rebuilds its display pipes, NVRMFB's BAR1 budget still looks available but RM's BAR1 mapping table returns `NV_ERR_NO_MEMORY` (`dmaAllocMapping_GM107: can't alloc VA space for mapping`); the old driver only used the mode 6 GPU-VA grant when the byte budget was spent, so `mapMemory(KERNEL)` was refused and `Fallback GPU Display Pipe transaction submission failed` left only the hardware cursor. Fixed on driver branch `feat/r7000-vram-mode6` in commit [`ab97d4c`](https://github.com/Emilelu/nvidia-macos-driver/commit/ab97d4c769101ede1375179ae7fb40109ba7369c) (the normal allocation/mapping failure path now also falls back to the mode 6 GPU-VA grant). A reboot clears it temporarily; installing an NVRMFB built from that commit fixes it.
- **Intermittent: the picture freezes after long uptime while `NVKMS-rm: ALLOC class 0x40 ... status 0x51` floods the log**: NVRMFB recognised a mode-6 grant on release by `r->phys`, but NVAccel's release request never carries `phys`, so the GPU-VA mapping and `gMode6Bytes` were never released (7.1 GB after ~1.5 h on the 4 GB card). RM ran out of memory, NVDEC session creation failed (`nvdecvt: startSession: NVDEC session failed`), and Mirrorcord stalled. Fixed on driver branch `feat/r7000-vram-mode6` in commit [`e210241b`](https://github.com/Emilelu/nvidia-macos-driver/commit/e210241bdffbfe9fd7a620bcfc5ad6cbcca3b221) (look the grant up by allocation cookie, unmap with the RM memory handle returned by the map call before freeing the VA, decrement the counter by the recorded size, and register `nvrmfb_vram_mode6_count/_fail/_va`). After installing an NVRMFB built from that commit and rebooting, Mirrorcord with `NVMTL_NVENCVT=Mirrorcord` ran 60 fps for 12+ min with `debug.nvrmfb_vram_mode6` stable at 606 MB and no `ALLOC class 0x40` failures.
- **Dual boot: after rebooting from macOS into Windows the Intel AX200 shows Code 10 and Windows spins for a long time at boot**: a warm reboot out of macOS (ForbiddenItlwm) leaves the card in a low-power / unreset state, and Windows Fast Startup then restores stale device state from the hibernation file, so PnP initialization fails (Code 10); the long spin is Windows retrying with timeouts. The real fix is to keep the card out of low-power states on both sides of the handoff. Windows: (1) in an elevated cmd run `powercfg /h off` to disable Fast Startup/hibernation (`powercfg /a` must no longer list hibernation); (2) Control Panel -> Power Options -> Change advanced power settings -> PCI Express -> Link State Power Management -> Off (battery and plugged in); (3) Device Manager -> Intel Wi-Fi 6 AX200 -> Properties -> Power Management: uncheck "Allow the computer to turn off this device to save power"; Advanced -> MIMO Power Save Mode -> No SMPS (if present); (4) update to the latest Intel AX200 driver; set BIOS Fast Boot to Disabled/Thorough. Switch systems with a full Shut down (Shift-click Shut down in the Start menu), not Restart. If Code 10 is already stuck: Device Manager uninstall the AX200 (do not delete the driver) -> Action -> Scan for hardware changes; if still stuck, unplug power and hold the power button 60 s to drain. Replacing the card with a macOS-native Broadcom (e.g. BCM94360NG) bypasses the macOS-side driver but does not guarantee the Windows side never recurs. Refs: [AX201/Linux dual-boot Code 10 analysis](https://syed-anwar-uddin.github.io/posts/intel-ax201-code-10-dual-boot/), [itlwm #329](https://github.com/OpenIntelWireless/itlwm/issues/329).
