# Zug Alert — design

Name chosen by the owner (addon folder `ZugAlert`, slash command `/zug`; no CurseForge project
of that name was found by search on 2026-12-13 — recheck on CurseForge itself before publishing).
Addon for **World of Warcraft: Forever** only
(client 1.60.1, interface `16001`, addon folder `_forever_/Interface/AddOns`).

## Intent

A warrior misses the Execute window because nothing on screen shouts at them. The addon shouts:
a big, simple on-screen warning ("EXECUTE HIM!") with a voice line from the player's own race,
the moment a tracked skill becomes usable. The same mechanism covers other "only usable under a
condition" skills. It must feel like part of the game, be trivially movable, come in a few looks
so it fits any UI, and walk a new user through setup with a tour that first shows what they get.

## Goals

- Alert (visual + sound) when a tracked skill turns usable in combat.
- Warrior works out of the box with sensible defaults; no setup required to get the Execute alert.
- User can untick defaults, add their own skills, and reset to defaults.
- Only skills the current character actually knows are ever shown.
- Alert position is set by dragging; several looks to choose from; live preview everywhere.
- First-run tour: show the alert, then guide through position, look, sound, tracked skills.
- Sounds come from the game's own voice files, matched to the character's race and gender.

## Non-goals

- Retail, Classic Era or any other client.
- Rotation advice, priority logic, or anything that tells the player what to press next beyond
  "this skill is now usable".
- Cooldown-ready alerts in v1 (see Constraints).
- Shipping custom audio or art files in v1 beyond what a look strictly needs.

## Anti-goals

- Any "Interface action failed because of an addon" message, ever. The addon must never do
  arithmetic, comparison or string operations on secret values.
- Alert spam: a sound that fires repeatedly while a skill stays usable, or flickers on/off.
- A settings screen listing skills the character cannot have.

## Constraints (measured in the owner's client with a throwaway probe, 2026-12-13)

Forever uses the modern retail UI/API with the Midnight "secret value" restrictions, in the open
world too.

| Signal | In combat |
|---|---|
| `C_Spell.IsSpellUsable(id)` → `usable, noPower` | readable booleans; Execute flipped to `true` exactly when the mob dropped low |
| `C_SpellActivationOverlay.IsSpellOverlayed(id)` | readable boolean (never seen `true` yet) |
| `UNIT_SPELLCAST_SUCCEEDED` for player, spell ID | readable |
| `C_Spell.GetSpellInfo(name)` → spell ID of the known rank | readable (Execute resolved to 20662) |
| `PlaySound` / `PlaySoundFile`, showing/hiding own frames, animations | work in combat |
| Target health, health percent, max health | secret |
| Player rage | secret |
| Spell cooldown duration | secret in combat, readable out of combat |
| Combat log for addons | `CombatLogGetCurrentEventInfo` does not exist |

Arithmetic on a secret value does not raise a Lua error that `pcall` hides; it produces the
"Interface action failed" message to the user. `issecretvalue(v)` exists and is safe to call.

Not yet observed: Overpower, Revenge and Victory Rush turning usable (they never procced in the
test fights). They are expected to work through the same usable signal; confirm in game early.

## Approaches

1. **Self-contained addon, no libraries, own settings window with live preview** — chosen.
   Full control over the tour, preview and looks; nothing breaks when a library lags behind the
   Forever client. Costs more hand-built settings UI.
2. **Ace3 (AceDB/AceConfig) + LibSharedMedia.** Faster settings, but generic look, awkward fit
   for tour and preview, and a dependency on libraries tracking a brand-new client.
3. **Build on Blizzard's Cooldown Viewer / Edit Mode.** Native feel, but little room for themes,
   race voices or custom text.

The owner handed over the how; approach 1 is the designer's pick because look, tour and
customisation are the point of the addon.

## How it works

### Detection

One mechanism for everything: poll `C_Spell.IsSpellUsable` for each tracked spell (the probe
polled every 0.2 s; `SPELL_UPDATE_USABLE` fires too and may replace or supplement polling —
builder's choice). An alert starts on the `false → true` transition, slams in, pulses for
2–3 seconds and then disappears (owner's decision; default 2.5 s, adjustable in settings). It
ends earlier if the skill stops being usable or the player casts it. It does not come back
until the skill has gone unusable and become usable again.

- Target change (owner's decision): when the target dies or the player switches target, the
  alert disappears immediately. If the skill is usable on the new target, that is a fresh
  alert: it slams in and shouts again, even though the usable signal may never have gone
  `false` in between. So `PLAYER_TARGET_CHANGED` resets the alert state for target-dependent
  skills (the sound's minimum gap still applies).
- Spell IDs are resolved from the spell name at login and on `SPELLS_CHANGED`, so the highest
  known rank is used.
- `usable=false, noPower=true` means the condition is met but rage is missing. Designer's call:
  no alert in that state by default, with a per-addon option "also warn when I lack rage/mana"
  that shows the alert dimmed and without sound.
- A proc glow (`IsSpellOverlayed`) counts as an additional "on" signal for the same spell.
- Sound plays once per transition, with a short minimum gap per spell (designer's call: 2 s) so
  flicker cannot machine-gun the voice line.
- When several tracked skills are usable at once, the one highest in the user's list is shown.
  The list is reorderable; Execute is first by default.
- Cooldowns (designer's call): `IsSpellUsable` ignores cooldowns and cooldown duration is
  secret in combat. So when `UNIT_SPELLCAST_SUCCEEDED` reports the player cast a tracked spell,
  its alert is dismissed and suppressed for that spell's cooldown, using a duration read while
  it is not secret (base cooldown, or the value captured out of combat). If no duration is
  known, suppress until the usable signal has gone `false` once. Confirm this with an early
  in-game spike on Overpower/Revenge before building settings on top of it.
- Noisy skills (designer's call): "Add skill" accepts any active spell, but if the chosen spell
  is usable at the moment it is added with nothing special going on, the picker warns that it
  is usable most of the time and the alert will be constant. The user may add it anyway.
- Optional "only in combat" toggle, on by default (Victory Rush and similar would otherwise
  alert while idle).

### Tracked skills

- Data file of defaults per class: spell name/base ID, default text, default on/off.
- v1 defaults, Warrior: Execute ("EXECUTE HIM!"), Overpower, Revenge, Victory Rush — all on.
- Other classes (owner's decision: ship defaults for them too). Researched 2026-12-13 from
  foreverchanges.pro (client build 1.60.1.71346; pages are change lists without spell IDs, so
  this is not a complete spellbook and nothing here has been seen working in the client):

  | Class | Default skill | Condition | Confidence |
  |---|---|---|---|
  | Paladin | Hammer of Wrath | target at 20% health or less | usable-gated, like Execute |
  | Hunter | Mongoose Bite | after you dodge (or Expose Prey talent proc) | usable-gated |
  | Hunter | Counterattack (talent) | after you parry | usable-gated |
  | Rogue | Riposte (talent) | after you parry | usable-gated |
  | Warlock | Conflagrate (talent) | target has your Immolate | usable-gated; default off (on most of the fight) |
  | Priest | Divine Grace | friendly target below 50% health, 10 min cooldown | usable-gated; default off |

  Proc talents that only make an always-castable spell cheaper, faster or free cannot be seen
  through the usable signal: Warlock Nightfall (instant Shadow Bolt) and Decimation (Soul Fire),
  Mage Missile Barrage, Heating Up, Fingers of Frost and Clearcasting, Shaman Maelstrom Weapon,
  Druid Eclipse and Omen of Clarity, Priest Searing Light. They can only be alerted if the game
  lights the proc glow for them (`IsSpellOverlayed`), which is unverified. Mage, Shaman and
  Druid therefore start with an empty default list. Spells resolve by English name against the
  character's spellbook, so a default that the character does not know simply does not appear.
  Every non-warrior default is marked "unverified" in the data until someone confirms it in the
  client via the diagnostic command.
- "Add skill" opens a picker listing only active (non-passive) spells the character knows.
- Per skill: on/off, alert text, sound (inherit global or own choice), remove.
- "Reset to defaults" restores the class list after a confirmation.
- Race enters only through sound and through which spells the character knows (racials appear
  in the picker like any other spell).

### Sound

- Global default: the character's race + gender battle shouts from the game's files, rotating
  randomly through the variants (never the same one twice in a row). The owner auditioned the
  orc male set and chose battle shouts 1–3 (1384088–1384090) in rotation. A sound choice is
  therefore a *set* of one or more files, not a single file. Candidates
  per race/gender: battle shout, charge shout, roar, "attack my target", taunt. File IDs come
  from the community listfile (`sound/character/...`); every ID must be verified to play in the
  Forever client (`PlaySoundFile` returns whether it will play) and silently skipped if not.
- Orc male IDs confirmed present in the listfile: battle shout 1384088–1384093, charge
  1384076–1384082 and 541389, roar 542504, attack-my-target 541417, taunt 1384072.
- Skyborne (new race in Forever) has voice files under `sound/character/skyborne_*`; pick the
  closest equivalents.
- Sound picker lists the character's own race voices first, then "other races", then a few
  neutral game sounds, each with a preview button. Also "no sound".
- Sound channel selectable (Master by default so it is heard with effects muted).

### Looks

The alert is one frame with interchangeable looks; all share text, size, colour and position.

- **Plain** — big outlined text only (the probe's look, which the owner approved).
- **Blizzard** — game font and gold/red colours in the style of the built-in raid warning.
- **Banner** — text on a dark textured strip with a selectable border (several Blizzard border
  styles, or none).
- **Icon + text** — the spell icon beside the text.

Options: font size, colour, show/hide spell icon, border style, background opacity.
Animation: slam-in then slow pulse (approved in the probe), with alternatives "fade" and "none".
All looks use textures and fonts already in the game client.

### Position

"Move" mode shows the alert with a sample text and a dark backdrop; drag to place, lock to save.
Reachable from the settings window, the tour and a slash command. Also a scale slider and a
"reset position" button.

### Settings window

One custom window (also registered in the game's AddOns settings list and openable by slash
command and minimap/compartment button). Left: live preview of the alert that reacts to every
change and has a "test alert" button that plays the full visual + sound. Tabs: Skills, Look,
Sound, General. Settings saved per character, with "copy from another character".

```
+--------------------------------------------------------------+
| Zug Alert                                    [Tour] [X]  |
| [Skills] [Look] [Sound] [General]                            |
|                                                              |
|   +------------------- preview -------------------+          |
|   |               EXECUTE HIM!                    | [Test]   |
|   +-----------------------------------------------+ [Move]   |
|                                                              |
|   [x] (icon) Execute        "EXECUTE HIM!"   sound: default  |
|   [x] (icon) Overpower      "OVERPOWER!"     sound: default  |
|   [x] (icon) Revenge        "REVENGE!"       sound: default  |
|   [x] (icon) Victory Rush   "VICTORY RUSH!"  sound: default  |
|                                                              |
|   [+ Add skill]                        [Reset to defaults]   |
+--------------------------------------------------------------+
```

### Tour

Runs on first login per account, can be skipped at any step, and re-run from settings.

1. **This is what you get** — the alert fires once with sound, as it will in combat.
2. **Put it where you want it** — move mode.
3. **Pick a look** — the looks side by side, click to choose.
4. **Pick your battle cry** — race voices with preview.
5. **Your skills** — the default list with checkboxes and "Add skill".
6. **Done** — how to reopen settings.

Characters of a class with no defaults get step 5 as "add your first skill".

## Left to the builder

File layout, polling versus events, saved-variable schema and migration, exact fonts, colours,
textures and timings, localisation structure (English text first), slash command names.
Remove the throwaway `AlertProbe` addon once the real one covers it.

## Verification

The builder cannot play the game; every in-client check is a round trip through the owner, so
batch them. Designer's calls: ship a diagnostic slash command that test-plays every voice file
for the current character and writes which ones played, plus the usable/glow state log, to
saved variables for the builder to read after `/reload`. Race voices are verified on the
characters the owner has; unverified races ship best-effort, with any file that will not play
skipped silently and a neutral game sound as fallback.

No automated test harness exists for the client. Each milestone is checked in the owner's
client: load without errors, `taint.log` (`/console taintLog 2`) free of addon entries after a
fight, and the alert firing on a real Execute window.
