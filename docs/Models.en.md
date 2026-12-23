# Models and hardware coverage (R7000 / R7000P 2020, iGPU branch)

> Back to [main README](../README.en.md)

> Language: English (this page) | [中文](./Models.md)

> ⚠️ `legacy-igpu` is an archived branch (iGPU + NootedRed, macOS 10.15–26), no longer maintained. The active mainline is [`main`](https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/tree/main).

This branch is based on the **Lenovo Legion R7000 2020 (Legion 5 15ARH05, Ryzen 7 4800H + GTX 1650) test machine**. The 4600H variant and the R7000P 2020 share the same Renoir iGPU family (Vega 7 / Vega 6), so NootedRed carries over; apart from the items below the EFI is shared and no extra branch is needed.

## Model matrix

| Model | CPU | iGPU | Discrete GPU (blocked) | Status | Changes needed |
|:---|:---|:---|:---|:---|:---|
| R7000 2020 (test machine) | Ryzen 7 4800H (8C/16T) | Vega 7 | GTX 1650 (`10de:1f99`), `SSDT-Disable_GPU_GPP0.aml` | Tested baseline | None |
| R7000 2020 | Ryzen 5 4600H (6C/12T) | Vega 6 | GTX 1650 (`10de:1f99`), blocked | Platform-compatible, untested | Use `EFI/OC/config-4600H.plist` (rename to `config.plist`) or run `tools/set-model.py` |
| R7000P 2020 | Ryzen 7 4800H | Vega 7 | RTX 2060 (`10de:1f11`, TU106) or 1650Ti (`10de:1f95`), blocked | Platform-compatible, untested | Keep the config; verify internal-panel EDID, USBMap ports and audio `layout-id` on the machine |

> The R7000P and R7000 2020 share the Legion 5 2020 platform (mainboard LNVNB161216): CPU, memory, AX200, RTL8111, M.2 slots, EC and ACPI paths match. On the iGPU setup the dGPU is only a blocked device, so its model does not affect NootedRed.

## Per-model checklist

| Item | Where | 4800H (test machine) | 4600H | R7000P 2020 |
|:---|:---|:---|:---|:---|
| Core-count patches `Force cpuid_cores_per_package` | `config.plist` → `Kernel → Patch` (4 entries) | 8-core: `uAgAAAAA` / `uggAAAAA` / `uggAAACQ` / `uggAAAA=` | 6-core: `uAYAAAAA` / `ugYAAAAA` / `ugYAAACQ` / `ugYAAAA=` | By CPU (as left) |
| CPU name | `NVRAM → Add → 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102 → revcpuname` | `AMD Ryzen 7 4800H` | `AMD Ryzen 5 4600H` | `AMD Ryzen 7 4800H` |
| Processor devices | `EFI/OC/ACPI/SSDT-PLUG-ALT.aml` | 16 Processors (C000–C00F) | 12 threads (regenerate from the 4600H DSDT, or at least confirm no extra 4 logical CPUs appear) | Same as 4800H |
| iGPU | `NootedRed.kext` + UMA Frame Buffer Size ≥ 1G | Vega 7, tested | Vega 6, NootedRed generic, untested | Vega 7, NootedRed generic, untested |
| Internal EDID | `EFI/OC/config.plist` → `DeviceProperties → Add → PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x0) → AAPL00,override-no-connect` | **Removed from the default config** (was the swapped LQ156T1JW05 EDID, see below) | Do not apply the old EDID; decide per panel | Do not apply the old EDID; decide per panel |
| USB ports | `EFI/OC/Kexts/USBMap.kext` | Local 12-port map | Usable as-is on the same chassis | Re-export with USBToolBox if ports differ |
| Audio | `DeviceProperties → PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x6) → layout-id` | ALC257, `101` | Same if the codec matches, otherwise check AppleALC | Confirm the codec on the machine |
| Factory SSD | `PC611Probe.kext` (12–26) / `PC611ProbeLegacy.kext` (11) | SK hynix PC611 `1C5C:1639` | Same; with another SSD the kext simply does not match | Same |
| dGPU block | `EFI/OC/ACPI/SSDT-Disable_GPU_GPP0.aml` | Enabled | Enabled (same path) | Enabled (same path) |
| xHCI preflight | `AMDXHCIPreflight.kext` | Renoir `1022:1639` | Same SoC, generic | Same SoC, generic |
| BIOS | Pure UEFI / CSM off / Switchable Graphics / UMA ≥ 1G | Tested | Same | Same |

## Internal EDID (removed from the default config)

Older configs hard-coded the 260-byte EDID of the **swapped LQ156T1JW05** panel (`AAPL00,override-no-connect` under `PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x0)`). It only fits that panel; using it with other panels (stock 4600H screens, stock R7000P 2020 screens) can cause a black screen or odd modes, so both default configs no longer carry it. Inject your own instead:

1. Dump your panel's EDID (on Windows with an EDID reader; on macOS via ioreg / display tools; a 128-byte block plus extensions concatenated to 256/260 bytes).
2. Base64-encode it and add under `DeviceProperties → Add`:

```xml
<key>PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x0)</key>
<dict>
    <key>AAPL00,override-no-connect</key>
    <data>
    (base64 EDID)
    </data>
</dict>
```

The old swapped LQ156T1JW05 EDID (reference only; do not use on other panels):

```
AP///////wBNEHQVAAAAAAogAQSlIhN4Aw+VrlJDsCYP
UFQAAAABAQEBAQEBAQEBAQEBAQEBY2MAoKCgd1AwIDUA
WMIQAAAYAAAA/QwwpQMDRgEKICAgICAgAAAAEAAAAAAA
AAAAAAAAAAAAAAAA/ABMUTE1NlQxSlcwNQogAfhwIHkC
ACIAKCmtCoT/CZ8ALwAfAJ8FdgACAAQA3OEDBP8JnwAv
AB8AnwV2AAIABAArAAwnADykAAAnADA7AAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA+ZA=
```

## Switching tool: `tools/set-model.py`

The script only touches the two CPU-dependent values (the four core-count patch `Replace` payloads and `revcpuname`); it edits text so formatting, comments and every other byte are preserved. Works on both `config.plist` and `config_Mojave2Catalina.plist`:

```bash
# Show what would change
python3 tools/set-model.py EFI/OC/config.plist --cpu 4600H --dry-run

# Switch to 4600H (6-core) in place
python3 tools/set-model.py EFI/OC/config.plist --cpu 4600H

# Switch back to 4800H (8-core)
python3 tools/set-model.py EFI/OC/config.plist --cpu 4800H
```

`EFI/OC/config-4600H.plist` is the pre-generated 4600H version (identical to running `--cpu 4600H` on the default `config.plist`); rename it to `config.plist` before use.

## Other notes

- **Installation**: as on the 4800H, temporarily disable `NootedRed.kext` for a fresh install, then re-enable it and reboot once you reach the desktop.
- **SSDT-PLUG-ALT.aml** is generated for 16 threads; if the 4600H shows a wrong thread count or SMCProcessorAMD sensor issues, regenerate it from the machine's DSDT.
- **Do not copy this machine's tuning**: the USB map and the old EDID are specific to the test machine.
- The dGPU-only mainline lives on [`main`](https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/tree/main), see its [Models.en.md](https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/blob/main/docs/Models.en.md).
