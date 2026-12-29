# Optional enhancements

> Back to the [main README](../README.en.md)

> Language: English (this page) | [中文](./Optional.md)

## HiDPI

- **Internal HiDPI on this branch (hidden-mode route)**: see [docs/hidpi](./hidpi/README.md) (12-byte desktop-size override + `nvfbhidpi=1` + FineDisplay CLI).
- **External display HiDPI**: `BetterDisplay` (Sonoma and above; <https://macked.app/tools/betterdisplay.php>), may stutter slightly while running; or the manual tutorial (pcbeta thread): <https://bbs.pcbeta.com/forum.php?mod=viewthread&tid=1950179>.

## Boot menu and default entry

OpenCore has **no** "remember the last boot" switch; what you can do is set a default entry and let the timeout boot it:

- Default entry: highlight the volume in the picker and press `Ctrl+Enter` (`Misc → Security → AllowSetDefault = true`), or switch it later in System Settings → Startup Disk;
- Timeout: `Misc → Boot → Timeout = 5` (boots the default entry after 5 idle seconds); set it back to `0` for an unlimited wait;
- Scan range: this branch uses `Misc → Security → ScanPolicy = 0`, which does not restrict filesystems or device types, so Windows / Linux entries appear too (`OpenLinuxBoot.efi` and `btrfs_x64.efi` are included); to hide NTFS set `33494787` (APFS / HFS / ESP / EXT, no NTFS); if a USB stick does not appear, check whether the ESP bit `0x400` is missing;
- Boot UI: OpenCanopy (`PickerMode = External`, `PickerAttributes = 17`), `HideAuxiliary = false`, `PollAppleHotKeys = true`, `LauncherOption = Disabled` (`RequestBootVarRouting = true` keeps the Ctrl+Enter default in OpenCore's own `OCBt` NVRAM namespace so macOS is the default without touching the firmware BootOrder or moving OpenCore's UEFI entry to first).

## Essential community scripts

- **Must-have scripts for Hackintosh** — pcbeta thread: <https://bbs.pcbeta.com/viewthread-2076529-1-1.html>

## SwitchResX registration

- Name: `Peter Gunn`
- Code: `0079FCB69A1708F8`

## Built-in microphone

The built-in microphone is usually driven directly by AppleALC (HDA path) — test recording first as-is. [AMDMicrophone-Continuity](https://github.com/hrx114514x/AMDMicrophone-Continuity) is an **alternative** for digital microphones on the Renoir ACP/PDM path (with DMA continuity fixes). If you adopt it, note:

- It must be installed to `/Library/Extensions`; OpenCore injection is not supported (hence not bundled in this EFI);
- Loading untrusted kexts must be allowed (`csr-active-config=01000000`, lowering system security);
- Verified on a Ryzen 5 5500U + macOS 26.5.1; whether this machine's microphone uses the ACP/PDM path needs to be confirmed by yourself.

## macOS 26 animation frame drops

Try [CompositorPacer](https://github.com/githubzijian/CompositorPacer): an invisible Metal "metronome" window keeps the WindowServer composition path busy, improving the animation frame-drop feel on some macOS 26 setups.

## iPhone mirroring (Mirrorcord)

[Mirrorcord](https://github.com/az-13/mirrorcord) is a free, open-source iPhone mirroring and control app (think scrcpy for iPhone): live screen over USB or Wi‑Fi in a Mac window, with mouse/trackpad/keyboard control (tap, swipe, two-finger gestures, pinch, long-press, typing, ⌘V paste, volume/lock/Control Center, screenshots). It uses the iPhone's own screen-capture feed and Apple's developer input services — no jailbreak or account.

- Requires macOS 13 Ventura or later; the universal build works on Intel Macs without a T2 chip, Apple silicon, and OpenCore Legacy Patcher machines. Wi‑Fi mode needs iOS 27+; USB is not limited by that.
- Works on this machine (R7000, macOS 26.7.4); USB is the recommended starting point. Unlock the iPhone and tap “Trust” when prompted.
- On the NVIDIA main branch it can use hardware encoding via `NVMTL_NVENCVT=Mirrorcord`; on the GTX 1650 it ran at 60 fps for 12+ minutes. For long sessions install the NVRMFB build with the mode-6 leak fix (see the `ALLOC class 0x40` entry in [KnownIssues](./KnownIssues.en.md)); otherwise RM can run out of memory, the NVDEC session fails, and the picture freezes.

## Virtual machines and Docker (AMD-V)

[RyzenHV](https://github.com/OverlordDev/ryzen-hypervisor.framework) is a kext that implements the `Hypervisor.framework` API on top of AMD-V (SVM). On AMD `kern.hv_support` is always 0, so Docker Desktop, Parallels, VirtualBox and `qemu -accel hvf` never start; with this kext they run unmodified. It is an **experimental project**, hence not bundled in this EFI. Before adopting it:

- **Turn SVM on in the BIOS** (this EFI's BIOS setup allows SVM off — installing RyzenHV makes that no longer true);
- Try it on a **spare EFI** first: `./rhv kext --native` writes the kext into the EFI; if anything goes wrong, boot the EFI without the kext, or add the boot-arg `-rhv_off`;
- The author verified it only on a Ryzen 7 5800H + Sequoia 15.8.1; this machine's 4800H and macOS 26 are untested (on macOS 26 Docker may also need AMFI relaxed);
- How well each VM program works varies a lot — treat the project README's matrix as the source of truth (0.7.7: Docker Desktop 4.97.0 works; Parallels only 26.5.0 build 57613; VirtualBox 7.x experimental; VMware Fusion not working yet).

## arm64 apps (Maclator)

[Maclator](https://github.com/linuxkid473/maclator) is a "reverse Rosetta": it loads the real arm64 userland (dyld plus the arm64e dyld shared cache, downloaded by you from Apple's servers) together with an arm64 Mach-O and runs the arm64 code with an interpreter plus an x86-64 JIT; syscalls go to the x86-64 host kernel and Metal calls can be bridged to the host GPU. The point is to keep apps that ship arm64 only within reach on x86-64. It is an experimental research project — note:

- It is designed for and verified on **Intel Macs** (Core i5-4440 + macOS 26.7); **verified working on this machine (R7000, Ryzen 7 4800H + GTX 1650, macOS 26.7.4)**: `maclator --selftest-jit dpreg 20000` passes (`mismatch=0`), an arm64 hello runs, and all Metal-bridge tests in `tests/gpu/metal_render_reflection.m` pass on the NVMTL/NVK device;
- Requires a macOS 26 host, Xcode Command Line Tools and a Rust toolchain, about 10 GB of free disk, plus a one-time ≈5.5 GB download of the arm64e dyld shared cache;
- arm64 CLI tools, a small AppKit app, VS Code and Chromium (with GPU acceleration) are reported working; audio, most IOKit hardware, sandboxed apps and `CAMetalLayer`-based apps are not;
- **GPU acceleration pitfall for Electron/Chromium apps**: ANGLE disables its Metal backend on NVIDIA GPUs by default (`disableMetalOnNvidia`). On this machine's GTX 1650 (NVMTL/NVK) the Electron GPU process logs `eglInitialize Metal failed with error EGL_NOT_INITIALIZED`, exits, and Chromium falls back to software rendering (`--use-gl=disabled`), which is very laggy. Override that ANGLE feature:

  ```bash
  maclator "/Applications/DeepSeek Harness.app" --no-sandbox \
    --disable-angle-features=disableMetalOnNvidia --disable-gpu-watchdog
  ```

  For example, the DeepSeek Harness (arm64-only Electron app) launcher `~/bin/deepseek-harness` does exactly this; after the fix there are no EGL errors and the GPU process no longer carries `--use-gl=disabled`;
- **Preparing the sysroot**: `scripts/fetch-sysroot.sh` needs an `ipsw` built with `DisableAcceptRangesHeaderCheck = true` (e.g. a self-built `~/bin/ipsw-patched`); if `ipsw download appledb` hangs, use `26.6.2` (25G83) directly or `--api`; the cache on this machine lives at `~/maclator-sysroot/25G83__Mac14,2` (≈5.5 GB).
