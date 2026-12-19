#!/usr/bin/env bash
# Remove Retrine's own language packs except English and Korean from an app, before signing.
# Usage: bash scripts/strip-languages.sh <folder.app>          remove the other languages in place
#        bash scripts/strip-languages.sh --check <app.ipa|folder.app>   fail if another language is left
#
# Only what Retrine puts into the app is touched: Retrine.bundle and the OpenInRetrine, OpenInRetrineSafari and
# SpotifyGlassLiveActivity app extensions (their *.lproj folders, and the _locales folders of the Safari extension).
# Spotify's own language packs, its frameworks' and extensions', and the app's Info.plist are left exactly as they are.
#
# Kept: Base, en and ko, with their region variants (en-GB, ko-KR) and the old long names (English, Korean). A
# language folder is left alone when its folder has no kept language beside it, so a bundle that only ever shipped
# one other language does not lose all of its strings. Choosing a removed language in Retrine shows English.
set -euo pipefail

MODE=strip
if [ "${1:-}" = "--check" ]; then MODE=check; shift; fi
TARGET="${1:-}"
if [ "$MODE" = strip ]; then
  [ -d "$TARGET" ] && [ -f "$TARGET/Info.plist" ] && [[ "${TARGET%/}" == *.app ]] \
    || { echo "usage: $0 <folder.app>  |  $0 --check <app.ipa|folder.app>" >&2; exit 1; }
else
  [ -e "$TARGET" ] || { echo "usage: $0 --check <app.ipa|folder.app>" >&2; exit 1; }
fi

python3 -B - "$MODE" "$TARGET" <<'PY'
from collections import defaultdict
import os
from pathlib import Path
import re
import shutil
import sys
import zipfile

mode, target = sys.argv[1], Path(sys.argv[2])
# Base, en, ko, their region or script variants (en-GB, en_US, ko-KR) and the pre-ISO names.
KEEP = re.compile(r"(base|en|english|ko|korean)([-_][A-Za-z0-9]+)*", re.IGNORECASE)
# What Retrine adds to the app; everything else in it is Spotify's.
OWNED = {"Retrine.bundle", "OpenInRetrine.appex", "OpenInRetrineSafari.appex", "SpotifyGlassLiveActivity.appex"}


def kept(language):
    return KEEP.fullmatch(language) is not None


def owned(parts):
    return any(part in OWNED for part in parts)


def language_of(parent_parts, name):
    """The language a folder holds, when it is a language folder: X.lproj, or a folder in a _locales folder."""
    if name.endswith(".lproj"):
        return name[:-len(".lproj")]
    if parent_parts and parent_parts[-1] == "_locales":
        return name
    return None


def removable(directories):
    """The language folders to remove, from (parent, name, language): the others, where a kept one stands beside."""
    parents = defaultdict(list)
    for parent, name, language in directories:
        parents[parent].append((name, language))
    found = []
    for parent, entries in parents.items():
        if not any(kept(language) for _, language in entries):
            continue
        found += [(parent, name) for name, language in entries if not kept(language)]
    return sorted(found)


def folders_in_app(app):
    found = []
    for directory, subdirectories, _ in os.walk(app):
        parent = Path(directory).relative_to(app).parts
        for name in list(subdirectories):
            language = language_of(parent, name)
            if language is None:
                continue
            subdirectories.remove(name)  # a language folder's insides are not bundles
            if owned(parent):
                found.append(("/".join(parent), name, language))
    return found


def folders_in_ipa(ipa):
    found = set()
    with zipfile.ZipFile(ipa) as archive:
        names = archive.namelist()
        if not any(re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", name) for name in names):
            raise SystemExit("IPA has no Payload/*.app/Info.plist")
        for name in names:
            parts = name.split("/")[2:]  # inside Payload/X.app
            for index, part in enumerate(parts[:-1]):
                language = language_of(parts[:index], part)
                if language is not None and owned(parts[:index]):
                    found.add(("/".join(parts[:index]), part, language))
                    break
    return sorted(found)


def summary(left):
    languages = sorted({Path(name).stem if name.endswith(".lproj") else name for _, name in left}, key=str.lower)
    return f"{len(left)} folders in {len({parent for parent, _ in left})} places ({', '.join(languages)})"


if mode == "check":
    left = removable(folders_in_ipa(target) if target.is_file() else folders_in_app(target))
    if left:
        for parent, name in left[:20]:
            print(f"    left: {parent}/{name}", flush=True)
        sys.exit(f"{target.name} still has other Retrine languages: {summary(left)}")
    print(f"    {target.name}: Retrine has only English and Korean language packs")
    sys.exit(0)

app = target
print(f"==> removing Retrine's language packs except English and Korean from {app.name} (Spotify's own stay)", flush=True)
removed = removable(folders_in_app(app))
for parent, name in removed:
    path = app / parent / name
    if path.is_symlink():
        path.unlink()
    elif path.is_dir():
        shutil.rmtree(path)
if removed:
    print(f"    removed {summary(removed)}", flush=True)
else:
    print("    no other Retrine language packs in this app", flush=True)

left = removable(folders_in_app(app))
if left:
    sys.exit(f"other Retrine language packs remain after removal: {summary(left)}")
print("    done: Retrine has only English and Korean language packs")
PY
