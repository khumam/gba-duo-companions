-- Expanded 4bpp backgrounds from the field renderer's scrolling layers.
local bases = { AVSE = 0x02014A00, AVSP = 0x02014A10 }
local base = bases[game.code]
local io = 0x04000000
local layerSize = 0x2A80
local stride = 90

local function display(allowDialogue)
  local control = mem.u16(io)
  -- Gameplay uses BG0 and BG1, sometimes BG2. The dialogue text uses a separate BG3 screenblock.
  if (control & 0x0387) ~= 0x0300 then return nil end
  if (control & 0x0800) == 0 then return control end
  local dialogue = mem.u16(io + 0x0E)
  if not allowDialogue or (dialogue & 0xFFFC) ~= 0x0304 then return nil end
  return control, {
    map = 0x06001800, tiles = 0x06004000,
    scrollX = mem.u16(io + 0x1C), scrollY = mem.u16(io + 0x1E),
  }
end

local function origin(shadow, scroll)
  -- Hardware wraps the scroll at 256 px. Use the shadow coordinate to unwrap it.
  return shadow + ((scroll - shadow + 128) & 0xFF) - 128
end

local function readLayer(index)
  local address = base + index * layerSize
  local control = mem.u16(io + 8 + index * 2)
  if (control & 0xC080) ~= 0 then return nil end
  local screenBlock = 0x06000000 + ((control >> 8) & 0x1F) * 0x800
  if mem.u32(address + 0x2A68) ~= screenBlock then return nil end
  local width = mem.u16(address + 0x2A3C)
  local height = mem.u16(address + 0x2A3E)
  if width < 1 or width > stride or height < 1 or height * stride * 2 > 0x2A30 then return nil end
  local scrollX = origin(mem.s16(address + 0x2A40), mem.u16(io + 0x10 + index * 4))
  local scrollY = origin(mem.s16(address + 0x2A42), mem.u16(io + 0x12 + index * 4))
  return {
    grid = address + 12, stride = stride, gridW = width, gridH = height, tileSize = 8,
    tiles = 0x06000000 + ((control >> 2) & 3) * 0x4000,
    priority = (control & 3) * 4 + index, x = scrollX, y = scrollY,
  }
end

local function cameraBounds(layers)
  -- The game clamps its camera against the rectangle in the current room header.
  -- Its reference BG can differ from the bottom BG used as the Wide world's origin.
  local room = mem.u32(base + 0x7F8C)
  if room < 0x08000000 or room > 0x08FFFFF0 then return nil end
  local camera = layers[(mem.u8(room + 0x0B) >> 6) + 1]
  if not camera then return nil end
  local x, y = mem.u8(room + 0x0C), mem.u8(room + 0x0D)
  local w, h = mem.u8(room + 0x0E), mem.u8(room + 0x0F)
  if w == 0 or h == 0 or x + w > camera.gridW or y + h > camera.gridH then return nil end
  return { x = x * 8 - camera.dx, y = y * 8 - camera.dy, w = w * 8, h = h * 8 }
end

local function world(allowDialogue)
  if not base then return nil end
  local control, mask = display(allowDialogue)
  if not control then return nil end
  local layers, byBG = {}, {}
  local last = (control & 0x0400) ~= 0 and 2 or 1
  local blend = mem.u16(io + 0x50)
  local alpha = mem.u16(io + 0x52)
  local alphaEnabled = (blend & 0xC0) == 0x40
  for index = 0, last do
    local layer = readLayer(index)
    if not layer then return nil end
    if alphaEnabled then
      layer.blendTarget = (blend >> (index + 8)) & 1
      if (blend & (1 << index)) ~= 0 then
        layer.alphaA = math.min(alpha & 0x1F, 16)
        layer.alphaB = math.min((alpha >> 8) & 0x1F, 16)
      end
    end
    layers[#layers + 1] = layer
    byBG[index + 1] = layer
  end
  table.sort(layers, function(a, b) return a.priority > b.priority end)
  local bottom = layers[1]
  for _, layer in ipairs(layers) do
    layer.dx, layer.dy = layer.x - bottom.x, layer.y - bottom.y
  end
  return {
    x = bottom.x, y = bottom.y, palette = 0x05000000,
    layers = layers, seamMask = mask,
    bounds = cameraBounds(byBG) or { x = 0, y = 0, w = bottom.gridW * 8, h = bottom.gridH * 8 },
  }
end

return { world = world }
