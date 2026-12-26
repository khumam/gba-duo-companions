<div align="center">

<img src="https://raw.githubusercontent.com/khumam/gba-duo/main/art/banner.png" alt="GBA Duo: play GBA, GBC and GB games with a companion on the bottom screen" width="100%">

<h3>Companion packs for GBADuo: what your game shows on the bottom screen.</h3>

<p>
  <a href="https://github.com/khumam/gba-duo-companions/releases/latest"><img src="https://img.shields.io/github/v/release/khumam/gba-duo-companions?label=packs&color=6c4ab6" alt="Latest packs release"></a>
  <a href="https://github.com/khumam/gba-duo/releases/latest"><img src="https://img.shields.io/github/v/release/khumam/gba-duo?label=app&color=e3a008" alt="Latest GBADuo release"></a>
</p>

<p>
  <strong><a href="https://github.com/khumam/gba-duo-companions/releases/latest">Download packs</a></strong>
  · <strong><a href="#packs">Packs</a></strong>
  · <strong><a href="#make-a-pack">Make a pack</a></strong>
  · <strong><a href="https://github.com/khumam/gba-duo">GBADuo app</a></strong>
  · <strong><a href="https://github.com/khumam/gba-duo-companion-simulator">Simulator</a></strong>
</p>

</div>

[GBADuo](https://github.com/khumam/gba-duo) plays Game Boy Advance, Game Boy Color
and Game Boy games on the top screen of a dual-screen handheld like the AYN Thor. The
bottom screen shows a **companion pack**: a layout, CSS and a Lua script that read the
game's memory as you play. This repo holds the packs, one folder each.

## Gallery

Every pack copies one screen of its game (the Bag window, the pause menu, the save list) and keeps it live from the game's memory. Tap a tile to open it, and in many packs change the game from the second screen. A few of the 12 shown here; every pack has an overview sheet in [`overview/`](https://github.com/khumam/gba-duo-companions/tree/main/overview).

<table>
<tr>
<td align="center" width="33%"><a href="https://github.com/khumam/gba-duo-companions/tree/main/pokemon-firered-companion"><img src="https://raw.githubusercontent.com/khumam/gba-duo-companions/main/overview/pokemon-firered-companion-overview.png" alt="Pokémon FireRed companion pack"></a><br><sub><b>Pokémon FireRed</b></sub></td>
<td align="center" width="33%"><a href="https://github.com/khumam/gba-duo-companions/tree/main/pokemon-emerald-companion"><img src="https://raw.githubusercontent.com/khumam/gba-duo-companions/main/overview/pokemon-emerald-companion-overview.png" alt="Pokémon Emerald companion pack"></a><br><sub><b>Pokémon Emerald</b></sub></td>
<td align="center" width="33%"><a href="https://github.com/khumam/gba-duo-companions/tree/main/golden-sun-companion"><img src="https://raw.githubusercontent.com/khumam/gba-duo-companions/main/overview/golden-sun-companion-overview.png" alt="Golden Sun companion pack"></a><br><sub><b>Golden Sun</b></sub></td>
</tr>
<tr>
<td align="center" width="33%"><a href="https://github.com/khumam/gba-duo-companions/tree/main/zelda-the-minish-cap-companion"><img src="https://raw.githubusercontent.com/khumam/gba-duo-companions/main/overview/zelda-the-minish-cap-companion-overview.png" alt="Zelda: The Minish Cap companion pack"></a><br><sub><b>Zelda: The Minish Cap</b></sub></td>
<td align="center" width="33%"><a href="https://github.com/khumam/gba-duo-companions/tree/main/metroid-fusion-companion"><img src="https://raw.githubusercontent.com/khumam/gba-duo-companions/main/overview/metroid-fusion-companion-overview.png" alt="Metroid Fusion companion pack"></a><br><sub><b>Metroid Fusion</b></sub></td>
<td align="center" width="33%"><a href="https://github.com/khumam/gba-duo-companions/tree/main/castlevania-aria-of-sorrow-companion"><img src="https://raw.githubusercontent.com/khumam/gba-duo-companions/main/overview/castlevania-aria-of-sorrow-companion-overview.png" alt="Castlevania: Aria of Sorrow companion pack"></a><br><sub><b>Castlevania: Aria of Sorrow</b></sub></td>
</tr>
<tr>
<td align="center" width="33%"><a href="https://github.com/khumam/gba-duo-companions/tree/main/fire-emblem-the-sacred-stones-companion"><img src="https://raw.githubusercontent.com/khumam/gba-duo-companions/main/overview/fire-emblem-the-sacred-stones-companion-overview.png" alt="Fire Emblem: The Sacred Stones companion pack"></a><br><sub><b>Fire Emblem: The Sacred Stones</b></sub></td>
<td align="center" width="33%"><a href="https://github.com/khumam/gba-duo-companions/tree/main/mario-luigi-superstar-saga-companion"><img src="https://raw.githubusercontent.com/khumam/gba-duo-companions/main/overview/mario-luigi-superstar-saga-companion-overview.png" alt="Mario & Luigi: Superstar Saga companion pack"></a><br><sub><b>Mario & Luigi: Superstar Saga</b></sub></td>
<td align="center" width="33%"><a href="https://github.com/khumam/gba-duo-companions/tree/main/harvest-moon-fomt-companion"><img src="https://raw.githubusercontent.com/khumam/gba-duo-companions/main/overview/harvest-moon-fomt-companion-overview.png" alt="Harvest Moon: FoMT companion pack"></a><br><sub><b>Harvest Moon: FoMT</b></sub></td>
</tr>
<tr>
<td align="center" width="33%"><a href="https://github.com/khumam/gba-duo-companions/tree/main/mother-3-companion"><img src="https://raw.githubusercontent.com/khumam/gba-duo-companions/main/overview/mother-3-companion-overview.png" alt="Mother 3 companion pack"></a><br><sub><b>Mother 3</b></sub></td>
<td align="center" width="33%"><a href="https://github.com/khumam/gba-duo-companions/tree/main/zelda-a-link-to-the-past-companion"><img src="https://raw.githubusercontent.com/khumam/gba-duo-companions/main/overview/zelda-a-link-to-the-past-companion-overview.png" alt="Zelda: A Link to the Past companion pack"></a><br><sub><b>Zelda: A Link to the Past</b></sub></td>
<td align="center" width="33%"><a href="https://github.com/khumam/gba-duo-companions/tree/main/final-fantasy-vi-advance-companion"><img src="https://raw.githubusercontent.com/khumam/gba-duo-companions/main/overview/final-fantasy-vi-advance-companion-overview.png" alt="Final Fantasy VI Advance companion pack"></a><br><sub><b>Final Fantasy VI Advance</b></sub></td>
</tr>
</table>

## Install a pack

1. Download the pack's `.zip` from the
   [latest release](https://github.com/khumam/gba-duo-companions/releases/latest) on the device.
2. In GBADuo, tap **⋮** next to the game, then **Import pack…**, and pick the zip.
3. Start the game. The companion shows on the bottom screen.

Each game remembers its pack; change it any time from the same **⋮** menu.

**Other regions.** A pack lists the game code it was mapped for (`BPRE` is FireRed USA).
GBADuo also offers it for the other regions and revisions of the same game (`BPRJ`, `BPRD`, ...):
pick it as usual and GBADuo warns that the pack is mapped for another region, so it may glitch or show
wrong data. A pack that pins a ROM checksum (`crc32`, like the hack packs) is only offered for that ROM.
If an other-region pack misbehaves, please open an issue with the game code and what you saw. This needs
GBADuo **v1.0.1**.
Most packs need GBADuo **v0.1.3** or newer; the Metroid and Oracle of Ages packs need **v0.1.8**. The **WIDE** button (Pokémon FireRed and LeafGreen, The Minish Cap, Golden Sun) paints the game's world beside the picture and needs **v0.1.9**, **v0.1.10** for The Minish Cap, or **v0.1.11** for Golden Sun. The Dragon Ball Z: Legacy of Goku II, Pokémon Monomyth, Light Platinum, Unbound, Golden Sun: The Lost Age, Castlevania, Fire Emblem, Harvest Moon, Mother 3 and A Link to the Past packs need **v0.1.15**.

## Packs

Each pack is a folder; the zip name is `<pack>-<version>.zip` on the
[latest release](https://github.com/khumam/gba-duo-companions/releases/latest).

### Pokémon

| Pack | Game | Game codes | Pages | Version | Notes |
|---|---|---|---|---|---|
| [`pokemon-firered-companion`](pokemon-firered-companion) | Pokémon FireRed | `BPRE` | Map, Party, Bag, Dex list, Card, Battle (with controls) | 3.1.7 | The Emerald companion's console layout in a soft red pastel palette: Pokédex list with entries, interactive battle buttons and move list, tap a Pokémon for its details. |
| [`pokemon-leafgreen-companion`](pokemon-leafgreen-companion) | Pokémon LeafGreen | `BPGE` | Map, Party, Bag, Dex list, Card, Battle (with controls) | 2.1.7 | The same console layout in a soft green pastel palette. |
| [`pokemon-emerald-companion`](pokemon-emerald-companion) | Pokémon Emerald | `BPEE` | Bag, Map, Party, Detail, Dex, Options, Battle | 1.1.8 | The trainer console: header band, windows, a bottom ring bar; Pokédex list, contest condition, interactive battle buttons. |
| [`pokemon-ruby-companion`](pokemon-ruby-companion) | Pokémon Ruby | `AXVE` | Bag, Map, Party, Detail, Dex, Options, Battle | 1.1.7 | The Emerald console ported to Ruby (USA 1.0), in a red pastel palette. |
| [`pokemon-sapphire-companion`](pokemon-sapphire-companion) | Pokémon Sapphire | `AXPE` | Bag, Map, Party, Detail, Dex, Options, Battle | 1.1.7 | The same console for Sapphire (USA 1.0), in a blue pastel palette. |
| [`pokemon-light-platinum-companion`](pokemon-light-platinum-companion) | Pokémon Light Platinum | `AXVE` (CRC `4b04b0c7`) | Bag, Map, Party, Detail, Dex, Options, Battle | 0.2.7 | The Emerald console on the Ruby based hack: every Ruby address holds, species names found in the ROM, Black/White sprites for the newer Pokémon. Side docks and a **NAV** setting, WIDE and COLOR. See [NOTES](pokemon-light-platinum-companion/NOTES.md). |
| [`pokemon-unbound-companion`](pokemon-unbound-companion) | Pokémon Unbound | `BPRE` (CRC `d8900587`, 2.1.1) | Map, Party, Bag, Dex, Card, Battle | 0.2.7 | The FireRed console for the CFRU based hack: plain party data, its repointed sprite tables read from the live sprites, Wide view with NPC markers. Side docks and a **NAV** setting. See [NOTES](pokemon-unbound-companion/NOTES.md). |
| [`pokemon-monomyth-companion`](pokemon-monomyth-companion) | Pokémon Monomyth | `MONE` (CRC `8441c61b`) | Bag, Map, Party, Detail, Dex, Options, Battle | 0.3.7 | The Emerald console on the Emerald based decomp hack: town picture and wild encounters, party and live battle from its own data tables (species, moves, abilities, items), 405 front and back sprites, a species book. Needs **GBADuo v0.1.15**. See [NOTES](pokemon-monomyth-companion/NOTES.md). |
| [`pokemon-firered-simple-companion`](pokemon-firered-simple-companion) | Pokémon FireRed (game menu) | `BPRE` | Pokémon, Bag, Pokédex, Card, Map, Option, Battle | 0.1.2 | The game's own menus on the second screen, drawn from your ROM, with a battle command screen. Needs **GBADuo v1.0.5**. Not checked on a device yet. See [NOTES](pokemon-firered-simple-companion/NOTES.md). |
| [`pokemon-emerald-simple-companion`](pokemon-emerald-simple-companion) | Pokémon Emerald (game menu) | `BPEE` | Pokémon, Bag, Pokédex, Card, Map, Option, Battle | 0.1.3 | The same idea for Emerald: the game's menus, layout, colours and fonts, drawn from your ROM. Needs **GBADuo v1.0.5**. See [NOTES](pokemon-emerald-simple-companion/NOTES.md). |
| [`pokemon-leafgreen-simple-companion`](pokemon-leafgreen-simple-companion) | Pokémon LeafGreen (game menu) | `BPGE` | Pokémon, Bag, Pokédex, Card, Map, Option, Battle | 0.1.0 | The FireRed game menu pack for LeafGreen, **Rev 1** ROM only. Needs **GBADuo v1.0.5**. Not checked on a device yet. See [NOTES](pokemon-leafgreen-simple-companion/NOTES.md). |
| [`pokemon-ruby-simple-companion`](pokemon-ruby-simple-companion) | Pokémon Ruby (game menu) | `AXVE` | Pokémon, Bag, Pokédex, Card, Map, Option, Battle | 0.1.1 | Ruby's own menus and frames, **1.0** ROM only. Needs **GBADuo v1.0.5**. Not checked on a device yet. See [NOTES](pokemon-ruby-simple-companion/NOTES.md). |
| [`pokemon-sapphire-simple-companion`](pokemon-sapphire-simple-companion) | Pokémon Sapphire (game menu) | `AXPE` | Pokémon, Bag, Pokédex, Card, Map, Option, Battle | 0.1.1 | Sapphire's own menus and frames, **1.0** ROM only. Needs **GBADuo v1.0.5**. Not checked on a device yet. See [NOTES](pokemon-sapphire-simple-companion/NOTES.md). |
| [`pokemon-light-platinum-simple-companion`](pokemon-light-platinum-simple-companion) | Pokémon Light Platinum (game menu) | `AXVE` (CRC `4b04b0c7`) | Pokémon, Bag, Pokédex, Card, Map, Option, Battle | 0.1.0 | The game's own menus on the second screen, drawn from your ROM, with a battle command screen. Needs **GBADuo v1.0.5**. Not checked on a device yet. See [NOTES](pokemon-light-platinum-simple-companion/NOTES.md). |
| [`pokemon-unbound-simple-companion`](pokemon-unbound-simple-companion) | Pokémon Unbound (game menu) | `BPRE` (CRC `d8900587`, 2.1.1) | Pokémon, Bag, Pokédex, Card, Map, Option, Battle | 0.1.0 | The game's own menus, with the Cube bag and TM Case, drawn from your ROM, with a battle command screen. Needs **GBADuo v1.0.5**. Not checked on a device yet. See [NOTES](pokemon-unbound-simple-companion/NOTES.md). |
| [`pokemon-monomyth-simple-companion`](pokemon-monomyth-simple-companion) | Pokémon Monomyth (game menu) | `MONE` (CRC `8441c61b`) | Pokémon, Bag, Card, Option, Battle | 0.1.0 | The game's own menus, drawn from your ROM, with a battle command screen showing HP, stats and stat changes. Needs **GBADuo v1.0.5**. Not checked on a device yet. See [NOTES](pokemon-monomyth-simple-companion/NOTES.md). |
| [`pokemon-pinball-rs-companion`](pokemon-pinball-rs-companion) | Pokémon Pinball: Ruby & Sapphire | `BPPE` `BPPP` | Table, Pokédex, Hi-Score, Options | 0.1.0 | The last catch, score, balls and coins, the area's wild list, Pokédex and Hi-Score boards in the game's own windows. Needs **GBADuo v1.0.5**. Not checked on a device yet. See [NOTES](pokemon-pinball-rs-companion/NOTES.md). |

### Metroid

| Pack | Game | Game codes | Pages | Version | Notes |
|---|---|---|---|---|---|
| [`metroid-zero-mission-companion`](metroid-zero-mission-companion) | Metroid: Zero Mission | `BMXE` `BMXP` `BMXJ` | Map, Status, Sectors, Log | 1.0.11 | The game's pause screen. Your explored map centered on Samus, her suit with the beams and gear you own (tap one to switch it on or off), area progress, boss targets and recovered tanks. Needs **GBADuo v0.1.8** and, for the switches, **Settings > Packs can change games**. See [NOTES](metroid-zero-mission-companion/NOTES.md). |
| [`metroid-fusion-companion`](metroid-fusion-companion) | Metroid Fusion | `AMTE` `AMTP` `AMTJ` | Map, Status, Arms, Sectors, Mission | 2.0.11 | The game's pause screen. Live map, Samus on her grid, every upgrade, sector progress, bosses, security hatches and your next objective. Game art is drawn from the US ROM; other regions show a text-only waiting screen. Needs **GBADuo v0.1.8**. See [NOTES](metroid-fusion-companion/NOTES.md). |

### Castlevania

| Pack | Game | Game codes | Pages | Version | Notes |
|---|---|---|---|---|---|
| [`castlevania-aria-of-sorrow-companion`](castlevania-aria-of-sorrow-companion) | Castlevania: Aria of Sorrow | `A2CE` | Status, Soul, Equip, Items, Ability, Enemy, Config, Map | 0.4.7 | The pause menu in a loop (left / right plates): status with tappable menu and equipment, the soul set, equipment, items, abilities, enemy data and the castle map. Equip, set souls and use items from the second screen (needs **Settings > Packs can change games**). Not checked on a device yet. See [NOTES](castlevania-aria-of-sorrow-companion/NOTES.md). |
| [`castlevania-circle-of-the-moon-companion`](castlevania-circle-of-the-moon-companion) | Castlevania: Circle of the Moon | `AAME` | Status, DSS, Items, Cards, Magic, Config, Map | 0.4.7 | The pause menu in a loop: status with the DSS combo and gear, the DSS card list, items, cards, magic, config and the castle map. Not checked on a device yet. See [NOTES](castlevania-circle-of-the-moon-companion/NOTES.md). |
| [`castlevania-harmony-of-dissonance-companion`](castlevania-harmony-of-dissonance-companion) | Castlevania: Harmony of Dissonance | `ACHE` | Map, Status, Equip, Items, Books, Relics, Config | 0.4.7 | The SELECT castle map (Castle A and B) and the pause menu: equipment, items, spell books, relics and the config buttons. Not checked on a device yet. See [NOTES](castlevania-harmony-of-dissonance-companion/NOTES.md). |
| [`castlevania-hod-companion`](castlevania-hod-companion) | Castlevania: Harmony of Dissonance (second pack, by Ress) | `ACHE` | Status, Items, Magic, Battle, Book, Map | 1.0.5 | Styled after the game's pause menu; every picture and text is read from your own ROM. Live enemy HP bars and boss card, the Encyclopedia and the castle map. Author: **Ress**. See its [README](castlevania-hod-companion/README.md). |
| [`castlevania-aria-shedevr-ru`](https://github.com/glinkoviv/castlevania-aria-shedevr-ru) | Castlevania: Aria of Sorrow (Russian fan translation, Shedevr) | `A2CE` | - | 0.4.7 | Community pack by **glinkoviv**. Russian UI for the Shedevr translation only (16 March 2012, CRC32 590767A8). Castle map, souls, equipment and bestiary. Optional memory writes. Based on khumam’s pack. Needs **GBADuo v1.0.7**. |

### Fire Emblem

| Pack | Game | Game codes | Pages | Version | Notes |
|---|---|---|---|---|---|
| [`fire-emblem-companion`](fire-emblem-companion) | Fire Emblem | `AE7Y` (Europe) | Units, Personal, Items, Weapons, Supply, Status | 0.1.7 | The game's unit screens (`< title > n/3`): every unit with stats, personal data, items, weapon ranks, the convoy and the chapter status. Portraits are read from your ROM. Only the European cartridge. Not checked on a device yet. See [NOTES](fire-emblem-companion/NOTES.md). |
| [`fire-emblem-the-sacred-stones-companion`](fire-emblem-the-sacred-stones-companion) | Fire Emblem: The Sacred Stones | `BE8E` | Units, Personal, Items, Weapons, Supply, Status | 0.1.7 | The same unit screens for The Sacred Stones, portraits read from your ROM. Only the USA cartridge. Not checked on a device yet. See [NOTES](fire-emblem-the-sacred-stones-companion/NOTES.md). |

### Zelda

| Pack | Game | Game codes | Pages | Version | Notes |
|---|---|---|---|---|---|
| [`zelda-minish-cap-companion`](zelda-the-minish-cap-companion) | The Minish Cap | `BZME` `BZMP` `BZMJ` | Map, Items, Kinstone, Quest | 3.4.2 | *Minish-OS*: wood and leather panels with stone item sockets. The world map, item icons, Link and the title logo are drawn from your ROM. Tap Ezlo for a hint. Wide view draws nearby enemies and NPCs in the margins and hides the HUD over the picture (the pack asks first); a **COLOR** button needs **GBADuo v0.1.13**. See [NOTES](zelda-the-minish-cap-companion/NOTES.md). Dungeon map by [Sauce4117](https://github.com/Sauce4117). |
| [`zelda-minish-cap-simple-companion`](zelda-the-minish-cap-simple-companion) | The Minish Cap (pause menu) | `BZME` `BZMP` | Map, Gear, Items, Settings | 0.1.1 | The game's own pause screens, drawn from your ROM. Needs **GBADuo v1.0.5**. Not checked on a device yet. See [NOTES](zelda-the-minish-cap-simple-companion/NOTES.md). Dungeon map by [Sauce4117](https://github.com/Sauce4117). |
| [`zelda-oracle-of-ages-companion`](zelda-oracle-of-ages-companion) | Oracle of Ages | `CGB-AZ8E` `CGB-AZ8P` `CGB-AZ8J` | Items, Map, Seeds, Rings, Status | 0.2.6 | Early version in the game's own subscreen style. Era maps that dim unvisited rooms, seeds, all 64 rings, hearts and essences. Needs **GBADuo v0.1.8**. See [NOTES](zelda-oracle-of-ages-companion/NOTES.md). |
| [`zelda-oracle-simple-companion`](zelda-oracle-simple-companion) | Oracle of Seasons & Ages (pause menu) | `CGB-AZ7E` `CGB-AZ7P` `CGB-AZ8E` `CGB-AZ8P` | Map, Items, Gear, Settings | 0.1.0 | Both Oracle games in their own pause menu; put items on B or A from the second screen. Needs **GBADuo v1.0.4**. Not checked on a device yet. See [NOTES](zelda-oracle-simple-companion/NOTES.md). |
| [`zelda-a-link-to-the-past-companion`](zelda-a-link-to-the-past-companion) | The Legend of Zelda: A Link to the Past | `AZLE` | Items, Status, Dungeons, Map | 0.1.7 | The GBA item screen: items grid, hearts, magic, bombs and arrows, rupees, dungeon progress and the overworld map. Read-only. Not checked on a device yet. See [NOTES](zelda-a-link-to-the-past-companion/NOTES.md). |

### Other games

| Pack | Game | Game codes | Pages | Version | Notes |
|---|---|---|---|---|---|
| [`advance-wars-companion`](advance-wars-companion) | Advance Wars | `AWRE` | Home, Units, Unit, Map, Armies, Guide, Log, Options | 0.3.7 | The day, funds and every army's units with HP, fuel and ammo, a map of the battlefield, a unit guide from the ROM's own table, an event log, and a movable navigation bar. |
| [`advance-wars-2-companion`](advance-wars-2-companion) | Advance Wars 2: Black Hole Rising | `AW2E` `AW2P` | CO, Intel, Units, Terrain, Map | 0.1.5 | The map menu in the turn army's colours: COs with power meters, Status intel, units with damage bars, terrain costs and the live battle map with zoom. Not device-tested yet. Needs **GBADuo v0.1.15**. See [NOTES](advance-wars-2-companion/NOTES.md). |
| [`baldurs-gate-dark-alliance-companion`](baldurs-gate-dark-alliance-companion) | Baldur's Gate: Dark Alliance | `BGDE` | Character, Armor, Weapons, Potions, Quest, Feats, Options | 0.1.1 | The game's pause menu: character, armor, weapons, potions, quest items and feats, drawn from your ROM. Refill HP and energy with Packs can change games. Needs **GBADuo v1.0.7**. See [NOTES](baldurs-gate-dark-alliance-companion/NOTES.md). |
| [`boktai-companion`](boktai-companion) | Boktai: The Sun Is in Your Hand | `U3IE` `U3IP` | Item, Weapon, Map, Options | 0.1.0 | The game's menus: items, weapons and the map. Equip lens, frame, grenade and battery with Packs can change games. Needs **GBADuo v1.0.5**. See [NOTES](boktai-companion/NOTES.md). |
| [`breath-of-fire-companion`](breath-of-fire-companion) | Breath of Fire | `ABFE` | Party, gear, vault and more | 0.10.5 | Community pack by **Ress**. Not checked by the maintainer yet. |
| [`donkey-kong-country-companion`](donkey-kong-country-companion) | Donkey Kong Country | `A5NE` | Kong Status, Level Stats, DK Island, Scrapbook, Options | 0.1.0 | The map menu look: Kong status, level stats, DK Island totals and the Scrapbook. Set lives to 9 with Packs can change games. Needs **GBADuo v1.0.5**. See [NOTES](donkey-kong-country-companion/NOTES.md). |
| [`donkey-kong-country-2-companion`](donkey-kong-country-2-companion) | Donkey Kong Country 2 | `B2DE` | Kong Status, Level Stats, Crocodile Isle, Scrapbook, Options | 0.1.0 | The game's parchment menus: Kong status, level stats, Crocodile Isle and the Scrapbook. Needs **GBADuo v1.0.5**. See [NOTES](donkey-kong-country-2-companion/NOTES.md). |
| [`dragon-ball-z-buus-fury-companion`](dragon-ball-z-buus-fury-companion) | Dragon Ball Z: Buu's Fury | `BG3E` (CRC `dcf23468`) | Status, Skills, Equip, Inventory, Journal, Options, Map | 0.1.0 | The game's own menus, cut from the real screens and kept live from memory: use supplies, spend stat points, change options. Needs **GBADuo v1.0.5**. Not checked on a device yet. See [NOTES](dragon-ball-z-buus-fury-companion/NOTES.md). |
| [`dragon-ball-z-legacy-of-goku-companion`](dragon-ball-z-legacy-of-goku-companion) | Dragon Ball Z: The Legacy of Goku | `ALGE` (CRC `d47ccff4`) | Quests, Inventory, Attacks, Save, Options, Credits | 0.1.0 | The game's pause menu on the second screen, read live from memory; the Options rows write to the game. Needs **GBADuo v1.0.5**. Not checked on a device yet. See [NOTES](dragon-ball-z-legacy-of-goku-companion/NOTES.md). |
| [`dragon-ball-z-legacy-of-goku-2-companion`](dragon-ball-z-legacy-of-goku-2-companion) | Dragon Ball Z: The Legacy of Goku II | `ALFE` | Journal, Status, Items, Options | 0.4.7 | The game's pause menu. Your party with live HP, EP, STR / POW / END, level and EXP, techniques, the items you carry with pictures and descriptions, and your active and finished quests. **Wide view** (Options page) paints the map around the game's picture, draws sprites that stick out of the frame, and stops at the map's edge; needs **GBADuo v0.1.15**. See [NOTES](dragon-ball-z-legacy-of-goku-2-companion/NOTES.md). |
| [`drill-dozer-companion`](drill-dozer-companion) | Drill Dozer | `V49E` | Equipment, Treasures, Map | 0.1.2 | The Trailer menu in the game's own look: Jill's drill bit, energy and chips, every treasure (found ones with art, missing ones as ???), and the stage map. Needs **GBADuo v0.1.15**. See [NOTES](drill-dozer-companion/NOTES.md). |
| [`final-fantasy-dawn-of-souls-companion`](final-fantasy-dawn-of-souls-companion) | Final Fantasy I & II: Dawn of Souls | `BFFE` `BFFP` | Party, Status, Items, Magic, Words, Settings | 0.1.2 | One pack for both games on the cart: whichever you play shows its party, status, items, magic and words. Settings use Packs can change games. Needs **GBADuo v1.0.5**. See [NOTES](final-fantasy-dawn-of-souls-companion/NOTES.md). |
| [`final-fantasy-iv-advance-companion`](final-fantasy-iv-advance-companion) | Final Fantasy IV Advance | `BZ4E` | Party, Status, Equip, Items | 0.1.4 | The pause menu in its blue windows: party with the game's portraits, status, equipment and items, on a tab bar where the white glove marks the page. Not device-tested yet. Needs **GBADuo v0.1.15**. See [NOTES](final-fantasy-iv-advance-companion/NOTES.md). |
| [`final-fantasy-tactics-advance-companion`](final-fantasy-tactics-advance-companion) | Final Fantasy Tactics Advance | `AFXE` | Clan, Unit, Skills, Jobs, Top, Compare, Battle, Stats, Options | 0.1.8 | The clan roster with stats worked out from base values, gear and jobs (checked against the game's own screens), equipped abilities, a gear compare, the battle's foes and the Day's laws, and a movable navigation bar. Ships no game graphics. |
| [`final-fantasy-v-advance-companion`](final-fantasy-v-advance-companion) | Final Fantasy V Advance | `BZ5E` `BZ5P` | Party, Job, Ability, Magic, Item, Status, Equip, Map | 0.1.4 | The pause menu in its blue windows: party, jobs with levels, abilities, every magic school and items; status and equipment under More, and the world map. Needs **GBADuo v0.1.15**. See [NOTES](final-fantasy-v-advance-companion/NOTES.md). |
| [`final-fantasy-vi-advance-companion`](final-fantasy-vi-advance-companion) | Final Fantasy VI Advance | `BZ6E` | Party, Items, Abilities, Equip, Relics, Status, Formation, Config | 0.2.8 | The game's whole pause menu in a loop (left / right buttons): your party, every item, Espers and Magic, gear, relics, base stats and commands, the party order (tap two to swap) and the Config settings (tap to change; needs **Packs can change games**). See [NOTES](final-fantasy-vi-advance-companion/NOTES.md). |
| [`golden-sun-companion`](golden-sun-companion) | Golden Sun | `AGSE` `AGSP` `AGSJ` `AGSI` | Party, Djinn, Psynergy, Maps | 0.5.0 | Early preview in the game's blue window style: party with the Djinn each member holds, Psynergy with icons, an area map that follows your character, a **WIDE** button that shows nearby people in the margins (US ROM only) and a **COLOR** button. Needs **GBADuo v0.1.13** for the COLOR look. |
| [`golden-sun-the-lost-age-companion`](golden-sun-the-lost-age-companion) | Golden Sun: The Lost Age | `AGFE` | Party, Djinn, Psynergy, Maps, Options | 0.2.0 | Cloned from the Golden Sun pack with The Lost Age's addresses (party, stats, coins, Djinn); name tables are still Golden Sun's. WIDE and COLOR need **GBADuo v0.1.13**. See [NOTES](golden-sun-the-lost-age-companion/NOTES.md). |
| [`harvest-moon-fomt-companion`](harvest-moon-fomt-companion) | Harvest Moon: Friends of Mineral Town | `A4NE` | Farm, Pack, Barn, Maps, Memo | 0.1.8 | The pause menu in the game's own paper windows: gold, the rucksack with the game's tool and item icons (drawn from your ROM), chickens, cattle and sheep with hearts (cure and max hearts need **Packs can change games**), the Memo's shipping list and the town and farm maps. Family, sprites, fishing, records and map markers are labelled sample values until their addresses are mapped. Only the US cartridge. Not checked on a device yet. See [NOTES](harvest-moon-fomt-companion/NOTES.md). |
| [`harvest-moon-mfomt-companion`](harvest-moon-mfomt-companion) | Harvest Moon: More Friends of Mineral Town | `BFGE` | Farm, Rucksack, Barn, Maps, Memo, Settings | 0.1.1 | Live farm, rucksack, animals, shipping, and progression. Needs **GBADuo v1.0.5**. See [NOTES](harvest-moon-mfomt-companion/NOTES.md). |
| [`kingdom-hearts-com-companion`](kingdom-hearts-com-companion) | Kingdom Hearts: Chain of Memories | `B8CE` `B8CP` | Status, Decks, Map, World, Battle, Floors, Journal | 0.1.2 | The game's pause menu: Sora's stats, decks and sleights, world map and floors, World Cards, Journal and live battle cards. Needs **GBADuo v1.0.5**. See [NOTES](kingdom-hearts-com-companion/NOTES.md). |
| [`lady-sia-companion`](lady-sia-companion) | Lady Sia | `ALDE` | Play, Quest, Map, Guide, Settings | 0.9.1 | Community pack by **Koyote Lab**. Live health, magic, gems and prisoners, a quest journal toward 100%, a pixel map with enemies and pickups, and a gameplay guide. Needs **GBADuo v1.0.4**. See [NOTES](lady-sia-companion/NOTES.md). |
| [`lufia-ruins-of-lore-companion`](lufia-ruins-of-lore-companion) | Lufia: The Ruins of Lore | `AGDE` | Party, Status, Skills, Items, Monster Book | 0.1.0 | The command window look: party, status, skills, items and monster book. Equip and use potions with Packs can change games. Needs **GBADuo v1.0.5**. See [NOTES](lufia-ruins-of-lore-companion/NOTES.md). |
| [`magical-vacation-companion`](magical-vacation-companion) | Magical Vacation | `AMVJ` | Party, Status, Items, Spirits, Formation, Settings | 0.1.0 | The game's menus: party, status, items, spirits and formation. Swap formation places with Packs can change games. Japanese ROM. Needs **GBADuo v1.0.5**. See [NOTES](magical-vacation-companion/NOTES.md). |
| [`mario-luigi-superstar-saga-companion`](mario-luigi-superstar-saga-companion) | Mario & Luigi: Superstar Saga | `A88E` `A88P` | Menu, Bros. Info, Items, Battle, Setup | 0.3.0 | The game's Select menu, drawn from your ROM: both brothers' passports (level, HP, BP, coins, play time), Bros. Info (stats, EXP, what is left to the next level and the gear worn), items and beans you can use on a brother, and a live Battle page with the foes' HP. Boots, hammer, key items and the map are not mirrored. See [NOTES](mario-luigi-superstar-saga-companion/NOTES.md). |
| [`mario-kart-super-circuit-companion`](mario-kart-super-circuit-companion) | Mario Kart: Super Circuit | `AMKE` | Start, Cups, Race, Racers, Records, Settings | 0.1.1 | Live race, cups, racers and records for Super Circuit. Needs **GBADuo v1.0.5**. See [NOTES](mario-kart-super-circuit-companion/NOTES.md). |
| [`mega-man-battle-network-companion`](mega-man-battle-network-companion) | Mega Man Battle Network | `AREE` | Folder, Library, MegaMan, Email, Items, Network | 0.1.8 | The PET menu in the game's own look: your chip folder with pictures (tap a chip, change its code), the Library, MegaMan's stats and armor, every mail, the key items and the Network page. Chip pictures and text are read from your own ROM. Edits need **Settings > Packs can change games**. Not checked on a device yet. See [NOTES](mega-man-battle-network-companion/NOTES.md). |
| [`mega-man-battle-network-2-companion`](mega-man-battle-network-2-companion) | Mega Man Battle Network 2 | `AE2E` `AM2P` | Folder, Library, MegaMan, Mail, Items, Map, Settings | 0.1.4 | The PET menu: chip folders, subchips, Library, MegaMan's style and stats, Mail, key items and the area Map. Using subchips needs Packs can change games. Needs **GBADuo v0.1.15**. See [NOTES](mega-man-battle-network-2-companion/NOTES.md). |
| [`mega-man-battle-network-3-companion`](mega-man-battle-network-3-companion) | Mega Man Battle Network 3 | `A3XE` `A3XP` `A6BE` `A6BP` | Folder, Library, MegaMan, Navi Cust, Mail, Items, More, Map, Settings | 0.1.5 | The PET menu for Blue and White: folder, library, MegaMan, Navi Customizer, mail, items, a map and settings, with chip pictures read from your ROM. Not checked on a device yet. |
| [`mega-man-battle-network-4-companion`](mega-man-battle-network-4-companion) | Mega Man Battle Network 4 | `B4WE` `B4WP` `B4BE` `B4BP` | Folder, Pack, Library, MegaMan, Navi Cust, Delete Time, E-mail, Items, More, Settings | 0.1.2 | The same PET menu for Red Sun and Blue Moon (each in its own colours). Not checked on a device yet. |
| [`mega-man-battle-network-5-companion`](mega-man-battle-network-5-companion) | Mega Man Battle Network 5 Team Colonel / Mega Man Battle Network 5 Team ProtoMan | `BRKE` `BRBE` | Folder, Chip Pack, Library, MegaMan, Navi Cust, Records, E-mail, Items, Settings | 0.1.0 | The PET menu for Team Colonel and Team ProtoMan: folder, chip pack, Library, MegaMan, Navi Cust, E-mail and items. SubChips and folders with Packs can change games. Needs **GBADuo v1.0.5**. See [NOTES](mega-man-battle-network-5-companion/NOTES.md). |
| [`mega-man-battle-network-6-companion`](mega-man-battle-network-6-companion) | Mega Man Battle Network 6 Cybeast Gregar | `BR5P` | Folder, Chip Pack, Library, MegaMan, Navi Cust, E-mail, Items, Settings | 0.1.0 | The PET menu for Cybeast Gregar: folder, chip pack, Library, MegaMan, Navi Cust, E-mail and items. SubChips and folders with Packs can change games. Needs **GBADuo v1.0.5**. See [NOTES](mega-man-battle-network-6-companion/NOTES.md). |
| [`megaman-zero-companion`](megaman-zero-companion) | Mega Man Zero | `AZCE` | Status, Arsenal, Mission, Settings | 0.5.3 | Zero's pause menu rebuilt with live data: status and weapons, the arsenal (change weapons and levels), missions and settings, with Wide view. Needs **GBADuo v0.1.15**. See [NOTES](megaman-zero-companion/NOTES.md). |
| [`mother-3-companion`](mother-3-companion) | Mother 3 (English fan translation v1.3) | `A3UJ` | Goods, Equip, PSI, Status | 0.1.8 | The game's pause windows: goods, equipment, PSI and status for the party, with portraits and item data read from your ROM. Not checked on a device yet. See [NOTES](mother-3-companion/NOTES.md). |
| [`pokemon-mystery-dungeon-red-companion`](pokemon-mystery-dungeon-red-companion) | Pokémon Mystery Dungeon: Red Rescue Team | `B24P` | Team, Friends, Items, Map, Base, Settings | 0.1.2 | Your rescue team with portraits, friends, the toolbox and Kangaskhan storage (move items between them), the world map and the base. Settings use Packs can change games. Needs **GBADuo v0.1.15**. See [NOTES](pokemon-mystery-dungeon-red-companion/NOTES.md). |
| [`shin-megami-tensei-ii-companion`](shin-megami-tensei-ii-companion) | Shin Megami Tensei II | `A5TJ` (CRC `af40cc99`) | Status, Equip, Comp, Roster, Magic, Items, Change, Battle | 0.1.0 | The game's menus on the second screen, with a live battle page; tap FIGHT, TALK, ESCAPE or AUTO to answer the battle prompt. Japanese ROM. Needs **GBADuo v1.0.7**. Not checked on a device yet. See [NOTES](shin-megami-tensei-ii-companion/NOTES.md). |
| [`star-wars-episode-iii-companion`](star-wars-episode-iii-companion) | Star Wars Episode III: Revenge of the Sith | `BE3E` | Status, Force, Style, Moves, Missions | 0.4.1 | Community pack by **GBA Duo community**. Character stats, Force powers, Jedi Style, moves and mission progress for Revenge of the Sith. Some values are not yet confirmed in a running game. Needs **GBADuo v0.1.15**. See [NOTES](star-wars-episode-iii-companion/NOTES.md). |
| [`summon-night-swordcraft-companion`](summon-night-swordcraft-companion) | Summon Night: Swordcraft Story | `AB4E` | Status, items, Guardian Beasts and more | 0.9.9 | Community pack by **Ress** with a game script (needs GBADuo v0.1.15+ for `gameScript`; formatVersion 4). Not checked by the maintainer yet. |
| [`yoshi-island-companion`](yoshi-island-companion) | Super Mario Advance 3: Yoshi's Island | `A3AE` | Collection, Scores, Items | 0.1.5 | Your progress through Yoshi's Island: flowers, red coins and stars per level, level scores and your items. Needs **GBADuo v0.1.15**. See [NOTES](yoshi-island-companion/NOTES.md). |
| [`super-mario-land-2-companion`](super-mario-land-2-companion) | Super Mario Land 2 DX: 6 Golden Coins / Super Mario Land 2: 6 Golden Coins | `CGB-????` `DMG-????` | Title, Save, Map, Level | 1.1.8 | Community pack by **Edoardo**. For the colourized DX version. Level plate with a start-to-goal progress track, the six golden coins with per-zone clears, lives, coins and power-up. Follows the title, save and world map screens. Needs **GBADuo v0.1.8**. |
| [`sword-of-mana-companion`](sword-of-mana-companion) | Sword of Mana | `AVSE` `AVSP` | Status, Arms, Spirits, Bag, Map, Settings | 0.1.1 | Live hero stats, items, equipment, skills, and battle information. Needs **GBADuo v1.0.5**. See [NOTES](sword-of-mana-companion/NOTES.md). |
| [`tactics-ogre-knight-of-lodis-companion`](tactics-ogre-knight-of-lodis-companion) | Tactics Ogre: The Knight of Lodis | `ATOE` | Army, Unit, Items, Spells, Supply, Map | 0.1.3 | Your army at a glance: every unit with stats and portraits, items, spells, supplies and the world map. Needs **GBADuo v0.1.15**. See [NOTES](tactics-ogre-knight-of-lodis-companion/NOTES.md). |
| [`tales-of-phantasia-companion`](tales-of-phantasia-companion) | Tales of Phantasia | `AN8E` | Party, Status, Equip, Items, Skill, Strat, Form, Cooking, Custom, Options | 0.1.0 | The field menu's blue windows: party, status, equip, items, skills, strategy, formation and cooking. Equip and heal with Packs can change games. Needs **GBADuo v1.0.5**. See [NOTES](tales-of-phantasia-companion/NOTES.md). |
| [`wario-land-4-companion-pack`](wario-land-4-companion-pack) | Wario Land 4 | `AWAE` | Play, Monsterpedia, Map, Settings | 0.9.5 | Community pack by **Koyote Lab**. Live room maps that follow Wario, a Monsterpedia, health, coins, jewels, Keyzer and CD tracking, with every picture drawn from your ROM. Needs **GBADuo v1.0.4**. |
| [`yu-gi-oh-eds-companion`](yu-gi-oh-eds-companion) | Yu-Gi-Oh! The Eternal Duelist Soul | `AY5E` | Cards, Battle, Record, Calendar | 0.1.1 | The game's own screens, drawn from your ROM: Deck Edit with card view, the duel hand, the Duel Score record and the Calendar. Read-only. Needs **GBADuo v1.0.5**. See [NOTES](yu-gi-oh-eds-companion/NOTES.md). |
| [`zoids-legacy-companion`](zoids-legacy-companion) | Zoids Legacy | `AZ2E` | Status, Details, Items, Settings | 0.1.2 | Live Zoid formation and inventory. Item use includes native battle and travel confirmation on supporting GBADuo builds. Needs **GBADuo v1.0.5**. See [NOTES](zoids-legacy-companion/NOTES.md). |

| [`harry-potter-prisoner-of-azkaban-companion`](harry-potter-prisoner-of-azkaban-companion) | Harry Potter and the Prisoner of Azkaban | `BHTE` | Status, Items, Cards, Creatures, Settings | 0.1.1 | Status, items, cards and creatures from the game's own menus. Not checked on a device yet. |
| [`summon-night-swordcraft-story-2-companion`](summon-night-swordcraft-story-2-companion) | Summon Night: Swordcraft Story 2 | `BSKE` | Status, Equip, Support, Item, Weapon, More, Settings | 0.1.0 | Status, equipment, support, items and weapons for Swordcraft Story 2. Not checked on a device yet. |
| [`breath-of-fire-ii-companion`](breath-of-fire-ii-companion) | Breath of Fire II | `AB2E` `AB2P` | Party, Status, Items, Spells, Formation, Settings | 0.1.0 | Party, status, items, spells and the formation, in the game's own menu look. Not checked on a device yet. |
| [`apotris-companion`](apotris-companion) | Apotris v3.4.5 | `2ATE` | Stats, Records, Profile, Settings | 0.1.0 | Live stats, records, profile and settings in the game's own option window. Needs **GBADuo v1.0.5**. Not checked on a device yet. See [NOTES](apotris-companion/NOTES.md). |
| [Wario Land 4 Companion](https://github.com/Sauce4117/wario-land-4-companion) | Wario Land 4 | `AWAE` | Map, Level, World, Game Corner, Item Shop | 1.0.0 | Community pack by **Sauce4117**, hosted in their own repository. Not checked by the maintainer yet. |

Want a pack for another game? [Open an issue](https://github.com/khumam/gba-duo-companions/issues). Made your own? See [CONTRIBUTING](CONTRIBUTING.md): host it in your own repository and add one entry to `companions.json`.

## Make a pack

A pack is a folder:

```
my-pack/
  manifest.json       id, name, version, which games it's for, update rate
  layout.json         the screen: boxes, text, images, bars, lists, tabs, pages, buttons
  style.css           real CSS: flex and grid, colors, borders, shadows, fonts, transitions
  main.lua            update() reads the game's memory and returns the values to show
  preview-data.json   sample values for the simulator (not used on the device)
  assets/             fonts and images
```

`manifest.json` matches games by `gameCode` (the 4-letter code in the ROM header) or by
`crc32`; `tickHz` is how often `update()` runs. List the region you mapped: GBADuo also offers the pack for
other regions of the same game (same first three letters of the code) with a warning, unless the manifest
lists `crc32`s.

The guides live in the app repo:

- [Styling the companion](https://github.com/khumam/gba-duo/blob/main/docs-packs/companion-styling.md) - layout widgets, CSS selectors and properties, fonts.
- [Pages and buttons](https://github.com/khumam/gba-duo/blob/main/docs-packs/companion-pages.md) - `onClick`, pages, and switching pages from `update()`.
- [Examples](https://github.com/khumam/gba-duo/tree/main/docs-packs/examples).
- [`skills/`](skills) - how the packs are built and styled, and where their sprites come from
  (shipped PNGs, the player's ROM at runtime, or art drawn in code), plus the forest art kit
  and a preview renderer, packaged as a Claude Code skill (`skills/SKILL.md`).

<details>
<summary><strong>Preview while you build</strong></summary>

The [companion simulator](https://github.com/khumam/gba-duo-companion-simulator) renders
a pack the way the app does. Open the pack's folder in it, edit `layout.json`,
`style.css` and `preview-data.json` side by side, and see the result straight away.
It doesn't run `main.lua`, so it shows the values in `preview-data.json`.

Then confirm on the device: zip the pack folder's contents (with `manifest.json` at the
root of the zip) and import it in GBADuo.

</details>

<details>
<summary><strong>Releasing packs</strong></summary>

Each release has one zip per pack, named `<pack-id>-<version>.zip`, with the pack's files
at the root of the zip. Bump `version` in the pack's `manifest.json` when it changes.
`art/` holds the scripts that build a pack's images (and their sources); it stays out
of the zip, along with `screenshoots/`, `NOTES.md` and `preview-data.json`.

```sh
cd my-pack && zip -rX ../my-pack-1.0.0.zip . -x '*.DS_Store' 'art/*' 'screenshoots/*' 'preview/*' NOTES.md preview-data.json
```

</details>

## Credits

<details>
<summary>Memory maps and fonts</summary>

- FireRed: the [pret](https://github.com/pret) pokefirered decompilation, and the
  Ironmon-Tracker's FireRed address table for battle data.
- Harvest Moon: [Data Crystal's RAM map](https://datacrystal.tcrf.net/wiki/Harvest_Moon:_Friends_of_Mineral_Town/RAM_map)
  and samurai goroh's code guide.
- The Minish Cap: the [zeldaret](https://github.com/zeldaret/tmc) tmc decompilation and
  samurai goroh's code guide.
- The Minish Cap dungeon map (both Minish Cap packs): [Sauce4117](https://github.com/Sauce4117).
- Metroid Fusion: [Data Crystal's RAM map](https://datacrystal.tcrf.net/wiki/Metroid_Fusion/RAM_map)
  and the [metroidret](https://github.com/metroidret/mf) mf decompilation.
- Metroid: Zero Mission: [Data Crystal's RAM map](https://datacrystal.tcrf.net/wiki/Metroid_Zero_Mission:RAM_map)
  and the [metroidret](https://github.com/metroidret/mzm) mzm decompilation (RAM layout, event flags and the
  ROM offsets of the title logo and map tiles).
- Oracle of Ages: the [oracles-disasm](https://github.com/Stewmath/oracles-disasm) disassembly
  (memory map, rooms, tilesets and item sprites). The 64 ring icons are cut from a community
  sprite sheet of the game's rings.
- Fonts: [Jersey 10](https://fonts.google.com/specimen/Jersey+10),
  [Press Start 2P](https://fonts.google.com/specimen/Press+Start+2P),
  [Silkscreen](https://fonts.google.com/specimen/Silkscreen),
  [Bungee](https://fonts.google.com/specimen/Bungee),
  [Barlow Semi Condensed](https://fonts.google.com/specimen/Barlow+Semi+Condensed),
  [Sniglet](https://fonts.google.com/specimen/Sniglet), [Mali](https://fonts.google.com/specimen/Mali),
  [Uncial Antiqua](https://fonts.google.com/specimen/Uncial+Antiqua),
  [Cinzel Decorative](https://fonts.google.com/specimen/Cinzel+Decorative),
  [Alegreya Sans](https://fonts.google.com/specimen/Alegreya+Sans),
  [Audiowide](https://fonts.google.com/specimen/Audiowide) and
  [Chakra Petch](https://fonts.google.com/specimen/Chakra+Petch), under the SIL Open Font License 1.1.
- The Minish Cap pack's font: "TLOZ Minish Cap/A Link to the Past/Four Sword" by
  David Fens ([FontStruct](https://fontstruct.com/fontstructions/show/875429)), under the
  FontStruct Non-Commercial License.
- Art: the packs' interfaces are original, drawn in code by each pack's `art/` scripts.
  The FireRed pack's Pokémon, item, type and badge sprites come from the
  [PokeAPI sprites](https://github.com/PokeAPI/sprites) repository; they belong to
  Nintendo, Game Freak and Creatures. Its Town Map, and all of the Minish Cap pack's game
  graphics, are read from the player's own ROM at runtime and not included. The Metroid
  Fusion pack draws its Samus, map and logo from your ROM and ships no game graphics. The Zero
  Mission pack draws its logo and map from your ROM too, but ships two small images of Samus's
  suit cut from the game's status screen (`art/samus.py`). The Oracle of Ages pack ships its item,
  seed, ring and map graphics, which come from the game's own data. The Dragon Ball Z: Legacy of Goku II pack ships the game's character portraits and item pictures (cut from its own menu by `art/extract.py`); its window chrome is original. The Final Fantasy VI Advance pack ships the 16 character portraits from the game's menu; its windows are original. The Mario & Luigi: Superstar Saga pack ships no game graphics: its menu, portraits and font are drawn from your ROM. The Advance Wars pack ships small unit-type, army and menu icons cut from the game's own Unit list, menu and HUD (the other armies' colours are derived from the Orange Star ones); its panels are original. The Final Fantasy Tactics Advance pack ships no game graphics. The Pokémon Light Platinum and Unbound packs ship Pokémon, item and type sprites from the same sources as the FireRed and Ruby packs (Light Platinum adds Black and White sprites for the newer Pokémon). The Pokémon Monomyth pack ships its 405 front and back Pokémon sprites, decoded from the game's own ROM by `art/gen_sprites.py`, with the Emerald pack's interface assets; its species, move, ability and item data are read from your ROM at runtime.

</details>

## Disclaimer

These packs are fan-made, not affiliated with or endorsed by Nintendo, Game Freak,
Creatures, The Pokémon Company or Marvelous. Pokémon, Harvest Moon, The Legend of Zelda, Metroid and all related
names are trademarks of their respective owners. No games are included: use your own
legally dumped ROMs. The FireRed pack includes Pokémon, item, type and badge sprites for
a non-commercial fan project; they remain the property of Nintendo, Game Freak and
Creatures and will be removed on request. The Oracle of Ages pack likewise includes the
game's item, seed, ring and map graphics for a non-commercial fan project; they remain the
property of Nintendo and will be removed on request. The Zero Mission pack likewise includes two small images of Samus's suit from the game's status
screen; they remain the property of Nintendo and will be removed on request. The Minish Cap and
Metroid Fusion packs include none of the game's graphics: they draw them from your ROM. The Final Fantasy VI Advance pack includes the game's 16 character portraits (cut from its main menu); they remain the property of Square Enix and will be removed on request. The Dragon Ball Z packs (The Legacy of Goku, The Legacy of Goku II, Buu's Fury) include character portraits, item pictures and menu backgrounds from the games' menus, and the Shin Megami Tensei II pack includes screen layers captured from its game; they remain the property of their owners (Bird Studios, Webfoot, Atari, Toei, Shueisha) and will be removed on request. The Pokémon Light Platinum, Unbound and Monomyth packs likewise include Pokémon sprites (and, in the Monomyth Game Menu, trainer portraits) for a non-commercial fan project; they remain the property of their owners (Nintendo, Game Freak and Creatures, and the hacks' authors) and will be removed on request. **Monomyth note:** the game's developers ask, in a message inside the ROM, that players do not datamine it before playing it through and that findings are not shared early. The Monomyth packs show their species, moves and stats from the first screen; if you want to avoid those spoilers, do not install it.

The Advance Wars pack likewise includes small unit and menu icons from the game for a non-commercial fan project; they remain the property of Nintendo and Intelligent Systems and will be removed on request.
