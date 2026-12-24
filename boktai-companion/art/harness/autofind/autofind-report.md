# autofind report

proven: 0 · likely: 0 · ambiguous: 4 · not-found: 0

saved copy sits +0x800 from the variable the game plays on

ram map: the save has 2 copies in RAM (0x0203E85E, 0x0203EC07): ram map not used; pick one with save.ram: {offset, addr, length}

## lifeNow: ambiguous
- reason: same address as lifeMax: the values cannot tell them apart; give them different known values, a probe that changes only one, or a sav.offset for each
- note: 0x0203D8FA: written value was reverted: the game derives or mirrors it (reads are fine, writes will not stick)
  - candidate 0x0203D840 = 5000: known, mirrored, persist, read, stable
  - candidate 0x0203D8FA = 5000: known, mirrored, derived, read, write, stable
  - candidate 0x0203E040 = 5000: known, sentinel, persist, stable
  - candidate 0x0203E0FA = 5000: known, sentinel, persist, stable
- next step: add a probe that changes only this field (for example spend, heal or equip) or a second known value

## lifeMax: ambiguous
- reason: same address as lifeNow: the values cannot tell them apart; give them different known values, a probe that changes only one, or a sav.offset for each
- note: 0x0203D8FA: written value was reverted: the game derives or mirrors it (reads are fine, writes will not stick)
  - candidate 0x0203D840 = 5000: known, mirrored, persist, read, stable
  - candidate 0x0203D8FA = 5000: known, mirrored, derived, read, write, stable
  - candidate 0x0203E040 = 5000: known, sentinel, persist, stable
  - candidate 0x0203E0FA = 5000: known, sentinel, persist, stable
- next step: add a probe that changes only this field (for example spend, heal or equip) or a second known value

## lens: ambiguous
- reason: 12 candidates, none proven
  - candidate 0x0203D81B = 8: known-weak, mirrored, persist, read, stable
  - candidate 0x0203D843 = 8: known-weak, mirrored, persist, read, stable
  - candidate 0x0203D850 = 8: known-weak, mirrored, persist, stable
  - candidate 0x0203D88A = 8: known-weak, mirrored, persist, stable
  - candidate 0x0203D88C = 8: known-weak, mirrored, persist, stable
  - candidate 0x0203D8C4 = 8: known-weak, saved, persist, stable
  - candidate 0x0203E01B = 8: known-weak, sentinel, persist, stable
  - candidate 0x0203E043 = 8: known-weak, sentinel, persist, stable
  - candidate 0x0203E050 = 8: known-weak, saved, persist, stable
  - candidate 0x0203E08A = 8: known-weak, sentinel, persist, stable
  - candidate 0x0203E08C = 8: known-weak, sentinel, persist, stable
  - candidate 0x0203E0C4 = 8: known-weak, sentinel, persist, stable
- next step: add a probe that changes only this field (for example spend, heal or equip) or a second known value

## frame: ambiguous
- reason: 14 candidates, none proven
- note: live/mirror distance +0x800 (7 pairs reached the save): 7 pair(s) of 1 that far apart
- note: 0x0203D8F3: written value was reverted: the game derives or mirrors it (reads are fine, writes will not stick)
  - candidate 0x0203D802 = 1: known-weak, mirrored, persist, stable
  - candidate 0x0203D804 = 1: known-weak, mirrored, persist, read, stable
  - candidate 0x0203D806 = 1: known-weak, mirrored, persist, stable
  - candidate 0x0203D858 = 1: known-weak, mirrored, persist, stable
  - candidate 0x0203D88E = 1: known-weak, mirrored, persist, stable
  - candidate 0x0203D892 = 1: known-weak, mirrored, persist, read, stable
  - candidate 0x0203D8F3 = 1: known-weak, mirrored, derived, write, stable
  - candidate 0x0203E002 = 1: known-weak, sentinel, persist, stable
  - candidate 0x0203E004 = 1: known-weak, sentinel, persist, stable
  - candidate 0x0203E006 = 1: known-weak, sentinel, persist, stable
  - candidate 0x0203E058 = 1: known-weak, sentinel, persist, stable
  - candidate 0x0203E08E = 1: known-weak, sentinel, persist, stable
  - candidate 0x0203E092 = 1: known-weak, sentinel, persist, stable
  - candidate 0x0203E0F3 = 1: known-weak, sentinel, persist, stable
- next step: add a probe that changes only this field (for example spend, heal or equip) or a second known value
