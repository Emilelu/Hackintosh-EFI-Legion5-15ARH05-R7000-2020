#!/usr/bin/env python3
"""Scrub SMBIOS identity from staged EFI plists and block the burned identity.

Installed as a pre-commit hook via `git config core.hooksPath .githooks`
(see .githooks/pre-commit). Behavior on every commit:

1. Any staged *.plist under EFI/ has its PlatformInfo>Generic identity fields
   (SystemSerialNumber, MLB, SystemUUID, ROM) blanked to the repository's
   placeholder convention (<string></string> / empty <data>). Formatting and
   every other byte of the file are preserved; already-empty fields are left
   untouched, so the scrub is idempotent. Scrubbed files are re-staged.
2. Every staged file is scanned for any token whose SHA-256 is in the burned
   set (all values ever leaked into public history, stored hashes only). If
   one shows up anywhere - including inside plists where the field scrub
   already ran - the commit is rejected; remove it and generate a fresh
   identity instead.

Bypass (only if you really know better): git commit --no-verify.
"""
import hashlib
import os
import re
import subprocess
import sys

# Burned identities (the pre-2026-10-31 set and the 2026-12-21..23 set,
# both scrubbed from history): stored only as SHA-256 of each token so the
# values themselves never re-enter a blob. Tokens are matched by the regex below.
BURNED_SHA256 = frozenset((
    "b1b651e16f2ec203e81070a857b372d6e34b393dc6781f35358a5d61fd288e32",
    "94c99c41dba9a38590b3a8d9f74a2401f4b55fa23f44f7e38ecb57a981fa5a8f",
    "ef01992930b74db7be616dce3efecf0e8c19a2c85ae8543eed7441d0be64d0d1",
    "302920453cf3059f87c9dbc2534be274706079df75eb32152a92ad1f7a105fbd",
    "642c3d9dfbd2322fd074fb93679bbdc28f679e102a49a9f69319cbac9edede9c",
    "11182d4a7adc26f5abbbbba5ef0a2e3f441f544d674baab354c5e3bdc27d6e73",
    "83241215da66ab6ab4ae6f45c5b8882f5e03babaf374a76bc604683309ea5bad",
    "496be93eea4ea85cd61aab5eb23b791886f4b9d844d6bfaa6bc6d6e1652d634e",
))

IDENTITY_STRING_FIELDS = ("SystemSerialNumber", "MLB", "SystemUUID")


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], text=True)


def scrub_plist(text: str) -> tuple[str, list[str]]:
    """Blank the four identity fields; return (new_text, list of scrubbed fields)."""
    changed = []
    for field in IDENTITY_STRING_FIELDS:
        pattern = r"(<key>" + field + r"</key>\s*<string>)[^<]*(</string>)"
        new_text, n = re.subn(pattern, r"\g<1>\g<2>", text)
        if n and new_text != text:
            changed.append(field)
        text = new_text
    # ROM is stored as base64 <data>; empty it to the HEAD convention
    # (<data>\n\t+...</data> keeps the whitespace shape of the closing tag).
    m = re.search(r"(<key>ROM</key>\s*<data>)(.*?)(\s*</data>)", text, re.S)
    if m and m.group(2).strip():
        text = text[:m.start()] + m.group(1) + m.group(3) + text[m.end():]
        changed.append("ROM")
    return text, changed


def main() -> int:
    top = git("rev-parse", "--show-toplevel").strip()
    staged = [s for s in git("diff", "--cached", "--name-only", "-z").split("\0") if s]

    # 1) scrub identity fields in staged EFI plists
    scrubbed = []
    for rel in staged:
        if not (rel.startswith("EFI/") and rel.endswith(".plist")):
            continue
        path = os.path.join(top, rel.replace("/", os.sep))
        if not os.path.isfile(path):
            continue
        with open(path, encoding="utf-8", newline="") as fh:
            text = fh.read()
        new_text, changed = scrub_plist(text)
        if changed:
            with open(path, "w", encoding="utf-8", newline="") as fh:
                fh.write(new_text)
            subprocess.check_call(["git", "add", "--", rel])
            scrubbed.append(f"{rel}: {', '.join(changed)}")

    # 2) burned identity must not enter the repository by any door
    #    (except this detector itself, which must carry the literals to match)
    blocked = []
    for rel in staged:
        path = os.path.join(top, rel.replace("/", os.sep))
        if not os.path.isfile(path):
            continue
        with open(path, "rb") as fh:
            blob = fh.read()
        for tok in set(re.findall(rb"[A-Za-z0-9+/=_-]{8,}", blob)):
            digest = hashlib.sha256(tok).hexdigest()
            if digest in BURNED_SHA256:
                blocked.append((rel, "sha256:" + digest[:12]))

    if blocked:
        print("COMMIT BLOCKED - the burned (publicly leaked) SMBIOS identity is in the staged content:")
        for rel, secret in blocked:
            print(f"  {rel}: contains {secret}")
        print("Remove it (or generate a fresh identity); never re-commit the leaked values.")
        return 1

    if scrubbed:
        print("pre-commit SMBIOS scrub:")
        for line in scrubbed:
            print(f"  {line}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
