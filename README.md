# Zug Alert

An addon for **World of Warcraft: Forever** (client 1.60.1, interface 16001).

When a tracked skill becomes usable, a big text alert slams onto your screen and your
character's own race shouts a battle cry. Built for Warrior's Execute ("EXECUTE HIM!"), and
works the same way for any skill that is only usable under a condition.

## What it does

- Alert + voice the moment a tracked skill turns usable in combat. It pulses for 2.5 seconds
  (adjustable) and goes away; it also goes away when you cast the skill, when the target dies
  or when you switch target, and fires again if the new target qualifies.
- One shout per window: regaining rage during an execute phase does not shout again.
- Race and gender voices taken from the game's own sound files, rotating at random.
- Four looks (plain text, Blizzard, banner with border, icon + text), three animations.
- Drag the alert anywhere; scale, size, font, outline and colour (any colour) are adjustable.
- Optional red flash around the screen edges when an alert fires.
- "Reset look to default" restores the appearance without touching skills, sound or position.
- Each skill can have its own colour (click the swatch in the skill list; right-click to clear).
- Choose where alerts fire (open world, dungeons, raids, PvP) and when they make a sound
  (solo, in a party, in a raid). The game does not let addons set the volume of a single sound.
- Optional countdown bar under the text, and a "slam in and shake" animation.
- Export your look, sound and switches as one line of text and import someone else's.
- Per-class default skills; add any skill from your spellbook, reorder, remove, reset.
- A first-run tour that shows the alert, then walks you through the setup.

## Install

Copy the `ZugAlert` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
From this repository: `scripts/install.sh` (checks syntax, runs the tests, then copies).

## Commands

| Command | |
|---|---|
| `/zug` | open settings |
| `/zug test` | show a test alert |
| `/zug move` | unlock / lock the alert for dragging |
| `/zug tour` | run the setup tour again |
| `/zug diag` | record diagnostics (see below) |
| `/zug reset` | reset all settings for this character |

## Default skills

| Class | Skills | Checked in game |
|---|---|---|
| Warrior | Execute, Overpower, Revenge, Victory Rush | Execute and Revenge yes; Overpower and Victory Rush not yet |
| Paladin | Hammer of Wrath | no |
| Hunter | Mongoose Bite, Counterattack | no |
| Rogue | Riposte | no |
| Warlock | Conflagrate (off by default) | no |
| Priest | Divine Grace (off by default) | no |
| Mage, Shaman, Druid | none: add your own | |

Unchecked defaults come from published Forever ability data and show a `?` in the skill list.
Skyborne voices are a best guess: the race's internal name has not been confirmed.

## How it knows

Forever applies the same addon restrictions as retail: target health, your rage and in-combat
cooldowns are hidden from addons. Zug Alert only asks the game "is this spell usable right
now?" and whether its proc glow is lit, which addons are allowed to read. That is also why
"cooldown ready" alerts are not included.

## Reporting a problem

Type `/zug diag`, fight a few mobs using the skill in question, then `/reload`. The recording
is saved in `WTF/Account/<account>/SavedVariables/ZugAlert.lua` under `diag`.

## License

MIT. Voices and textures are the game's own files, referenced by ID; none are included.

## Development

`luajit tests/run.lua` runs the unit tests and a smoke test that loads the whole addon against
a fake game API. Design and plan are in `docs/`.
