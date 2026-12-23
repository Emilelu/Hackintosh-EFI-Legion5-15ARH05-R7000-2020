# Dual-boot Bluetooth: importing Windows pairing keys into macOS

> Back to [main README](../README.md)

> Language: English (this page) | [中文](./Bluetooth.md)

**Status: procedure implemented in a local script; the reconnect on macOS has not been verified on hardware yet (2026-12-23).** This repository contains no real pairing keys and no script that embeds them.

## How it works

When a Bluetooth device pairs with a host, both sides derive a 128-bit LinkKey (for BLE, a set of keys such as LTK/IRK). The device keeps one key for one host address. Windows and macOS each create their own key when paired separately, so switching systems normally forces a re-pair. Make both systems use the **same Windows key** and the device reconnects without pairing again:

- Windows keeps the keys under `HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Keys\<adapter MAC>`. Only SYSTEM can read it, so export it by running reg as SYSTEM through Sysinternals PsExec.
- On macOS 12+ the keys live in the **System keychain**: Classic Bluetooth is a generic password with `service = MobileBluetooth` and `account = <device MAC>`; BLE uses `service = BluetoothLE` with `account = "Random <MAC>"` or `"Public <MAC>"`. macOS 11 and older kept LinkKeys in `/private/var/root/Library/Preferences/com.apple.bluetoothd.plist` (`LinkKeys`), which this page does not cover.
- The password of either item is an XML plist. Write it with `security add-generic-password`, pass `-T /usr/sbin/bluetoothd` (optionally also `/usr/libexec/bluetoothuserd`), and write only to `System.keychain`.

## Devices exported for this machine (2026-12-23)

The three devices currently paired in Windows (adapter: the built-in Intel AX200; both systems use the same Bluetooth address):

| Device | Type | macOS item |
|---|---|---|
| AirPods Pro 2 | Classic BR/EDR | `MobileBluetooth` / `<device MAC>` |
| OPPO Enco Free2 | Classic BR/EDR | `MobileBluetooth` / `<device MAC>` |
| BT5.0 | BLE (Windows `AddressType=1`, Random) | `BluetoothLE` / `Random <device MAC>` |

Windows `Keys`/`Devices` also retains old entries from around May 2026 (iPhone, iPad Pro, Xbox controllers). They are not among the current three and were not exported. The pairing keys exist only in the local `D:\bt-windows-to-macos-import.command` (explained by `D:\bt-windows-to-macos-import.txt`); **never commit it back to the repository**.

## Windows side: export as SYSTEM

```powershell
PsExec64.exe -s -accepteula reg.exe export `
  "HKLM\SYSTEM\CurrentControlSet\Services\BTHPORT\Parameters\Keys" `
  "D:\BTHPORT-Keys.reg" /y
```

A Classic device's LinkKey is the 16-byte REG_BINARY value named after the device MAC directly under the adapter key. A BLE device is a subkey named after the device MAC containing `LTK`, `KeyLength`, `ERand`, `EDIV`, `IRK`, `Address` and `AddressType`. `AddressType=0` is Public, `1` is Random. The export contains private keys — do not upload it.

## macOS side: keychain formats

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

The script uses `UnAuthenticated` for both headsets; if authentication fails, try `Authenticated` (untested on this machine).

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

The keychain account for BT5.0 is `Random <device MAC>` (from Windows `AddressType=1` and the little-endian `Address` converted back to its 6 MAC bytes). Real addresses stay only in the local script/export; this repository uses placeholders.

## Import command and script

The runnable macOS script is already generated locally (it embeds the keys, so it is not in the repository):

```sh
sudo sh "/Volumes/<mount name of the D partition>/bt-windows-to-macos-import.command"
# dry run: --dry-run; classic two headsets only: --classic-only; do not restart Bluetooth: --no-reload
```

What the script does: `plutil -lint` the three XML payloads → back up `/Library/Keychains/System.keychain` to `/var/root/bt-import-backup-<timestamp>/` → `security add-generic-password -U -a <device MAC> -s <service> -w "$XML" -T /usr/sbin/bluetoothd -T /usr/libexec/bluetoothuserd /Library/Keychains/System.keychain` → read back the item to confirm → `killall bluetoothd bluetoothuserd` to reload. Then check System Settings → Bluetooth; if the device still holds an older pairing record, remove (“Forget”) it and toggle Bluetooth; if it still fails, reboot macOS once.

Equivalent manual command:

```sh
security add-generic-password -U -a "<device MAC>" -s "MobileBluetooth" \
  -w "$(cat classic.xml)" -T /usr/sbin/bluetoothd -T /usr/libexec/bluetoothuserd \
  /Library/Keychains/System.keychain
```

## Caveats

- Both systems must use the same Bluetooth adapter MAC (the same AX200 with the same firmware address). Different adapters cannot share keys this way.
- Keys are credentials: never post them, screenshot them or put them in an issue. The script grants access only to `bluetoothd` / `bluetoothuserd`; it does not use `-A`.
- BLE addresses change (resolvable private addresses, or after re-pairing). Re-export if BT5.0's Random address changes.
- `-U` overwrites an existing item with the same account/service: an old macOS key for the same device is replaced by the Windows one.
- This makes macOS use the Windows key. It does not copy drivers or alter `bluetoothd`. It is unrelated to this repository's `BTLEAdvFixup` / `ForbiddenItlwm` / `-btlfxa2dpcheck`.
- Validation: `bash -n` passes; all three embedded plists parse; bytes were compared item by item with the Windows registry (Classic same order; BLE LTK/ERand same order, IRK reversed, EDIV little-endian). **Real connection is not yet verified.**

## References

- [fernvenue: how to sync Bluetooth keys in dual boot](https://blog.fernvenue.com/zh/archives/how-to-sync-bluetooth-in-dual-boot/) (Windows registry keys and sync idea)
- [Hackintool `WindowsBluetooth.swift`](https://github.com/benbaker76/Hackintool/blob/master/Hackintool/Sources/Features/Utilities/WindowsBluetooth.swift) (macOS 12+ System-keychain `MobileBluetooth` / `BluetoothLE` fields and conversions)
- [calepin: macOS dual boot Bluetooth](https://mmems.gitbook.io/calepin/operating-systems/macos/macos-dual-boot-bluetooth) (keychain XML examples)
- [ArchWiki: Bluetooth § Dual boot pairing](https://wiki.archlinux.org/title/Bluetooth#Dual_boot_pairing) (extraction and byte order)
- [pexcn gist: share Bluetooth pairing data between Windows and macOS](https://gist.github.com/pexcn/1f5fa959c28f2bc46167c4cf3b974074) (LTK/ERand/EDIV/IRK mapping)