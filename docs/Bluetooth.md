# 双系统蓝牙：Windows 配对密钥导入 macOS

> 返回 [主 README](../README.md)

> Language: [English](./Bluetooth.en.md) | 中文（本页）

**状态：流程已落地到本机脚本，尚未在 macOS 侧实机验证回连（2026-12-23）。** 仓库不包含任何真实配对密钥或含密钥的脚本。

## 原理

蓝牙设备与一台主机配对时会生成 128 位 LinkKey（BLE 则是 LTK/IRK 等一组密钥），设备端对同一主机地址只保留一份。Windows 和 macOS 各自配对会生成不同密钥，所以切系统后必须重新配对。让两个系统使用**同一份 Windows 密钥**即可无缝回连：

- Windows 密钥在 `HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Keys\<适配器MAC>`，仅 SYSTEM 可读（用 Sysinternals PsExec 以 SYSTEM 执行导出）。
- macOS 12+ 的配对密钥在 **System keychain**：经典蓝牙是 generic password，`service = MobileBluetooth`、`account = 设备 MAC`；BLE 是 `service = BluetoothLE`、`account = "Random <MAC>"` 或 `"Public <MAC>"`。macOS 11 及更早在 `/private/var/root/Library/Preferences/com.apple.bluetoothd.plist` 的 `LinkKeys`，不在本文范围。
- 两条记录的口令都是一段 XML plist。写入用 `security add-generic-password`，必须 `-T /usr/sbin/bluetoothd`（可再加 `/usr/libexec/bluetoothuserd`）并只写 `System.keychain`。

## 本次导出的设备（2026-12-23）

Windows 当前配对的三台设备（适配器：本机 Intel AX200，双方的蓝牙 MAC 相同）：

| 设备 | 类型 | macOS 目标项 |
|---|---|---|
| AirPods Pro 2 | 经典蓝牙 BR/EDR | `MobileBluetooth` / `<设备 MAC>` |
| OPPO Enco Free2 | 经典蓝牙 BR/EDR | `MobileBluetooth` / `<设备 MAC>` |
| BT5.0 | BLE（Windows `AddressType=1`，Random） | `BluetoothLE` / `Random <设备 MAC>` |

Windows 的 `Keys`/`Devices` 里还留有 2026-05 前后的 iPhone、iPad Pro、Xbox 手柄等旧条目；它们不是当前三台，没有导出。配对密钥只在本地 `D:\bt-windows-to-macos-import.command` 里（由 `D:\bt-windows-to-macos-import.txt` 说明），**不要提交回仓库**。

## Windows 侧：以 SYSTEM 导出

```powershell
PsExec64.exe -s -accepteula reg.exe export `
  "HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Keys" `
  "D:\BTHPORT-Keys.reg" /y
```

经典设备的 LinkKey 是适配器键下**以设备 MAC 命名**的 16 字节 REG_BINARY 值。BLE 设备是适配器下的**同名子键**，里面有 `LTK`、`KeyLength`、`ERand`、`EDIV`、`IRK`、`Address`、`AddressType`。`AddressType=0` 表示 Public，`1` 表示 Random。导出文件含私钥，勿上传。

## macOS 侧：keychain 格式

### 1) 经典蓝牙 → `MobileBluetooth`

口令 XML（`LinkKey` 用大写、`-` 分隔的 16 字节；与 Windows 值同序；`LocalAddress` 是本机适配器 MAC）：

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>LinkKey</key><string>XX-XX-XX-XX-XX-XX-XX-XX-XX-XX-XX-XX-XX-XX-XX-XX</string>
  <key>LinkKeyType</key><string>UnAuthenticated</string>
  <key>LocalAddress</key><string>AA:BB:CC:DD:EE:FF</string>
</dict>
</plist>
```

本次脚本对两台耳机使用 `UnAuthenticated`；若设备回连认证失败，可改用 `Authenticated` 再试（未在本机实测）。

### 2) BLE → `BluetoothLE`

口令 XML 是 `Local Encryption` / `Remote Encryption` 两个字典加 `Remote IRK`。字段对应与字节序：

| macOS plist 键 | Windows 值 | 变换 |
|---|---|---|
| `Remote Encryption` → `Long-term Key` | `LTK` | 原序 16 字节 |
| `Remote Encryption` → `Long-term Key Length` | `KeyLength` | 16（`0x10`） |
| `Remote Encryption` → `Random Number` | `ERand` | 原序 8 字节 |
| `Remote Encryption` → `Encrypted Diversifier` | `EDIV` | 小端 2 字节（`0xa01b` → `1b a0`） |
| `Remote IRK` | `IRK` | **倒序** 16 字节 |
| `Local Encryption` → `Long-term Key` 等 | `LTK` / `KeyLength` | 同 Remote，另写 `Long-term Key Type = 03` |

本次 BT5.0 的 keychain 账户是 `Random <设备 MAC>`（来自 Windows `AddressType=1` + `Address` 小端翻转后的 6 字节 MAC）。真实地址只在本地脚本/导出文件里，仓库内一律用占位符。

## 导入命令与脚本

本机已生成可直接在 macOS 运行的脚本（含密钥，故不在仓库里）：

```sh
sudo sh "/Volumes/<D盘在macOS的挂载名>/bt-windows-to-macos-import.command"
# 预演：加 --dry-run；只导两台经典耳机：加 --classic-only；不重启蓝牙：加 --no-reload
```

脚本做的事：用 `plutil -lint` 校验 3 段 XML → 备份 `/Library/Keychains/System.keychain` 到 `/var/root/bt-import-backup-<时间>/` → `security add-generic-password -U -a <设备MAC> -s <service> -w "$XML" -T /usr/sbin/bluetoothd -T /usr/libexec/bluetoothuserd /Library/Keychains/System.keychain` → 回读确认 → `killall bluetoothd bluetoothuserd` 重载。写完后在“系统设置 → 蓝牙”里查看；设备仍记着旧配对时先“忽略此设备”再开关蓝牙，不行重启一次 macOS。

核心等价命令（手工复现）：

```sh
security add-generic-password -U -a "<设备 MAC>" -s "MobileBluetooth" \
  -w "$(cat classic.xml)" -T /usr/sbin/bluetoothd -T /usr/libexec/bluetoothuserd \
  /Library/Keychains/System.keychain
```

## 注意

- 两个系统的蓝牙适配器 MAC 必须一致（同一块 AX200、同一固件地址）；不同适配器不能这样共用。
- 密钥等同凭据；不要提交、截图或发到 issue。脚本只给 `bluetoothd` / `bluetoothuserd` 授权，不用 `-A`。
- BLE 地址会变（可解析私有地址、重配后换地址）时，必须按新地址重新导出；本次 BT5.0 的 Random 地址若失效要重来。
- 覆盖旧 key 用 `-U`；如果 macOS 里已经配对过同一设备但 key 不同，它会更新为该 Windows key。
- 这是“让 macOS 用 Windows 的 key”；不是复制 Windows 的蓝牙驱动或改 `bluetoothd` 逻辑。与本仓库的 `BTLEAdvFixup` / `ForbiddenItlwm` / `-btlfxa2dpcheck` 无关。
- 校验状态：`bash -n` 通过、3 个内嵌 plist 可解析、与 Windows 注册表字节逐项比对通过（Classic 同序，BLE LTK/ERand 同序、IRK 倒序、EDIV 小端）。**真机连接尚未验证**。

## 参考

- [fernvenue：雙系統如何同步藍牙密鑰?](https://blog.fernvenue.com/zh/archives/how-to-sync-bluetooth-in-dual-boot/)（Windows 注册表键与同步思路）
- [Hackintool `WindowsBluetooth.swift`](https://github.com/benbaker76/Hackintool/blob/master/Hackintool/Sources/Features/Utilities/WindowsBluetooth.swift)（macOS 12+ System keychain 的 `MobileBluetooth` / `BluetoothLE` 字段与转换）
- [calepin：macOS dual boot Bluetooth](https://mmems.gitbook.io/calepin/operating-systems/macos/macos-dual-boot-bluetooth)（keychain XML 实例）
- [ArchWiki：Bluetooth § Dual boot pairing](https://wiki.archlinux.org/title/Bluetooth#Dual_boot_pairing)（双系统密钥提取/字节序）
- [pexcn gist：Windows 和 macOS 共享蓝牙配对信息](https://gist.github.com/pexcn/1f5fa959c28f2bc46167c4cf3b974074)（LTK/ERand/EDIV/IRK 对应）