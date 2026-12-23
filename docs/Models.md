# 机型与硬件适配（R7000 / R7000P 2020，核显分支）

> 返回 [主 README](../README.md)

> Language: [English](./Models.en.md) | 中文（本页）

> ⚠️ 本分支 `legacy-igpu` 为归档分支（核显 + NootedRed，macOS 10.15–26），不再维护。新主线见 [`main`](https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/tree/main)。

本分支以 **Lenovo Legion R7000 2020（Legion 5 15ARH05，Ryzen 7 4800H + GTX 1650）实测机** 为基准，同代 4600H 与 R7000P 2020 的核显同为 Renoir Vega，NootedRed 通用；除下表项目外 EFI 主体共用，不必另开分支。

## 机型矩阵

| 机型 | CPU | 核显 | 独显（屏蔽） | 状态 | 需要的改动 |
|:---|:---|:---|:---|:---|:---|
| R7000 2020（本机） | Ryzen 7 4800H（8C/16T） | Vega 7 | GTX 1650（`10de:1f99`），`SSDT-Disable_GPU_GPP0.aml` | 实测基准 | 无 |
| R7000 2020 | Ryzen 5 4600H（6C/12T） | Vega 6 | GTX 1650（`10de:1f99`），屏蔽 | 平台兼容，未实机验证 | 使用 `EFI/OC/config-4600H.plist`（重命名为 `config.plist`），或运行 `tools/set-model.py` |
| R7000P 2020 | Ryzen 7 4800H | Vega 7 | RTX 2060（`10de:1f11`，TU106）或 1650Ti（`10de:1f95`），屏蔽 | 平台兼容，未实机验证 | config 不改；按实机确认内屏 EDID、USBMap 端口、声卡 `layout-id` |

> R7000P 与 R7000 2020 同属 Legion 5 2020 平台（主板 LNVNB161216）：CPU、内存、AX200、RTL8111、M.2 盘位、EC 与 ACPI 路径一致。核显方案下独显只作为被屏蔽设备，型号差异不影响 NootedRed。

## 按型号需要检查的项目

| 项目 | 位置 | 4800H（本机） | 4600H | R7000P 2020 |
|:---|:---|:---|:---|:---|
| 核数补丁 `Force cpuid_cores_per_package` | `config.plist` → `Kernel → Patch` 的 4 条 | 8 核：`uAgAAAAA` / `uggAAAAA` / `uggAAACQ` / `uggAAAA=` | 6 核：`uAYAAAAA` / `ugYAAAAA` / `ugYAAACQ` / `ugYAAAA=` | 取决于 CPU（同左） |
| CPU 名称 | `NVRAM → Add → 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102 → revcpuname` | `AMD Ryzen 7 4800H` | `AMD Ryzen 5 4600H` | `AMD Ryzen 7 4800H` |
| 处理器设备 | `EFI/OC/ACPI/SSDT-PLUG-ALT.aml` | 16 个 Processor（C000–C00F） | 12 线程（建议按 4600H 的 DSDT 重新生成；至少实机确认不会多出 4 个逻辑核） | 同 4800H |
| 核显 | `NootedRed.kext` + UMA Frame Buffer Size ≥ 1G | Vega 7，实测 | Vega 6，NootedRed 通用，未实测 | Vega 7，NootedRed 通用，未实测 |
| 内屏 EDID | `EFI/OC/config.plist` → `DeviceProperties → Add → PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x0) → AAPL00,override-no-connect` | **已从默认 config 移除**（原为换屏 LQ156T1JW05 的 EDID，见下文） | 不要套用旧 EDID；按实机面板决定是否注入 | 不要套用旧 EDID；按实机面板决定是否注入 |
| USB 端口 | `EFI/OC/Kexts/USBMap.kext` | 本机预生成的 12 端口映射 | 同模具可先用 | 端口若有差异请用 USBToolBox 重新导出 |
| 声卡 | `DeviceProperties → PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x6) → layout-id` | ALC257，`101` | codec 相同则同，否则查 AppleALC | 需按实机 codec 确认 |
| 出厂 SSD | `PC611Probe.kext`（12–26）/ `PC611ProbeLegacy.kext`（11） | SK hynix PC611 `1C5C:1639` | 同；换其它 SSD 时该 kext 不匹配，无副作用 | 同 |
| 独显屏蔽 | `EFI/OC/ACPI/SSDT-Disable_GPU_GPP0.aml` | 启用 | 启用（同路径） | 启用（同路径） |
| xHCI 预初始化 | `AMDXHCIPreflight.kext` | Renoir `1022:1639` | 同 SoC，通用 | 同 SoC，通用 |
| BIOS | 纯 UEFI / 关 CSM / Switchable Graphics / UMA ≥ 1G | 实测 | 相同 | 相同 |

## 内屏 EDID（已从默认 config 移除）

旧版 config 在 `PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x0)` 下硬编码了 **换屏 LQ156T1JW05** 的 260 字节 EDID（`AAPL00,override-no-connect`）。它只适合这一块屏，其他面板（4600H 原厂屏、R7000P 2020 原厂屏）直接套用可能导致黑屏或模式异常，因此已从两份默认 config 中移除，需要时按实机面板自己注入：

1. 在 Windows 或 macOS 上导出本机内屏 EDID（Windows：EDID 读取工具；macOS：ioreg / displayplacer list 或从显示相关工具取 128/256 字节，扩展块拼成 260 字节）。
2. base64 编码后，在 `DeviceProperties → Add` 添加：

```xml
<key>PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x0)</key>
<dict>
    <key>AAPL00,override-no-connect</key>
    <data>
    （base64 后的 EDID）
    </data>
</dict>
```

旧换屏 LQ156T1JW05 的 EDID（仅作对照，不要直接用于其它面板）：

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

## 切换工具：`tools/set-model.py`

脚本只改两处 CPU 相关值（4 条核数补丁的 `Replace` 与 `revcpuname`），按文本替换，其余字节与注释保持不变；`config.plist` 与 `config_Mojave2Catalina.plist` 均可使用：

```bash
# 查看会改什么
python3 tools/set-model.py EFI/OC/config.plist --cpu 4600H --dry-run

# 改为 4600H（6 核）并写回
python3 tools/set-model.py EFI/OC/config.plist --cpu 4600H

# 改回 4800H（8 核）
python3 tools/set-model.py EFI/OC/config.plist --cpu 4800H
```

`EFI/OC/config-4600H.plist` 是仓库预生成的 4600H 版本（等于对默认 `config.plist` 执行 `--cpu 4600H` 的结果），使用前同样重命名为 `config.plist`。

## 其它提示

- **安装阶段**：4600H / R7000P 与 4800H 一样，全新安装时先把 `NootedRed.kext` 临时禁用，进入桌面后再启用并重启。
- **SSDT-PLUG-ALT.aml** 按 16 线程生成；若 4600H 上出现线程数或 SMCProcessorAMD 传感器异常，请按实机 DSDT 重新生成。
- **不要照搬本机调优**：本机制作的 USB 映射与旧 EDID 都是本机实测产物。
- 独显直连（dGPU-only）主线请见 [`main`](https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/tree/main) 的 [Models.md](https://github.com/Emilelu/Hackintosh-EFI-Legion5-15ARH05-R7000-2020/blob/main/docs/Models.md)。
