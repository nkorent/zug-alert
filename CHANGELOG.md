# Changelog

## 1.1.2-alpha2 — 2026-12-22

- Fixed: pressing ALT (the self-cast key) fired alerts, most visibly Execute after a PvP fight
  when your own health was low. Nothing is checked while that key is held.
- `/zug diag` also records whether the alert is visible half a second after it appears.

## 1.1.2-alpha1 — 2026-12-21

- `/zug diag` records more, to track down alerts that do not fire in PvP: values the game hides,
  modifier keys, target and combat changes, zone type, and whether the alert was really shown.
- `/zug diag 20` records for 20 minutes (up to 30).

## 1.1.1 — 2026-12-16

- The addon has its own icon (the Zug Alert logo) in the addon list and the addon compartment.

## 1.1.0 — 2026-12-15

- Settings now live inside the game's own settings (Options > AddOns > Zug Alert) instead of a
  separate window. `/zug` and the addon compartment button open that page.
- Buttons, checkboxes, sliders, dropdowns, text boxes, scroll bars and confirmation prompts use
  the game's standard look.
- "Move" closes the settings so the alert can be dragged; right-click the alert to lock it and
  return to the settings.

## 1.0.0 — 2026-12-13

First release, for World of Warcraft: Forever (1.60.1).

- Alert and race battle cry when a tracked skill becomes usable.
- Default skills for Warrior (Execute, Overpower, Revenge, Victory Rush), Paladin, Hunter,
  Rogue, Warlock and Priest; add any skill from your spellbook.
- Four looks, four animations, font, outline, any colour, per-skill colours, countdown bar,
  optional screen-edge flash.
- Choose where alerts fire (world, dungeons, raids, PvP) and when they make a sound.
- First-run setup tour, settings export/import, copy settings between characters.
