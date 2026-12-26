local field = pack.require("field")

if game.wideTileGrid then
  function wide() return field.world(true) end
end

local color = {
  saturation = 1.06, contrast = 1.04, tint = { 1.02, 1, 0.98 },
  vignette = 0.16, vignetteColor = { 0.59, 0.62, 0.69 },
  sunX = 0, shadow = 0.30, shadowLength = 5, shadowColor = { 0.66, 0.67, 0.76 },
  rim = 0.17, rimColor = { 1, 0.94, 0.8 }, crease = 0.2, bloom = 0.12,
}

function ambient()
  if field.world(true) then return color end
end
