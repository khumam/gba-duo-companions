# autofind report

proven: 2 · likely: 0 · ambiguous: 2 · not-found: 0

save in RAM: xor:0x9F, file offset 0x100 at 0x02000000 (0x7C14 bytes)

## zenny: proven
- address: 0x0200299C (mirrors 0x020060CC), type u32
- evidence: known, sentinel, persist, read, stable
- reason: identity + liveness + stable

## hp: ambiguous
- reason: same address as hpMax: the values cannot tell them apart; give them different known values, a probe that changes only one, or a sav.offset for each
- note: no value written to a candidate reached the saved file: the game computes this value when it saves, or the candidates are not it
  - candidate 0x020052E8 = 1200: known, persist, read, stable
  - candidate 0x020052EA = 1200: known, persist, read, stable
  - candidate 0x020079A2 = 1200: known, persist, stable
- next step: add a probe that changes only this field (for example spend, heal or equip) or a second known value

## hpMax: ambiguous
- reason: same address as hp: the values cannot tell them apart; give them different known values, a probe that changes only one, or a sav.offset for each
- note: no value written to a candidate reached the saved file: the game computes this value when it saves, or the candidates are not it
  - candidate 0x020052E8 = 1200: known, persist, read, stable
  - candidate 0x020052EA = 1200: known, persist, read, stable
  - candidate 0x020079A2 = 1200: known, persist, stable
- next step: add a probe that changes only this field (for example spend, heal or equip) or a second known value

## bugfrags: proven
- address: 0x020029A0 (mirrors 0x020069D8), type u32
- evidence: known-weak, sentinel, persist, read, stable
- reason: identity + liveness + stable
- note: 0x030056CA: written value was reverted: the game derives or mirrors it (reads are fine, writes will not stick)
