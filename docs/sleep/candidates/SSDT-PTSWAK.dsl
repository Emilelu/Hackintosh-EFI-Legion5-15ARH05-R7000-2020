/*
 * SSDT-PTSWAK.dsl  —  v2（睡眠/唤醒接管表）
 * 目标机：Lenovo Legion R7000 2020 / Ryzen 7 4800H / Renoir
 * 前提（必须同时做，否则本表无效）：
 *   ACPI->Patch  "PTSWAK: rename _PTS to ZPTS"  DSDT  5F505453 -> 5A505453
 *   ACPI->Patch  "PTSWAK: rename _WAK to ZWAK"  DSDT  5F57414B -> 5A57414B
 * 与参考(Vietnam Legion 7 16ACHg6)的差异：
 *   - 不调用 \_SB.PCI0.GPP0.PEGP._ON / _OFF（本机独显直连内屏，动了就黑屏）
 *   - LID 通知内联，不依赖 SSDT-EXT3.aml
 *   - 增加 SLPM 设备作为"本表是否加载成功"的探针（ioreg 可查）
 */
DefinitionBlock ("", "SSDT", 2, "OCLT", "PTSWAK", 0x00000000)
{
    External (_SB_.PCI0.LPC0.EC0.LID0, DeviceObj)
    External (_SB_.LID0, DeviceObj)
    External (_SB_.LID, DeviceObj)
    External (ZPTS, MethodObj)
    External (ZWAK, MethodObj)

    Scope (\_SB)
    {
        /* 探针：表加载成功且 Darwin 下生效时，ioreg -p IOACPIPlane -n SLPM 可见 */
        Device (SLPM)
        {
            Name (_HID, "SLP0001")
            Name (TPTS, Zero)          /* 最近一次 _PTS 的 Arg0 */
            Name (TWAK, Zero)          /* 最近一次 _WAK 的 Arg0 */
            Method (_STA, 0, NotSerialized)
            {
                If (_OSI ("Darwin"))
                {
                    Return (0x0F)
                }
                Return (Zero)
            }
        }
    }

    /* 睡眠前：记录参数，然后交给原 DSDT 的 _PTS（已改名为 ZPTS） */
    Method (_PTS, 1, NotSerialized)
    {
        \_SB.SLPM.TPTS = Arg0
        ZPTS (Arg0)
    }

    /* 唤醒后先跑原 DSDT 的 _WAK；仅 S3 (Arg0=3) 在 Darwin 下补发内屏 LID 通知 */
    Method (_WAK, 1, NotSerialized)
    {
        \_SB.SLPM.TWAK = Arg0
        Local0 = ZWAK (Arg0)

        If (_OSI ("Darwin"))
        {
            If ((Arg0 == 0x03))
            {
                If (CondRefOf (\_SB.PCI0.LPC0.EC0.LID0))
                {
                    Notify (\_SB.PCI0.LPC0.EC0.LID0, 0x80)
                }
                ElseIf (CondRefOf (\_SB.LID0))
                {
                    Notify (\_SB.LID0, 0x80)
                }
                ElseIf (CondRefOf (\_SB.LID))
                {
                    Notify (\_SB.LID, 0x80)
                }
            }
        }
        Return (Local0)
    }
}
