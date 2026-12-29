# 双系统蓝牙：Windows 配对密钥导入 macOS

> 返回 [主 README](../README.md)

> Language: [English](./Bluetooth.en.md) | 中文（本页）

**状态：已在本机 macOS 26.7.4 实机验证回连（2026-12-26）：AirPods Pro 2、OPPO Enco Free2（经典蓝牙）与 BT5.0（BLE 键盘）均已用 Windows 导出的密钥直接连上。** 仓库不包含任何真实配对密钥或含密钥的脚本。

> **2026-12-28 更新：AirPods 的 key 每次 macOS 连接都会被 MagicPairing 重新派生（不是固定 key）；另有无硬件的 Windows 适配器地址方案。见文末「2026-12-28 补充：MagicPairing 轮换与 Windows 适配器地址方案」。**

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

## 反向同步：macOS → Windows（AirPods 被 macOS 重新配对之后）

2026-12-27 现象：把 Windows 导出的密钥导入 macOS 后，AirPods 在 macOS 上能连；但 AirPods 的经典蓝牙绑定按适配器 MAC 只保存一份，macOS / iPhone / iCloud 或 CTKD 流程可能让它与 macOS 重新配对并刷新 LinkKey。此后 macOS keychain 里是新 key，Windows 注册表里还是旧 key，回到 Windows 后 AirPods 认证失败（`BTHUSB` 事件 ID 16：`The mutual authentication ... failed`，设备 `40:DA:5C:64:C6:33`）。这不是导入失败，而是设备端已经换 key，只能反过来把 macOS 当前的 key 写回 Windows。

### 脚本位置

- Windows：`D:\Files\System\Windows\BT Backup\bt-macos-export\`
  - `export-macos-bt.py` / `export-macos-bt.command`：macOS 导出（读 System keychain → 生成 `.reg`）
  - `import-macos-bt.ps1` / `import-macos-bt.cmd`：Windows 导入（备份 → SYSTEM `reg import` → 回读校验）
  - `README.txt`
- Exchange 卷（exFAT，两边都可读写；macOS 挂载为 `/Volumes/Exchange`）：`bt-macos-export\`，同样一份文件，macOS 直接从 `/Volumes/Exchange/bt-macos-export/` 运行。

### 步骤

1. 启动 macOS，连上 AirPods（确认**真的已连接并能播放声音**；如果只是运行脚本而 AirPods 没连上，keychain 里可能还是上一次的旧 key，导入 Windows 后仍会报 `BTHUSB` Event 16）。
2. 在 macOS 的 **Terminal.app** 里运行：

   ```sh
   sudo /usr/bin/python3 "/Volumes/Exchange/bt-macos-export/export-macos-bt.py"
   ```

   或在 Finder 双击 `/Volumes/Exchange/bt-macos-export/export-macos-bt.command`。
   脚本默认只导出 `targets.txt` 里列出的设备（本机只有 AirPods `40:DA:5C:64:C6:33`），所以只会弹 **一次** System keychain 授权：输入登录密码后点“始终允许 / Always Allow”（只点“允许 / Allow”只会放行本次，每个条目都会再弹）。
   要导出其它设备：加 `--all`（经典 + BLE，每个条目各弹一次授权）或 `--device <MAC>`；只想看会选中哪些条目、不读密钥：`--list`。脚本带单实例锁，重复启动不会叠加弹窗。
   成功后生成 `/Volumes/Exchange/bt-macos-export/macos-bt-keys.reg` 与 `macos-bt-export.json`（导出时间、设备 MAC、key 的 sha256、`reg_sha256`）。
   > 2026-12-28 实测：确认 AirPods 在 macOS 已连接后重新导出（key 变化），Windows 导入后**未重启**、开关一次蓝牙即回连成功。之前失败是导出时 keychain 里还是 AirPods 已不再使用的旧 key。
3. 重启进入 Windows，双击 `D:\Files\System\Windows\BT Backup\bt-macos-export\import-macos-bt.cmd`（管理员）。脚本会：
   - 自动在 D: 与所有卷（含无盘符的 Exchange）中找最新的 `bt-macos-export\macos-bt-keys.reg`；
   - 备份当前 `HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Keys` 到 `backup-Keys-<时间>.reg`；
   - 建临时 SYSTEM 计划任务执行 `reg import`（`Keys` 只有 SYSTEM 可写）；
   - 再以 SYSTEM 导出 Keys 回读校验经典设备密钥匹配，写日志 `import-log.txt`。
4. Windows 会直接使用新密钥，**无需重启**；若 AirPods 未立刻连上，开关一次蓝牙即可（2026-12-28 实测）。

### 注意事项

- **不要 `sc stop BTHPORT`**：`BTHPORT` 是内核驱动（`TYPE: 1 KERNEL_DRIVER`），停它会卡在 `STOP_PENDING`（`Win32_SystemDriver` 变 Degraded），蓝牙直到重启才恢复。Windows 会即时读取 `Keys` 里的新 LinkKey，不用停任何服务。旧备份里的 `恢复蓝牙配对.cmd` 曾含 `sc stop BTHPORT`，已于 2026-12-27 修复（`D:\Windows蓝牙配对备份-20261226` 与 zip 均已更新，不再停任何服务）。
- **`security find-generic-password -w` 不能在 SSH / 无 GUI 会话里读**：System keychain 条目的 ACL 只信任 `/usr/sbin/bluetoothd`，非 GUI 会话会得到 `rc=36` / `User interaction is not allowed`，`SecKeychainItemSetAccess` 同样失败。`security dump-keychain`（只读属性）不受影响，可用来列设备。务必在 Terminal.app 里运行并点“始终允许”；之后同一 item 读取不再弹窗（若 macOS 重建了 item 会再弹一次）。
- 反向导入只覆盖 `.reg` 里出现的设备值（当前导出的经典 + BLE 条目），Windows 里其它设备不受影响。
- 若 macOS 的 AirPods 仍用旧 key（未重新配对），导出内容与 Windows 相同，导入是无害的 no-op。
- 导出的 `.reg` / `.json` 含密钥或密钥哈希，等同凭据，不要提交仓库或外发。
- 回滚：用导入前的 `backup-Keys-*.reg` 以 SYSTEM 执行 `reg import`（同样不要停 BTHPORT）。

### 为什么“导进 macOS 总是被覆盖”

- AirPods 对同一主机适配器只保留一份 Classic bond，且很容易因 iPhone / iCloud 连接或 macOS 的 CTKD 被刷新（`wzin/airpods-dualboot` README 也描述了该行为：key 过期 → 设备拒绝 → 回退到失败的重新配对）。
- 双向同步的正确姿势：**哪边当前能用，就以哪边的 key 为准同步到另一边**。Windows → macOS 用前文流程；macOS 用过（AirPods 被 macOS 刷新）后用本节反向流程。
- 根治思路是让 macOS 和 Windows 在 AirPods 眼里成为两台不同主机：① 给 Windows 单独用一块蓝牙适配器（USB dongle，不同 MAC），AirPods 对两块适配器各存一份 key，互不覆盖；② 不买硬件时改 Windows 适配器地址（Intel 0xFC31，见下节；同样要全部重配）。

### 验证状态（2026-12-27）

- Windows 导入脚本已用当前 Keys 备份在 R7000 实机验证：SYSTEM 导入成功、回读校验 `2/2` 匹配，`bthserv` / `BTHPORT` 保持 `RUNNING`（不重启）。
- macOS 导出脚本已在 HP macOS 26.7.3 用临时 keychain 验证 Classic + BLE 的 plist → `.reg` 转换与字节序。
- R7000 真实 System keychain 上首次运行需在 Terminal.app 点“始终允许”；2026-12-28 最终实测：在 macOS 确认 AirPods 已连接后重新导出（key 变化）→ Windows 导入（未重启，仅开关一次蓝牙）回连成功。
- 排错记录（2026-12-27/28）：导出时若 AirPods 并未真正连接 macOS，keychain 里仍是旧 key，Windows 导入后依然报 `BTHUSB` Event 16；重新在 macOS 连好 AirPods 再导出即可（`key_sha256` 会变化）。
- 旧备份 `恢复蓝牙配对.cmd` 已去掉 `sc stop BTHPORT` / `sc stop bthserv`（2026-12-27）：在 R7000 实测 PsExec 以 SYSTEM 导入 `BTHPORT-Parameters.reg` 成功，Keys 回读 hash 与备份一致（`785E8C99…`），`bthserv` / `BTHPORT` 保持 RUNNING；`SHA256SUMS.txt`、`恢复说明.txt` 与 zip 已同步更新（zip sha256 `5C628EC7…`）。

## 2026-12-28 补充：MagicPairing 轮换与 Windows 适配器地址方案

### 根因：AirPods 的 MagicPairing 每次连接都会换 LTK

AirPods 在 macOS 上（同一 Apple 账户 / iCloud）走的不是普通 Bluetooth 配对，而是 Apple 的 **MagicPairing**：每次连接都会用 iCloud 密钥派生一把新的 LTK，不是只在配对时生成一把永久 key（Sophos：“generates a new LTK for every connection, not merely every time you pair a device”；论文《MagicPairing: Apple's Take on Securing Bluetooth Peripherals》, arXiv:2005.07255）。所以 macOS 每连一次 AirPods，keychain 里的 key 就换一版：导出到 Windows 的 key 只能撑到下一次 macOS 连接，之后又是 BTHUSB Event 16。**“再导出 / 再导入”只能救一次，不是治本**；普通键鼠等固定 LinkKey 设备才有“一份 key 双系统共用”的长期效果（本页前半）。远景 1859514 里“其它设备都行、唯独 AirPods 2 不行”的旧结论也是这个原因。

### 无硬件方案：改 Windows 适配器地址（Intel 0xFC31，2026-12-28 实测）

原理：BD_ADDR 是控制器级地址。把 Windows 的 AX200 蓝牙地址换成与 macOS 不同的地址（如原 `B8:9A:2A:55:E6:7C` → `BA:9A:2A:55:E6:7C`，首字节置 locally-administered bit 0x02），macOS 仍是原地址，AirPods 把两者当成两台主机、各存一份 key，不再互相覆盖。

- **代价（必须知道）**：改地址就是换主机身份，设备端按旧地址存的**所有**配对都会作废、必须**全部重新配对一次**（`bluez/bluez#2966` 原话：changing the address breaks every existing pairing）。不能只让 AirPods 用新地址、其他设备留旧地址——一个控制器同一时刻只有一个 public address，没有 per-device 地址；要并存只能有两个控制器。
- **命令**：Intel 私有 HCI 命令 `0xFC31`（Linux `drivers/bluetooth/btintel.c` 的 `btintel_set_bdaddr()` 用同一条），Windows 经 `IOCTL_BTH_HCI_VENDOR_COMMAND`（0x00410050）发 `BTH_VENDOR_SPECIFIC_COMMAND`：`ManufacturerId=0x0002`（Intel）、`LmpVersion=0`、`MatchAnySinglePattern=1`、`HciHeader.OpCode=0xFC31`、`HciHeader.TotalParameterLength=6`、`Data`=6 字节地址（显示顺序倒序：`BA:9A:2A:55:E6:7C` → `7C E6 55 2A 9A BA`）。**`bthioctl.h` 的结构是 pack(1)**：Data 从偏移 9 开始（按默认对齐放到偏移 10 会 `ERROR_INVALID_PARAMETER` 87）；还要在 token 里启用 `SeLoadDriverPrivilege`（`LookupPrivilegeValue` 的字符串就是 `SeLoadDriverPrivilege`，不是 `SeLoadDriverName`）。
- **生效**：发完 0xFC31 控制器回 `Command Complete 0E 04 01 31 FC 00`（opcode 0xFC31, status 0x00）；但 BthPort 还缓存旧地址（BluetoothGetRadioInfo 仍显示旧值）。对 `Win32_PnPEntity`（`USB\VID_8087&PID_0029\6&DBEE9AA&0&3`）做 **Disable → Enable** 后，`BluetoothGetRadioInfo` 与 `Get-NetAdapter`（Bluetooth Network Connection）都变成 `BA:9A:2A:55:E6:7C`（2026-12-28 实测）。`Restart-Service bthserv` 不够；`pnputil /restart-device` 说需要重启也不顶。
- **非持久**：每次 Windows 启动都要重发 0xFC31 + 同样的 WMI refresh（本机已建 `BT-Address-Restore-AtBoot` SYSTEM 开机任务；脚本 `change-bt-address-0xfc31.ps1` / `restore-bt-address-on-boot.ps1` 在 `D:\Files\System\Windows\BT Backup\bt-macos-export`，未入库）。刷新后旧配对已清空（Get-PnpDevice 只剩 Intel 适配器）；重新配对后 Windows 的新 key 会写到 `...\Parameters\Keys\ba9a2a55e67c`（旧 `b89a...` 下的旧值还在），全新配对结果待实测。2026-12-28 19:56 首版开机任务失败（wrapper 把输出重定向到脚本 Write-Log 的同一个 log → 文件独占冲突，LastTaskResult=1）；20:00 已修 wrapper（不再同文件重定向）和 PowerShell 5.1 下 `Get-CimInstance -Filter "DeviceID='USB\...'"` 的反斜杠匹配（改 `Get-CimInstance Win32_PnPEntity | Where-Object { $_.DeviceID -eq $bthDev.InstanceId }`），20:01 重测 LastTaskResult=0、BA 生效。 Windows 侧完整记录（0xFC31、开机任务、BtAudioUtil 与 Equalizer APO 共存）见 [Lenovo-Legion-R7000-2020-Windows-7-8.1 的 docs/windows-11/bluetooth-airpods-dualboot.md](https://github.com/Emilelu/Lenovo-Legion-R7000-2020-Windows-7-8.1/blob/main/docs/windows-11/bluetooth-airpods-dualboot.md)。
- 另一条无硬件想法（未采用）：`dlech/windows-vhci-driver` 虚拟蓝牙控制器在 testsigning 下能起虚拟 radio，但 implementation-plan 写明只跑通 LE/GATT，BR/EDR 只到初始化——AirPods 音频走 Classic A2DP，接不了；测试签名不是障碍，BR/EDR 才是。

## 注意

- 本页前文的「共用同一份 Windows key」方法要求两个系统的蓝牙适配器 MAC 一致（同一块 AX200、同一固件地址）。2026-12-28 的 0xFC31 改地址方案是另一条路：两边地址刻意不同，不靠共享 key。一个控制器同一时刻只有一个 BD_ADDR，不能只给 AirPods 一个新地址而其它设备留旧地址；要并存只能两个控制器。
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
- [MagicPairing: Apple's Take on Securing Bluetooth Peripherals (arXiv:2005.07255)](https://arxiv.org/abs/2005.07255)（每次连接派生新 LTK）
- [Sophos: Apple “MagicPairing” for AirPods – the magic isn’t perfect yet](https://www.sophos.com/en-us/blog/apple-magicpairing-for-airpods-the-magic-isnt-perfect-yet)（same, 通俗版）
- [Linux btintel.c — btintel_set_bdaddr() 0xFC31](https://github.com/torvalds/linux/blob/master/drivers/bluetooth/btintel.c) · [IOCTL_BTH_HCI_VENDOR_COMMAND](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/bthioctl/ni-bthioctl-ioctl_bth_hci_vendor_command) · [bluez/bluez#2966](https://github.com/bluez/bluez/issues/2966) · [dlech/windows-vhci-driver](https://github.com/dlech/windows-vhci-driver)
