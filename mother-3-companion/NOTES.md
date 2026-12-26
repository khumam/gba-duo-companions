# Verification 2026-12-12 (Japanese ROM + Japanese save; 0.1.8, uncommitted, not device-tested)
Someone reported the pack does not match on an A3UJ ROM: it was the **Japanese original** (`Mother 3 (Japan).gba`, 32 MB, CRC 42AC9CB9; the English v1.3 is CRC 8A3BC5A8).
The user then added a Japanese save (`ROMs/Mother 3 (Japan).sav`, two slots, Chapter 4 Club Titiboo: slot 1 = Lucas alone, level 99, a wounded Lucas with 263/287 HP;
slot 2 = Lucas L11 + Boney L10). Every game screen below was read in the harness (pause menu: Start; Goods / Equip / PSI / Status tabs) and compared with the pack on the same dump.

**1. Bug: the pack never left the waiting screen on the Japanese ROM.** `party()` demanded a name read as `ascii - 0x20`; the Japanese ROM stores kana codes
(>= 0x100, e.g. Flint = 0x1AC 0x1C1 0x1CA 0x19F) so every name was refused. Characters are now told apart by their **record index** (0 Flint, 1 Lucas, 2 Duster,
3 Kumatora, 4 Boney, 5 Salsa, 6 Wess, 7 Thomas, 8 Ionia, 9 Fuel, 10 Alec, 11 Fassad, 12 Claus). The ROM is told apart by its English item table (ROM 0x1F8C404, all 0xFF on the
Japanese ROM): on the Japanese ROM the default English name of the record is shown, on the English ROM the player's name. Portraits / Skills key on the index too, so a renamed
Lucas (English ROM) keeps his portrait (checked on a copy of a dump with the name "Tomato"); before, the key was the lowercase name.

**2. Bug: party and DP were read from stale IWRAM copies.** On the Japanese save the IWRAM block `0x03006D72` / `0x03006D68` read the same in both slots (party `02 05 07 00`, three
members) while the game's menu shows Lucas alone in slot 1 and Lucas + Boney in slot 2; writing that block never changes the menu, and in the Prologue it holds other data (DP reads
`0x08000000`, a ROM pointer). The menu follows the save-block copy: **party `0x02004860`** (4 x u8 = record index + 1, 0 ends it) and **DP `0x02004868`** (u32; `0x0200486C` holds the bank
balance, ちょきん). Proven by writes: clearing byte 0x02004861 drops Boney from the menu, writing `02 05 01 04` shows Lucas, Boney, Flint, Kumatora; writing 0x02004868 = 379 shows 379 in the
menu's DP counter, writing 0x03006D68 does nothing. The pack now reads those two; the Prologue needs no gate (party `02 00 00 00`, DP 0 -> ready, Lucas alone). Both ROMs hold the same bytes there in a new game.
Not checked: the English Chapter 8 save the pack was first tested on (that save is not here); the old IWRAM party was right there, the new addresses are what the menu reads.

**3. Bug: learned PSI was a guess, now read.** The learned-PSI table is `0x02004F73 + 13 * record index`, 13 bytes per character, **bit (id - 1)** of the little-endian bytes = PSI id learned (ids = data.lua ids).
Found by matching the game's lists: Lucas (slot 1) shows Lifeup α, Healing α, PK Love α = mask `02 00 40 08` at 0x02004F80; Kumatora shows Lifeup α, PK Freeze α, PK Fire α, PK Thunder α = `80 88 40 00`
at 0x02004F9A (= base + 13 * 3). Writing all ones into Lucas's first four bytes makes the game list Lifeup α-Ω, Refresh, Healing α-Ω, PSI Magnet α, PK Love α-Ω, PK Flash, PK Starstorm (ids 1-32).
The PSI page now lists only what the selected character has learned (the same PSI as the game; the order is the data.lua id order, the game groups them differently) and the Skills line shows "PSI"
only when Lucas / Kumatora know one (the game shows None / なし for Lucas at level 1; a new game gives an empty PSI page). The stride was proven on record 1 and 3 only; Duster / Boney show no PSI tab in the game.

**4. Bug: Use (heal) wrote HP / PP where the game ignores it.** Record +0x16 / +0x1A are refreshed from the live party-order block: **HP `0x0200DE0E`, PP `0x0200DE4A`, 3 u16 copies per party slot, slots 12 bytes apart**
(slot order = party order; checked with a four-member party: Lucas 0x0200DE0E, Boney DE1A, Flint DE26, Kumatora DE32 = 98 = her record HP; PP Kumatora DE6E = 81). Writing only the record HP (100) left the menu at 263;
writing the middle copy (0x0200DE10) made the game roll back to 134; writing 0x0200DE12 (and the other two, plus the record) shows exactly 100 / 287. `actions.doUse` now writes the three live copies and the record. Max HP / PP stay read
from the record (+0x1E / +0x22; writing +0x20 made the menu show 999 as the max, so they are live). The pack still *reads* the record (every state tested agreed with the menu); the game copies the live block's third copy into the record within 1-2 frames, with no menu open (field test: wrote 0x0200DE12 = 100, record read 100 two frames later, and again 50 after a second write). **Battle not checked**: the save's area (Chapter 4 ship hold, the way right is blocked by crates) has no enemy within reach of the harness, so whether a battle writes the same live block, and when it flushes to the record, is unknown; the pack keeps reading the record because reading `0x0200DE12 + 12 * slot` would be wrong if battle uses another block.

**5. EXP is capped at 9999999** like the game's display (the save has 67142608 for Lucas L99; the game shows 9999999, NEXT 0).

**Matched the game, nothing to change:** Status numbers on the Japanese save: slot 1 Lucas LV 99, HP 263/287, PP 43/53, Offense 206, Defense 94, IQ 103, Speed 82, NEXT 0, weapon Easy-Grip Stick, body Mini-Mini Charm
(game: にぎりやすいぼう / ミニミニおまもり); slot 2 Lucas LV 11, HP 105/105, PP 48/48, Offense 46, Defense 22, IQ 16, Speed 10, EXP 913, NEXT 262. A wounded value (263 of 287) matches too. Goods: all 15 items of slot 1 match
the game's two-column list slot by slot (Jerky, Sprinting Bomb, Bread Roll, Made-You-Look, Big City Fries, Bug Spray, Peculiar Cheese ...). Duster (put in the party by writing 0x02004860) matches the game's Status tab too (stats only; HP / PP of a member added by a party write read full by construction, the game copies the old slot's live HP into the new member's record and clamps): LV 15, Offense 48, Defense 40, IQ 14, Speed 25, EXP 2980, NEXT 75, Durable Shoes / Flea Charm / Chick Bandana / Aquarius Bracelet, Skills Thief Tools.
New game on both ROMs (no save): the 13-record template at `0x0200417E + 0x6C * i` is byte-equal (only names differ); EXP table 0xCDABC and PSI structs 0xE18DC are byte-identical in the two ROMs; Prologue Lucas LV 1, HP 38/38, PP 22/22,
Offense 9, Defense 4, IQ 6, Speed 2, EXP 0, NEXT 5 match the pack. Equipment bonuses: Stick (id 3) + Ordinary Hat (id 65) written into Lucas -> game Offense 11, Defense 7 = pack (bonuses from the English descriptions are right for the Japanese game).
The title screen reads waiting on both ROMs.

**Not the same on the Japanese ROM:** no text pool at 0xCF9300 and no item table at 0x1F8C404, so names and descriptions in `data.lua` are the English v1.3 ones (item / PSI ids are identical) shown over the Japanese game.

**Open:**
- **Use replayed with the action's own writes** (`run.lua --act 'doUse(0)'` on a dump with Lucas at HP 50 / PP 20, then the printed `wr:` lines in the harness): Beef Jerky -> game Status HP 110/287 (50 + 60), Goods list compacted, PP kept 20; Magic Gelatin
  (id 135 written into slot 16) -> PP 40/53 (20 + 20), HP kept 50, Gelatin gone from Goods. Give / Drop only rewrite the inventory bytes (proven earlier on the English ROM); not replayed on Japanese.
- **English ROM with the same save** (`mother3.gba` loads the Japanese .sav; names show as garbled ascii, so that is the only difference): slot 2 in the English game: menu Lucas + Boney, DP 259, Status LV 11 / HP 105 / PP 48 / 46 22 16 10 / EXP 913 / NEXT 262,
  PSI Lifeup α, Healing α, PK Love α, same Goods list; the pack on that dump reads the same (party, DP, PSI mask, stats). So the moved party / DP addresses and the PSI table are right on the English ROM in a chapter state too.
- The game's PSI order (Lifeup, Healing, ..., PK Love) differs from the pack's id order; Boney (Sniff) / Duster (Thief Tools) Skills text is still fixed.
- Slot 2's PSI list and the key items tab were not looked at in the game; the Japanese save is only Chapter 4.
- The original English Chapter 8 save (4 characters, level 58) is no longer here, so the move of party / DP to the save-block copy was checked on the English ROM with the Japanese save only (above).

# Mother 3 companion (English fan translation v1.3, A3UJ, CRC 8A3BC5A8)

Read-only pack, v0.1.0, not released. Pages (ring, bottom bar prev | page | next, character tabs on top): Goods, Equip, PSI, Status.
Design = the game's own pause windows (screenshots: Goods/PSI/Equip/Status). Portraits/icons are cut from the game's frames by `art/crop.py`
(`art/ref/*.ppm` are 240x160 emulator frames); text/data come from the player's ROM via `art/extract.py` (`data.lua`). Layout: `art/layout.py`.
`lua art/preview.lua <state.ss>` runs main.lua on a save state and writes preview-data.json. Preview: `skill/preview-pack.sh mother-3-companion`.

## RAM (verified on the device, Chapter 8 save, 4 characters at level 58-59)
- Party: EWRAM `0x02004860`, 4 x u8 = character record index + 1, in the game's menu order (0 ends it). DP (money): u32 `0x02004868`. (The IWRAM copies 0x03006D72 / 0x03006D68 are stale: see Verification 2026-12-12.)
- Character records: EWRAM `0x0200417E` + `0x6C * index` (index 0 Flint, 1 Lucas, 2 Duster, 3 Kumatora, 4 Boney, 5 Salsa ...).
  +0x00 name (u16 per letter = ascii - 0x20, 0xFFFF ends, max 8 letters), +0x10 level u8, +0x12 EXP u32, +0x16 HP u16, +0x1A PP u16,
  +0x1E max HP u16, +0x22 base max PP u16, +0x26 offense/+0x27 defense/+0x28 IQ/+0x29 speed (u8, WITHOUT equipment),
  +0x32 equipment u8 x4 (weapon, body, head, other), +0x3A inventory u8 x16 (item ids, 0 = empty; row-major in two columns).
- Shown offense/defense/IQ/speed = base + sum of equipment bonuses parsed from the item descriptions ("Offense +100."): matches all four characters.
- Next level = EXP table (ROM 0xCDABC: 99 u32 increments, cumulative sum[L] = EXP to leave level L) - EXP.
- Learned PSI: 13 bytes per record index at `0x02004F73`, bit id-1. Live HP / PP: `0x0200DE0E` / `0x0200DE4A`, 3 u16 per party slot, 12 bytes apart.

## ROM tables (text is u16 = ascii - 0x20, space = 0x40, 0xFFFF ends; 0xFFxx are control codes)
- Item names `0x1F8C404 + 0x2C * id`; item description = string (id + 71) of the pool at 0xCF9300 (strings split on 0xFFFF).
- PSI names `0x0D2902C + 0x28 * id` (greek = 0x3B..0x3E), PSI struct `0x0E18DC + 0x38 * id` (+0 PP cost, +0x20 u16 event-flag-like id), PSI description = string (2 + rank among non-EMPTY ids). ids 2-5 are shown as "PK Love" in game.

## Goods actions (v0.1.0, formatVersion 3, permission memory-write)
- Use / Give / Drop buttons under the list, "On whom?" / "Give to whom?" window, Drop asks Yes/No; GAME CHANGES pill (the app's `writePermission`) asks for consent.
- Write = rewrite the 16 inventory bytes at record+0x3A with the item removed and the rest shifted up (Give appends to the first free slot of the target).
  Checked in the emulator: writing those bytes makes the game's own Goods menu show the item gone, list compacted, E markers intact.
- Use only works for items whose description says "Restores N HP/PP": raises HP (record+0x16) / PP (+0x1A) up to the max and removes the item. Not verified on the device yet.
- Equipped items can't be given or dropped (unequip first). Do it from the field, not while the game's own Goods menu is open (it keeps its own list copy).
- Device test status: UI, dialog and the refusal path verified; the first real write needs the player to allow Settings > Packs can change games AND answer the app's prompt, which was never answered by the user.
- Gotchas: a box without onClick lets taps fall through to what is behind it (the dialog needs onClick); a stored consent answer lives in files/games/gba/<game>/consent.json.

## Open
- Key items tab (the key icon in Goods) not read; max PP is `max(current, base)` (Lucas shows 262 while the base field says 212, +50 source unknown), so it is wrong when PP is below max.
- HP/max HP: record +0x16 / +0x1E matched a wounded Lucas (263/287) on the Japanese save; battle (odometer rolling) not checked.
- Battle, map, Flint/Salsa/Wess portraits (initial letter shown), item icons, DP/EXP odometer look, memos/sleep not done. Only tested on this one Chapter 8 save (Empire Porky Building).
- Both A3UJ ROMs work (see Verification 2026-12-12): the English v1.3 and the Japanese original.
