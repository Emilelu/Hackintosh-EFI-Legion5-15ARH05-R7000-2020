# Models and hardware coverage (R7000 / R7000P 2020)

> Back to [main README](../README.en.md) · Related: [NVIDIA driver installation guide](./NVIDIA-INSTALL.md) · [NVIDIA 4K 152Hz / HiDPI](./NVIDIA-GTX1650-4K152.md)

> Language: English (this page) | [中文](./Models.md)

This repository is maintained against the **Lenovo Legion R7000 2020 (Legion 5 15ARH05, Ryzen 7 4800H + GTX 1650) test machine**, and also covers the 4600H variant and the R7000P 2020. Apart from the items below, the EFI itself (OpenCore, ACPI, kexts, NVIDIA driver) is shared; no extra branch is needed.

## Model matrix

| Model | CPU | Discrete GPU | Status | Changes needed |
|:---|:---|:---|:---|:---|
| R7000 2020 (test machine) | Ryzen 7 4800H (8C/16T) | GTX 1650 (`10de:1f99`, TU117) | Tested baseline | None |
| R7000 2020 | Ryzen 5 4600H (6C/12T) | GTX 1650 (`10de:1f99`) | Platform-compatible, untested | Use `EFI/OC/config-4600H.plist` (rename it to `config.plist`), or run `tools/set-model.py` on your config |
| R7000P 2020 | Ryzen 7 4800H | RTX 2060 (`10de:1f11`, TU106), some SKUs GTX 1650Ti (`10de:1f95`) | Platform-compatible, untested | Keep the config; verify internal-panel EDID/modes, USBMap ports and audio `layout-id` on the actual machine |

> The R7000P 2020 and R7000 2020 share the Legion 5 2020 platform (mainboard LNVNB161216): CPU, memory, AX200, RTL8111, M.2 slots, EC and ACPI paths match; the differences are the discrete GPU and the internal panel. If your ACPI dump or ports differ, trust the hardware.

## Per-model checklist

| Item | Where | 4800H (test machine) | 4600H | R7000P 2020 |
|:---|:---|:---|:---|:---|
| Core-count patches `Force cpuid_cores_per_package` | `config.plist` → `Kernel → Patch` (4 entries) | 8-core: `uAgAAAAA` / `uggAAAAA` / `uggAAACQ` / `uggAAAA=` | 6-core: `uAYAAAAA` / `ugYAAAAA` / `ugYAAACQ` / `ugYAAAA=` | By CPU (as left) |
| CPU name | `NVRAM → Add → 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102 → revcpuname` | `AMD Ryzen 7 4800H` | `AMD Ryzen 5 4600H` | `AMD Ryzen 7 4800H` |
| Processor devices | `EFI/OC/ACPI/SSDT-PLUG-ALT.aml` | 16 Processors (C000–C00F) | 12 threads (regenerate from the 4600H DSDT, or at least confirm no extra 4 logical CPUs appear) | Same as 4800H |
| Discrete GPU | `SUPPORTED_IDS` in the driver's `package/install.sh` | `1F99` | `1F99` | `1F11` (RTX 2060) / `1F95` (1650Ti); already listed |
| Driver tuning | `Emilelu/nvidia-macos-driver` `feat/r7000-vram-mode6` | Tested: DSC/HBR2, RM vblank fallback, VRAM mode 6 | Same, untested | Generic Turing path (`nvEvoC5` and the RM vblank fallback apply equally), untested |
| Internal display | EDID / HiDPI override | Swapped LQ156T1JW05, 2560x1440@165, wired to the dGPU | Stock panel: do not apply the `docs/hidpi` override or `nvfbhidpi=1` | Stock panel (e.g. 1080p 144Hz): do not apply `docs/hidpi` or `nvfbhidpi=1` |
| External 4K 152Hz 12-bit | `nvmaxbpc=12` and related boot-args | Tuned for HKC G28XR | Keep only with that display; otherwise drop | Keep only with that display; otherwise drop |
| Audio | `DeviceProperties → PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x6) → layout-id` | ALC257, `101` | Same if the codec matches, otherwise check AppleALC | Confirm the codec on the machine |
| USB ports | `EFI/OC/Kexts/USBMap.kext` | Local 12-port map | Usable as-is on the same chassis | Re-export with USBToolBox if ports differ |
| Factory SSD | `PC611Probe.kext` | SK hynix PC611 `1C5C:1639` | Same; with another SSD the kext simply does not match | Same |

## Switching tool: `tools/set-model.py`

The script only touches the two CPU-dependent values (the four core-count patch `Replace` payloads and `revcpuname`); it edits text so formatting, comments and every other byte are preserved:

```bash
# Show what would change
python3 tools/set-model.py EFI/OC/config.plist --cpu 4600H --dry-run

# Switch to 4600H (6-core) in place
python3 tools/set-model.py EFI/OC/config.plist --cpu 4600H

# Switch back to 4800H (8-core)
python3 tools/set-model.py EFI/OC/config.plist --cpu 4800H
```

`EFI/OC/config-4600H.plist` is the pre-generated 4600H version (identical to running `--cpu 4600H` on `config.plist`); rename it to `config.plist` before use.

## Notes for other models

- **SSDT-PLUG-ALT.aml** is generated for the 16-thread 4800H. The 4600H has 12 threads; the extra `C00C–C00F` entries are usually not enumerated, but if anything looks wrong (SMCProcessorAMD sensors, thread count), regenerate it from the machine's DSDT.
- **R7000P 2020**: `SSDT-Disable_NVMe_GPP1.aml`, `SSDT-EC.aml`, `SSDT-XOSI.aml`, `SSDT-USB-Reset.aml`, `SSDT-USBW.aml`, `AMDXHCIPreflight.kext` and the rest follow the Renoir SoC paths and should carry over; on first boot keep `-v debug=0x100 keepsyms=1` to spot differences.
- **Do not copy this machine's tuning**: `nvfbhidpi=1`, `nvmaxbpc=12` and the 12-byte desktop-size override in `docs/hidpi` were measured on the swapped LQ156T1JW05 panel plus an external HKC G28XR.
- **Driver**: the R7000P's RTX 2060 (TU106) and GTX 1650Ti (TU117) are Turing and use the same installer package; see [NVIDIA-INSTALL.md](./NVIDIA-INSTALL.md) and the driver repo's `docs/R7000-TU117-4K152-DSC-VBLANK.md`.
