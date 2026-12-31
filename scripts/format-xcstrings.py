#!/usr/bin/env python3
"""Writes Localizable.xcstrings the way Xcode does, so a build doesn't change the file.

Run it after every edit made outside Xcode:

    python3 scripts/format-xcstrings.py           # rewrite the file
    python3 scripts/format-xcstrings.py --check   # only report, exit 1 if it would change
"""
import json
import re
import sys
from pathlib import Path

CATALOG = Path(__file__).resolve().parent.parent / "ios/Randnotiz/Resources/Localizable.xcstrings"
PLACEHOLDER = re.compile(r"%(?:%|(lld|llu|lf|@))")


def numbered(key):
    """'%lld of %lld' -> '%1$lld of %2$lld'. None with fewer than two placeholders."""
    count = 0

    def number(match):
        nonlocal count
        if not match[1]:
            return match[0]
        count += 1
        return f"%{count}${match[1]}"

    value = PLACEHOLDER.sub(number, key)
    return value if count > 1 else None


def dump(value, indent=0):
    """JSON with Xcode's ' : ' and its empty object, which spans three lines."""
    if not isinstance(value, dict):
        return json.dumps(value, ensure_ascii=False)
    pad = "  " * indent
    if not value:
        return "{\n\n" + pad + "}"
    lines = [f"{pad}  {json.dumps(k, ensure_ascii=False)} : {dump(v, indent + 1)}" for k, v in value.items()]
    return "{\n" + ",\n".join(lines) + "\n" + pad + "}"


def sort_nested(value):
    return {k: sort_nested(value[k]) for k in sorted(value)} if isinstance(value, dict) else value


def formatted(text):
    catalog = json.loads(text)
    source = catalog["sourceLanguage"]
    for key, entry in catalog["strings"].items():
        # Xcode adds the source text itself when a key has several placeholders.
        if (value := numbered(key)) and entry.get("extractionState") != "manual":
            entry.setdefault("localizations", {}).setdefault(
                source, {"stringUnit": {"state": "new", "value": value}}
            )
    # Xcode's order ignores case: "Account", "becomes", "Better".
    keys = sorted(catalog["strings"], key=lambda k: (k.casefold(), k))
    catalog["strings"] = {k: sort_nested(catalog["strings"][k]) for k in keys}
    return dump({k: catalog[k] for k in sorted(catalog)})  # no newline at the end


def main():
    old = CATALOG.read_bytes().decode("utf-8")
    new = formatted(old)
    if old == new:
        return 0
    if "--check" in sys.argv[1:]:
        print(f"{CATALOG.name} is not in Xcode's format. Run: python3 scripts/format-xcstrings.py")
        return 1
    CATALOG.write_bytes(new.encode("utf-8"))
    print(f"Rewrote {CATALOG.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
