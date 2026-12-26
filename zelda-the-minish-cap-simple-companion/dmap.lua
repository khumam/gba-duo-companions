-- The dungeon map of the pause menu: one floor as the game draws it, 128 x 128 map pixels. Each room's
-- picture (2 bits a pixel) is read from the player's ROM; which rooms show depends on the map item and
-- on where Link has been. Based on the full pack's dungeon_map.lua
-- (Sauce4117, https://github.com/Sauce4117).

local data = pack.require("dungeon_data")
local screen = pack.require("screen")

local M = {}

local SAVE_FLAGS = 0x02002A40 + 0x25C
local ROOM_AREA, ROOM_ID = 0x03000BF4, 0x03000BF5
local ROOM_ORIGIN_X, ROOM_ORIGIN_Y = 0x03000BF6, 0x03000BF8
local PLAYER_X, PLAYER_Y = 0x03001160 + 0x2E, 0x03001160 + 0x32
local DUNGEON_MAP_X, DUNGEON_MAP_Y = 0x030010AC + 0x10, 0x030010AC + 0x12

local AT_X, AT_Y = 80, 16 -- where the 128 x 128 map sits on the game's screen

-- gLocalFlagBanks, and the bank of each dungeon area (tmc: flags.c, areaMetadata.c)
local AREA_BANK = {
  [0x18] = 0x300, [0x48] = 0x500, [0x49] = 0x500, [0x50] = 0x5C0, [0x51] = 0x5C0, [0x57] = 0x5C0,
  [0x58] = 0x680, [0x59] = 0x680, [0x5A] = 0x680, [0x5F] = 0x680, [0x60] = 0x740, [0x61] = 0x740,
  [0x68] = 0x300, [0x70] = 0x800, [0x71] = 0x800, [0x77] = 0x800,
  [0x88] = 0x8C0, [0x89] = 0x8C0, [0x8A] = 0x8C0, [0x8B] = 0x8C0, [0x8C] = 0x8C0, [0x8D] = 0x8C0,
}

local function isSet(room, n)
  if n == 0 then return false end
  local bit = (room.u3 == 1 and 0x300 or AREA_BANK[room.a] or 0) + n
  return (mem.u8(SAVE_FLAGS + (bit >> 3)) >> (bit & 7)) & 1 == 1
end

local pictures = {} -- room picture bytes, by ROM address
local lastSig, lastTiles
-- The pause menu reads area 0, yet the game's map still lights Link's room, so keep the last one seen
-- in a dungeon. For the colour only: paused, the position comes from the game's own map values.
local seenArea, seenRoom

-- colour[i] is the fill of room i (0: not shown). Pixel values of a room picture: 0 nothing,
-- 1 the grey around it, 2 its floor, 3 a door or stairs.
local function paint(rooms, colour)
  local buf = {}
  for i = 1, 128 * 128 do buf[i] = 0 end
  for i, room in ipairs(rooms) do
    local fill = colour[i]
    if fill ~= 0 then
      local at = room.addr[game.code]
      local stride = (room.w + 3) >> 2
      local raw = pictures[at]
      if not raw then
        raw = mem.read(at, stride * room.h)
        pictures[at] = raw
      end
      local value = { [0] = 0, 1, fill, 7 }
      for y = 0, room.h - 1 do
        local gy = room.my + y
        if gy < 128 then
          for x = 0, room.w - 1 do
            local gx = room.mx + x
            local v = value[(raw:byte(y * stride + (x >> 2) + 1) >> (2 * (3 - (x & 3)))) & 3]
            if v ~= 0 and gx < 128 then buf[gy * 128 + gx + 1] = v end
          end
        end
      end
    end
  end
  local out, k = {}, 0
  for ty = 0, 15 do
    for tx = 0, 15 do
      for py = 0, 7 do
        local row = (ty * 8 + py) * 128 + tx * 8
        k = k + 1
        out[k] = string.char(buf[row + 1] | buf[row + 2] << 4, buf[row + 3] | buf[row + 4] << 4,
          buf[row + 5] | buf[row + 6] << 4, buf[row + 7] | buf[row + 8] << 4)
      end
    end
  end
  return table.concat(out)
end

-- floor: the row on screen, 0 = the top floor. linkFloor: Link's. Returns what the layout places;
-- left / top are in art pixels for px() to turn into CSS.
function M.read(dungeon, floor, linkFloor, hasMap, hasCompass)
  local rooms = data.dungeons[dungeon] and data.dungeons[dungeon][floor]
  if not rooms then return nil end

  local area, id = mem.u8(ROOM_AREA), mem.u8(ROOM_ID)
  if AREA_BANK[area] then seenArea, seenRoom = area, id end
  local colour, chests, here = {}, {}, nil
  for i, room in ipairs(rooms) do
    local current = room.a == seenArea and room.r == seenRoom
    if room.a == area and room.r == id then here = room end
    local fill = 0
    if room.u2 & 1 == 0 then
      if current then fill = 8 elseif isSet(room, room.vf) then fill = 3 elseif hasMap then fill = 2 end
      if hasCompass then
        for _, c in ipairs(room.ch) do
          if not isSet(room, c[1]) then chests[#chests + 1] = { x = AT_X + c[2] - 4, y = AT_Y + c[3] - 4 } end
        end
      end
    end
    colour[i] = fill
  end

  local sig = dungeon .. ":" .. floor .. ":" .. table.concat(colour, ",")
  if sig ~= lastSig then lastSig, lastTiles = sig, paint(rooms, colour) end

  local out = {
    image = "", chests = chests, showLink = floor == linkFloor,
  }
  local palette = screen.mapPalette()
  if palette then
    local ok, key = pcall(gfx.decode, { tiles = lastTiles, palette = palette, width = 128, height = 128 })
    if ok then out.image = key end
  end

  if out.showLink then
    local x, y
    if here then
      x = here.mx + (mem.u16(PLAYER_X) - mem.u16(ROOM_ORIGIN_X)) // 16
      y = here.my + (mem.u16(PLAYER_Y) - mem.u16(ROOM_ORIGIN_Y)) // 16
    else
      x, y = (mem.u16(DUNGEON_MAP_X) >> 4) & 0x7F, (mem.u16(DUNGEON_MAP_Y) >> 4) & 0x7F
    end
    out.linkX, out.linkY = AT_X + math.max(0, math.min(127, x)) - 4, AT_Y + math.max(0, math.min(127, y)) - 4
  end
  return out
end

return M
