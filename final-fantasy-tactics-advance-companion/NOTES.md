# Notes

## Europe (AFXP) support (2026-11-30, not device-tested, RAM not checked live)
- "Final Fantasy Tactics Advance (Europe) (En,Fr,De,Es,It)" (boots into a language menu).
- ROM tables found byte-for-byte: jobs 0x086E5464, items 0x086E0BE0, abilities 0x086DF5B4 (+0x1C3A50), skill sets
  0x086E6DBC, laws 0x086E8AA8 (+0x1BFB78). English name tables found through their strings: names 0x08724C34 (685/700
  entries identical to USA, the rest European spellings), second names 0x08720D40 (758/767).
- RAM assumed unchanged: the one address the game's code names directly (day's laws 0x02003C34) maps to itself; the
  harness could not get past either ROM's title screen with key presses (the original work used a save state), so the
  roster block was not compared live. Check on the device with a European copy before relying on it.
- Ready check (2026-11-30): the game fills the roster with its starting clan at boot (title screen showed Marche,
  Montblanc...). update() now also needs the save block magic "FFTEX000" at 0x02000000 (both regions) or a clan name
  at 0x0200001A; both zero on the title (harness, USA with save + Europe fresh boot / new game).
- Prologue (2026-11-30, EU harness new game): before the clan exists, a battle's units are shown. FOES (0x02002FDC) holds
  EVERY unit of a battle, not only foes, ended by an empty record; byte +0x11 of a record is the side (0x80 the other
  team, 0x00 the player's, 0x10 the referee "Mr. Leslaie"). The snowball fight has 9 records (the old scan stopped at 8).
  The battle page now lists allies first with an ALLY / FOE tag; clan pages show "No clan yet" (`prologue` flag).
  Clan members are NOT copied into that table: they fight from their roster record, with bit 0x80 set at roster
  +0x10 while deployed (Marche 0x81 in the first Ivalice battle, 0x01 on the world map; read on the Thor through a
  log() debug copy). Guests are copied in (Montblanc, side byte 0x20). Rule used: roster bit 0x80 -> ally; in the
  table, side bit 0x80 -> foe, no race -> referee (Judge, Mr. Leslaie), else ally. Not yet seen in a normal battle.
- Text: full stop is 0xE4 in the job/item font and 0xE5 in the name font ("Mr.", "D.J."); apostrophe 0xF4 in the
  item font ("Kain's Lance").
- Ready check (2026-11-30, Thor EU new game): the save block (0x02000000) stays empty until the first in-game save,
  and the clan name is not at 0x0200001A then. 0x02001F6C (u16) is a story counter: 0 title, 1 prologue, 2 when the
  clan forms, 111 in the USA late save. Clan pages show when the magic is there or the counter is >= 2. Clan funds
  (0x02001F64) are no use: 5000 already at boot.
