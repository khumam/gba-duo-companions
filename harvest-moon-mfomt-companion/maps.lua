local S = pack.require("save")
local M = {}
local TOWN_AREAS = 0x08106028
local WORLD_VTABLE = 0x080EE404
local PLAYER_VTABLE = 0x080EEB98
local unpackArchive = pack.require("farm_unpack")
local townPicture
local worldCache

function M.load()
  local tiles = unpackArchive(0x086FB584, 0x2298, 0x8000)
  townPicture = {
    width = 240, height = 104, stride = 30,
    palette = string.rep("\0", 32) .. mem.read(0x086FD81C, 6 * 32),
    layers = {
      { tiles = tiles, map = 0x086FAF6C, opaque = true },
      { tiles = tiles, map = 0x086FB278 },
    },
  }
end

function M.image()
  local ok, picture = pcall(gfx.tilemap, townPicture)
  return ok and picture or nil
end

local areas = {
  [0] = "Mother's Hill", "Mineral Beach", "Farm", "Forest", "Behind the Church", "North Mineral Town",
  "Rose Square", "South Mineral Town", "Mother's Hill Summit", "Horse Stable",
  "Poultry Farm", "Poultry Farm", "Church", "Zack's House", "Ellen's House", "Supermarket", "Supermarket",
  "Chicken Coop", "Mountain Cottage", "Mineral Clinic", "Mineral Clinic", "Inn", "Inn", "Inn",
  "Library", "Library", "Basil's House", "Basil's House", "Harvest Sprites' Hut", "Farmhouse", "Mayor's House",
  "Aja Winery", "Aja Winery", "Aja Winery Cellar", "Aja Winery Cellar", "Beach House", "Kai's Restaurant",
  "Barn", "Blacksmith", "Town Cottage", "Gotz's House", "Yodel Ranch", "Yodel Ranch", "Lake Mine",
  "Mother's Hill Summit", "Mother's Hill Summit", "Mother's Hill Summit", "Tutorial Field", "Tutorial Field",
  "Tutorial Coop", "Tutorial Barn", "Spring Mine",
}

local function ewram(address)
  return address >= 0x02000000 and address <= 0x0203FFB0 and address % 4 == 0
end

local function worldMatches(world, base)
  if mem.u32(world - 12) ~= 1 or mem.u32(world) ~= WORLD_VTABLE then return false end
  local actor = mem.u32(world + 8)
  return ewram(actor) and mem.u32(actor) == world and mem.u32(actor + 0x14) == PLAYER_VTABLE
      and mem.u32(actor + 0x38) == base + S.farmer
end

local function activeWorld(base)
  if worldCache and worldMatches(worldCache, base) then return worldCache end
  worldCache = nil
  for address, size, used in S.blocks() do
    if used == 1 and size >= 0x10CC and size < 0x10EC and worldMatches(address + 16, base) then
      worldCache = address + 16
      return worldCache
    end
  end
end

local function location(world, id, model, modelOffset)
  if world then
    local actor = mem.u32(world + 8 + id * 4)
    if ewram(actor) and mem.u32(actor) == world and mem.u32(actor + modelOffset) == model then
      return mem.u16(actor + 4), mem.s16(actor + 0x0A), mem.s16(actor + 0x0E)
    end
  end
  return S.location(model + (id == 0 and 0x24 or 0))
end

local function townPosition(map, x, y)
  if map >= 0x34 and map <= 0x133 then return 40, 63 end
  if map >= 0x134 and map <= 0x233 then return 10, 79 end
  if map >= 0x34 then return end
  local entry = TOWN_AREAS + map * 8
  local areaX, areaY = mem.u8(entry), mem.u8(entry + 1)
  local bounds = mem.u32(entry + 4)
  -- The native table stores optional rectangular overrides ending in an empty rectangle.
  if bounds >= 0x08000000 and bounds < 0x09000000 then
    for i = 0, 63 do
      local record = bounds + i * 12
      local left, top, right, bottom = string.unpack("<I2I2I2I2", mem.read(record, 8))
      if left >= right or top >= bottom then break end
      if x >= left and x < right and y >= top and y < bottom then
        return mem.u8(record + 8), mem.u8(record + 9)
      end
    end
  end
  if areaX ~= 0 or areaY ~= 0 then return areaX, areaY end
end

local function markers(r, key, map, x, y)
  local tx, ty = townPosition(map, x, y)
  if tx then
    r[key .. "X"], r[key .. "Y"] = tx * 100 / 240, ty * 100 / 104
    r[key .. "OnTown"] = true
  end
  if map == 2 then
    r[key .. "FarmX"] = math.max(0, math.min(512, x // 2)) * 100 / 512
    r[key .. "FarmY"] = math.max(0, math.min(352, y // 2)) * 100 / 352
    r[key .. "OnFarm"] = true
  end
end

function M.update(base, r)
  local world = activeWorld(base)
  local map, x, y = location(world, 0, base + S.farmer, 0x38)
  markers(r, "player", map, x, y)
  r.where = areas[map] or (map >= 0x34 and map <= 0x133 and "Spring Mine"
      or (map >= 0x134 and map <= 0x233 and "Lake Mine" or "Location unavailable"))

  local dog = base + S.dog
  r.dogName = S.name(dog + 8, 13) or "Dog"
  markers(r, "dog", location(world, 43, dog, 0x34))
  local horse = S.horse(base)
  if horse then
    r.hasHorse = true
    r.horseName = S.name(horse + 8, 13) or "Horse"
    markers(r, "horse", location(world, 44, horse, 0x34))
  end
end

return M
