# autofind report

proven: 12 · likely: 0 · ambiguous: 0 · not-found: 0

save in RAM: swap8, file offset 0x373 at 0x03000A5B (0xC25 bytes)

## archeHp: proven
- address: 0x03000BC0, type u16
- evidence: known, sentinel, persist, read, stable
- reason: identity + liveness + stable

## archeMaxHp: proven
- address: 0x03000BBE, type u16
- evidence: known, sentinel, persist, read, stable
- reason: identity + liveness + stable

## archeNext: proven
- address: 0x03000BB0, type u16
- evidence: known, sentinel, persist, read, stable
- reason: identity + liveness + stable

## clausHp: proven
- address: 0x03000C64, type u16
- evidence: known, sentinel, persist, read, stable
- reason: identity + liveness + stable

## clausMaxHp: proven
- address: 0x03000C62, type u16
- evidence: known, sentinel, persist, read, stable
- reason: identity + liveness + stable

## clausNext: proven
- address: 0x03000C54, type u16
- evidence: known, sentinel, persist, read, stable
- reason: identity + liveness + stable

## cressMaxHp: proven
- address: 0x03000A76, type u16
- evidence: known, sentinel, persist, read, stable
- reason: identity + liveness + stable

## mintMaxHp: proven
- address: 0x03000B1A, type u16
- evidence: known, sentinel, persist, read, stable
- reason: identity + liveness + stable

## mintTp: proven
- address: 0x03000B22, type u16
- evidence: known, sentinel, persist, read, stable
- reason: identity + liveness + stable

## mintMaxTp: proven
- address: 0x03000B20, type u16
- evidence: known, sentinel, persist, read, stable
- reason: identity + liveness + stable

## clausLv: proven
- address: 0x03000C4E, type u8
- evidence: known-weak, strided, strided-unique, persist, read, stable
- reason: identity + liveness + stable
- note: the Save steps did not change the save file: check save.menu, or the values written stop the game from saving
- note: too many candidates for the Save round trip (stopped after 10 Saves)
- note: records repeat every 0xA4 (5 field pairs): kept 1 of 62 candidates that have a partner one record away in another field

## archeLv: proven
- address: 0x03000BAA, type u8
- evidence: known-weak, sentinel, strided, strided-unique, persist, read, stable
- reason: identity + liveness + stable
- note: too many candidates for the Save round trip (stopped after 10 Saves)
- note: records repeat every 0xA4 (5 field pairs): kept 1 of 44 candidates that have a partner one record away in another field
