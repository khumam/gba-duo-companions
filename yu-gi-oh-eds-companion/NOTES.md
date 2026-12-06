# The Eternal Duelist Soul Companion

Supported ROM: USA (AY5E, CRC32 DFD07A36). Requires GBADuo 1.0.5 for layered card artwork. Taps browse the pack and read card details. The pack requests no memory-write permissions.

## Memory and ROM map

| Source | Values |
| --- | --- |
| EWRAM `02011C20 + 8 + id × 4` | Packed counts per printing. The low 10 bits hold Trunk copies. The next three two-bit fields are Main, Side and Fusion. |
| EWRAM `02013CF4` | Packed duel results. The low 11 bits hold wins, the next 11 hold losses, and the remaining 10 hold draws. The Record screen sets the opponent order. Later opponents appear after a duel has been recorded. |
| EWRAM `020192E4` and `0201A048` | Player and opponent Life Points, hand size, and draw pile count in that order. The 16-bit Life Points field is followed by two one-byte counts. |
| EWRAM `02019968 + slot × 4` | Player hand entries with a card ID in the low 11 bits. The opponent's hidden cards are left on the game screen. |
| I/O `04000000` and `0400000A` | The duel field uses mode 0, 1D OBJ mapping and BG1 configuration `8106`. The post-duel dialogue can retain BG1, so both registers are checked. |
| ROM `0822C720`, `082461A0`, `08621DE0` | Card name, rules text and packed card metadata indexed by card ID. |
| ROM `082A6500` and `08608360` | Tiled 6-bit artwork and per-card BGR555 palettes. Four 4bpp layers reproduce the colors in the current renderer. |
| ROM `08198468`, `087E7964` | Duelist names and portrait strips. Palette sizes vary per portrait. |

## Verification

The harness used the supplied USA save through a scratch copy and separately booted without a save and selected a starter deck. Deck Edit showed 40 Main, 15 Side and 3 Fusion cards. Moving one 7 Colored Fish to Main in the game gave 3 in Trunk and 1 in Main, with 41 total in Main. A played duel changed the player's LP from 8000 to 7100, and the deck count from 35 to 34 to 33 as cards were drawn. All 24 available records matched the five in-game Duel Score pages. The artwork decoder reproduced 4,723,200 pixels across 820 ROM slots. The portrait offsets were checked against the five Record tilemaps and their palettes.

`art/deck.steps` and `art/duel.steps` replay the relevant screens with the reference save through `skill/tools/harness/play.py`. Run `python3 art/layout.py` from the pack to regenerate `layout.json`. The Android companion renderer was used for the previews at the Thor's display size. Physical device testing is pending.

Battle opens automatically on entry and its tab stays available during the duel. It returns to the last Deck or Record tab after four consecutive ticks outside the arena. Navigation away from Battle during a duel is respected.


### Live startup

The companion uses live inventory and duel values. It keeps the last
coherent inventory during brief empty reads and drops it if the game
stays uninitialized. Deck, Record and scope controls accept touch
input, and card artwork is decoded from the running ROM.


### Battle and render work

The Battle slot remains in the navigation row. Automatic entry retries
until the renderer reports the Battle page. The pack preserves the duel
during arena overlays and returns to the player's old tab when the game
returns to its menus. Battle reads the hand only for the Battle page.
The card list reuses search results while inventory, filter and query
are unchanged. The selected artwork and eight recently composed
tilemap descriptors are cached. The pack has no memory-write permission
or memory-write calls.

The Deck filters span the content area. Deck and Battle use a 3:2
list-to-detail split. Card detail scrolls as a single pane, and the
empty hand keeps the same layout. Editing a search resets pagination.
Record requests game portraits again on entry in case browsing cards
has filled the native image cache.

The screen keeps its last coherent snapshot if an update fails.
Card text and stats are available before optional artwork decoding.
The pack reads the ROM name bank once at load and packs eight pixels
per artwork scanline. The game's full-screen Card View keeps the
current Deck or Battle context instead of counting as a duel exit.

## Calendar

The campaign day counter at `0x02013D70` starts at January 1, 2001. The Calendar tab highlights the live game date and allows browsing and selecting dates. The schedule follows the USA calendar's event rules and campaign result gates at `0x02013D7E–0x02013D80`. Event names come from the ROM table at `0x081980D4`.

The reference save opens on November 3, 2001. Checked November 4 (National Championship), November 6 (Weekly Yu-Gi-Oh!), and November 10 (Weekend Duel) against the in-game calendar. See `art/calendar-reference.png`.

## Pane weights (ui-principle 7c, 2026-12-06)

Deck (list 3 : card 2) and the Life Points pair (YOU 3 : OPPONENT 2) were already unequal. The Battle hand | card pair
was also 3 : 2, so its seam lined up under the LP seam; it is now 2 : 3 (`.duel-detail` rules at the end of style.css).
Rendered with the real engine from a harness dump (deck and duel); the duel dump had an empty hand, so the card
detail state was not seen. The four Trunk/Main/Side/Fusion filter tiles stay equal (repeated filter components).
