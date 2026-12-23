# 睡眠候选表源文件（只作资料，不默认启用）

- `SSDT-PTSWAK.dsl` / `.aml`（374 B）：候选 A（唤醒后内屏黑）的 v2 表，含 `SLPM` 探针与 LID 通知。
  2026-11-18 编译（iasl 0 错 0 警）。**不是**旧分支 ACPI 里那份 118 B 占位表。
- `SSDT-SLEEP-USBFIX.dsl` / `.aml`（227 B）：候选 C（顽固秒醒），Darwin 下 XHC0/XHC1 `_STA=0`。
- `SSDT-EXT3.dsl`：由旧分支 `EFI/OC/ACPI/SSDT-EXT3.aml`（133 B）反编译，候选 A 的配套 LID 通知表（需要时自行用 iasl 编译为 `.aml`）。
- `SSDT-GPRW.dsl`：由 `EFI/OC/ACPI/SSDT-GPRW.aml`（88 B）反编译，候选 B 的 GPE 0x19 → 0x6D 表。

这些文件的用法与症状对应见 [../Sleep.md](../Sleep.md) 第 3 节。默认 config 未启用任何一张（当前已启用的是最终方案：`SSDT-USBW.aml` + `USBWakeFixup.kext` + `acpi-wake-type`）。
