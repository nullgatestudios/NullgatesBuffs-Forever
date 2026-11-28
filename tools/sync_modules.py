"""Copies each class addon into Nullgate's Buffs as a class module, so a module always does exactly
what its class addon does. Edit the class addon, never the copy under Modules\\.

  python tools/sync_modules.py              copy every module from the sibling class addon repos
  python tools/sync_modules.py --check      fail when a module differs from its class addon
  python tools/sync_modules.py --src DIR    look for the class addon repos in DIR (default: the parent folder)

For each module it:
  - copies the Lua files the class addon's .toc loads (except the shared NullgateReport.lua and NullgateBuffKit.lua,
    which Buffs ships once),
    adding one line after "local <name>, ns = ...": the module gets its own namespace from the hub, or
    the file stops right there when the module isn't running (other class, or the class addon is loaded);
  - lists those files in the Buffs .toc between "# modules:begin" and "# modules:end";
  - declares Buffs' own key bindings for the class addon's buttons in Bindings.xml (see build());
  - records the class addon's version in Modules\\Versions.lua;
  - copies the class addon's smoke test to tests\\modules\\<key>_smoke.lua, pointed at the module inside
    Buffs, so every module passes exactly the tests its class addon passes.
"""
import argparse
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = "NullgatesBuffs-Forever"
OUT = os.path.join(ROOT, ADDON)

# key, folder under Modules\, class addon (repo and folder name). Hub.lua's MODULES must match.
MODULES = [
    ("paladin", "Paladin", "NullgatesBlessings-Forever"),
    ("priest", "Priest", "NullgatesFortitude-Forever"),
    ("warlock", "Warlock", "NullgatesWarlockArmors-Forever"),
    ("mage", "Mage", "NullgatesMageIntellect-Forever"),
    ("druid", "Druid", "NullgatesDruidWild-Forever"),
    ("shaman", "Shaman", "NullgatesTotems-Forever"),
    ("rogue", "Rogue", "NullgatesPoisons-Forever"),
    ("warrior", "Warrior", "NullgatesWarriorShouts-Forever"),
    ("hunter", "Hunter", "NullgatesHunterAspects-Forever"),
]

HEADER = re.compile(r"^local (\w+), ns = \.\.\.\s*$")
SKIP = {"NullgateReport.lua", "NullgateBuffKit.lua"}  # shared files Buffs ships once


def read(path):
    with open(path, encoding="utf-8-sig", newline="") as f:
        return f.read()


def toc_files(toc_text):
    files = []
    for line in toc_text.splitlines():
        line = line.strip()
        if line and not line.startswith("#") and line.lower().endswith(".lua"):
            files.append(line.replace("\\", "/"))
    return files


def transform(text, key, source_name, rel):
    nl = "\r\n" if "\r\n" in text else "\n"
    lines = text.split(nl)
    for i, line in enumerate(lines):
        m = HEADER.match(line)
        if m:
            # Inside Buffs the hub's namespace has Module(); a test loading one file into a bare table doesn't.
            lines[i] = line.rstrip() + "; if ns.Module then ns = ns.Module(%r); if not ns then return end end" % key
            lines[i] = lines[i].replace("'", '"')
            note = "-- Copied from %s (%s) by tools/sync_modules.py. Edit it there, not here." % (source_name, rel)
            return note + nl + nl.join(lines)
    raise SystemExit("%s: no 'local <name>, ns = ...' line in %s" % (source_name, rel))


def smoke_copy(text, addon, folder, key):
    """The class addon's smoke test, loading Nullgate's Buffs instead of the class addon."""
    nl = "\r\n" if "\r\n" in text else "\n"
    old = 'local folder = "%s"' % addon
    if text.count(old) != 1:
        raise SystemExit("%s smoke test: no '%s' line" % (addon, old))
    # The copy lives one folder deeper (tests\modules\), so the repository is one level further up.
    text = text.replace(old, 'repo = repo:match("^(.*)[/\\\\][^/\\\\]*$") or "."' + nl + 'local folder = "%s"' % ADDON)
    # Data files the test loads by hand live under the module folder and need a module namespace.
    text = text.replace('assert(loadfile(root .. "Data/', 'assert(loadfile(root .. "Modules/%s/Data/' % folder)
    text = text.replace('local data = {}', 'local data = {}; data.Module = function() return data end')
    # After loading, the test looks inside the module's namespace (the hub's namespace holds only the hub).
    anchor = nl + "local core" + nl
    if text.count(anchor) != 1:
        raise SystemExit("%s smoke test: no single 'local core' line after loading the .toc" % addon)
    text = text.replace(anchor, nl + "ns = (ns.Hub and ns.Hub.Space(%r)) or ns" % key + anchor)
    note = ("-- Copied from %s (tests/smoke.lua) by tools/sync_modules.py: the same test, run against the" + nl +
            "-- module inside Nullgate's Buffs. Edit it there, not here.") % addon
    return note + nl + text


def build(src_dir):
    """Returns { relative path under the Buffs addon folder: text } and the .toc lines and bindings."""
    out, toc_lines, bindings, versions = {}, [], [], []
    for key, folder, addon in MODULES:
        base = os.path.join(src_dir, addon, addon)
        toc = read(os.path.join(base, addon + ".toc"))
        version = re.search(r"^## Version:\s*(.+?)\s*$", toc, re.M).group(1)
        versions.append('    %s = { addon = "%s", version = "%s" },' % (key, addon, version))
        for rel in toc_files(toc):
            if os.path.basename(rel) in SKIP:
                continue
            target = "Modules/%s/%s" % (folder, rel)
            out[target] = transform(read(os.path.join(base, rel)), key, addon, rel)
            toc_lines.append(target.replace("/", "\\"))
        smoke = os.path.join(src_dir, addon, "tests", "smoke.lua")
        if os.path.exists(smoke):
            out["../tests/modules/%s_smoke.lua" % key] = smoke_copy(read(smoke), addon, folder, key)
        bind = os.path.join(base, "Bindings.xml")
        if os.path.exists(bind):
            for name in re.findall(r'<Binding\s+name="([^"]+)"', read(bind)):
                m = re.match(r"^CLICK (\w+):LeftButton$", name)
                if not m:
                    raise SystemExit("%s: only CLICK <button>:LeftButton bindings can be carried into Buffs (%s)" % (addon, name))
                bindings.append((m.group(1), name))
    # Buffs can't declare the class addon's own bindings (the game warns when both addons are loaded), so
    # it declares its own: the same secure buttons clicked as "MiddleButton". The buttons' generic "type"
    # attribute answers any mouse button, so these work whether the class addon or the module runs.
    pairs = ['    { "CLICK %s:MiddleButton", "%s" },' % (button, name) for button, name in bindings]
    out["Modules/Versions.lua"] = "\n".join([
        "-- Generated by tools/sync_modules.py: the class addon version each module was copied from, and",
        "-- Buffs' key bindings with the class addon binding whose name they show.",
        "local _, ns = ...",
        "",
        "ns.Hub.MODULE_VERSIONS = {",
    ] + versions + ["}", "", "ns.Hub.BINDINGS = {"] + pairs + ["}", ""])
    lines = []
    for i, (button, _) in enumerate(bindings):
        header = ' header="NULLGATESBUFFS"' if i == 0 else ""
        lines.append('    <Binding name="CLICK %s:MiddleButton"%s/>' % (button, header))
    out["Bindings.xml"] = "\n".join(["<Bindings>",
        "    <!-- Generated by tools/sync_modules.py: the class addons' buttons, under Buffs' own binding names -->"]
        + lines + ["</Bindings>", ""])
    return out, toc_lines


def toc_with(toc_text, toc_lines):
    begin, end = "# modules:begin", "# modules:end"
    pattern = re.compile(re.escape(begin) + r".*?" + re.escape(end), re.S)
    block = "\n".join([begin, "Modules\\Versions.lua"] + toc_lines + [end])
    if not pattern.search(toc_text):
        raise SystemExit("the .toc has no '%s' ... '%s' section" % (begin, end))
    return pattern.sub(lambda _: block, toc_text)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--src", default=os.path.dirname(ROOT))
    args = ap.parse_args()
    files, toc_lines = build(args.src)
    toc_path = os.path.join(OUT, ADDON + ".toc")
    files[ADDON + ".toc"] = toc_with(read(toc_path), toc_lines)

    wanted = {os.path.normpath(os.path.join(OUT, rel)) for rel in files}
    existing = set()
    for dirpath, _, names in os.walk(os.path.join(OUT, "Modules")):
        for n in names:
            existing.add(os.path.normpath(os.path.join(dirpath, n)))
    stale = existing - wanted

    differ = []
    for rel, text in files.items():
        path = os.path.join(OUT, rel)
        current = read(path) if os.path.exists(path) else None
        if current is None or current.replace("\r\n", "\n") != text.replace("\r\n", "\n"):
            differ.append(rel)
    if args.check:
        problems = differ + [os.path.relpath(p, OUT) + " (no longer in a class addon)" for p in sorted(stale)]
        if problems:
            print("Modules differ from their class addons; run tools/sync_modules.py:")
            for p in problems:
                print("  " + p)
            sys.exit(1)
        print("modules: %d files match their class addons" % len(files))
        return
    for rel in differ:
        path = os.path.join(OUT, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(files[rel])
    for path in stale:
        os.remove(path)
    print("synced: %d changed, %d removed" % (len(differ), len(stale)))


if __name__ == "__main__":
    main()
