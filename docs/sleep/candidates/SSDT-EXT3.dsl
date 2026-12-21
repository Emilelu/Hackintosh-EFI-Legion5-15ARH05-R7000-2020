/*
 * Intel ACPI Component Architecture
 * AML/ASL+ Disassembler version 20250404 (32-bit version)
 * Copyright (c) 2000 - 2025 Intel Corporation
 * 
 * Disassembling to symbolic ASL+ operators
 *
 * Disassembly of SSDT-EXT3.aml
 *
 * Original Table Header:
 *     Signature        "SSDT"
 *     Length           0x00000085 (133)
 *     Revision         0x02
 *     Checksum         0x76
 *     OEM ID           "OCLT"
 *     OEM Table ID     "EXT3"
 *     OEM Revision     0x00000000 (0)
 *     Compiler ID      "INTL"
 *     Compiler Version 0x20260408 (539362312)
 */
DefinitionBlock ("", "SSDT", 2, "OCLT", "EXT3", 0x00000000)
{
    External (_SB_.PCI0.LPC0.EC0_.LID0, DeviceObj)

    Method (EXT3, 1, NotSerialized)
    {
        If ((0x03 == Arg0))
        {
            If (CondRefOf (\_SB.PCI0.LPC0.EC0.LID0))
            {
                Notify (\_SB.PCI0.LPC0.EC0.LID0, 0x80) // Status Change
            }
        }
    }
}

