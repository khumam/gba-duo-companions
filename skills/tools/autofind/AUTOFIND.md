# autofind: one command for the address search

`autofind` finds RAM addresses (IWRAM and EWRAM, u8 / u16 / u32) of values a pack needs, and says how sure it is.
It replaces the manual loop of `ramsearch.py`, screenshots and guessing. Run it before searching by hand; whatever it
proves does not need to be searched again.

```sh
cd gbaduo-companions
python3 -I skills/tools/autofind/autofind.py init <pack>              # writes <pack>/scenarios.yaml to edit
python3 -I skills/tools/autofind/autofind.py run <pack>               # search; report -> <pack>/art/harness/autofind/
python3 -I skills/tools/autofind/autofind.py report <pack>            # print the last report again
python3 -I skills/tools/autofind/autofind.py export <pack>            # proven fields -> gamedata.fragment / gamedata.json
python3 -I skills/tools/autofind/autofind.py sav inspect|find|diff|patch|markers|swap8 ...   # save-file helpers
```

Needs the current `gba-harness` (`skills/tools/harness/build.sh /tmp/h/gba-harness`); an old binary fails with a
rebuild message. Python 3.9+, stdlib only. The ROM and `.sav` you point at are never modified: every run works on copies.

## How it proves an address (RAM only, no screenshots)

1. **Boot** the game from a save copy by `boot.steps` until the `ready` gate holds.
2. **Noise**: the same state is sampled twice; addresses that change by themselves are dropped.
3. **Values**: every address holding `known` (at the field's width, stride 1, so odd u16 works) is a candidate.
4. **Rounds** (probes): after an action, only addresses that changed the expected way stay.
5. **Save sentinels**: unique in-range values are patched into the save (copies, two boots with different values). An
   address that shows the sentinel in RAM is *identity*: the game loaded that save field into that address.
6. **Liveness**: the harness traces loads and stores. An address the game reads in `read_in` (or that takes a write
   and keeps it) is live.

| Verdict | Means | You do |
|---|---|---|
| `proven` | identity + liveness + stable + exactly one address (live mirrors with the same value merge) | use it, record in NOTES.md |
| `likely` | identity + stable, liveness could not be measured | write it once to confirm |
| `ambiguous` | several candidates, a flood of matches, or two fields on one address | read the reason and the next step in the report |
| `not-found` | no candidate | check range, state, save accepted (checksum) |

`persist` (a written value stays) and `derived` (the game puts the old value back) are shown but never count as
liveness: a save-buffer copy persists too. When both exist the persisting copy is the address; the derived one is the
mirror you read from.

**Mirrors are not always optional.** A `proven` address with mirrors means the game holds the value in several places.
Some games cross-check them: in Battle Network 5 writing only the zenny address shows `0z`, both copies shows the new
value. Write every address in `mirrors` too, and check on screen once.

**Read-once menus.** Many menus read their numbers only while they open. autofind therefore replays a `read_in`
state's `steps` from its parent with the read trace on; keep the opening key presses in `steps` (not only in `hold`).

## Writing `scenarios.yaml`

See `scenarios.example.yaml`. Things that decide the result:

- **`known`** is the value on screen. Pick a rare one: 1 or 0 floods (thousands of matches, weak identity). Spend or
  gain something first if the game starts on a common number.
- **Two fields with the same value** (life now = life max) cannot be told apart by value. Give them different `known`
  values (damage one), a probe, or a `sav.offset` each. autofind marks both `ambiguous` rather than giving both one
  address. This is the main lesson from the first real run (Boktai).
- **`read_in`**: the state where the game really reads the value (a menu that prints it). Without it only writes
  prove liveness. Keys held while checking (SELECT-menus) go in the state's `hold`.
- **`save.transform`**: how the file differs from what the harness loads (DBZ LoG1 `.sav` is `swap8`).
  **`save.view`**: how values are laid out inside the file; EEPROM saves keep 8-byte blocks reversed, so the search and
  patch work in that view and convert back (`sav inspect` flags it with `swap_guess`). Boktai uses `view: swap8`.
- **`save.view` layers**: `none`, `swap8`, `swap16`, `xor:0xNN`, joined with `+` (`xor:0x9F+swap8`). `sav inspect FILE`
  prints a suggested view (a dominant non-zero fill byte means XOR with that byte). Checksums and sentinels are applied
  in the view, so choose the layer the game's own check runs on.
- **`save.checksum`**: if the game rejects edited saves (`save-rejected` note) add a recipe: `sum16`, `sum32`, `crc32`
  (`range: [lo, hi]`, `at`) or `bytesum` (sum of every byte of the range, its own field left out, + `add`, u16 or
  u32 via `size`; the Battle Network style). Without one, the sentinel stage is skipped and the report says so.
  Do not guess one: run `sav checksum-find <pack>` (below).
- **`type: auto`** picks the widest width that has surviving candidates and says so once in the report.
- **Probes** need an action that changes only that field. Check by hand that it really does; a probe that changes
  nothing removes every candidate.

## Two ways to use the save without a checksum (any game)

**The save's copy in RAM (`save.ram`, automatic).** Most games copy the save into EWRAM/IWRAM at boot. After the
boot the finder matches 16-byte windows of the save (in `save.view`) against the RAM dump; one consistent shift maps
every save offset to a RAM address. `autofind run` does this by itself and the report prints `save in RAM: ... file
offset 0x100 at 0x02000000`. Uses: a known value that matches thousands of addresses is looked up in the save and
only its RAM copies are kept (`save copy` note); the round trip below checks the expected offset. If the save has
several copies the report lists them: choose one with `save.ram: {offset, addr, length}`. If RAM holds the save in
another layout the note tells you which `save.view` to set. `save.ram: none` turns it off.

**The game saves for you (`save.menu`).** Give the button steps that make the game itself save (open the menu, Save,
Yes, ...). The finder writes a different value into every candidate address, runs those steps, reads the `.sav` the
game wrote, and looks for the values. A value that shows up in the file proves the address is saved state; when the
file offset it lands on held the known value in your original save, that is identity proof (`sentinel`), and no
checksum has to be known because the game computes it. Candidates that never reach the file stay (some games save
from a mirror and play on another copy, as Boktai does, 0x800 apart); the report shows which ones carry `sentinel`.
When nothing reaches the file there is a note (Battle Network 5 derives HP when it saves). Notes:

- give fields a `range` that contains the known value; the game clamps (HP above max HP is not saved);
- a save that draws a new xor key every time is read with its own key automatically;
- if the steps leave the save file unchanged the report says `the Save steps did not change the save file`;
- 40 addresses per Save, 10 Saves per run, fields with the fewest candidates first. Writing many random values can stop
  the game from saving (Tales of Phantasia: the menu breaks): a Save that changes nothing is retried with each half
  of its addresses. A save takes 7 to 13 s, so a flooded run lasts minutes.
- the ROM and `.sav` you gave are never touched.

**Live/mirror distance (learned, no setting).** Some games play on one variable and save from a copy a fixed
distance away (Boktai: the save copy is 0x800 above). After the first round trip, if at least three pairs
(unsaved copy, copy that reached the file) share one distance, the finder keeps that distance and uses it twice: a
field that has saved copies drops the unsaved ones with no saved partner, and the live partners get the weak
identity token `mirrored`; a field whose known value matched thousands of addresses is cut down to the pairs
that sit that far apart, and those go through a second Save. The report prints `saved copy sits +0x800 from the
variable the game plays on`. Boktai `frame` (value 1): 5340 addresses to 12.

**Record stride (learned, no setting).** Party members, item slots and enemy tables repeat one struct at a fixed
distance. When at least three pairs of proven fields (one address each, no mirrors) sit the same distance apart and no
other distance ties it, that distance is the stride. Fields still ambiguous (the levels of two characters, all of them
26 and 24 and found in dozens of places) keep only the candidates with a partner exactly one stride away in another
open field; a lone survivor gets the strong token `strided-unique`, so the verdict can prove it. Only adjacent records
count (a partner three records away is another character). The report prints `records repeat every 0xA4`. Give open
fields of the same kind for two neighbouring records (Arche and Claus level) so they can support each other.
Tales of Phantasia: both level fields went from 44 and 62 candidates to the right address (12 of 12 proven).

```yaml
save:
  menu: {from: boot, steps: "st w60 d w10 d w10 d w10 d w10 d w10 d w10 d w10 a w60 a w60 a w120 a w300"}
```

Battle Network 5: zenny and bugfrags (and their mirrors) proven this way in 8 seconds, with a save whose checksum is
still unknown.

## Finding a save checksum for any game

```sh
python3 -I skills/tools/autofind/autofind.py sav checksum-find <pack>     # needs scenarios.yaml (rom, save, boot, view)
```

The game is the oracle: a save counts as accepted when the RAM after the boot steps looks like the unmodified save's
boot, not like a boot without a save. It flips one bit every size/64 bytes (rejected = covered by the check), bisects
each edge to the byte, proposes recipes for the covered ranges (`bytesum`, `sum16`, `sum32`, `crc32`, the field at
either end of the range or inside it) and proves each one: edit a covered byte, fix the checksum with the recipe, the
game must accept it. A proven recipe is printed ready to paste under `save:`. About 90-130 boots, 1-3 minutes.
Exit 2 and the covered ranges when no family matches.

**More saves make it stronger.** `--sample SAVE` (repeat it) adds other *valid* saves of the same game, for example
files the game wrote after you used its own Save menu at different moments. Every candidate has to fit all of them, so
coincidences drop out, and the finder also hunts for a `bytesum` with any constant and a field anywhere in the file
(one save cannot tell a big constant from luck; two can for a u32, three for a u16). When the scenario view is an
`xor:` layer each sample is read with its own key (guessed from its fill byte). Samples must be the same size.
A saved copy of a game's own save is the best sample: take it from the harness work dir after an in-game save.

```sh
python3 -I skills/tools/autofind/autofind.py sav checksum-find <pack> --sample a.sav --sample b.sav
```

What it cannot do yet:

- several independent blocks each with their own checksum (Boktai: three ranges, none proven);
- a key that changes with every save (Battle Network 5 writes a new XOR key each time it saves; the file you have
  decodes with one fixed key only while it is untouched, so a static `xor:0xNN` view is right for that file only);
- checksums that are not one range sum or CRC-32 (other CRC polynomials, rotating sums).

## Limits (do not read "proven" as more than it says)

- Only IWRAM and EWRAM. VRAM, SRAM and ROM tables are out of scope.
- DMA and CpuSet HLE writes/reads do not pass the harness hooks, so a value moved only by DMA shows no liveness.
- Scaled, packed or compressed values (stored as value*8, bit fields, delta) are not found by plain `known`.
- A dead save-buffer copy can hold the same value; sentinels and liveness separate them, a value search alone cannot.
- It does not read the screen. If a value never appears in RAM as shown, fall back to `tools/README.md` section 2.

## After a run

Record in the pack's `NOTES.md` only what the report proved (address, width, verdict, date). `export` writes
`gamedata.fragment.json` (and `gamedata.json` when absent) from `proven` fields; `likely` needs `--status likely`.
`scenarios.yaml` stays in the pack root and is left out of the release zip.
