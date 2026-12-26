# 双系统蓝牙：Windows 配对密钥导入 macOS

> 返回 [主 README](../README.md)

> Language: [English](./Bluetooth.en.md) | 中文（本页）

**状态：已在本机 macOS 26.7.4 实机验证回连（2026-12-26）：AirPods Pro 2、OPPO Enco Free2（经典蓝牙）与 BT5.0（BLE 键盘）均已用 Windows 导出的密钥直接连上。** 仓库不包含任何真实配对密钥或含密钥的脚本。

## 原理

蓝牙设备与一台主机配对时会生成 128 位 LinkKey（BLE 则是 LTK/IRK 等一组密钥），设备端对同一主机地址只保留一份。Windows 和 macOS 各自配对会生成不同密钥，所以切系统后必须重新配对。让两个系统使用**同一份 Windows 密钥**即可无缝回连：

- Windows 密钥在 `HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Keys\<适配器MAC>`，仅 SYSTEM 可读（用 Sysinternals PsExec 以 SYSTEM 执行导出）。
- macOS 12+ 的配对密钥在 **System keychain**：经典蓝牙是 generic password，`service = MobileBluetooth`、`account = 设备 MAC`；BLE 是 `service = BluetoothLE`、`account = "Random <MAC>"` 或 `"Public <MAC>"`，且条目的 label（`security dump-keychain` 中的 `0x00000007` 属性）必须等于设备在 macOS 配对库中的 **UUID**。macOS 11 及更早在 `/private/var/root/Library/Preferences/com.apple.bluetoothd.plist` 的 `LinkKeys`，不在本文范围。
- BLE 还有第二处状态：macOS 的 LE 配对库 `/Library/Bluetooth/com.apple.MobileBluetooth.ledevices.paired.db`（SQLite，表 `PairedDevices`）。它的 `Uuid`、`Name`、`Address`、`ResolvedAddress` 要和 keychain 条目一致。**BLE 设备重新配对后可能更换随机地址**：以最后一次（Windows）配对导出的地址为准，同时更新 keychain 账户和 `PairedDevices.Address/ResolvedAddress`，否则 macOS 会一直去连旧地址。
- 两条记录的口令都是一段 XML plist。写入用 `security add-generic-password`，必须 `-T /usr/sbin/bluetoothd`（可再加 `/usr/libexec/bluetoothuserd`）并只写 `System.keychain`。

## 本次导出的设备（2026-12-23）

Windows 当前配对的三台设备（适配器：本机 Intel AX200，双方的蓝牙 MAC 相同）：

| 设备 | 类型 | macOS 目标项 |
|---|---|---|
| AirPods Pro 2 | 经典蓝牙 BR/EDR | `MobileBluetooth` / `<设备 MAC>` |
| OPPO Enco Free2 | 经典蓝牙 BR/EDR | `MobileBluetooth` / `<设备 MAC>` |
| BT5.0（BLE 键盘） | BLE（Windows `AddressType=1`，Random） | `BluetoothLE` / `Random <MAC>`，label = `<PairedDevices.Uuid>` |

Windows 的 `Keys`/`Devices` 里还留有 2026-05 前后的 iPhone、iPad Pro、Xbox 手柄等旧条目；它们不是当前三台，没有导出。配对密钥只在本地含密钥脚本里（如 `D:\bt-windows-to-macos-import.command`，由同名 `.txt` 说明），**不要提交回仓库**。

> BLE 设备在 macOS 与 Windows 两端配对后可能得到不同的随机地址（本次 `BT5.0` 在 macOS 旧记录与 Windows 新导出里就不同）。以最后一次 Windows 配对导出的地址为准，并按下面的步骤同步 `PairedDevices` 与 keychain。

## Windows 侧：以 SYSTEM 导出

```powershell
PsExec64.exe -s -accepteula reg.exe export `
  "HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Keys" `
  "D:\BTHPORT-Keys.reg" /y
# 可选：同时导出设备表/名称，便于核对设备
PsExec64.exe -s -accepteula reg.exe export `
  "HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Devices" `
  "D:\BTHPORT-Devices.reg" /y
```

经典设备的 LinkKey 是适配器键下**以设备 MAC 命名**的 16 字节 REG_BINARY 值。BLE 设备是适配器下的**同名子键**，里面有 `LTK`、`KeyLength`、`ERand`、`EDIV`、`IRK`、`Address`、`AddressType`。`AddressType=0` 表示 Public，`1` 表示 Random。导出文件含私钥，勿上传。

## macOS 侧：keychain 与配对库格式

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

本次脚本对两台耳机使用 `UnAuthenticated`，实测可回连；若某设备认证失败，可改用 `Authenticated` 再试。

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

本次 BT5.0 的 keychain 条目还必须满足：

- `service = BluetoothLE`
- `account = "Random <MAC>"`（Windows `AddressType=1`；`AddressType=0` 用 `Public <MAC>`）
- **label（0x00000007）= 该设备在 macOS `PairedDevices` 里的 `Uuid`**。
  `security add-generic-password` 不指定 `-l` 时 label 默认是 service 名 `BluetoothLE`，`bluetoothd` 不会算作已配对 LE 设备（日志 `Found N paired LE devices in local keychain` 会少这一台），设备会像丢失配对一样不出现。
- `-T /usr/sbin/bluetoothd -T /usr/libexec/bluetoothuserd`，且只写 `/Library/Keychains/System.keychain`。

真实地址与 UUID 只留在本地脚本/导出里，仓库内一律用占位符。

## 导入命令与脚本

本机已生成可直接在 macOS 运行的脚本（含密钥，故不在仓库里）：

```sh
sudo sh "/Volumes/<D盘在macOS的挂载名>/bt-windows-to-macos-import.command"
# 预演：加 --dry-run；只导两台经典耳机：加 --classic-only；不重启蓝牙：加 --no-reload
```

脚本做的事（经典蓝牙）：`plutil -lint` 校验 XML → 备份 `/Library/Keychains/System.keychain` 到 `/var/root/bt-import-backup-<时间>/` → 删除同名旧条目后 `security add-generic-password -a <设备MAC> -s MobileBluetooth -w "$XML" -T /usr/sbin/bluetoothd -T /usr/libexec/bluetoothuserd /Library/Keychains/System.keychain` → 回读确认 → `killall bluetoothd bluetoothuserd` 重载。

BLE 设备额外要做两步：

```sh
KC=/Library/Keychains/System.keychain
DB=/Library/Bluetooth/com.apple.MobileBluetooth.ledevices.paired.db
UUID='<PairedDevices.Uuid>'
MAC='<Windows Address 小端翻转后的 6 字节，如 AA:BB:CC:DD:EE:FF>'
ACCT="Random $MAC"                      # AddressType=0 时改为 "Public $MAC"

# 0) 改前备份 keychain 与 LE 配对库
BK="/var/root/bt-import-backup-$(date +%Y%m%d-%H%M%S)"; sudo mkdir -p "$BK"
sudo cp -pL "$KC" "$BK/"
sudo cp -p "$DB"* "$BK/"

# 1) 把 macOS 配对库里的地址同步成 Windows 最新导出的地址
sudo sqlite3 "$DB" "UPDATE PairedDevices SET Address='$ACCT', ResolvedAddress='$ACCT' WHERE Uuid='$UUID';"
sudo sqlite3 -header -column "$DB" "SELECT Uuid,Name,Address,ResolvedAddress FROM PairedDevices WHERE Uuid='$UUID';"

# 2) 重建 BLE keychain 条目（label 必须是设备 UUID）
sudo security delete-generic-password -a "$ACCT" -s BluetoothLE "$KC" 2>/dev/null || true
sudo security add-generic-password -a "$ACCT" -s BluetoothLE -l "$UUID" \
  -w "$(cat ble-device.xml)" -T /usr/sbin/bluetoothd -T /usr/libexec/bluetoothuserd "$KC"

# 3) 重载蓝牙守护进程
sudo killall bluetoothd bluetoothuserd
```

经典蓝牙的手工等价命令（同样先删后建）：

```sh
sudo security delete-generic-password -a "<设备 MAC>" -s MobileBluetooth "$KC" 2>/dev/null || true
sudo security add-generic-password -a "<设备 MAC>" -s MobileBluetooth \
  -w "$(cat classic.xml)" -T /usr/sbin/bluetoothd -T /usr/libexec/bluetoothuserd "$KC"
```

## 排错（基于 2026-12-26 BLE 键盘实测）

用 `log show --last 5m --style compact --predicate 'process == "bluetoothd"'` 看日志，常见现象与处理：

- `Found N paired LE devices in local keychain` 里少了目标设备 → keychain 条目的 label（`0x00000007`）不是设备 UUID（默认成了 `BluetoothLE`）。删除并用 `-l "<PairedDevices.Uuid>"` 重建。
- `Loading keys from keychain for device address Random <旧地址>`，而设备实际广播地址是 Windows 导出的新地址 → 按上面同步 `PairedDevices` 与 keychain 到新地址，再重载 `bluetoothd`。
- `Outgoing LE Connection complete ... status 702`（约 6 秒超时）→ 控制器连的仍是旧地址、设备不在那里广播；核对 `system_profiler SPBluetoothDataType` 与 `PairedDevices` 里的地址。
- 连上约 3 秒后 `LE Link disconnected ... reason 719` → 用了旧 key，或地址/密钥不一致；换成 Windows key 后重载 `bluetoothd`。
- 改完重载后设备未自动回连：按一下键盘按键或重新开关一次蓝牙；`system_profiler SPBluetoothDataType` 显示 `Connected` 且几秒后仍在即正常。
- 回滚：用备份目录里的 `System.keychain` 与 `paired.db*` 覆盖回原位，再 `sudo killall bluetoothd bluetoothuserd`。

## 注意

- 两个系统的蓝牙适配器 MAC 必须一致（同一块 AX200、同一固件地址）；不同适配器不能这样共用。
- 密钥等同凭据；不要提交、截图或发到 issue。脚本只给 `bluetoothd` / `bluetoothuserd` 授权，不用 `-A`。
- BLE 地址会变（可解析私有地址、重新配对后换随机地址）：必须用最后一次配对（Windows）的地址，并同步 macOS `PairedDevices` 与 keychain；只改 keychain 不够。
- 不要依赖 `security add-generic-password -U` 更新已有条目：非交互会话改旧条目的 ACL 会报 `User interaction is not allowed`；先 `delete-generic-password` 再 `add-generic-password`。
- 这是“让 macOS 用 Windows 的 key”；不是复制 Windows 的蓝牙驱动或改 `bluetoothd` 逻辑。与本仓库的 `BTLEAdvFixup` / `ForbiddenItlwm` / `-btlfxa2dpcheck` 无关。
- 校验状态（2026-12-26）：`bash -n` 通过、3 个内嵌 plist 可解析、与 Windows 注册表字节逐项比对通过（Classic 同序，BLE LTK/ERand 同序、IRK 倒序、EDIV 小端）；**三台设备均已在 macOS 26.7.4 实机回连并保持连接**。

## 参考

- [fernvenue：雙系統如何同步藍牙密鑰?](https://blog.fernvenue.com/zh/archives/how-to-sync-bluetooth-in-dual-boot/)（Windows 注册表键与同步思路）
- [Hackintool `WindowsBluetooth.swift`](https://github.com/benbaker76/Hackintool/blob/master/Hackintool/Sources/Features/Utilities/WindowsBluetooth.swift)（macOS 12+ System keychain 的 `MobileBluetooth` / `BluetoothLE` 字段与转换）
- [calepin：macOS dual boot Bluetooth](https://mmems.gitbook.io/calepin/operating-systems/macos/macos-dual-boot-bluetooth)（keychain XML 实例）
- [ArchWiki：Bluetooth § Dual boot pairing](https://wiki.archlinux.org/title/Bluetooth#Dual_boot_pairing)（双系统密钥提取/字节序）
- [pexcn gist：Windows 和 macOS 共享蓝牙配对信息](https://gist.github.com/pexcn/1f5fa959c28f2bc46167c4cf3b974074)（LTK/ERand/EDIV/IRK 对应）
