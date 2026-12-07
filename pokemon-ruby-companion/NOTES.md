
## ROM icons (2026-12-07)
- Badges: raw (uncompressed) 128x16 4bpp tiles at 0x3B5AB8, palette bank at 0x3B5F2C (grey 1-4, colour pairs 5-14, outline 15); found by tracing the Trainer Card's VRAM in the mGBA harness. Cut by `pokemon-mockups/rom-icons.py` into assets/ui/badge1..8.png.
- Item icons: none in the game. Checked in the harness (Ruby save): bag list, item menu, party, summary, PC Item Storage (withdraw) show text only, no 24x24 item sprite in OAM, and no Emerald-style icon table in the ROM. So the packs keep their fetched item sprites. Not checked: Poke Mart. Not device-tested.

## Background (2026-12-07)
All pages share the base `.page` stripe background; the per-page overrides for map, party, detail and battle were removed from style.css.
