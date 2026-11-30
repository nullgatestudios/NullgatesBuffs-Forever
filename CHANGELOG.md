# Changelog - Nullgate's Buffs (Forever)

All notable changes to **Nullgate's Buffs - Forever** are documented below.

## [1.0.0-beta.10] - 2026-11-29

### New

- **Paladin module: camp benefits count.** In WoW Forever the Lodestone, Mana Well and Fish Bowl stand in for Might, Wisdom and Kings, and the game won't let a player have both. When a player's camp benefit gives more than your best rank of that blessing, the plan gives them a different blessing. The bar, Top Up and the smart macro follow the plan. It's the same code as Blessings 1.0.0-beta.16.
- **Paladin module: the smart macro no longer gets stuck on Might.** With no friendly target and nothing under the Top Up time, it now shows whichever of your planned blessings runs out first, instead of casting your first leaning on you.

## [1.0.0-beta.9] - 2026-11-28

### New

- **Hunter module:** everything **Nullgate's Hunter Aspects** does: Trueshot Aura kept up on your group (one hunter per group) and your aspect, with a bar, Top Up and the smart macro. It's the same code as Hunter Aspects 1.0.0-beta.1.
- If Nullgate's Hunter Aspects is installed and turned on, it runs and Buffs steps aside for that class, sharing its settings.
- **Warrior module:** everything **Nullgate's Warrior Shouts** does: Battle Shout and Commanding Shout (new in Forever) kept up on your group and shared between the warriors in it, with a bar, Top Up and the smart macro. It's the same code as Warrior Shouts 1.0.0-beta.1.
- If Nullgate's Warrior Shouts is installed and turned on, it runs and Buffs steps aside for that class, sharing its settings.

## [1.0.0-beta.8] - 2026-11-27

### New

- **Rogue module:** everything **Nullgate's Poisons** does: two buttons that apply your chosen poison to each weapon at the highest rank you carry, with warnings before a poison wears off or runs out of charges. It's the same code as Poisons 1.0.0-beta.3.
- If Nullgate's Poisons is installed and turned on, it runs and Buffs steps aside for that class, sharing its settings.
- **Shaman module:** everything **Nullgate's Totems** does: the four element buttons that drop your chosen totems at your highest rank, with timers, a party range list and a weapon imbue reminder. It's the same code as Totems 1.0.0-beta.5.
- If Nullgate's Totems is installed and turned on, it runs and Buffs steps aside for that class, sharing its settings.

## [1.0.0-beta.7] - 2026-11-27

### New

- **Druid module:** everything **Nullgate's Druid Wild** does: Mark of the Wild shared between druids (Gift of the Wild in a raid) and Thorns on the tanks, with party frames, Top Up and the smart macro. It's the same code as Druid Wild 1.0.0-beta.1.
- If Nullgate's Druid Wild is installed and turned on, it runs and Buffs steps aside for that class, sharing its settings.

## [1.0.0-beta.6] - 2026-11-27

### New

- **Mage module:** everything **Nullgate's Mage Intellect** does: Arcane Intellect shared between mages (Arcane Brilliance in a raid), Amplify or Dampen Magic, and your armor, with party frames, Top Up and the smart macro. It's the same code as Mage Intellect 1.0.0-beta.1.
- If Nullgate's Mage Intellect is installed and turned on, it runs and Buffs steps aside for that class, sharing its settings.

## [1.0.0-beta.5] - 2026-11-27

### New

- **Warlock module:** the smart macro (`/narmor macro`) now puts on your armor when it's missing or running out, as in Nullgate's Warlock Armors 1.0.0-beta.2.

## [1.0.0-beta.4] - 2026-11-27

### New

- **Warlock module:** everything **Nullgate's Warlock Armors** does. It keeps up your armor (the best you know, Forever's new Fel Armor first, or the one you pick), plus Unending Breath and Detect Invisibility on your group, shared between warlocks, with party frames, Top Up and the smart macro. It's the same code as Warlock Armors 1.0.0-beta.1.
- If Nullgate's Warlock Armors is installed and turned on, it runs and Buffs steps aside for your warlock, sharing its settings.

## [1.0.0-beta.3] - 2026-11-27

### Changed

- **Modules updated** to Nullgate's Blessings 1.0.0-beta.14 and Nullgate's Fortitude 1.0.0-beta.2, which now share their building blocks (`NullgateBuffKit.lua`). Buffs loads that shared file once for every module. Nothing changes in how the modules look or work.

## [1.0.0-beta.2] - 2026-11-27

### New

- **Priest module:** everything **Nullgate's Fortitude** does. That's Power Word: Fortitude, Divine Spirit and Shadow Protection at the right rank, shared between priests, with Prayer versions in a raid, party frames, Top Up, the smart macro, Fear Ward on the tank and an Inner Fire reminder. It's the same code as Fortitude 1.0.0-beta.1.
- If Nullgate's Fortitude is installed and turned on, it runs and Buffs steps aside for your priest, sharing its settings.

## [1.0.0-beta.1] - 2026-11-27: First Beta

The first test version, with the paladin module. More classes follow in later betas.

### New

- **One addon for every class's buffs.** Nullgate's Buffs loads only the module for the class you're playing.
- **Paladin module:** everything **Nullgate's Blessings** does (smart blessing assignments shared between paladins, auras, Oath of Light, the bar, the plan window and the smart macro), because it is the same code as Blessings 1.0.0-beta.13.
- **Works with the class addons.** If Nullgate's Blessings is installed and turned on, it runs and Buffs leaves your paladin to it. Turn Blessings off and Buffs' paladin module takes over.
- **Shared settings.** Buffs and Blessings save the same settings. When both are installed, whichever was used last wins, so a change in one carries over to the other.
- `/nbuffs` shows which module is running for your character, and `/nbuffs check` opens a bug report to copy. The paladin module keeps Blessings' own commands, such as `/nbless`.

### Good to know

- **Key bindings** for the paladin buttons are listed under Nullgate's Buffs in Key Bindings. They work whether Blessings or Buffs is running. Keys bound in Blessings' own list stay with Blessings.
- Settings carry over the next time both addons are loaded together. Saved settings stay in the game's WTF folder even after an addon is uninstalled.
