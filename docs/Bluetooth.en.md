# Dual-boot Bluetooth: importing Windows pairing keys into macOS

> Back to [main README](../README.md)

> Language: English (this page) | [中文](./Bluetooth.md)

**Status: verified on hardware with macOS 26.7.4 (2026-12-26): AirPods Pro 2, OPPO Enco Free2 (Classic Bluetooth) and BT5.0 (BLE keyboard) all reconnect using the keys exported from Windows.** This repository contains no real pairing keys and no script that embeds them.

> **2026-12-28 update: AirPods' key is re-derived by MagicPairing on every macOS connection (not a fixed key); a hardware-free Windows adapter-address route is included too. See “2026-12-28 addendum: MagicPairing key rotation and the Windows adapter address route” at the end.**

## How it works

When a Bluetooth device pairs with a host, both sides derive a 128-bit LinkKey (for BLE, a set of keys such as LTK/IRK). The device keeps one key for one host address. Windows and macOS each create their own key when paired separately, so switching systems normally forces a re-pair. Make both systems use the **same Windows key** and the device reconnects without pairing again:

- Windows keeps the keys under `HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Keys\<adapter MAC>`. Only SYSTEM can read it, so export it by running reg as SYSTEM through Sysinternals PsExec.
- On macOS 12+ the keys live in the **System keychain**: Classic Bluetooth is a generic password with `service = MobileBluetooth` and `account = <device MAC>`; BLE uses `service = BluetoothLE` with `account = "Random <MAC>"` or `"Public <MAC>"`, and the item's label (the `0x00000007` attribute in `security dump-keychain`) must be the device **UUID** from the macOS pairing database. macOS 11 and older kept LinkKeys in `/private/var/root/Library/Preferences/com.apple.bluetoothd.plist` (`LinkKeys`), which this page does not cover.
- BLE has a second piece of state: the macOS LE pairing database `/Library/Bluetooth/com.apple.MobileBluetooth.ledevices.paired.db` (SQLite, table `PairedDevices`). Its `Uuid`, `Name`, `Address` and `ResolvedAddress` must line up with the keychain item. **A BLE device may rotate its random address when re-paired**: take the address from the latest (Windows) pairing and update both the keychain account and `PairedDevices.Address/ResolvedAddress`; otherwise macOS keeps connecting to the old address.
- The password of either keychain item is an XML plist. Write it with `security add-generic-password`, pass `-T /usr/sbin/bluetoothd` (optionally also `/usr/libexec/bluetoothuserd`), and write only to `System.keychain`.

## Devices exported for this machine (2026-12-23)

The three devices paired in Windows (adapter: the built-in Intel AX200; both systems use the same Bluetooth address):

| Device | Type | macOS item |
|---|---|---|
| AirPods Pro 2 | Classic BR/EDR | `MobileBluetooth` / `<device MAC>` |
| OPPO Enco Free2 | Classic BR/EDR | `MobileBluetooth` / `<device MAC>` |
| BT5.0 (BLE keyboard) | BLE (Windows `AddressType=1`, Random) | `BluetoothLE` / `Random <MAC>`, label = `<PairedDevices.Uuid>` |

Windows `Keys`/`Devices` also retains old entries from around May 2026 (iPhone, iPad Pro, Xbox controllers). They are not among the current three and were not exported. Pairing keys exist only in the local key script (e.g. `D:\bt-windows-to-macos-import.command`, explained by the matching `.txt`); **never commit it back to the repository**.

> A BLE device can end up with different random addresses after pairing on macOS and Windows (that is what happened to `BT5.0`: its old macOS record and the new Windows export had different addresses). Use the address from the latest Windows pairing and sync both `PairedDevices` and the keychain as shown below.

## Windows side: export as SYSTEM

```powershell
PsExec64.exe -s -accepteula reg.exe export `
  "HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Keys" `
  "D:\BTHPORT-Keys.reg" /y
# Optional: export the device table/names for cross-checking
PsExec64.exe -s -accepteula reg.exe export `
  "HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Devices" `
  "D:\BTHPORT-Devices.reg" /y
```

A Classic device's LinkKey is the 16-byte REG_BINARY value named after the device MAC directly under the adapter key. A BLE device is a subkey named after the device MAC containing `LTK`, `KeyLength`, `ERand`, `EDIV`, `IRK`, `Address` and `AddressType`. `AddressType=0` is Public, `1` is Random. The export contains private keys — do not upload it.

## macOS side: keychain and pairing database formats

### 1) Classic Bluetooth → `MobileBluetooth`

Password XML (`LinkKey` is the 16-byte key as uppercase hex separated by `-`, same byte order as the Windows value; `LocalAddress` is the host adapter MAC):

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

The local script uses `UnAuthenticated` for both headsets and they reconnect on hardware; if a device fails authentication, try `Authenticated`.

### 2) BLE → `BluetoothLE`

The password XML has two dictionaries, `Local Encryption` and `Remote Encryption`, plus `Remote IRK`. Field mapping and byte order:

| macOS plist key | Windows value | Transform |
|---|---|---|
| `Remote Encryption` → `Long-term Key` | `LTK` | 16 bytes, same order |
| `Remote Encryption` → `Long-term Key Length` | `KeyLength` | 16 (`0x10`) |
| `Remote Encryption` → `Random Number` | `ERand` | 8 bytes, same order |
| `Remote Encryption` → `Encrypted Diversifier` | `EDIV` | 2 bytes little-endian (`0xa01b` → `1b a0`) |
| `Remote IRK` | `IRK` | 16 bytes, **reversed** |
| `Local Encryption` → `Long-term Key` etc. | `LTK` / `KeyLength` | same as Remote, plus `Long-term Key Type = 03` |

For the BT5.0 keyboard the keychain item must also satisfy:

- `service = BluetoothLE`
- `account = "Random <MAC>"` (Windows `AddressType=1`; use `Public <MAC>` when `AddressType=0`)
- **label (`0x00000007`) = the device's `Uuid` in macOS `PairedDevices`**.
  Without `-l`, `security add-generic-password` defaults the label to the service name (`BluetoothLE`); `bluetoothd` then does not count the item as a paired LE device (the log `Found N paired LE devices in local keychain` omits it) and the device behaves as if its pairing is gone.
- `-T /usr/sbin/bluetoothd -T /usr/libexec/bluetoothuserd`, and only `/Library/Keychains/System.keychain`.

Real addresses and UUIDs stay only in local scripts/exports; this repository uses placeholders.

## Import commands and script

The runnable macOS script is generated locally (it embeds keys, so it is not in the repository):

```sh
sudo sh "/Volumes/<mount name of the D partition>/bt-windows-to-macos-import.command"
# dry run: --dry-run; classic two headsets only: --classic-only; do not restart Bluetooth: --no-reload
```

What the script does (Classic): `plutil -lint` the XML → back up `/Library/Keychains/System.keychain` to `/var/root/bt-import-backup-<timestamp>/` → delete the old item with the same account and run `security add-generic-password -a <device MAC> -s MobileBluetooth -w "$XML" -T /usr/sbin/bluetoothd -T /usr/libexec/bluetoothuserd /Library/Keychains/System.keychain` → read back to confirm → `killall bluetoothd bluetoothuserd` to reload.

For a BLE device two extra things are required:

```sh
KC=/Library/Keychains/System.keychain
DB=/Library/Bluetooth/com.apple.MobileBluetooth.ledevices.paired.db
UUID='<PairedDevices.Uuid>'
MAC='<6 bytes from the Windows Address, little-endian reversed, e.g. AA:BB:CC:DD:EE:FF>'
ACCT="Random $MAC"                      # use "Public $MAC" when AddressType=0

# 0) Back up keychain and LE pairing database first
BK="/var/root/bt-import-backup-$(date +%Y%m%d-%H%M%S)"; sudo mkdir -p "$BK"
sudo cp -pL "$KC" "$BK/"
sudo cp -p "$DB"* "$BK/"

# 1) Point the macOS pairing DB at the latest Windows address
sudo sqlite3 "$DB" "UPDATE PairedDevices SET Address='$ACCT', ResolvedAddress='$ACCT' WHERE Uuid='$UUID';"
sudo sqlite3 -header -column "$DB" "SELECT Uuid,Name,Address,ResolvedAddress FROM PairedDevices WHERE Uuid='$UUID';"

# 2) Recreate the BLE keychain item (label must be the device UUID)
sudo security delete-generic-password -a "$ACCT" -s BluetoothLE "$KC" 2>/dev/null || true
sudo security add-generic-password -a "$ACCT" -s BluetoothLE -l "$UUID" \
  -w "$(cat ble-device.xml)" -T /usr/sbin/bluetoothd -T /usr/libexec/bluetoothuserd "$KC"

# 3) Reload the Bluetooth daemons
sudo killall bluetoothd bluetoothuserd
```

Manual equivalent for Classic Bluetooth (also delete first, then add):

```sh
sudo security delete-generic-password -a "<device MAC>" -s MobileBluetooth "$KC" 2>/dev/null || true
sudo security add-generic-password -a "<device MAC>" -s MobileBluetooth \
  -w "$(cat classic.xml)" -T /usr/sbin/bluetoothd -T /usr/libexec/bluetoothuserd "$KC"
```

## Troubleshooting (from the 2026-12-26 BLE keyboard test)

Use `log show --last 5m --style compact --predicate 'process == "bluetoothd"'` and look for:

- `Found N paired LE devices in local keychain` omits the target device → its keychain label (`0x00000007`) is not the device UUID (defaulted to `BluetoothLE`). Delete and recreate with `-l "<PairedDevices.Uuid>"`.
- `Loading keys from keychain for device address Random <old address>` while the device actually advertises the new Windows-exported address → sync `PairedDevices` and the keychain to the new address as above, then reload `bluetoothd`.
- `Outgoing LE Connection complete ... status 702` (about 6 s timeout) → the controller is still connecting to an old address where the device is not advertising; compare `system_profiler SPBluetoothDataType` with `PairedDevices`.
- `LE Link disconnected ... reason 719` about 3 s after connecting → old key, or address/key mismatch; replace with the Windows key and reload `bluetoothd`.
- If the device does not reconnect automatically after reload: press a key on the keyboard or toggle Bluetooth once; `system_profiler SPBluetoothDataType` should show `Connected` and remain connected after several seconds.
- To roll back: restore `System.keychain` and `paired.db*` from the backup directory, then `sudo killall bluetoothd bluetoothuserd`.

## Reverse sync: macOS → Windows (after macOS re-keys AirPods)

Observed 2026-12-27: after importing the Windows-exported key into macOS, AirPods connect on macOS; however AirPods keep only one Classic bond per host adapter MAC, and macOS / iPhone / iCloud or CTKD may make AirPods re-pair with macOS and rotate the LinkKey. macOS then holds the new key in its keychain while Windows still has the old one, so back on Windows AirPods fail authentication (`BTHUSB` Event ID 16: `The mutual authentication ... failed`, device `40:DA:5C:64:C6:33`). This is not a failed import: the device changed its key. The fix is to write macOS's current key back to Windows.

### Script locations

- Windows: `D:\Files\System\Windows\BT Backup\bt-macos-export\`
  - `export-macos-bt.py` / `export-macos-bt.command`: macOS export (read System keychain → generate `.reg`)
  - `import-macos-bt.ps1` / `import-macos-bt.cmd`: Windows import (backup → SYSTEM `reg import` → read-back verification)
  - `README.txt`
- Exchange volume (exFAT, writable from both systems; mounted as `/Volumes/Exchange` on macOS): `bt-macos-export\` — the same files; macOS runs the export from `/Volumes/Exchange/bt-macos-export/`.

### Steps

1. Boot macOS, connect AirPods (confirm they are actually connected and can play audio; if AirPods are not connected the keychain may still hold the old key and Windows will keep logging `BTHUSB` Event 16).
2. In macOS **Terminal.app** run:

   ```sh
   sudo /usr/bin/python3 "/Volumes/Exchange/bt-macos-export/export-macos-bt.py"
   ```

   or double-click `/Volumes/Exchange/bt-macos-export/export-macos-bt.command` in Finder.
   By default the script exports only the devices listed in `targets.txt` (here just AirPods `40:DA:5C:64:C6:33`), so it triggers **one** System-keychain prompt: enter the login password and click “Always Allow” (clicking only “Allow” permits that single call and prompts again for every other item).
   Use `--all` to export every Classic + BLE item (one prompt per item) or `--device <MAC>`; `--list` shows the selection without reading secrets. A single-instance lock prevents overlapping prompt storms.
   On success it writes `/Volumes/Exchange/bt-macos-export/macos-bt-keys.reg` and `macos-bt-export.json` (export time, device MACs, key sha256, `reg_sha256`).
   > Verified 2026-12-28: after confirming AirPods were connected on macOS and re-exporting (the key changed), the Windows import worked **without a reboot** — toggling Bluetooth once was enough. The earlier failure was because the exported keychain key was stale (no longer held by AirPods).
3. Boot Windows and double-click `D:\Files\System\Windows\BT Backup\bt-macos-export\import-macos-bt.cmd` (as Administrator). It will:
   - find the newest `bt-macos-export\macos-bt-keys.reg` on D: and across all volumes (including the drive-letter-less Exchange volume);
   - back up the current `HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Keys` to `backup-Keys-<time>.reg`;
   - run `reg import` via a temporary SYSTEM scheduled task (`Keys` is writable only by SYSTEM);
   - export Keys as SYSTEM again to verify the Classic device keys match, writing `import-log.txt`.
4. Windows uses the new keys immediately — **no reboot needed**; if AirPods do not connect at once, toggle Bluetooth off and on (verified 2026-12-28).

### Notes

- **Never run `sc stop BTHPORT`**: `BTHPORT` is a kernel driver (`TYPE: 1 KERNEL_DRIVER`); stopping it leaves it stuck in `STOP_PENDING` (`Win32_SystemDriver` Degraded) and Bluetooth stays broken until reboot. Windows picks up new LinkKeys from `Keys` immediately; no service needs to be stopped. The old backup `恢复蓝牙配对.cmd` used to contain `sc stop BTHPORT`; fixed on 2026-12-27 (both `D:\Windows蓝牙配对备份-20261226` and its zip were updated and no longer stop any service).
- **`security find-generic-password -w` cannot read from SSH / a non-GUI session**: the System keychain item ACL trusts only `/usr/sbin/bluetoothd`; from a non-GUI session it returns `rc=36` / `User interaction is not allowed`, and `SecKeychainItemSetAccess` fails the same way. `security dump-keychain` (attributes only) is unaffected and can list devices. Run from Terminal.app and click “Always Allow”; later reads of the same item are silent (a prompt returns if macOS recreates the item).
- The reverse import only overwrites device values present in the `.reg` (the exported Classic + BLE entries); other Windows devices are untouched.
- If AirPods are still on the old key on macOS (not re-paired), the export matches Windows and importing it is a harmless no-op.
- The exported `.reg` / `.json` contain keys or key hashes — treat as credentials; never commit or share them.
- Roll back by importing a pre-import `backup-Keys-*.reg` as SYSTEM (again without stopping BTHPORT).

### Why importing into macOS keeps getting overwritten

- AirPods keep only one Classic bond per host adapter MAC and readily drop/refresh it after iPhone / iCloud connections or macOS CTKD (see also the `wzin/airpods-dualboot` README: stale key → device rejects it → falls back to a failing fresh pairing).
- The right mental model: **whichever side currently works is authoritative — sync its key to the other side.** For Windows → macOS use the flow above; after using macOS (when AirPods were re-keyed there), use this reverse flow.
- The thorough fix is to make macOS and Windows two different hosts to the AirPods: (1) a separate Bluetooth adapter for Windows (USB dongle with a different MAC) — AirPods keep one key per adapter, so the two systems no longer overwrite each other; or (2) without new hardware, change the Windows adapter address (Intel 0xFC31, next section; all devices must be re-paired as well).

### Verification status (2026-12-27)

- The Windows import script was tested on R7000 with the current Keys backup: SYSTEM import succeeded, read-back verification matched `2/2` Classic keys, and `bthserv` / `BTHPORT` stayed `RUNNING` (no reboot).
- The macOS export script was tested on HP (macOS 26.7.3) with a temporary keychain for Classic + BLE plist → `.reg` conversion and byte order.
- On the real R7000 System keychain the first run needs “Always Allow” in Terminal.app; final hardware test 2026-12-28: confirm AirPods connected on macOS, re-export (new key) → Windows import (no reboot, just one Bluetooth toggle) reconnected successfully.
- Troubleshooting (2026-12-27/28): if AirPods are not actually connected on macOS when exporting, the keychain still holds a stale key and Windows keeps logging `BTHUSB` Event 16. Reconnect AirPods on macOS, export again (`key_sha256` changes), and re-import.
- The old backup `恢复蓝牙配对.cmd` no longer contains `sc stop BTHPORT` / `sc stop bthserv` (fixed 2026-12-27): tested on R7000 — PsExec imported `BTHPORT-Parameters.reg` as SYSTEM, the read-back Keys hash matched the backup (`785E8C99…`), and `bthserv` / `BTHPORT` stayed RUNNING; `SHA256SUMS.txt`, `恢复说明.txt` and the zip were updated (zip sha256 `5C628EC7…`).

## 2026-12-28 addendum: MagicPairing key rotation and the Windows adapter address route

### Root cause: AirPods' MagicPairing derives a new LTK on every connection

On macOS (with the same Apple Account / iCloud) AirPods do not use ordinary Bluetooth pairing: they use Apple's **MagicPairing**, which derives a fresh LTK from iCloud keys on every connection, not a single permanent key created at pairing time (Sophos: “generates a new LTK for every connection, not merely every time you pair a device”; paper *MagicPairing: Apple's Take on Securing Bluetooth Peripherals*, arXiv:2005.07255). So every time macOS connects the AirPods the keychain key changes version: a key exported to Windows only survives until the next macOS connection, after which BTHUSB Event 16 returns. **Re-export/re-import is a one-shot rescue, not a fix**; only fixed-LinkKey devices (keyboards, mice) get the long-lived “one key shared by both systems” behaviour described at the top of this page. The old observation in pcbeta thread 1859514 (“every other device works, only AirPods 2 does not”) has the same cause.

### Hardware-free route: change the Windows adapter address (Intel 0xFC31, tested 2026-12-28)

Principle: BD_ADDR is a controller-level address. Give the Windows AX200 a public address different from macOS (e.g. original `B8:9A:2A:55:E6:7C` → `BA:9A:2A:55:E6:7C`, set the locally-administered bit 0x02 in the first byte); macOS keeps the original address, so AirPods see two hosts and keep one key each without overwriting each other.

- **Cost (must know)**: changing the address changes the host identity; **every** existing pairing stored on the device is invalidated and all devices must be **re-paired once** (`bluez/bluez#2966`: changing the address breaks every existing pairing). You cannot give only AirPods the new address while other devices keep the old one — a controller has one public address at a time and no per-device address; only two controllers could coexist.
- **Command**: Intel vendor HCI command `0xFC31` (the same one as `btintel_set_bdaddr()` in Linux `drivers/bluetooth/btintel.c`), sent from Windows with `IOCTL_BTH_HCI_VENDOR_COMMAND` (0x00410050) and `BTH_VENDOR_SPECIFIC_COMMAND`: `ManufacturerId=0x0002` (Intel), `LmpVersion=0`, `MatchAnySinglePattern=1`, `HciHeader.OpCode=0xFC31`, `HciHeader.TotalParameterLength=6`, `Data`=6-byte address (reverse display order: `BA:9A:2A:55:E6:7C` → `7C E6 55 2A 9A BA`). **`bthioctl.h` structures are pack(1)**: Data starts at offset 9 (a default-aligned buffer puts it at 10 and returns `ERROR_INVALID_PARAMETER` 87); the token also needs `SeLoadDriverPrivilege` enabled (the `LookupPrivilegeValue` string is `SeLoadDriverPrivilege`, not `SeLoadDriverName`).
- **Apply**: after 0xFC31 the controller returns `Command Complete 0E 04 01 31 FC 00` (opcode 0xFC31, status 0x00), but BthPort still caches the old address (BluetoothGetRadioInfo still shows the old value). WMI `Win32_PnPEntity` **Disable → Enable** (instance `USB\VID_8087&PID_0029\6&DBEE9AA&0&3`) makes `BluetoothGetRadioInfo` and `Get-NetAdapter` (Bluetooth Network Connection) both show `BA:9A:2A:55:E6:7C` (tested 2026-12-28). `Restart-Service bthserv` is not enough; `pnputil /restart-device` says a reboot is needed and does not help either.
- **Not persistent**: re-send 0xFC31 and repeat the WMI refresh on every Windows boot (a `BT-Address-Restore-AtBoot` SYSTEM startup task was registered; `change-bt-address-0xfc31.ps1` / `restore-bt-address-on-boot.ps1` live in `D:\Files\System\Windows\BT Backup\bt-macos-export`, not in the repo). After the refresh old pairings are gone (Get-PnpDevice shows only the Intel adapter); after re-pairing Windows writes new keys under `...\Parameters\Keys\ba9a2a55e67c` (old values remain under `b89a...`) — the full new pairing is untested so far. The first 19:56 startup attempt failed (the wrapper redirected output into the same log the script's Write-Log appends to -> file-sharing violation, LastTaskResult=1); fixed at 20:00 (no same-file redirect; in PowerShell 5.1 a `Get-CimInstance -Filter "DeviceID='USB\...'"` backslash match also failed, so it now uses `Get-CimInstance Win32_PnPEntity | Where-Object { $_.DeviceID -eq $bthDev.InstanceId }`); 20:01 retest: LastTaskResult=0, BA applied. The full Windows-side write-up (0xFC31, startup task, BtAudioUtil vs Equalizer APO) is in [Lenovo-Legion-R7000-2020-Windows-7-8.1: docs/windows-11/bluetooth-airpods-dualboot.md](https://github.com/Emilelu/Lenovo-Legion-R7000-2020-Windows-7-8.1/blob/main/docs/windows-11/bluetooth-airpods-dualboot.md).
- Another hardware-free idea (not used): `dlech/windows-vhci-driver` virtual Bluetooth controller can start a virtual radio under testsigning, but its implementation-plan says only LE/GATT works and BR/EDR stops at initialisation — AirPods audio uses Classic A2DP, so it cannot drive them; test signing was never the blocker, BR/EDR is.

## Caveats

- The “share one Windows key” method above requires both systems to use the same Bluetooth adapter MAC (the same AX200 with the same firmware address). The 2026-12-28 0xFC31 address route is different: the addresses are deliberately different and keys are not shared. A controller has one BD_ADDR at a time, so you cannot give only AirPods a new address and leave other devices on the old one; two controllers are needed for that.
- Keys are credentials: never post them, screenshot them or put them in an issue. The script grants access only to `bluetoothd` / `bluetoothuserd`; it does not use `-A`.
- BLE addresses change (resolvable private addresses, or a new random address after re-pairing): use the address from the last pairing (Windows) and sync macOS `PairedDevices` plus the keychain; updating the keychain alone is not enough.
- Do not rely on `security add-generic-password -U` to update an existing item: changing the ACL of an existing item in a non-interactive session fails with `User interaction is not allowed`. Delete the item first, then add it.
- This makes macOS use the Windows key. It does not copy drivers or alter `bluetoothd`. It is unrelated to this repository's `BTLEAdvFixup` / `ForbiddenItlwm` / `-btlfxa2dpcheck`.
- Validation (2026-12-26): `bash -n` passes, all three embedded plists parse, bytes match the Windows registry (Classic same order; BLE LTK/ERand same order, IRK reversed, EDIV little-endian); **all three devices reconnected on hardware with macOS 26.7.4 and stayed connected**.

## References

- [fernvenue: how to sync Bluetooth keys in dual boot](https://blog.fernvenue.com/zh/archives/how-to-sync-bluetooth-in-dual-boot/) (Windows registry keys and sync idea)
- [Hackintool `WindowsBluetooth.swift`](https://github.com/benbaker76/Hackintool/blob/master/Hackintool/Sources/Features/Utilities/WindowsBluetooth.swift) (macOS 12+ System-keychain `MobileBluetooth` / `BluetoothLE` fields and conversions)
- [calepin: macOS dual boot Bluetooth](https://mmems.gitbook.io/calepin/operating-systems/macos/macos-dual-boot-bluetooth) (keychain XML examples)
- [ArchWiki: Bluetooth § Dual boot pairing](https://wiki.archlinux.org/title/Bluetooth#Dual_boot_pairing) (extraction and byte order)
- [pexcn gist: share Bluetooth pairing data between Windows and macOS](https://gist.github.com/pexcn/1f5fa959c28f2bc46167c4cf3b974074) (LTK/ERand/EDIV/IRK mapping)
- [MagicPairing: Apple's Take on Securing Bluetooth Peripherals (arXiv:2005.07255)](https://arxiv.org/abs/2005.07255) (new LTK per connection)
- [Sophos: Apple “MagicPairing” for AirPods – the magic isn’t perfect yet](https://www.sophos.com/en-us/blog/apple-magicpairing-for-airpods-the-magic-isnt-perfect-yet) (plain-language version)
- [Linux btintel.c — btintel_set_bdaddr() 0xFC31](https://github.com/torvalds/linux/blob/master/drivers/bluetooth/btintel.c) · [IOCTL_BTH_HCI_VENDOR_COMMAND](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/bthioctl/ni-bthioctl-ioctl_bth_hci_vendor_command) · [bluez/bluez#2966](https://github.com/bluez/bluez/issues/2966) · [dlech/windows-vhci-driver](https://github.com/dlech/windows-vhci-driver)
