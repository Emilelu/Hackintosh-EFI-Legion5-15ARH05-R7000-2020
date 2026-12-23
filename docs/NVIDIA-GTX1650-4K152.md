# NVIDIA GTX 1650（dGPU-only）外接 4K 152Hz 12bit 与内屏 HiDPI 说明

适用于 R7000 2020 关闭核显 / 独显直连（dGPU-only，两块屏都挂在 NVIDIA 上）的 `main` 分支（macOS 15 Sequoia / 26 Tahoe），驱动为
[Emilelu/nvidia-macos-driver](https://github.com/Emilelu/nvidia-macos-driver) 分支 `feat/r7000-vram-mode6`（基于
[nullmoth/nvidia-macos-driver](https://github.com/nullmoth/nvidia-macos-driver)，上游 PR
[#804](https://github.com/nullmoth/nvidia-macos-driver/pull/804)）。

> 本文的 4K 152Hz 12bit（HKC G28XR）、内屏 HiDPI 与 `nvmaxbpc=12` / `nvfbhidpi=1` 均针对本机实测环境（换屏 LQ156T1JW05 + 外接 HKC G28XR）。R7000P 2020（RTX 2060，`10de:1f11`）与 4600H 机型可共用驱动，但显示调优需按自己的面板与显示器重新验证，见 [Models.md](./Models.md)。

## 需要的驱动

- 驱动分支：`feat/r7000-vram-mode6`（含 `kexts/NVRM/patches/620-dsc-handshake-workaround.patch`
  与 `620-rm-vblank-fallback.patch`，以及 NVRM 的 `-mfunction-return=keep` + `___x86_return_thunk`
  链接修正、NBCI `_DSM` Arg4 用 Buffer 等提交）。
- 驱动 kext（`NVRM`、`NVAccel`、`NVRMFB`、`NVRMAGDC`）安装到 `/Library/Extensions`，由 1401 app 或驱动仓库 `install.sh` 安装/重建 AuxKC；**不要**从 `EFI/OC/Kexts` 注入。
- 本 EFI 负责 OpenCore 侧设置：`csr-active-config = 0x77`（Data `77000000`，当前实测值；驱动仓库 README 给出的测试值为 `430A0000`，改动前请自行验证）、`IONDRVSupport` block、`NMTrust.kext`、boot-args 与 `NullMothSafe.efi` 恢复入口。关闭 SIP 会导致系统更新无法完成；更新前需恢复 SIP（此时 NVIDIA 驱动失效），更新后再切回关闭 SIP，见 [KnownIssues.md](./KnownIssues.md)。
- 详见驱动仓库 `docs/R7000-TU117-4K152-DSC-VBLANK.md`。

## boot-args 关键项（config.plist → NVRAM → 7C436110-… → boot-args）

- `nvfb=1 nvaccel=1 nvfbheads=4`：NVRMFB / NVAccel 走 NVIDIA，4 个显示头。
- `-nvkmsnosmooth nvrmsettle=10000`：当前实测的驱动启动参数（见驱动仓库）。
- `amfi_get_out_of_my_way=0x1 amfi=0x80`：放宽 AMFI，让 WindowServer 加载 `NVMTLDriver.bundle`。
- `nvrmacpibl=1`：启用 ACPI 的 NBCI `_DSM` 背光（配合 `EFI/OC/ACPI` 里修正 NBCI 表项数量的
  ACPI Patch），内屏亮度才可调并跨重启保存。
- `nvmaxbpc=12`：允许 12 bpc（默认上限 10）。外屏 4K 152Hz 在 HBR2 + DSC 199bpp 下才能吃到 12bpc。
- `nvfbhidpi=1`：生成内屏隐藏 HiDPI 模式（需配合 `docs/hidpi` 的 override plist）。
- 不要加 `nvfbhotplugpoll`（会引发 WindowServer 每 2 秒重设模式、内屏黑）。
- 完整 boot-args 见 [README](../README.md)。

## 结果

- 外屏：3840x2160 @152Hz、12bit RGB、HBR2 (4×540) + DSC 199 bpp；`metalfps2` 149–151 fps，
  Safari testufo 152（需关闭 Safari 的 "Prefer Page Rendering Updates near 60fps" 功能标志）。
- 内屏：2560x1440 @165Hz，亮度可调（最低 5% 可保存）。
- 外接屏热插拔（切输入源再切回）正常。
- AirDrop：由 ForbiddenItlwm + BTLEAdvFixup 提供，可用（见 [Compatibility.md](./Compatibility.md)）。
- 内屏 HiDPI：可用。需要 12 字节 desktop-size 的 `scale-resolutions` override（1280x720、1152x648、1024x576、
  840x472、800x450、640x360，md5 425f9fe2…）+ boot-arg `nvfbhidpi=1`；macOS 会在 WindowServer 的私有模式表里
  生成隐藏的 HiDPI（density 2.0）模式：1152x648 / 1504x846 / 1680x945 / 1920x1080 / 2048x1152 / 2304x1296 /
  2560x1440 @165。用私有 CGS API（如 FineDisplay CLI：`~/bin/finedisplay set 2 1152x648`）切换；
  CG 的公开列表看不到这些模式。实测 fps3：1152x648 HiDPI 152 / 1920x1080 HiDPI 146 / 2560x1440 HiDPI 135。
  一般靠 macOS 自己的持久化（WindowServer ByHost 记 IODisplayModeID）即可；`com.local.finedisplay-apply` LaunchAgent 是可选的（用它就得同步 FineDisplay 的保存项，否则会覆盖系统设置）。

详见 [docs/hidpi/README.md](./hidpi/README.md)（含 override plist、LaunchAgent、可用模式表与用法）。

## 已知限制与备注

- 重启后两屏有时回到 60Hz（0x10000），需要重新选一次 165/152（或在“显示器”里选）。
- Safari 的 WebKit GPU 沙盒可能无法加载 `/Library/GPUBundles/NVMTLDriver.bundle`，Safari 的 WebGL / GPU 合成可能受限（上游问题）；Chrome 2D canvas 走软件渲染；Firefox 使用 NVK/WebRender 可达 152fps 但跟随主显示器刷新率（Mozilla bug 1759232）。
- 偶发 kernel panic（疑似 PCIe 设备中断相关，未确认）仍在排查中，见 [KnownIssues.md](./KnownIssues.md)。
- `nvrmfb_vram_sysmem` 需要为 6（由 macOS 侧 LaunchDaemon `com.emilelu.nvaccel-wait.plist` 设置，不在本 EFI 仓库内）。
