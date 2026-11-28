# Nullgate's Buffs - Forever

> **Status: beta** (1.0.0-beta.9, a module for every class). See [CHANGELOG.md](CHANGELOG.md).

**Nullgate's Buffs** is every Nullgate class buff addon in one download for **World of Warcraft: Forever**. Each class module is the class addon itself, copied in, so it does exactly what the class addon does and shares its settings.

| Class | Module | Class addon |
| :--- | :--- | :--- |
| Paladin | `Modules/Paladin` | [Nullgate's Blessings](https://github.com/nullgatestudios/NullgatesBlessings-Forever) |
| Priest | `Modules/Priest` | [Nullgate's Fortitude](https://github.com/nullgatestudios/NullgatesFortitude-Forever) |
| Warlock | `Modules/Warlock` | [Nullgate's Warlock Armors](https://github.com/nullgatestudios/NullgatesWarlockArmors-Forever) |
| Mage | `Modules/Mage` | [Nullgate's Mage Intellect](https://github.com/nullgatestudios/NullgatesMageIntellect-Forever) |
| Druid | `Modules/Druid` | [Nullgate's Druid Wild](https://github.com/nullgatestudios/NullgatesDruidWild-Forever) |
| Shaman | `Modules/Shaman` | [Nullgate's Totems](https://github.com/nullgatestudios/NullgatesTotems-Forever) |
| Rogue | `Modules/Rogue` | [Nullgate's Poisons](https://github.com/nullgatestudios/NullgatesPoisons-Forever) |
| Warrior | `Modules/Warrior` | [Nullgate's Warrior Shouts](https://github.com/nullgatestudios/NullgatesWarriorShouts-Forever) |
| Hunter | `Modules/Hunter` | [Nullgate's Hunter Aspects](https://github.com/nullgatestudios/NullgatesHunterAspects-Forever) |

## How It Works

1. **`Hub.lua` loads first** and gives each module a state: `active` (your class, its class addon isn't loaded), `standalone` (the class addon is loaded and runs instead) or `other` (another class).
2. **Each module file** starts with `ns = ns.Module("<key>")`: the module gets its own namespace, or the file stops there. The class addons list nothing special for this; `tools/sync_modules.py` adds the line when it copies them.
3. **Settings:** Buffs also declares each class addon's saved variable (`NullgatesBlessingsDB`). When the class addon is loaded too, `Hub.ShareSettings` keeps the copy saved most recently (`savedAt`, written at logout) and both addons use that one table.
4. The class addons load first (`OptionalDeps`), so Buffs knows whether they're running.
5. **Key bindings:** Buffs can't declare a class addon's bindings (the game warns when a binding is loaded twice), so the sync declares `CLICK <button>:MiddleButton` for each `CLICK <button>:LeftButton`. The class buttons use a generic `type` attribute, so any mouse button casts; the hub shows the class addon's binding names under a Nullgate's Buffs heading.

## Keeping modules in step

Never edit `Modules/`. Change the class addon, then:

```
python tools/sync_modules.py          # copy every module (and its smoke test) from the sibling repos
python tools/sync_modules.py --check  # fails when a module differs; package.ps1 and CI run it
```

The sync also copies each class addon's `tests/smoke.lua` to `tests/modules/<key>_smoke.lua`, pointed at the module inside Buffs, so every module passes its class addon's own tests. Release Buffs right after any class addon release.

## Slash Commands

| Command | Action |
| :--- | :--- |
| `/nbuffs` | Show which module runs for this character. |
| `/nbuffs check` | Self test and bug report window. |

Each module keeps its class addon's commands (`/nbless` for paladins).

## Tests

```
lua tests/smoke.lua                 # the hub: which module runs, shared settings, report
lua tests/locales.lua               # the hub's strings in all 10 languages
lua tests/modules/paladin_smoke.lua # Blessings' own smoke test, against the module
```
