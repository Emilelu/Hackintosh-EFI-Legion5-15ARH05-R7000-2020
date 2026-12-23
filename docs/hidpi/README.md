# 内屏 HiDPI（隐藏模式路线）

内屏 LQ156T1JW05 2560x1440 eDP，macOS 26.7.4（`main` 分支）+ 驱动 `feat/r7000-vram-mode6`。仅适用于本机换装的 LQ156T1JW05 面板；其它面板（原厂 1080p 144Hz 等）不要套用，见 [Models.md](../Models.md)。

## 原理

macOS 的 HiDPI 模式在 WindowServer 私有模式表里（`CGSGetNumberOfDisplayModes` /
`CGSGetDisplayModeDescriptionOfLength`，description 的 `density` @0xD0 = 2.0），
`CGDisplayCopyAllDisplayModes` 不会返回它们。所以只能用私有 CGS API 枚举/切换
（如 FineDisplay CLI）。

## 需要的条件

1. 把本目录的 `DisplayProductID-1574.plist` 复制为：
   `/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-4d10/DisplayProductID-1574`
   （目标文件名**不带** `.plist` 扩展名）。这是 12 字节 desktop-size `scale-resolutions` 版本
   （md5 `425f9fe25607427b668a5b934456736c`，条目 1280x720、1152x648、1024x576、840x472、800x450、640x360）。
2. boot-arg `nvfbhidpi=1`（OpenCore config，EFI 里已带）。
3. 切换工具：FineDisplay CLI（`ofbakirci/finedisplay` releases 的
   `finedisplay-cli-1.2.0.zip`，放到 `~/bin/finedisplay`）。
4. （可选）登录自动应用 `com.local.finedisplay-apply.plist`（本目录）。注意：macOS 自己会在 WindowServer 的 ByHost 偏好里记住上次选的模式（含隐藏 HiDPI），一般不需要它；开了它会用 FineDisplay 保存项覆盖系统设置的选择，二者要一致，否则重启会被改回去。该 plist 里的 `/Users/emilelu/bin/finedisplay` 路径请按实际用户名/路径修改。

## 可用的 HiDPI 模式（165Hz，165 时 2x backing）

| 逻辑 | backing |
|---|---|
| 1152×648 | 2304×1296 |
| 1504×846 | 3008×1692 |
| 1680×945 | 3360×1890 |
| 1920×1080 | 3840×2160 |
| 2048×1152 | 4096×2304（≈ Windows 125%） |
| 2304×1296 | 4608×2592 |
| 2560×1440 | 5120×2880 |

## 用法

```
~/bin/finedisplay list
~/bin/finedisplay set 2 2048x1152        # 切 HiDPI（数字 2 看 list 里的编号）
~/bin/finedisplay set 2 2560x1440 --1x   # 回 1x 原生
```

实测 fps3（安静系统）：1152×648 152、1920×1080 146、2560×1440 135、2048×1152 ~132。

## 失败的路子（别再试）

- 16 字节 `scale-resolutions`（0x00200000 flag）：只生成 1x scaled 模式。
- 12 字节但写逻辑尺寸：只生成 1x。
- 12 字节写 2560x1440（= 原生 raster）：macOS 生成 desktop 0x0 的时序并选为当前 → 内屏黑。
- CG 的公开模式列表永远看不到 HiDPI 位（0x2000000）。
