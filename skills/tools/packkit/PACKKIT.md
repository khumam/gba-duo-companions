# packkit — pack scaffolding, gamedata generation, and offline checks

Tools for creating companion packs with declared, repeatable memory access instead of ad-hoc
addresses in `main.lua`.

What this covers:

- `new` — scaffold a starter pack folder from a game code and version.
- `build` — compile `gamedata.json` into a Lua data module (`gamedata.lua`) and vendor `packlib.lua`.
- `check` — validate the spec, confirm generated files are fresh, verify a matching ROM header/build,
  and optionally verify values against a ROM and a RAM dump.
- `run.lua` (existing) — run a pack offline against a ROM + RAM dump, same API as the app.

Not covered: matching the game's UI (capture/clone flow), art, and full layout authoring. `new` only
creates a minimal neutral starter layout so the pack is runnable immediately.

## Requirements

- Python 3.9+ (standard library only).
- Lua 5.4+ for `run.lua` (5.5 works).
- `luac` (optional) — `check` uses it to syntax-check generated Lua if present.
- No files outside the target pack are written by the tool. The only shared template is
  `skills/tools/packkit/templates/packlib.lua`.

## Quick start

From the repo root:

```bash
python3 -I skills/tools/packkit/packkit.py new my-pack \
  --id my-pack --name "My Game" --game-code ABCD --version 1
```

The game code is the 4-character GBA license code in the ROM header (bytes `0xAC..0xAF`, e.g.
`AAMP`). Use lowercase variant ids (`us`, `eu`, `jp`, `rev1`).

Two generated files appear in the pack on `new`/`build`:

- `gamedata.lua` — compiled from `gamedata.json`
- `packlib.lua` — vendored runtime copied from `skills/tools/packkit/templates/packlib.lua`

Commit those with the pack (packs are self-contained on the device). Do not edit either by hand;
edit `gamedata.json` or the template, then rerun `build`. `check` fails if either is missing or stale.

## Everyday loop

1. Edit `my-pack/gamedata.json`.
2. Regenerate: `python3 -I skills/tools/packkit/packkit.py build my-pack`
3. Verify (with a ROM, and optionally a RAM dump captured in-game):
   ```bash
   python3 -I skills/tools/packkit/packkit.py check my-pack --rom gamedev/roms/game.gba --dump game.ramdump.bin
   ```
4. Run the pack offline:
   ```bash
   ( cd my-pack && lua ../skills/tools/packkit/run.lua ../game.gba ../game.ramdump.bin )
   ```
   Works from any directory as long as the working directory is the pack directory.
5. Read values in `main.lua` from `G` (see below), never with raw `mem.u16(...)` constants.

`check` is read-only. It prints every resolved value (ROM strings/pointers/records/bytes and RAM
fields) so you can copy verified values into `expect` (optional sanity asserts) and the pack notes.

## Pack layout created by `new`

```
manifest.json       formatVersion 5; adds match.variants (id, gameCode, version)
gamedata.json       declared RAM fields, ROM tables, charsets, builds
main.lua            starter probe()/update() using G
layout.json         one starter screen ({value}) — replace with the real UI later
style.css           starter styles only
preview-data.json   sample data for the preview kit
NOTES.md            checklist; record verified addresses and harness screenshots
art/ref/.gitkeep    screenshots of the original UI (reference only, never shipped)
```

After `build`: `gamedata.lua` and `packlib.lua` are added.

## gamedata.json contract (`specVersion: 1`)

```json
{
  "specVersion": 1,
  "charsets": {},
  "ram": {},
  "rom": {},
  "builds": [
    {
      "id": "us",
      "gameCode": ["ABCD"],
      "version": [1],
      "crc32": ["0x1234ABCD"],
      "probe": [{ "addr": "0x08000000", "text": "MYGAME" }],
      "ram": {},
      "rom": {}
    }
  ]
}
```

- Top-level `ram`/`rom`/`charsets` are shared; a build's own `ram`/`rom` merge over them.
- A build matches a ROM when every listed condition matches: `gameCode` (string or list),
  `version` (int or list; header version byte), `crc32` (hex string or list). Omit a key to accept
  any value. `run.lua`/the app select by `game.variant` (manifest `match.variants[].id`) first,
  then by these fields.
- Unknown keys are errors. `note` and `verified` are accepted on builds/fields/tables as metadata.
- `probe` is checked at runtime by `G:probe()` (`{addr, text}` ASCII string or `{addr, bytes}`
  hex bytes; all entries must match or the pack reports unsupported).

### RAM fields (`ram`)

Exactly one of `addr` or `base`:

- `addr` — absolute GBA address (e.g. `"0x02000100"`).
- `base` + `offset` — name of another scalar RAM field treated as a pointer at runtime;
  resolved address = value of that field + `offset`. Base fields must be scalars (not arrays),
  and cycles are rejected.
- `type` — `u8`, `s8`, `u16`, `s16`, `u32`, `s32` (little-endian).
- `count` (default 1) — >1 returns a 1-based array; `stride` (default = type width) is the byte
  distance between entries.
- `expect` — optional value(s) verified by `check --dump` (int for scalar, int list for arrays).

```json
{
  "ram": {
    "hp": { "addr": "0x02000100", "type": "u16", "expect": 35 },
    "savePtr": { "addr": "0x02000200", "type": "u32" },
    "gold": { "base": "savePtr", "offset": "0x10", "type": "u16" },
    "bag": { "addr": "0x02000400", "type": "u16", "count": 30, "stride": 2 }
  }
}
```

At runtime: `G:ram("hp")`, `G:ram("gold")`, `G:read("hp")` (same), `G:array("bag")`,
`G:at("bag", 3)`, `G:addr("gold")`, and `G:u8(name)`/`G:u16(name)`/`G:u32(name)` etc. for reading
the field's own address with an explicit width.

### ROM tables (`rom`)

ROM addresses must be in the GBA ROM window `0x08000000`–`0x09FFFFFF`. GB/GBC builds use
`0x000000`–`0x1000000` (see `run.lua` for dump formats). `codec` defaults to `ascii`;
`max` limits string length (default 64).

- `string` — `{ "kind": "string", "addr": "0x08010000", "codec": "ascii", "max": 64, "expect": "..." }`
- `ptrs` — pointer table of strings:
  `{ "kind": "ptrs", "table": "0x08010100", "count": 2, "ptrSize": 4, "ptrStride": 4, "ptrBase": 0, "targetOffset": 0, "codec": "ascii", "expect": ["...", "..."] }`
  - `ptrSize` 4 (default) or 2; `ptrStride` defaults to `ptrSize`.
  - pointer 0 reads as 0 (null); target address = raw pointer + `ptrBase` + `targetOffset`.
    For ROM-relative pointers use `ptrBase: "0x08000000"`.
- `records` — fixed-size struct array:
  `{ "kind": "records", "addr": "0x08010400", "count": 2, "size": 4, "fields": { "id": {"offset": 0, "type": "u8"}, "score": {"offset": 2, "type": "u16"} } }`
  Field offsets are relative to each record; `offset + width <= size`. Value getters:
  `G:record("records", i)` / `G:records("records")`.
- `table` — flat integer array:
  `{ "kind": "table", "addr": "0x08010300", "type": "u16", "count": 3, "stride": 2, "expect": [1, 2, 3] }`
  (unsigned/signed ints only; for a struct use `records`).
- `bytes` — raw signature/bytes:
  `{ "kind": "bytes", "addr": "0x08010500", "len": 6, "expect": "53574f5244" }`
  `expect` is hex (spaces allowed). Runtime returns a Lua string (`G:bytes("sig")`).

### Charsets (`charsets`)

Built-in codec names: `ascii` (0x20–0x7E, terminated by `0x00`). Custom charsets:

```json
{
  "charsets": {
    "game": {
      "base": "ascii",
      "map": { "1": "é" },
      "term": [255]
    }
  }
}
```

- `base` — `"ascii"` or `"none"` (default `"none"`).
- `map` — byte (decimal string key) → replacement text.
- `term` — terminator byte(s), default `[0]`.
- Charset names must be valid Lua identifiers (`[A-Za-z_][A-Za-z0-9_]*`); `ascii` is reserved.

## Runtime API (`packlib.lua`)

`main.lua` receives the app globals `game` (`code`, `version`, `title`, `variant`, `crc32`) and
`pack`; the generated data is loaded through `pack.require("gamedata")`. Always call methods with
colons:

```lua
local data = pack.require("gamedata")
local G = data:forGame(game)       -- bound build, or nil when this ROM is unsupported

function probe()
  if not G then return false, data:unsupported(game) end
  return G:probe()                 -- checks build.probe entries against the live ROM
end
```

`Build` methods:

- `G:ram(name)` — declared RAM field value (alias `G:read(name)`), scalar or 1-based array.
- `G:array(name)` — always a 1-based array; `G:at(name, i)` — one array element.
- `G:addr(name)` — resolved address (handles `base`+`offset` pointers).
- `G:ptr(name, i)` — raw pointer table entry (0 stays 0).
- `G:ptrs(name)` — all raw pointer table entries.
- `G:string(name)` — decoded ROM string; `G:text(name, i)` — decoded pointer-table entry (or full
  list when `i` is omitted); `G:texts(name)` — full decoded pointer table.
- `G:table(name)` — ROM integer array; `G:bytes(name)` — raw ROM bytes as a Lua string.
- `G:record(name, i)` / `G:records(name)` — ROM records.
- `G:bytes(name)` — raw ROM bytes as a Lua string.
- `G:id` / `G.spec` — matched build id and raw build spec.

`packlib.lua` is sandbox-safe: no `io`, `os`, or `require`; only `mem`, `string`, `table`, `math`,
and the standard Lua base functions the app exposes. Keep data modules generated — do not
hand-write `pack.require` calls in `main.lua`.

## CLI reference

```
python3 -I skills/tools/packkit/packkit.py new PATH --id ID [--name NAME] [--author AUTHOR]
        --game-code CODE [--variant us] [--version N]
python3 -I skills/tools/packkit/packkit.py build PACK
python3 -I skills/tools/packkit/packkit.py check PACK [--rom ROM] [--dump DUMP] [--variant ID]
```

- `new` refuses to write into an existing non-empty directory. The manifest gets one variant
  (`--variant`, default `us`) with `gameCode` and `version` as given; `manifest.json` uses
  `formatVersion: 5`. It also runs `build` so the pack is immediately runnable/checkable.
- `build` writes `gamedata.lua` and copies `packlib.lua` from the template (only rewrites when
  contents change). Exits non-zero on schema errors.
- `check`:
  - Loads `gamedata.json`; schema errors stop immediately.
  - Checks `manifest.json` `match.variants` against spec build ids (missing variant/build ids are
    errors/warnings).
  - Fails when `gamedata.lua` differs from what `build` would write, or `packlib.lua` differs from
    the template.
  - Runs `luac -p` on both generated files when `luac` is on `PATH`.
  - With `--rom`: detects GBA vs GB/GBC, prints header code/version/crc32, picks the matching spec
    build (`--variant` forces one), then validates the ROM tables and prints resolved values.
    `expect` mismatches fail.
  - With `--dump` (requires `--rom`): verifies RAM fields against the dump. The dump format is
    GBA only: 32 KiB IWRAM (`0x03000000`–`0x03007FFF`) followed by 256 KiB EWRAM
    (`0x02000000`–`0x0203FFFF`), total `0x48000` bytes. Other layouts/GB dumps are rejected.
  - Exits 1 when any error was found; prints `ok` otherwise.

### Runtime runner (`run.lua`)

`run.lua` already exists and can execute a pack offline; it serves `mem.*` from the ROM, a RAM dump
(same GBA layout as above for `--dump` checks; GB/GBC use the format from `tools/gbc-harness.c`),
and optional `--vram` files. See the comment header of `skills/tools/packkit/run.lua` for the full
option list (`--page`, `--ui`, `--variant`, `--preview`, `--states`, `--act`, `--writes`, `--ticks`).
If a pack has no valid build for the ROM (`data:forGame` returns nil), `probe()` returns
`false, data:unsupported(game)` and the app shows that message instead of running `update`.

## Verification workflow tips

- Capture a RAM dump while the save/state is loaded in an emulator or on hardware. Verify the
  fields with `expect`; remove temporary guesses and document proven addresses in `NOTES.md`.
- Keep `expect` in `gamedata.json` for stable sanity anchors (HP, gold, pointers). `check` fails
  loudly if a different ROM variant changes layout.
- For multiple revisions/regions, give each its own build with `gameCode`/`version`/`crc32` and
  its own `ram`/`rom` maps; `manifest.json` `match.variants` must list the same ids.
- ROM pointers on GBA are usually absolute `0x08xxxxxx`; if a table stores offsets, set
  `ptrBase: "0x08000000"`. Use `targetOffset` for struct-of-pointers layouts.
- Never hardcode addresses in `main.lua`: add a field to `gamedata.json`, rebuild, and call
  `G:ram(...)`/`G:text(...)` so `check` keeps covering it.
- `new` is intentionally UI-neutral; use the existing capture/clone workflow and harness scripts
  in `skills/tools/packkit/` (e.g. `overview.sh`, `gfxmock.py`) for matching the game's screens.
