-- Live multi-floor Dungeon Automap (Option B: All-Region BZME/BZMP/BZMJ).
-- By Sauce4117 (https://github.com/Sauce4117).
-- Uses static dungeon layout/chest metadata from dungeon_data.lua (extracted from
-- zeldaret/tmc) and reads gMapData 2bpp room pixel graphics directly from the
-- loaded ROM at runtime using region-accurate addresses from map.json.

local dungeon_data = pack.require("dungeon_data")

local M = {}

local ROM_CODE = 0x080000AC
local SUPPORTED = { BZME = true, BZMP = true, BZMJ = true }

-- Shared RAM addresses (identical across US/EU/JP)
local SAVE_FLAGS = 0x02002A40 + 0x25C
local ROOM_AREA = 0x03000BF4
local ROOM_ID = 0x03000BF5
local ROOM_ORIGIN_X = 0x03000BF6
local ROOM_ORIGIN_Y = 0x03000BF8
local PLAYER_X = 0x03001160 + 0x2E
local PLAYER_Y = 0x03001160 + 0x32
local PLAYER_STATUS = 0x030010A0 + 0x0C
local DUNGEON_AREA = PLAYER_STATUS + 0x0A
local DUNGEON_ROOM = PLAYER_STATUS + 0x0B
local DUNGEON_ENTRY_X = PLAYER_STATUS + 0x0C
local DUNGEON_ENTRY_Y = PLAYER_STATUS + 0x0E
local DUNGEON_MAP_X = PLAYER_STATUS + 0x10
local DUNGEON_MAP_Y = PLAYER_STATUS + 0x12

-- gLocalFlagBanks (refs/tmc/src/flags.c & include/flags.h)
local FLAG_BANKS = {
  [0] = 0x000, 0x000, 0x100, 0x200, 0x300, 0x400, 0x500,
  0x5C0, 0x680, 0x740, 0x800, 0x8C0, 0x9C0, 0xA80,
}

-- Area flag_bank for dungeon areas (refs/tmc/src/data/areaMetadata.c)
local AREA_FLAG_BANK = {
  [0x18] = 4, -- Wind Ruins mole cave (LOCAL_BANK_3)
  [0x48] = 6, [0x49] = 6, -- Deepwood Shrine (LOCAL_BANK_5)
  [0x50] = 7, [0x51] = 7, [0x57] = 7, -- Cave of Flames (LOCAL_BANK_6)
  [0x58] = 8, [0x59] = 8, [0x5A] = 8, [0x5F] = 8, -- Fortress of Winds (LOCAL_BANK_7)
  [0x60] = 9, [0x61] = 9, -- Temple of Droplets (LOCAL_BANK_8)
  [0x68] = 4, -- Royal Crypt (LOCAL_BANK_3)
  [0x70] = 10, [0x71] = 10, [0x77] = 10, -- Palace of Winds (LOCAL_BANK_9)
  [0x88] = 11, [0x89] = 11, [0x8A] = 11, [0x8B] = 11, [0x8C] = 11, [0x8D] = 11, -- Dark Hyrule Castle (LOCAL_BANK_10)
}

local regionCode
local function getRegion()
  if regionCode ~= nil then return regionCode or nil end
  local code = {}
  for i = 0, 3 do code[i + 1] = string.char(mem.u8(ROM_CODE + i)) end
  local s = table.concat(code)
  regionCode = SUPPORTED[s] and s or false
  return regionCode or nil
end

local function checkLocalFlag(bankOffset, flag)
  if flag == 0 then return false end
  local idx = bankOffset + flag
  local b = mem.u8(SAVE_FLAGS + (idx >> 3))
  return ((b >> (idx & 7)) & 1) ~= 0
end

-- 16-color BGR555 palette (32 bytes):
-- 0: transparent, 1: room outline, 2: map-only unvisited fill,
-- 3: visited fill, 7: doors/stairs/special, 8: current room fill.
local function bgr555(r, g, b)
  local v = (r & 31) | ((g & 31) << 5) | ((b & 31) << 10)
  return string.char(v & 0xFF, (v >> 8) & 0xFF)
end

local PALETTE_BYTES = table.concat({
  bgr555(0, 0, 0),    -- 0: transparent
  bgr555(3, 5, 8),    -- 1: dark outline
  bgr555(7, 10, 15),  -- 2: unvisited (map item)
  bgr555(9, 17, 24),  -- 3: visited room
  bgr555(0, 0, 0),    -- 4
  bgr555(0, 0, 0),    -- 5
  bgr555(0, 0, 0),    -- 6
  bgr555(27, 24, 15), -- 7: special (stairs/doors)
  bgr555(11, 23, 15), -- 8: current room
  bgr555(0, 0, 0),    -- 9
  bgr555(0, 0, 0),    -- 10
  bgr555(0, 0, 0),    -- 11
  bgr555(0, 0, 0),    -- 12
  bgr555(0, 0, 0),    -- 13
  bgr555(0, 0, 0),    -- 14
  bgr555(0, 0, 0),    -- 15
})

-- Cached floor geometry + ROM pixel bytes: floorCache[dungeonIdx][floorIdx]
local floorCache = {}
local dungeonBoundsCache = {}

local function loadFloorGeometry(dungeonIdx, floorIdx)
  local byDungeon = floorCache[dungeonIdx]
  if byDungeon and byDungeon[floorIdx] ~= nil then
    return byDungeon[floorIdx] or nil
  end
  floorCache[dungeonIdx] = floorCache[dungeonIdx] or {}

  local reg = getRegion()
  local dData = reg and dungeon_data.dungeons[dungeonIdx]
  local fData = dData and dData[floorIdx]
  if not fData then
    floorCache[dungeonIdx][floorIdx] = false
    return nil
  end

  local rooms = {}
  local minX, minY, maxX, maxY = 128, 128, 0, 0

  for _, r in ipairs(fData) do
    local bankOffset = 0
    if r.u3 == 1 then
      bankOffset = 0x300
    else
      local bankIdx = AREA_FLAG_BANK[r.a]
      bankOffset = bankIdx and (FLAG_BANKS[bankIdx] or 0) or 0
    end

    local chests = {}
    for _, c in ipairs(r.ch) do
      chests[#chests + 1] = { flag = c[1], x = c[2], y = c[3] }
    end

    -- Read 2bpp room pixel bytes from the loaded ROM at region-specific address
    local stride = (r.w + 3) >> 2
    local dataAddr = r.addr[reg]
    local rawBytes = {}
    for i = 0, stride * r.h - 1 do
      rawBytes[i + 1] = mem.u8(dataAddr + i)
    end

    local entry = {
      area = r.a,
      room = r.r,
      hidden = (r.u2 & 1) ~= 0,
      isBoss = (r.u2 & 2) ~= 0,
      bankOffset = bankOffset,
      visitFlag = r.vf,
      chests = chests,
      mapX = r.mx,
      mapY = r.my,
      w = r.w,
      h = r.h,
      stride = stride,
      rawBytes = rawBytes,
    }
    rooms[#rooms + 1] = entry

    if not entry.hidden then
      if r.mx < minX then minX = r.mx end
      if r.my < minY then minY = r.my end
      if r.mx + r.w > maxX then maxX = r.mx + r.w end
      if r.my + r.h > maxY then maxY = r.my + r.h end
    end
  end

  if #rooms == 0 or maxX <= minX or maxY <= minY then
    floorCache[dungeonIdx][floorIdx] = false
    return nil
  end

  -- Align bounding box to a square multiple of 8px tiles with a 4px margin
  local padMinX = math.max(0, minX - 4)
  local padMinY = math.max(0, minY - 4)
  local padMaxX = math.min(128, maxX + 4)
  local padMaxY = math.min(128, maxY + 4)

  local span = math.max(padMaxX - padMinX, padMaxY - padMinY)
  local size = math.min(128, math.max(16, ((span + 7) // 8) * 8))
  local cx = (minX + maxX) // 2
  local cy = (minY + maxY) // 2
  local x0 = math.max(0, math.min(128 - size, ((cx - size // 2) // 8) * 8))
  local y0 = math.max(0, math.min(128 - size, ((cy - size // 2) // 8) * 8))
  local imgW, imgH = size, size

  local geo = {
    rooms = rooms,
    x0 = x0,
    y0 = y0,
    imgW = imgW,
    imgH = imgH,
  }
  floorCache[dungeonIdx][floorIdx] = geo
  return geo
end

-- Compute a single shared 5:4 bounding box across all floors of a dungeon
-- so that switching floors (1F, B1, B2, ...) keeps rooms aligned in the same world space.
local function getDungeonBounds(dungeonIdx)
  if dungeonBoundsCache[dungeonIdx] ~= nil then
    return dungeonBoundsCache[dungeonIdx] or nil
  end
  local dData = dungeon_data.dungeons[dungeonIdx]
  if not dData then
    dungeonBoundsCache[dungeonIdx] = false
    return nil
  end

  local minX, minY, maxX, maxY = 128, 128, 0, 0
  local any = false
  for _, fData in pairs(dData) do
    for _, r in ipairs(fData) do
      if (r.u2 & 1) == 0 then
        any = true
        if r.mx < minX then minX = r.mx end
        if r.my < minY then minY = r.my end
        if r.mx + r.w > maxX then maxX = r.mx + r.w end
        if r.my + r.h > maxY then maxY = r.my + r.h end
      end
    end
  end

  if not any or maxX <= minX or maxY <= minY then
    dungeonBoundsCache[dungeonIdx] = false
    return nil
  end

  local padMinX = math.max(0, minX - 4)
  local padMinY = math.max(0, minY - 4)
  local padMaxX = math.min(128, maxX + 4)
  local padMaxY = math.min(128, maxY + 4)

  local spanW = padMaxX - padMinX
  local spanH = padMaxY - padMinY
  local hTiles = math.max(3, (math.max(spanH, math.ceil(spanW * 4 / 5)) + 7) // 8)
  local wTiles = math.max(4, (math.max(spanW, math.ceil(hTiles * 8 * 5 / 4)) + 7) // 8)
  local imgW = math.min(128, wTiles * 8)
  local imgH = math.min(128, hTiles * 8)

  local cx = (minX + maxX) // 2
  local cy = (minY + maxY) // 2
  local x0 = math.max(0, math.min(128 - imgW, ((cx - imgW // 2) // 8) * 8))
  local y0 = math.max(0, math.min(128 - imgH, ((cy - imgH // 2) // 8) * 8))

  local bounds = { x0 = x0, y0 = y0, imgW = imgW, imgH = imgH }
  dungeonBoundsCache[dungeonIdx] = bounds
  return bounds
end

-- Build 4bpp tile string for gfx.decode from a floor's geometry + live exploration state
local lastSig, lastTiles
local function renderFloorTiles(dungeonIdx, viewFloor, geo, curArea, curRoom, hasMap, visitedFlags)
  local parts = {}
  for i, r in ipairs(geo.rooms) do
    parts[i] = visitedFlags[i] and "1" or "0"
  end
  local sig = string.format("%d:%d:%d:%d:%d:%d:%d:%d:%d:%s",
    dungeonIdx, viewFloor, geo.x0, geo.y0, geo.imgW, geo.imgH, curArea, curRoom, hasMap and 1 or 0, table.concat(parts))
  if sig == lastSig and lastTiles then
    return lastTiles
  end

  local w, h = geo.imgW, geo.imgH
  local x0, y0 = geo.x0, geo.y0
  local buf = {}
  local total = w * h
  for i = 1, total do buf[i] = 0 end

  for i, r in ipairs(geo.rooms) do
    if not r.hidden then
      local feat = 0
      if r.area == curArea and r.room == curRoom then
        feat = 8
      elseif visitedFlags[i] then
        feat = 3
      elseif hasMap then
        feat = 2
      end

      if feat ~= 0 then
        local raw = r.rawBytes
        local stride = r.stride
        for ry = 0, r.h - 1 do
          local gy = r.mapY + ry - y0
          if gy >= 0 and gy < h then
            local rowOff = ry * stride
            local dstRow = gy * w
            for rx = 0, r.w - 1 do
              local gx = r.mapX + rx - x0
              if gx >= 0 and gx < w then
                local b = raw[rowOff + (rx >> 2) + 1] or 0
                local px = (b >> (2 * (~rx & 3))) & 3
                local col
                if px == 0 or px == 1 then
                  col = px
                elseif px == 2 then
                  col = feat
                else
                  col = 7
                end
                if col ~= 0 then
                  buf[dstRow + gx + 1] = col
                end
              end
            end
          end
        end
      end
    end
  end

  -- Pack flat pixel buffer into 4bpp 8x8 GBA tiles
  local tilesX = w >> 3
  local tilesY = h >> 3
  local out = {}
  local k = 1
  for ty = 0, tilesY - 1 do
    for tx = 0, tilesX - 1 do
      local bx, by = tx * 8, ty * 8
      for py = 0, 7 do
        local rowBase = (by + py) * w + bx
        for px = 0, 7, 2 do
          local lo = buf[rowBase + px + 1]
          local hi = buf[rowBase + px + 2]
          out[k] = string.char((hi << 4) | lo)
          k = k + 1
        end
      end
    end
  end

  lastSig = sig
  lastTiles = table.concat(out)
  return lastTiles
end

local function toPct(px, origin, span)
  if span <= 0 then return "50" end
  local f = math.max(0.03, math.min(0.97, (px - origin) / span))
  return string.format("%.2f", f * 100)
end

--- Returns automap state for the active dungeon and selected floor, or nil if unavailable.
function M.read(dungeonIdx, viewFloor, linkFloor, hasMap, hasCompass, cleared)
  local geo = loadFloorGeometry(dungeonIdx, viewFloor)
  if not geo then return nil end

  local curArea = mem.u8(ROOM_AREA)
  local curRoom = mem.u8(ROOM_ID)

  local visitedFlags = {}
  local chests = {}
  local boss = nil
  local entry = nil

  local dArea = mem.u8(DUNGEON_AREA)
  local dRoom = mem.u8(DUNGEON_ROOM)
  local curRoomGeo = nil

  local bounds = getDungeonBounds(dungeonIdx)
  local viewGeo = bounds and {
    rooms = geo.rooms,
    x0 = bounds.x0,
    y0 = bounds.y0,
    imgW = bounds.imgW,
    imgH = bounds.imgH,
  } or geo

  for i, r in ipairs(viewGeo.rooms) do
    visitedFlags[i] = r.visitFlag ~= 0 and checkLocalFlag(r.bankOffset, r.visitFlag)
    if r.area == curArea and r.room == curRoom then
      curRoomGeo = r
    end
    if hasCompass and not r.hidden then
      for _, c in ipairs(r.chests) do
        if not checkLocalFlag(r.bankOffset, c.flag) then
          chests[#chests + 1] = {
            x = toPct(c.x + 0.5, viewGeo.x0, viewGeo.imgW),
            y = toPct(c.y + 0.5, viewGeo.y0, viewGeo.imgH),
          }
        end
      end
      if r.isBoss and not cleared then
        boss = {
          x = toPct(r.mapX + r.w * 0.5, viewGeo.x0, viewGeo.imgW),
          y = toPct(r.mapY + r.h * 0.5, viewGeo.y0, viewGeo.imgH),
        }
      end
    end
    if r.area == dArea and r.room == dRoom then
      entry = {
        x = toPct(((mem.u16(DUNGEON_ENTRY_X) >> 4) & 0x7F) + 0.5, viewGeo.x0, viewGeo.imgW),
        y = toPct(((mem.u16(DUNGEON_ENTRY_Y) >> 4) & 0x7F) + 0.5, viewGeo.y0, viewGeo.imgH),
      }
    end
  end

  local tileBytes = renderFloorTiles(dungeonIdx, viewFloor, viewGeo, curArea, curRoom, hasMap, visitedFlags)
  local ok, imgKey = pcall(gfx.decode, {
    tiles = tileBytes,
    palette = PALETTE_BYTES,
    width = viewGeo.imgW,
    height = viewGeo.imgH,
  })
  if not ok or not imgKey then
    return nil
  end

  -- Link's position in shared dungeon space (bright on Link's floor, dimmed on other floors)
  local onLinkFloor = (viewFloor == linkFloor)
  local lx, ly
  if onLinkFloor and curRoomGeo then
    local px = mem.u16(PLAYER_X) - mem.u16(ROOM_ORIGIN_X)
    local py = mem.u16(PLAYER_Y) - mem.u16(ROOM_ORIGIN_Y)
    lx = curRoomGeo.mapX + px / 16
    ly = curRoomGeo.mapY + py / 16
  else
    lx = ((mem.u16(DUNGEON_MAP_X) >> 4) & 0x7F) + 0.5
    ly = ((mem.u16(DUNGEON_MAP_Y) >> 4) & 0x7F) + 0.5
  end
  local linkX = toPct(lx, viewGeo.x0, viewGeo.imgW)
  local linkY = toPct(ly, viewGeo.y0, viewGeo.imgH)

  return {
    image = imgKey,
    showLink = onLinkFloor,
    showLinkDim = not onLinkFloor,
    linkX = linkX,
    linkY = linkY,
    chests = chests,
    hasBoss = boss ~= nil,
    bossX = boss and boss.x or "50",
    bossY = boss and boss.y or "50",
    hasEntry = entry ~= nil,
    entryX = entry and entry.x or "50",
    entryY = entry and entry.y or "50",
  }
end

return M
