![Zug Alert](https://raw.githubusercontent.com/nkorent/zug-alert/main/docs/images/banner.png)

# Zug Alert

An addon for **World of Warcraft: Forever**.

The moment a skill you care about becomes usable, a big alert slams onto your screen and your
character shouts a battle cry in their own race's voice. Built for Warrior's Execute
("EXECUTE HIM!"), and it works the same way for any class and any skill that is only usable
some of the time.

![How it works](https://raw.githubusercontent.com/nkorent/zug-alert/main/docs/images/how.png)

## Why you want it

- **You stop missing Execute.** The alert fires the moment the skill lights up, and goes away
  when you cast it, when the target dies or when you switch target. If the new target
  qualifies too, it shouts again.
- **No spam.** One shout per chance. Getting rage back in the middle of an execute phase does
  not set it off again.
- **Your character's own voice.** Orcs roar like orcs, dwarves like dwarves. The battle cries
  come from the game itself and rotate at random.
- **It looks the way you want.** Four looks, four animations, any colour, several fonts, and
  you drag it wherever it fits your UI.
- **Any skill, any class.** Sensible defaults for your class are already ticked. Add anything
  from your spellbook, give each skill its own text, colour and sound.

![The four looks](https://raw.githubusercontent.com/nkorent/zug-alert/main/docs/images/looks.png)

## Getting started

Log in and a short tour shows you the alert, then walks you through moving it, picking a look
and a battle cry, and choosing your skills. It takes about a minute.

Settings live in the game's own options: **Options > AddOns > Zug Alert**, or type `/zug`.

| Command | |
|---|---|
| `/zug` | open settings |
| `/zug test` | show a test alert |
| `/zug move` | unlock the alert to drag it (right-click it to lock) |
| `/zug tour` | run the setup tour again |
| `/zug reset` | reset all settings for this character |

## More options

- Choose where alerts fire: open world, dungeons, raids, PvP.
- Choose when they make a sound: solo, in a party, in a raid.
- Optional countdown bar under the text and a red flash around the screen edges.
- Optional dimmed warning when the skill is available but you lack the rage, energy or mana.
- Copy settings from another character, or export them as one line of text to share.
- "Reset look to default" restores the appearance without touching your skills.

## Default skills

| Class | Skills |
|---|---|
| Warrior | Execute, Overpower, Revenge, Victory Rush |
| Paladin | Hammer of Wrath |
| Hunter | Mongoose Bite, Counterattack |
| Rogue | Riposte |
| Warlock | Conflagrate (off by default) |
| Priest | Divine Grace (off by default) |
| Mage, Shaman, Druid | none yet: add your own |

Execute and Revenge are confirmed in the game. The others are set up from published ability
data and have not been tried on a real character yet; they show a `?` in the skill list. If one
of them does not fire for you, please report it.

Alerts for "cooldown is ready" are not included: Forever hides cooldowns from addons in combat.

## Reporting a problem

Type `/zug diag`, fight a few mobs using the skill in question, then `/reload`. Open an issue at
[github.com/nkorent/zug-alert](https://github.com/nkorent/zug-alert/issues) and attach
`WTF/Account/<account>/SavedVariables/ZugAlert.lua`.

## License

MIT. Voices and textures are the game's own files, referenced by ID; none are included.
