#!/usr/bin/env python3
"""Checks Locales/*.lua against the texts used in the code.

The English text is the key: L["English text"]. Missing translations are only reported (the addon then
shows English). A changed placeholder (%d, %s ...) is an error, because it would cause a Lua error.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
Q = r'"((?:[^"\\]|\\.)*)"'
FMT = re.compile(r"%[-0-9.]*[sdif]")


def used_keys():
    keys = set()
    for f in ROOT.glob("*.lua"):
        keys.update(re.findall(r"\bL\[" + Q + r"\]", f.read_text(encoding="utf-8")))
    return keys


def main():
    keys = used_keys()
    errors = 0
    for path in sorted((ROOT / "Locales").glob("*.lua")):
        if path.name == "enUS.lua":
            continue
        loc = dict(re.findall(r"^L\[" + Q + r"\]\s*=\s*" + Q, path.read_text(encoding="utf-8"), re.M))
        missing = [k for k in keys if k not in loc]
        unknown = [k for k in loc if k not in keys]
        bad = [k for k, v in loc.items() if k in keys and sorted(FMT.findall(v)) != sorted(FMT.findall(k))]
        print(f"{path.stem}: {len(keys) - len(missing)}/{len(keys)}")
        if missing:
            print("   fehlt (zeigt Englisch): " + "; ".join(missing))
        if unknown:
            print("   unbekannt: " + "; ".join(unknown))
        if bad:
            errors += 1
            print("   FEHLER Platzhalter: " + "; ".join(bad))
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
