-- Ambient look for Breath of Fire II (top-down field, flat blue menus). Gentle on purpose: the game's own palette stays.
-- One table for now (no RAM map yet, so it can't tell field from town or dungeon); later: warmer / shorter shadows indoors.
return {
  ambient = function()
    return {
      saturation = 1.08, contrast = 1.05, brightness = 1.0,
      vignette = 0.22, vignetteColor = { 0.85, 0.9, 1.0 },
      sunX = 0, sunSlope = 0.1,
      shadow = 0.45, shadowLength = 6, shadowColor = { 0.7, 0.75, 0.9 },
      rim = 0.15, rimColor = { 1.0, 0.92, 0.75 },
      crease = 0.2,
    }
  end,
}
