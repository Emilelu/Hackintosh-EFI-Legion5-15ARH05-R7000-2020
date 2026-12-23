/*
 * SSDT-SLEEP-USBFIX.dsl  —  阶段 C（最后手段，默认不启用）
 * 思路来自参考 EFI 的 SSDT-SLEEP.aml（OEM MIKIGL / TableID USBFIX）：
 *   Darwin 下把 USB xHCI 控制器 _STA 置 0，切断固件 USB 唤醒事件 = 不再"秒醒"。
 * 本机命名空间（已从本机 DSDT 反编译确认）：
 *   \_SB.PCI0.GP17.XHC0  _ADR 0x03，dsl:2934
 *   \_SB.PCI0.GP17.XHC1  _ADR 0x04，dsl:3263
 *   两者都**没有** _STA 定义 → 这里的同名方法不会撞名，表能加载。
 * 代价（参考 README 原文）：不能用键盘/鼠标唤醒，只能电源键或开盖；
 *   Hackintool USB 页显示端口断开（预期行为）。
 * 未证实的一点：本仓库 SSDT-USB-Reset.aml 早已对 XHC0.RHUB/XHC1.RHUB 做 Darwin
 *   _STA=0 且处于启用状态，USB 却没人报坏 → _STA=0 在这台机器上是否真能把设备
 *   从 macOS 拔掉，只有真机能回答。所以本表必须最后试、且人在机器旁。
 */
DefinitionBlock ("", "SSDT", 2, "OCLT", "USBFIX", 0x00001000)
{
    External (_SB_.PCI0.GP17.XHC0, DeviceObj)
    External (_SB_.PCI0.GP17.XHC1, DeviceObj)

    If (CondRefOf (\_SB.PCI0.GP17.XHC0))
    {
        Scope (\_SB.PCI0.GP17.XHC0)
        {
            Method (_STA, 0, NotSerialized)
            {
                If (_OSI ("Darwin"))
                {
                    Return (Zero)
                }
                Return (0x0F)
            }
        }
    }
    If (CondRefOf (\_SB.PCI0.GP17.XHC1))
    {
        Scope (\_SB.PCI0.GP17.XHC1)
        {
            Method (_STA, 0, NotSerialized)
            {
                If (_OSI ("Darwin"))
                {
                    Return (Zero)
                }
                Return (0x0F)
            }
        }
    }
}
