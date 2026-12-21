# NVIDIA GTX 1650 (dGPU-only) 外接 4K 152Hz 12bit 说明

适用于 R7000 2020 关闭核显 / dGPU-only（两块屏都挂在 NVIDIA 上）并使用
`Emilelu/nvidia-macos-driver` 分支 `feat/r7000-vram-mode6` 的情况。

## 需要的驱动

- 驱动分支：`feat/r7000-vram-mode6`（含 `kexts/NVRM/patches/620-dsc-handshake-workaround.patch`
  与 `620-rm-vblank-fallback.patch`，以及 NVRM 的 `-mfunction-return=keep` + `___x86_return_thunk`
  链接修正、NBCI `_DSM` Arg4 用 Buffer 等提交）。
- 详见驱动仓库 `docs/R7000-TU117-4K152-DSC-VBLANK.md`。

## boot-args 关键项（config.plist → NVRAM → 7C436110-… → boot-args）

- `nvfb=1 nvaccel=1 nvfbheads=4`：NVRMFB / NVAccel 走 NVIDIA。
- `nvrmacpibl=1`：启用 ACPI 的 NBCI `_DSM` 背光（配合 `EFI/OC/ACPI` 里修正 NBCI 表项数量的
  ACPI Patch），内屏亮度才可调并跨重启保存。
- `nvmaxbpc=12`：允许 12 bpc（默认上限 10）。外屏 4K 152Hz 在 HBR2 + DSC 199bpp 下才能吃到 12bpc。
- 不要加 `nvfbhotplugpoll`（会引发 WindowServer 每 2 秒重设模式、内屏黑）。

## 结果

- 外屏：3840x2160 @152Hz、12bit RGB、HBR2 (4×540) + DSC 199 bpp；`metalfps2` 149–151 fps，
  Safari testufo 152（需关闭 Safari 的 "Prefer Page Rendering Updates near 60fps" 功能标志）。
- 内屏：2560x1440 @165Hz，亮度可调（最低 5% 可保存）。
- 外接屏热插拔（切输入源再切回）正常。
- 内屏 HiDPI：未成功（`scale-resolutions` 的 16 字节 / 12 字节各方案都试过，已回滚原版 override）。

## 备注

- 重启后两屏有时回到 60Hz（0x10000），需要重新选一次 165/152（或在“显示器”里选）。
- `nvrmfb_vram_sysmem` 需要为 6（由 LaunchDaemon `com.emilelu.nvaccel-wait.plist` 设置）。
