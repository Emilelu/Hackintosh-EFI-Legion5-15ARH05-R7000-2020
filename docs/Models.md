# 机型与硬件适配（R7000 / R7000P 2020）

> 返回 [主 README](../README.md) · 相关：[NVIDIA 驱动安装指南](./NVIDIA-INSTALL.md) · [NVIDIA 4K 152Hz / HiDPI](./NVIDIA-GTX1650-4K152.md)

> Language: [English](./Models.en.md) | 中文（本页）

仓库以 **Lenovo Legion R7000 2020（海外版 Legion 5 15ARH05，Ryzen 7 4800H + GTX 1650）实测机** 为基准维护，同时兼容同代 4600H 与 R7000P 2020。除下表列出的项目外，EFI 主体（OpenCore、ACPI、kext、NVIDIA 驱动）可以共用，不必另开分支。

## 机型矩阵

| 机型 | CPU | 独显 | 状态 | 需要的改动 |
|:---|:---|:---|:---|:---|
| R7000 2020（本机） | Ryzen 7 4800H（8C/16T） | GTX 1650（`10de:1f99`，TU117） | 实测基准 | 无 |
| R7000 2020 | Ryzen 5 4600H（6C/12T） | GTX 1650（`10de:1f99`） | 平台兼容，未实机验证 | 使用 `EFI/OC/config-4600H.plist`（重命名为 `config.plist`），或对现有 config 运行 `tools/set-model.py` |
| R7000P 2020 | Ryzen 7 4800H | RTX 2060（`10de:1f11`，TU106），部分配置 GTX 1650Ti（`10de:1f95`） | 平台兼容，未实机验证 | config 不改；按实机确认内屏 EDID / 面板模式、USBMap 端口、声卡 `layout-id` |

> R7000P 2020 与 R7000 2020 同属 Legion 5 2020 平台（主板 LNVNB161216）：CPU、内存、AX200、RTL8111、M.2 盘位、EC 与 ACPI 路径一致，主要差别是独显型号与内屏面板。若实机 ACPI dump 或端口有差异，以实机为准。

## 按型号需要检查的项目

| 项目 | 位置 | 4800H（本机） | 4600H | R7000P 2020 |
|:---|:---|:---|:---|:---|
| 核数补丁 `Force cpuid_cores_per_package` | `config.plist` → `Kernel → Patch` 的 4 条 | 8 核：`uAgAAAAA` / `uggAAAAA` / `uggAAACQ` / `uggAAAA=` | 6 核：`uAYAAAAA` / `ugYAAAAA` / `ugYAAACQ` / `ugYAAAA=` | 取决于 CPU（同左） |
| CPU 名称 | `NVRAM → Add → 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102 → revcpuname` | `AMD Ryzen 7 4800H` | `AMD Ryzen 5 4600H` | `AMD Ryzen 7 4800H` |
| 处理器设备 | `EFI/OC/ACPI/SSDT-PLUG-ALT.aml` | 16 个 Processor（C000–C00F） | 12 线程（建议按 4600H 的 DSDT 重新生成；至少实机确认不会多出 4 个逻辑核） | 同 4800H |
| 独显 | 驱动 `package/install.sh` 的 `SUPPORTED_IDS` | `1F99` | `1F99` | `1F11`（RTX 2060）/ `1F95`（1650Ti），列表已包含 |
| 驱动调优 | `Emilelu/nvidia-macos-driver` `feat/r7000-vram-mode6` | 实测：DSC/HBR2、RM vblank fallback、VRAM mode 6 | 同，未实测 | 走通用 Turing 路径（`nvEvoC5` 与 RM vblank fallback 同样适用），未实测 |
| 内屏 | EDID / HiDPI override | 换屏 LQ156T1JW05，2560x1440@165，内屏直连独显 | 原厂面板：不要套用 `docs/hidpi` 的 override 与 `nvfbhidpi=1` | 原厂面板（如 1080p 144Hz）：不要套用 `docs/hidpi` 与 `nvfbhidpi=1` |
| 外接 4K 152Hz 12bit | `nvmaxbpc=12` 等 boot-args | 针对 HKC G28XR 调校 | 仅接该显示器时保留，否则可删 | 仅接该显示器时保留，否则可删 |
| 声卡 | `DeviceProperties → PciRoot(0x0)/Pci(0x8,0x1)/Pci(0x0,0x6) → layout-id` | ALC257，`101` | codec 相同则同，否则查 AppleALC | 需按实机 codec 确认 |
| USB 端口 | `EFI/OC/Kexts/USBMap.kext` | 本机预生成的 12 端口映射 | 同模具可先用 | 端口若有差异请用 USBToolBox 重新导出 |
| 出厂 SSD | `PC611Probe.kext` | SK hynix PC611 `1C5C:1639` | 同；换其它 SSD 时该 kext 不匹配，无副作用 | 同 |

## 切换工具：`tools/set-model.py`

脚本只改上面两处 CPU 相关值（4 条核数补丁的 `Replace` 与 `revcpuname`），按文本替换，其余字节与注释保持不变：

```bash
# 查看会改什么
python3 tools/set-model.py EFI/OC/config.plist --cpu 4600H --dry-run

# 改为 4600H（6 核）并写回
python3 tools/set-model.py EFI/OC/config.plist --cpu 4600H

# 改回 4800H（8 核）
python3 tools/set-model.py EFI/OC/config.plist --cpu 4800H
```

`EFI/OC/config-4600H.plist` 是仓库预生成的 4600H 版本（内容等于对 `config.plist` 执行 `--cpu 4600H` 的结果），使用前同样重命名为 `config.plist`。

## 其它机型提示

- **SSDT-PLUG-ALT.aml**：按 4800H 的 16 线程生成。4600H 只有 12 线程，多出的 `C00C–C00F` 一般不会被枚举，但若出现异常（如 SMCProcessorAMD 传感器或线程数异常），请按实机 DSDT 重新生成。
- **R7000P 2020**：`SSDT-Disable_NVMe_GPP1.aml`、`SSDT-EC.aml`、`SSDT-XOSI.aml`、`SSDT-USB-Reset.aml`、`SSDT-USBW.aml`、`AMDXHCIPreflight.kext` 等按 Renoir SoC 路径编写，理论上通用；首次使用请保留 `-v debug=0x100 keepsyms=1` 便于定位差异。
- **不要照搬本机调优**：`nvfbhidpi=1`、`nvmaxbpc=12`、`docs/hidpi` 的 12 字节 desktop-size override，都是针对本机换屏（LQ156T1JW05）+ 外接 HKC G28XR 实测的参数。
- **驱动本体**：R7000P 的 RTX 2060（TU106）与 GTX 1650Ti（TU117）均为 Turing，走同一份驱动安装包；详见 [NVIDIA-INSTALL.md](./NVIDIA-INSTALL.md) 与驱动仓库 `docs/R7000-TU117-4K152-DSC-VBLANK.md`。
