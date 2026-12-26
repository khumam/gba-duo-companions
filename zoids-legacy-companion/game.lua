-- Zoids Legacy USA (AZ2E). The terrain writer at 0809D5F4 resolves the live
-- metatile grid to BG0's scrolling screenblock. The overworld uses
-- additional scrolling layers and has its own display mode.
local STORY_TASK = 0x03000b5c
local CAMERA = 0x03000054
local MAP_ID = 0x0202ecf4
local MAP_SIZE = 0x020324a4
local TERRAIN_GRID = 0x02032e88
local TERRAIN_METATILES = 0x02032e90

local function cameraPixel(address, scrollRegister)
  local fixed = mem.u32(address)
  if fixed >= 0x80000000 then fixed = fixed - 0x100000000 end
  local predicted = fixed // 256
  local offset = mem.u16(scrollRegister) & 0x1ff
  -- The live world origin is larger than the 9-bit scroll registers.
  return predicted + ((offset - predicted + 256) & 0x1ff) - 256
end

function wide()
  if mem.u32(STORY_TASK) ~= CAMERA or mem.u16(MAP_ID) == 0 or mem.u16(0x04000000) ~= 0x1b40 then return end
  local control = mem.u16(0x04000008)
  if (control & 0xdf80) ~= 0 then return end

  local width, height = mem.u16(MAP_SIZE), mem.u16(MAP_SIZE + 2)
  if width < 2 or height < 2 or width > 512 or height > 512 or (width | height) & 1 ~= 0 then return end

  local grid = mem.u32(TERRAIN_GRID)
  local metatiles = mem.u32(TERRAIN_METATILES)
  if grid ~= 0x02032e98 or metatiles ~= 0x02036e98 or width * height > 0x4000 then return end

  local x = cameraPixel(CAMERA, 0x04000010)
  local y = cameraPixel(CAMERA + 4, 0x04000012)
  if x < -240 or y < -160 or x >= width * 8 or y >= height * 8 then return end
  return {
    x = x, y = y, palette = 0x05000000,
    bounds = {x = 0, y = 0, w = width * 8, h = height * 8},
    layers = {{
      grid = grid, stride = width // 2, gridW = width // 2, gridH = height // 2,
      idMask = 0xffff, metatiles = metatiles,
      tiles = 0x06000000 + ((control >> 2) & 3) * 0x4000
    }}
  }
end
