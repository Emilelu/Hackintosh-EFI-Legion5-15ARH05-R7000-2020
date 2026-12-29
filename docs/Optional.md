# 可选优化与增强

> 返回 [主 README](../README.md)

> Language: [English](./Optional.en.md) | 中文（本页）

## HiDPI

- **本分支内屏 HiDPI（隐藏模式路线）**：见 [docs/hidpi](./hidpi/README.md)（12 字节 desktop-size override + `nvfbhidpi=1` + FineDisplay CLI）。
- **外接显示器 HiDPI**：`BetterDisplay`（Sonoma 及以上；<https://macked.app/tools/betterdisplay.php>），运行时可能轻微卡顿；或参考手动教程（远景帖）：<https://bbs.pcbeta.com/forum.php?mod=viewthread&tid=1950179>。

## 启动菜单与默认系统

OpenCore **没有**「记住上次启动」的开关，能做的只有「设定默认项 + 超时自动进入」：

- 默认项：在选择器里高亮目标盘后按 `Ctrl+Enter`（`Misc → Security → AllowSetDefault = true`），或进 macOS 后在「系统设置 → 启动磁盘」里切换；
- 超时：`Misc → Boot → Timeout = 5`（5 秒无操作自动进默认项）；想恢复无限等待改回 `0`；
- 扫描范围：本分支 `Misc → Security → ScanPolicy = 0`，不限制文件系统与设备类型，Windows / Linux 都会出现在菜单（已内置 `OpenLinuxBoot.efi` 与 `btrfs_x64.efi`）；若想隐藏 NTFS 可改为 `33494787`（APFS / HFS / ESP / EXT，不含 NTFS）；插 U 盘看不到引导项时检查 ESP 位 `0x400`；
- 引导界面：OpenCanopy（`PickerMode = External`，`PickerAttributes = 17`），`HideAuxiliary = false`，`PollAppleHotKeys = true`，`LauncherOption = Disabled`（`RequestBootVarRouting = true` 让 Ctrl+Enter 的默认项存在 OpenCore 自己的 `OCBt` NVRAM 命名空间，默认启动 macOS，同时不修改固件 BootOrder、不会把 OpenCore 的 UEFI 启动项顶到第一位）。

## 常用脚本

- **黑果子必备常用脚本**（远景帖）：<https://bbs.pcbeta.com/viewthread-2076529-1-1.html>

## SwitchResX 注册信息

- Name：`Peter Gunn`
- Code：`0079FCB69A1708F8`

## 内建麦克风

内建麦克风通常已由 AppleALC 直接驱动（HDA 通道），可先直接测试录音是否正常。[AMDMicrophone-Continuity](https://github.com/hrx114514x/AMDMicrophone-Continuity) 是**另一种方案**：针对走 Renoir ACP/PDM 通道的数字麦克风（含 DMA 连续性修复）。若采用，注意：

- 必须安装到 `/Library/Extensions`，不支持经 OpenCore 注入（因此本 EFI 不内置）；
- 需允许加载不受信任的 kext（`csr-active-config=01000000`，降低系统安全性）；
- 已在 Ryzen 5 5500U + macOS 26.5.1 验证；本机麦克风是否走 ACP/PDM 通道需自行确认。

## macOS 26 动画掉帧

可尝试 [CompositorPacer](https://github.com/githubzijian/CompositorPacer)：通过一个不可见的 Metal 节拍窗口保持 WindowServer 合成路径活跃，改善部分 macOS 26 环境下的动画掉帧感。

## iPhone 镜像（Mirrorcord）

[Mirrorcord](https://github.com/az-13/mirrorcord) 是免费开源的 iPhone 镜像/控制工具（类似 iPhone 版 scrcpy）：USB 或 Wi‑Fi 连接，在 Mac 窗口里显示 iPhone 实时画面，并可用鼠标/触控板/键盘操作（点击、滑动、双指、缩放、长按、输入、⌘V 粘贴、音量/锁屏/控制中心、截图等）。它使用 iPhone 自带的屏幕采集与开发者输入服务，不需要越狱或账号。

- 要求 macOS 13 Ventura 或更高；Universal 版本，Intel（无 T2）、Apple Silicon 与 OpenCore Legacy Patcher 机器都可用。Wi‑Fi 模式需要 iOS 27+，USB 模式不受此限制。
- 本机（R7000，macOS 26.7.4）可用；建议先用 USB。iPhone 需解锁并点“信任”，首次连接后在 iPhone 上确认。
- NVIDIA 主分支下可配合 `NVMTL_NVENCVT=Mirrorcord` 使用硬件编码；本机 GTX 1650 实测连续 12 分钟 60fps。长时间运行需安装包含 NVRMFB mode-6 泄漏修复的驱动（见 [KnownIssues](./KnownIssues.md) 的 `ALLOC class 0x40` 条目），否则 RM 资源耗尽后 NVDEC 会话会失败、画面卡死。

## 虚拟机与 Docker（AMD-V）

[RyzenHV](https://github.com/OverlordDev/ryzen-hypervisor.framework) 用 kext 在 AMD-V（SVM）之上实现 `Hypervisor.framework` 接口。AMD 平台 `kern.hv_support` 恒为 0，Docker Desktop、Parallels、VirtualBox、`qemu -accel hvf` 因此都起不来；装上它，这些程序无需改动即可运行。**属实验性项目**，本 EFI 不内置，自行取用前注意：

- 需在 BIOS 中**开启 SVM**（本 EFI 的 BIOS 设置里 SVM 可关，装了 RyzenHV 这条即不再成立）；
- 先在**备用 EFI** 上试：kext 由 `./rhv kext --native` 写入 EFI，出问题改从不含该 kext 的 EFI 启动，或临时加 boot-arg `-rhv_off`；
- 作者仅在 Ryzen 7 5800H + Sequoia 15.8.1 上验证，本机 4800H 与 macOS 26 均未验证（macOS 26 下 Docker 可能还需放宽 AMFI）；
- 各虚拟机程序的可用程度差别很大，以项目 README 的支持矩阵为准（0.7.7：Docker Desktop 4.97.0 可用；Parallels 仅 26.5.0 build 57613；VirtualBox 7.x 实验性；VMware Fusion 尚不可用）。

## arm64 应用（Maclator）

[Maclator](https://github.com/linuxkid473/maclator) 是“反向 Rosetta”：把真正的 arm64 用户态（dyld 与 arm64e dyld 共享缓存，由你自行从 Apple 服务器下载）与 arm64 Mach-O 一起加载，用解释器 + x86-64 JIT 执行，系统调用交给 x86-64 宿主内核，Metal 调用可桥接到宿主 GPU。用途是让只发 arm64 的新应用在 x86-64 上还有一试的余地。属实验性研究项目，注意：

- 作者按 **Intel Mac** 设计，并在 Intel Core i5-4440 + macOS 26.7 上验证；**本机（R7000，Ryzen 7 4800H + GTX 1650，macOS 26.7.4）实测可用**：`maclator --selftest-jit dpreg 20000` 通过（`mismatch=0`），arm64 hello 与 `tests/gpu/metal_render_reflection.m` 的 Metal 桥测试（NVMTL/NVK）全部 PASS；
- 需 macOS 26 宿主、Xcode 命令行工具与 Rust 工具链，约 10 GB 空闲磁盘，首次还要下载约 5.5 GB 的 arm64e dyld 共享缓存；
- 已跑通 arm64 命令行工具、小型 AppKit 应用、VS Code 与 Chromium（含 GPU 加速）；音频、多数 IOKit 硬件、沙盒应用与 `CAMetalLayer` 类应用尚不支持；
- **Electron/Chromium 应用的 GPU 加速坑**：ANGLE 的 Metal 后端默认对 NVIDIA GPU 关闭（`disableMetalOnNvidia`），本机 GTX 1650（NVMTL/NVK）下 Electron 的 GPU 进程会报 `eglInitialize Metal failed with error EGL_NOT_INITIALIZED` 并退出，回退到 `--use-gl=disabled` 纯软件渲染，界面非常卡。给应用加 ANGLE feature override 关掉该检查即可：

  ```bash
  maclator "/Applications/DeepSeek Harness.app" --no-sandbox \
    --disable-angle-features=disableMetalOnNvidia --disable-gpu-watchdog
  ```

  例如 DeepSeek Harness（arm64-only Electron 应用）的启动器 `~/bin/deepseek-harness` 就是这样写的；修复后日志不再出现 EGL 报错，GPU 进程也不再带 `--use-gl=disabled`；
- **准备 sysroot**：`scripts/fetch-sysroot.sh` 需要打过 `DisableAcceptRangesHeaderCheck = true` 补丁的 `ipsw`（可自行编译为 `~/bin/ipsw-patched`）；若 `ipsw download appledb` 卡住，可直接用 `26.6.2`（25G83）或加 `--api`；本机缓存放在 `~/maclator-sysroot/25G83__Mac14,2`（≈5.5 GB）。
