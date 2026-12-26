-- Dragon Ball Z: Buu's Fury companion (US, BG3E).
-- Live from the first frame: every value is read from the game's IWRAM party block (the EWRAM copy is only filled by
-- a save/load, so it is empty in a new game). The pages open as soon as the party block holds a started game.

local data = pack.require("gamedata")
local G = data:forGame(game)

-- Roster in the game's own order. levelX = where "LVL n" starts after the name (game pixels).
local ROSTER = {
  { name = "GOKU",    lower = "goku",    levelX = 58 },
  { name = "GOHAN",   lower = "gohan",   levelX = 68 },
  { name = "GOTEN",   lower = "goten",   levelX = 66 },
  { name = "TRUNKS",  lower = "trunks",  levelX = 74 },
  { name = "VEGETA",  lower = "vegeta",  levelX = 75 },
  { name = "GOTENKS", lower = "gotenks", levelX = 83 },
}
local TAB_W = { 29, 35, 35, 41, 40, 46 } -- tab widths incl. border, as the game draws them
local TAB_GAP, TAB_LIMIT = 4, 168

local function clamp(v, a, b) if v < a then return a end if v > b then return b end return v end

-- Equipment ids: id = base + position in EQUIP[slot] (checked in the game for all four slots).
local GEAR_BASE = { 17, 56, 89, 123 }

local xpTable
local function levelOf(xp)
  if not xpTable then xpTable = G:table("xpTable") end
  local idx = 1
  for i = 1, #xpTable do
    if xp >= xpTable[i] then idx = i else break end
  end
  local lvl = 50 + (idx - 1)
  local nxt = xpTable[idx + 1]
  if lvl >= 200 or not nxt then return 200, 0 end
  return lvl, nxt - xp
end

-- Returns nil until the game has a started party in RAM (title / file select hold defaults and zero clocks).
local function readState()
  if not G then return nil end
  local ok, st = pcall(function()
    local hp, hpMax = G:array("charHp"), G:array("charHpMax")
    if hpMax[1] <= 0 or hpMax[1] > 99999 or hp[1] > hpMax[1] then return nil end
    local cb, cr = G:ram("clockBase"), G:ram("clockRun")
    if cb == 0 and cr == 0 then return nil end
    local ep, epMax = G:array("charEp"), G:array("charEpMax")
    local xp, pts = G:array("charXp"), G:array("charPts")
    local sk1, sk2, sk3 = G:array("skLv1"), G:array("skLv2"), G:array("skLv3")
    local str, pow = G:array("charStr"), G:array("charPow")
    local end_, spd = G:array("charEnd"), G:array("charSpd")
    local tStr, tPow = G:array("totStr"), G:array("totPow")
    local tEnd, tSpd = G:array("totEnd"), G:array("totSpd")
    local gb, gh = G:array("gearBody"), G:array("gearHands")
    local gf, ga = G:array("gearFeet"), G:array("gearAcc")
    local joined = G:array("charJoined")
    local list, chars = { 1 }, {}
    for j = 1, 5 do if joined[j] == 3 then list[#list + 1] = j + 1 end end
    for i = 1, 6 do
      local r = ROSTER[i]
      local lvl, nxt = levelOf(xp[i])
      chars[i] = {
        name = r.name, lower = r.lower, levelX = r.levelX, level = lvl, nextXp = nxt,
        hp = hp[i], hpMax = hpMax[i], ep = ep[i], epMax = epMax[i], xp = xp[i], pts = pts[i],
        str = str[i], pow = pow[i], end_ = end_[i], spd = spd[i],
        tot = {
          tStr[i] > 0 and tStr[i] or str[i], tPow[i] > 0 and tPow[i] or pow[i],
          tEnd[i] > 0 and tEnd[i] or end_[i], tSpd[i] > 0 and tSpd[i] or spd[i],
        },
        gear = { gb[i], gh[i], gf[i], ga[i] },
        skLv = { sk1[i] + 1, sk2[i] + 1, sk3[i] + 1 }, -- levels of grid slots 1..3
      }
    end
    local frames = cb + cr
    if frames < 0 then frames = 0 end
    local minutes = math.floor(frames / 3600)
    return {
      chars = chars, list = list, zennie = G:ram("zennie"),
      clock = string.format("%d:%02d", math.floor(minutes / 60), minutes % 60),
    }
  end)
  if ok then return st end
  return nil
end

local function liveSupplyCount(i)
  local ok, v = pcall(function() return G:at("supplies", i) end)
  if ok and v then return v end
  return nil
end

local function liveStoryCount(i)
  local ok, v = pcall(function() return G:at("storyItems", i) end)
  if ok and v then return v end
  return nil
end

-- Equipment -----------------------------------------------------------------
local SLOT_NAMES = { "Body", "Hands", "Feet", "Accessories" }
local ICON_DIM = {
  ["bar_fill.png"] = { 110, 5 },
  ["bar_track.png"] = { 110, 5 },
  ["btn_a.png"] = { 11, 11 },
  ["btn_b.png"] = { 11, 11 },
  ["btn_down.png"] = { 11, 11 },
  ["cursor.png"] = { 8, 9 },
  ["cursor_arrow.png"] = { 15, 9 },
  ["equip_100_ton_armbands.png"] = { 16, 16 },
  ["equip_100_ton_boots.png"] = { 16, 16 },
  ["equip_alligator_loafers.png"] = { 16, 16 },
  ["equip_bandana.png"] = { 16, 16 },
  ["equip_black_belt.png"] = { 16, 16 },
  ["equip_charge_gloves.png"] = { 16, 16 },
  ["equip_clean_armor.png"] = { 16, 16 },
  ["equip_clean_belt.png"] = { 16, 16 },
  ["equip_clean_boots.png"] = { 16, 16 },
  ["equip_clean_gauntlets.png"] = { 16, 16 },
  ["equip_clean_gi.png"] = { 16, 16 },
  ["equip_clean_gloves.png"] = { 16, 16 },
  ["equip_clean_tabi.png"] = { 16, 16 },
  ["equip_crisis_ring.png"] = { 16, 16 },
  ["equip_crystal_gauntlets.png"] = { 16, 16 },
  ["equip_crystal_o_yoroi.png"] = { 16, 16 },
  ["equip_demon_mask.png"] = { 16, 16 },
  ["equip_doom_amulet.png"] = { 16, 16 },
  ["equip_eldritch_cameo.png"] = { 16, 16 },
  ["equip_emerald_amulet.png"] = { 16, 16 },
  ["equip_enhanced_energy_gloves.png"] = { 16, 16 },
  ["equip_enhanced_hyper_boots.png"] = { 16, 16 },
  ["equip_enhanced_space_armor.png"] = { 16, 16 },
  ["equip_evil_talisman.png"] = { 16, 16 },
  ["equip_flippers.png"] = { 16, 16 },
  ["equip_four_leaf_clover.png"] = { 16, 16 },
  ["equip_gokuu_hat.png"] = { 16, 16 },
  ["equip_green_belt.png"] = { 16, 16 },
  ["equip_halloween_costume.png"] = { 16, 16 },
  ["equip_iron_armor.png"] = { 16, 16 },
  ["equip_iron_kabuto.png"] = { 16, 16 },
  ["equip_jade_keiko.png"] = { 16, 16 },
  ["equip_list.png"] = { 240, 160 },
  ["equip_magician_s_gloves.png"] = { 16, 16 },
  ["equip_main.png"] = { 240, 160 },
  ["equip_monocle.png"] = { 16, 16 },
  ["equip_mystic_aegis.png"] = { 16, 16 },
  ["equip_ox_king_s_hat.png"] = { 16, 16 },
  ["equip_pilaf_s_gloves.png"] = { 16, 16 },
  ["equip_polka_dot_kazoo.png"] = { 16, 16 },
  ["equip_power_gauntlets.png"] = { 16, 16 },
  ["equip_quartz_amulet.png"] = { 16, 16 },
  ["equip_rabbit_s_foot.png"] = { 16, 16 },
  ["equip_reflective_gloves.png"] = { 16, 16 },
  ["equip_rhinestone_leisure_suit.png"] = { 16, 16 },
  ["equip_rhinestone_sunglasses.png"] = { 16, 16 },
  ["equip_ruby_amulet.png"] = { 16, 16 },
  ["equip_saiyan_gloves.png"] = { 16, 16 },
  ["equip_sapphire_amulet.png"] = { 16, 16 },
  ["equip_scuba_gloves.png"] = { 16, 16 },
  ["equip_shock_boots.png"] = { 16, 16 },
  ["equip_skull_ring.png"] = { 16, 16 },
  ["equip_sneakers.png"] = { 16, 16 },
  ["equip_snorkel.png"] = { 16, 16 },
  ["equip_soccer_cleats.png"] = { 16, 16 },
  ["equip_spiked_breastplate.png"] = { 16, 16 },
  ["equip_spirit_geta.png"] = { 16, 16 },
  ["equip_stylish_haori.png"] = { 16, 16 },
  ["equip_super_boots.png"] = { 16, 16 },
  ["equip_super_gloves.png"] = { 16, 16 },
  ["equip_talisman_of_light.png"] = { 16, 16 },
  ["equip_wet_suit.png"] = { 16, 16 },
  ["inventory_story.png"] = { 240, 160 },
  ["inventory_supplies.png"] = { 240, 160 },
  ["item_capsule.png"] = { 16, 16 },
  ["item_cherry_sodas.png"] = { 16, 16 },
  ["item_chicken_leg.png"] = { 16, 16 },
  ["item_cookies.png"] = { 16, 16 },
  ["item_curry_plates.png"] = { 16, 16 },
  ["item_dinosaur_milk.png"] = { 16, 16 },
  ["item_dinosaur_tails.png"] = { 16, 16 },
  ["item_elixirs.png"] = { 16, 16 },
  ["item_grandpas_key.png"] = { 16, 16 },
  ["item_hamburger.png"] = { 16, 16 },
  ["item_headdress_of_totenhotep.png"] = { 16, 16 },
  ["item_hercule_ades.png"] = { 16, 16 },
  ["item_hercule_exhibit.png"] = { 16, 16 },
  ["item_holy_waters.png"] = { 16, 16 },
  ["item_key.png"] = { 16, 16 },
  ["item_large_fish.png"] = { 16, 16 },
  ["item_lazarus_crystal.png"] = { 16, 16 },
  ["item_milk.png"] = { 16, 16 },
  ["item_miso_soup.png"] = { 16, 16 },
  ["item_ninja_key.png"] = { 16, 16 },
  ["item_old_shoes.png"] = { 16, 16 },
  ["item_onigiri.png"] = { 16, 16 },
  ["item_red_snapper.png"] = { 16, 16 },
  ["item_rice_ball.png"] = { 16, 16 },
  ["item_root_beers.png"] = { 16, 16 },
  ["item_senzu_beans.png"] = { 16, 16 },
  ["item_small_fish.png"] = { 16, 16 },
  ["item_sodas.png"] = { 16, 16 },
  ["item_steaks.png"] = { 16, 16 },
  ["item_super_elixirs.png"] = { 16, 16 },
  ["item_switch.png"] = { 16, 16 },
  ["item_tea.png"] = { 16, 16 },
  ["item_three_course_meals.png"] = { 16, 16 },
  ["item_turkeys.png"] = { 16, 16 },
  ["item_vanilla_sodas.png"] = { 16, 16 },
  ["item_z_fighter_exhibit.png"] = { 16, 16 },
  ["journal_completed.png"] = { 240, 160 },
  ["journal_goals.png"] = { 240, 160 },
  ["map_local.png"] = { 240, 160 },
  ["map_world.png"] = { 240, 160 },
  ["options_bg.png"] = { 240, 160 },
  ["popup_a.png"] = { 11, 11 },
  ["popup_b.png"] = { 11, 11 },
  ["popup_big.png"] = { 240, 160 },
  ["popup_small.png"] = { 240, 160 },
  ["skill_big_bang.png"] = { 22, 13 },
  ["skill_big_bang_kamehameha.png"] = { 22, 13 },
  ["skill_burning_attack.png"] = { 22, 13 },
  ["skill_dragon_fist.png"] = { 22, 13 },
  ["skill_electric_kamehameha.png"] = { 22, 13 },
  ["skill_energy_blast.png"] = { 22, 13 },
  ["skill_energy_punch.png"] = { 22, 13 },
  ["skill_energy_sword.png"] = { 22, 13 },
  ["skill_final_flash.png"] = { 22, 13 },
  ["skill_flame_kamehameha.png"] = { 22, 13 },
  ["skill_instant_transmission.png"] = { 22, 13 },
  ["skill_kamehameha.png"] = { 22, 13 },
  ["skill_masenko.png"] = { 22, 13 },
  ["skill_masenkoha.png"] = { 22, 13 },
  ["skill_super_ghost_attack.png"] = { 22, 13 },
  ["skill_super_kamikaze_ghost_attack.png"] = { 22, 13 },
  ["skill_super_saiyan.png"] = { 22, 13 },
  ["skill_super_saiyan_3.png"] = { 22, 13 },
  ["skill_ultra_volleyball_attack.png"] = { 22, 13 },
  ["skills_gohan.png"] = { 240, 160 },
  ["skills_goku.png"] = { 240, 160 },
  ["skills_goten.png"] = { 240, 160 },
  ["skills_trunks.png"] = { 240, 160 },
  ["skills_vegeta.png"] = { 240, 160 },
  ["slot_acc.png"] = { 16, 16 },
  ["slot_body.png"] = { 16, 16 },
  ["slot_feet.png"] = { 16, 16 },
  ["slot_hands.png"] = { 16, 16 },
  ["star.png"] = { 19, 16 },
  ["stripe.png"] = { 1, 2 },
}
local SLOT_ICONS = { "slot_body.png", "slot_hands.png", "slot_feet.png", "slot_acc.png" }

local function iconDims(path)
  local f = tostring(path or ""):match("([^/]+)$")
  local d = f and ICON_DIM[f]
  return d and d[1] or 0, d and d[2] or 0
end
local function setIconDims(out, key, path)
  local w, h = iconDims(path)
  out[key .. "W"] = tostring(w)
  out[key .. "H"] = tostring(h)
end
local EQUIP = {
  {
    { name = "Clean Gi", icon = "equip_clean_gi.png", stats = { 200, 210, 213, 50 }, req = 90,
      desc = "A gi so clean it shines!" },
    { name = "Mystic Aegis", icon = "equip_mystic_aegis.png", stats = { 200, 200, 216, 50 }, req = 96,
      desc = "A mystical chestplate that reduces the cost of the energy block." },
    { name = "Halloween Costume", icon = "equip_halloween_costume.png", stats = { 200, 200, 212, 50 }, req = 85,
      desc = "It's a scary Halloween costume." },
    { name = "Spiked Breastplate", icon = "equip_spiked_breastplate.png", stats = { 200, 200, 216, 50 }, req = 95,
      desc = "This breastplate is covered with sharp spikes." },
    { name = "Iron Armor", icon = "equip_iron_armor.png", stats = { 200, 200, 215, 40 }, req = 92,
      desc = "A chestplate made of iron." },
    { name = "Jade Keiko", icon = "equip_jade_keiko.png", stats = { 210, 200, 200, 50 }, req = 88,
      desc = "A traditional samurai scale armor made of jade that reduces damage done while blocking." },
    { name = "Crystal O-Yoroi", icon = "equip_crystal_o_yoroi.png", stats = { 200, 200, 238, 50 }, req = 155,
      desc = "The crystals in this armor make your energy attacks stronger." },
    { name = "Rhinestone Leisure Suit", icon = "equip_rhinestone_leisure_suit.png", stats = { 200, 207, 220, 50 }, req = 124,
      desc = "This a really tacky looking suit." },
    { name = "Enhanced Space Armor", icon = "equip_enhanced_space_armor.png", stats = { 216, 200, 230, 40 }, req = 140,
      desc = "This high tech armor emits an electronic aura." },
    { name = "Stylish Haori", icon = "equip_stylish_haori.png", stats = { 200, 200, 205, 50 }, req = 121,
      desc = "Wearing this stylish jacket gives you a lot of charisma." },
    { name = "Wet Suit", icon = "equip_wet_suit.png", stats = { 200, 200, 225, 50 }, req = 142,
      desc = "This suit helps you catch better fish." },
    { name = "Clean Armor", icon = "equip_clean_armor.png", stats = { 200, 216, 225, 50 }, req = 125,
      desc = "An armor so clean it shines!" },
    { name = "Enhanced Space Armor", icon = "equip_enhanced_space_armor.png", stats = { 216, 200, 230, 40 }, req = 140,
      desc = "This high tech armor emits an electronic aura." },
  },
  {
    { name = "Pilaf's Gloves", icon = "equip_pilaf_s_gloves.png", stats = { 208, 200, 206, 55 }, req = 87,
      desc = "Legend has it wearing these gloves will make you rich!" },
    { name = "Reflective Gloves", icon = "equip_reflective_gloves.png", stats = { 203, 200, 206, 50 }, req = 67,
      desc = "A pair of gloves made of a reflective material resistant to energy attacks." },
    { name = "Charge Gloves", icon = "equip_charge_gloves.png", stats = { 213, 200, 205, 50 }, req = 108,
      desc = "You can detect power flowing through these high tech gloves." },
    { name = "Super Gloves", icon = "equip_super_gloves.png", stats = { 213, 200, 200, 50 }, req = 115,
      desc = "These gloves have magic that make Super Saiyan last longer." },
    { name = "Crystal Gauntlets", icon = "equip_crystal_gauntlets.png", stats = { 223, 200, 212, 50 }, req = 156,
      desc = "The crystals in these gauntlets make your energy attacks stronger." },
    { name = "Enhanced Energy Gloves", icon = "equip_enhanced_energy_gloves.png", stats = { 220, 200, 220, 50 }, req = 140,
      desc = "These are powerful high tech gloves." },
    { name = "Scuba Gloves", icon = "equip_scuba_gloves.png", stats = { 215, 200, 200, 50 }, req = 140,
      desc = "These gloves helps you catch better fish." },
    { name = "Clean Gloves", icon = "equip_clean_gloves.png", stats = { 205, 200, 207, 50 }, req = 72,
      desc = "Gloves so clean they shine!" },
    { name = "Magician's Gloves", icon = "equip_magician_s_gloves.png", stats = { 207, 200, 205, 50 }, req = 107,
      desc = "These magic gloves reduce the cost of an energy block." },
    { name = "Saiyan Gloves", icon = "equip_saiyan_gloves.png", stats = { 220, 200, 200, 50 }, req = 152,
      desc = "Gloves like the Saiyans once wore." },
    { name = "Power Gauntlets", icon = "equip_power_gauntlets.png", stats = { 215, 220, 202, 50 }, req = 133,
      desc = "These gauntlets are glowing with energy." },
    { name = "Clean Gauntlets", icon = "equip_clean_gauntlets.png", stats = { 214, 200, 215, 50 }, req = 116,
      desc = "Gauntlets so clean they shine!" },
    { name = "100 Ton Armbands", icon = "equip_100_ton_armbands.png", stats = { 200, 200, 200, 30 }, req = 130,
      desc = "Weighted armbands slow you down, but give you more experience as a reward." },
  },
  {
    { name = "Sneakers", icon = "equip_sneakers.png", stats = { 200, 200, 205, 75 }, req = 84,
      desc = "These are sneakers... For sneaking!" },
    { name = "Spirit Geta", icon = "equip_spirit_geta.png", stats = { 205, 215, 190, 65 }, req = 102,
      desc = "There is a mysterious supernatural aura around these sandals." },
    { name = "Enhanced Hyper Boots", icon = "equip_enhanced_hyper_boots.png", stats = { 218, 200, 218, 75 }, req = 142,
      desc = "These are powerful high tech boots." },
    { name = "Clean Boots", icon = "equip_clean_boots.png", stats = { 200, 220, 220, 75 }, req = 153,
      desc = "Boots so clean they shine!" },
    { name = "Clean Tabi", icon = "equip_clean_tabi.png", stats = { 200, 205, 208, 60 }, req = 75,
      desc = "Tabi boots so clean they shine!" },
    { name = "Soccer Cleats", icon = "equip_soccer_cleats.png", stats = { 200, 200, 212, 80 }, req = 165,
      desc = "These soccer cleats pack quite a kick!" },
    { name = "Shock Boots", icon = "equip_shock_boots.png", stats = { 200, 215, 212, 70 }, req = 138,
      desc = "You can detect power flowing through these high tech boots." },
    { name = "Alligator Loafers", icon = "equip_alligator_loafers.png", stats = { 200, 200, 202, 55 }, req = 100,
      desc = "These are some expensive shoes!" },
    { name = "Super Boots", icon = "equip_super_boots.png", stats = { 200, 200, 218, 70 }, req = 129,
      desc = "These boots have magic that makes Super Saiyan last longer." },
    { name = "Flippers", icon = "equip_flippers.png", stats = { 200, 200, 200, 70 }, req = 113,
      desc = "These flippers helps you catch better fish." },
    { name = "100 Ton Boots", icon = "equip_100_ton_boots.png", stats = { 200, 200, 200, 30 }, req = 131,
      desc = "Weighted boots slow you down, but give you more experience as a reward." },
    { name = "Soccer Cleats", icon = "equip_soccer_cleats.png", stats = { 200, 200, 212, 80 }, req = 165,
      desc = "These soccer cleats pack quite a kick!" },
    { name = "Enhanced Hyper Boots", icon = "equip_enhanced_hyper_boots.png", stats = { 218, 200, 218, 75 }, req = 142,
      desc = "These are powerful high tech boots." },
  },
  {
    { name = "Quartz Amulet", icon = "equip_quartz_amulet.png", stats = { 200, 202, 200, 50 }, req = 60,
      desc = "This is an amulet made of quartz." },
    { name = "Rabbit's Foot", icon = "equip_rabbit_s_foot.png", stats = { 200, 200, 201, 50 }, req = 86,
      desc = "This rabbit's foot gives you good luck!" },
    { name = "Green Belt", icon = "equip_green_belt.png", stats = { 200, 200, 210, 50 }, req = 82,
      desc = "This is a green karate belt." },
    { name = "Skull Ring", icon = "equip_skull_ring.png", stats = { 200, 209, 212, 50 }, req = 87,
      desc = "There's an evil aura around this ring..." },
    { name = "\"Gokuu\" Hat", icon = "equip_gokuu_hat.png", stats = { 200, 200, 205, 50 }, req = 100,
      desc = "If you wear this hat while you level up, you'll get a bonus!" },
    { name = "Ox-King's Hat", icon = "equip_ox_king_s_hat.png", stats = { 211, 200, 210, 50 }, req = 96,
      desc = "This is the kind of viking hat that Ox-King is often seen wearing." },
    { name = "Emerald Amulet", icon = "equip_emerald_amulet.png", stats = { 200, 212, 200, 50 }, req = 95,
      desc = "This is an amulet made of emerald." },
    { name = "Sapphire Amulet", icon = "equip_sapphire_amulet.png", stats = { 200, 210, 200, 50 }, req = 86,
      desc = "This is an amulet made of sapphire." },
    { name = "Monocle", icon = "equip_monocle.png", stats = { 200, 201, 204, 50 }, req = 80,
      desc = "Wearing this classy monocle gives you lots of charisma." },
    { name = "Snorkel", icon = "equip_snorkel.png", stats = { 208, 200, 210, 50 }, req = 83,
      desc = "This snorkel helps you catch better fish." },
    { name = "Iron Kabuto", icon = "equip_iron_kabuto.png", stats = { 200, 200, 220, 50 }, req = 96,
      desc = "A traditional samurai helmet made of iron." },
    { name = "Polka-Dot Kazoo", icon = "equip_polka_dot_kazoo.png", stats = { 200, 200, 200, 50 }, req = 96,
      desc = "This is a very silly kazoo." },
    { name = "Evil Talisman", icon = "equip_evil_talisman.png", stats = { 190, 218, 195, 55 }, req = 105,
      desc = "There is a terrible cost to this talisman's power." },
    { name = "Demon Mask", icon = "equip_demon_mask.png", stats = { 207, 195, 209, 50 }, req = 76,
      desc = "This a terrifying looking mask." },
    { name = "Talisman of Light", icon = "equip_talisman_of_light.png", stats = { 209, 210, 212, 50 }, req = 95,
      desc = "This talisman increases the amount of energy recharged when you use melee attacks." },
    { name = "Doom Amulet", icon = "equip_doom_amulet.png", stats = { 210, 200, 220, 50 }, req = 95,
      desc = "There's an evil aura around this amulet..." },
    { name = "Crisis Ring", icon = "equip_crisis_ring.png", stats = { 205, 202, 210, 50 }, req = 132,
      desc = "When you're about to die, this ring makes you stronger." },
    { name = "Black Belt", icon = "equip_black_belt.png", stats = { 200, 200, 225, 50 }, req = 145,
      desc = "This is a black karate belt." },
    { name = "Rhinestone Sunglasses", icon = "equip_rhinestone_sunglasses.png", stats = { 200, 200, 202, 50 }, req = 50,
      desc = "These are some really tacky looking sunglasses." },
    { name = "Clean Belt", icon = "equip_clean_belt.png", stats = { 200, 220, 220, 50 }, req = 150,
      desc = "A belt so clean it shines!" },
    { name = "Ruby Amulet", icon = "equip_ruby_amulet.png", stats = { 200, 216, 200, 50 }, req = 134,
      desc = "This is an amulet made of ruby." },
    { name = "Clean Belt", icon = "equip_clean_belt.png", stats = { 200, 220, 220, 50 }, req = 150,
      desc = "A belt so clean it shines!" },
    { name = "Bandana", icon = "equip_bandana.png", stats = { 203, 203, 203, 50 }, req = 70,
      desc = "Only a really vicious criminal would wear something like this." },
    { name = "Bandana", icon = "equip_bandana.png", stats = { 203, 203, 203, 50 }, req = 70,
      desc = "Only a really vicious criminal would wear something like this." },
    { name = "Bandana", icon = "equip_bandana.png", stats = { 203, 203, 203, 50 }, req = 70,
      desc = "Only a really vicious criminal would wear something like this." },
    { name = "Four-Leaf Clover", icon = "equip_four_leaf_clover.png", stats = { 200, 200, 201, 50 }, req = 126,
      desc = "This four-leaf clover gives you good luck!" },
    { name = "Eldritch Cameo", icon = "equip_eldritch_cameo.png", stats = { 190, 190, 230, 50 }, req = 140,
      desc = "This carving of unfathomable age is etched in a long forgotten ancient language." },
    { name = "Four-Leaf Clover", icon = "equip_four_leaf_clover.png", stats = { 200, 200, 201, 50 }, req = 126,
      desc = "This four-leaf clover gives you good luck!" },
  },
}
local BASE_STATS = { 200, 200, 200, 50 }

-- Skills --------------------------------------------------------------------
local SKILLS = {
  { -- Goku
    { name = "Energy Blast", icon = "skill_energy_blast.png", level = nil, levelTop = 0, wrap = false,
      desc = "Press the B Button to shoot out a concentrated missile of internal energy.  Press the B Button multiple times to shoot out many blasts." },
    { name = "Kamehameha", icon = "skill_kamehameha.png", level = 3, levelTop = 57, wrap = false, lvSlot = 1,
      desc = "Hold the B Button to emit a long beam of energy." },
    { name = "Instant Transmission", icon = "skill_instant_transmission.png", level = 3, levelTop = 121, wrap = true, lvSlot = 2,
      desc = "Hold the B Button to bring up the cursor.  Use the +Control Pad to select an item, enemy, or switch.  Release the B Button to teleport there and back." },
    { name = "Super Saiyan", icon = "skill_super_saiyan.png", level = nil, levelTop = 0, wrap = false,
      desc = "Press the B Button to transform into a Super Saiyan." },
  },
  { -- Gohan
    { name = "Energy Blast", icon = "skill_energy_blast.png", level = nil, levelTop = 0, wrap = false,
      desc = "Press the B Button to shoot out a concentrated missile of internal energy.  Press the B Button multiple times to shoot out many blasts." },
    { name = "Super Saiyan", icon = "skill_super_saiyan.png", level = nil, levelTop = 0, wrap = false,
      desc = "Press the B Button to transform into a Super Saiyan." },
    { name = "Electric Kamehameha", icon = "skill_electric_kamehameha.png", level = 3, levelTop = 121, wrap = true, lvSlot = 2,
      desc = "Hold the B Button to emit a long beam of energy.  Enemies hit by this beam can become electrically charged." },
    { name = "Masenkoha", icon = "skill_masenkoha.png", level = 3, levelTop = 109, wrap = false, lvSlot = 3,
      desc = "Hold the B Button to make a cursor appear in front of the player.  Upon releasing the B Button, a large ball of energy will be thrown at the cursor's location." },
  },
  { -- Goten
    { name = "Energy Blast", icon = "skill_energy_blast.png", level = nil, levelTop = 0, wrap = false,
      desc = "Press the B Button to shoot out a concentrated missile of internal energy.  Press the B Button multiple times to shoot out many blasts." },
    { name = "Super Saiyan", icon = "skill_super_saiyan.png", level = nil, levelTop = 0, wrap = false,
      desc = "Press the B Button to transform into a Super Saiyan." },
    { name = "Kamehameha", icon = "skill_kamehameha.png", level = 3, levelTop = 109, wrap = false, lvSlot = 2,
      desc = "Hold the B Button to emit a long beam of energy." },
    { name = "Energy Punch", icon = "skill_energy_punch.png", level = 3, levelTop = 109, wrap = false, lvSlot = 3,
      desc = "Press the B Button to throw a mighty punch, enhanced with energy." },
  },
  { -- Trunks
    { name = "Energy Blast", icon = "skill_energy_blast.png", level = nil, levelTop = 0, wrap = false,
      desc = "Press the B Button to shoot out a concentrated missile of internal energy.  Press the B Button multiple times to shoot out many blasts." },
    { name = "Super Saiyan", icon = "skill_super_saiyan.png", level = nil, levelTop = 0, wrap = false,
      desc = "Press the B Button to transform into a Super Saiyan." },
    { name = "Burning Attack", icon = "skill_burning_attack.png", level = 3, levelTop = 109, wrap = false, lvSlot = 2,
      desc = "Press the B Button to shoot a spiked ball of chrono-energy which stuns enemies on contact.  Hold the B Button longer to increase stun time." },
    { name = "Flame Kamehameha", icon = "skill_flame_kamehameha.png", level = 3, levelTop = 109, wrap = false, lvSlot = 3,
      desc = "Hold the B Button to emit a chain of energy flames.  While holding the B Button, press the +Control Pad to move the flames like a whip." },
  },
  { -- Vegeta
    { name = "Energy Blast", icon = "skill_energy_blast.png", level = nil, levelTop = 0, wrap = false,
      desc = "Press the B Button to shoot out a concentrated missile of internal energy.  Press the B Button multiple times to shoot out many blasts." },
    { name = "Super Saiyan", icon = "skill_super_saiyan.png", level = nil, levelTop = 0, wrap = false,
      desc = "Press the B Button to transform into a Super Saiyan." },
    { name = "Final Flash", icon = "skill_final_flash.png", level = 3, levelTop = 109, wrap = false, lvSlot = 2,
      desc = "Hold the B Button to emit a long beam of energy which travels across land instantly." },
    { name = "Big Bang", icon = "skill_big_bang.png", level = 3, levelTop = 109, wrap = false, lvSlot = 3,
      desc = "Press the B Button and release to emit a large ball of energy that explodes on contact.  Hold the B Button longer to make the attack stronger." },
  },
  { -- Gotenks
    { name = "Energy Blast", icon = "skill_energy_blast.png", level = nil, levelTop = 0, wrap = false,
      desc = "Press the B Button to shoot out a concentrated missile of internal energy.  Press the B Button multiple times to shoot out many blasts." },
    { name = "Super Saiyan", icon = "skill_super_saiyan.png", level = nil, levelTop = 0, wrap = false,
      desc = "Press the B Button to transform into a Super Saiyan." },
    { name = "Super Kamikaze Ghost Attack", icon = "skill_super_kamikaze_ghost_attack.png", level = nil, levelTop = 0, wrap = true,
      desc = "" },
    { name = "Ultra Volleyball Attack", icon = "skill_ultra_volleyball_attack.png", level = nil, levelTop = 0, wrap = true,
      desc = "" },
  },
}

-- Inventory -----------------------------------------------------------------
local SUPPLIES = {
  { slot = 0, name = "Miso Soups", singular = "Miso Soup", icon = "item_miso_soup.png", default = 8, healHp = 20, healEp = 0,
    desc = "A tasty, yet nutritious soup. Restores 20 hit points." },
  { slot = 1, name = "Rice Balls", singular = "Rice Ball", icon = "item_rice_ball.png", default = 11, healHp = 40, healEp = 0,
    desc = "A small ball of sticky rice. Restores 40 hit points." },
  { slot = 2, name = "Chicken Legs", singular = "Chicken Leg", icon = "item_chicken_leg.png", default = 12, healHp = 80, healEp = 0,
    desc = "It tastes like chicken! Restores 80 hit points." },
  { slot = 3, name = "Hamburgers", singular = "Hamburger", icon = "item_hamburger.png", default = 8, healHp = 120, healEp = 0,
    desc = "A flame broiled and delicious hamburger. Restores 120 hit points." },
  { slot = 4, name = "Onigiri", singular = "Onigiri", icon = "item_onigiri.png", default = 6, healHp = 200, healEp = 0,
    desc = "A traditional triangle of rice, wrapped in kelp. Restores 200 hit points." },
  { slot = 5, name = "Curry Plates", singular = "Curry Plate", icon = "item_curry_plates.png", default = 2, healHp = 400, healEp = 0,
    desc = "A dish of chicken and rice covered in a spicy curry sauce. Restores 400 hit points." },
  { slot = 6, name = "Turkeys", singular = "Turkey", icon = "item_turkeys.png", default = 25, healHp = 800, healEp = 0,
    desc = "A full sized turkey with stuffing. Restores 800 hit points." },
  { slot = 7, name = "Steaks", singular = "Steak", icon = "item_steaks.png", default = 11, healHp = 600, healEp = 0,
    desc = "A medium-rare steak seasoned to perfection. Restores 600 hit points." },
  { slot = 8, name = "Three Course Meals", singular = "Three Course Meal", icon = "item_three_course_meals.png", default = 8, healHp = 1100, healEp = 0,
    desc = "Are you sure you can eat that all by yourself? Restores 1100 hit points." },
  { slot = 9, name = "Dinosaur Tails", singular = "Dinosaur Tail", icon = "item_dinosaur_tails.png", default = 2, healHp = 1500, healEp = 0,
    desc = "They say the most succulent dinosaur meat comes from the tail. Restores 1500 hit points." },
  { slot = 10, name = "Milk", singular = "Milk", icon = "item_milk.png", default = 14, healHp = 0, healEp = 20,
    desc = "A carton of milk. Restores 20 energy points." },
  { slot = 11, name = "Tea", singular = "Tea", icon = "item_tea.png", default = 14, healHp = 0, healEp = 40,
    desc = "Care for a spot of tea? Restores 40 energy points." },
  { slot = 12, name = "Sodas", singular = "Soda", icon = "item_sodas.png", default = 20, healHp = 0, healEp = 80,
    desc = "Now that's a tasty beverage! Restores 80 energy points." },
  { slot = 13, name = "Vanilla Sodas", singular = "Vanilla Soda", icon = "item_vanilla_sodas.png", default = 12, healHp = 0, healEp = 125,
    desc = "Vanilla makes a good soda even better! Restores 125 energy points." },
  { slot = 14, name = "Cherry Sodas", singular = "Cherry Soda", icon = "item_cherry_sodas.png", default = 8, healHp = 0, healEp = 175,
    desc = "There's nothing like a good Cherry Soda! Restores 175 energy points." },
  { slot = 15, name = "Root Beers", singular = "Root Beer", icon = "item_root_beers.png", default = 6, healHp = 0, healEp = 250,
    desc = "A cool refreshing root beer. Restores 250 energy points." },
  { slot = 16, name = "Hercule-ades", singular = "Hercule-ade", icon = "item_hercule_ades.png", default = 18, healHp = 0, healEp = 350,
    desc = "Replenishes your precious electrolytes. Restores 350 energy points." },
  { slot = 17, name = "Elixirs", singular = "Elixir", icon = "item_elixirs.png", default = 41, healHp = 0, healEp = 500,
    desc = "A rare magical liquid that restores your vitality! Restores 500 energy points." },
  { slot = 18, name = "Super Elixirs", singular = "Super Elixir", icon = "item_super_elixirs.png", default = 8, healHp = 0, healEp = 750,
    desc = "The best magical elixir on the market. Restores 750 energy points." },
  { slot = 19, name = "Dinosaur Milk", singular = "Dinosaur Milk", icon = "item_dinosaur_milk.png", default = 57, healHp = 0, healEp = 2500,
    desc = "Where does dinosaur milk come from? Restores 2500 energy points." },
  { slot = 20, name = "Holy Waters", singular = "Holy Water", icon = "item_holy_waters.png", default = 6, healHp = 0, healEp = 0,
    desc = "The legendary holy water of Korin. Greatly increases your stats for 30 seconds." },
  { slot = 21, name = "Senzu Beans", singular = "Senzu Bean", icon = "item_senzu_beans.png", default = 255, healHp = 9999, healEp = 9999,
    desc = "One of Korin's special Senzu Beans. Fully restores hit points and energy." },
  { slot = 22, name = "Capsules", singular = "Capsule", icon = "item_capsule.png", default = 0, healHp = 0, healEp = 0,
    desc = "A Dyna-Cap.  What is contained inside? It is a mystery." },
  { slot = 23, name = "Lazarus Crystals", singular = "Lazarus Crystal", icon = "item_lazarus_crystal.png", default = 1, healHp = 0, healEp = 0,
    desc = "A strange blue crystal. Some say carrying them is good luck!" },
  { slot = 24, name = "Cookies", singular = "Cookie", icon = "item_cookies.png", default = 255, healHp = 5, healEp = 0,
    desc = "Mrs. Brief's freshly baked chocolate chip cookie! Restores 5 hit points." },
}
local STORY_ITEMS = {
  { slot = 0, name = "Large Fish", singular = "Large Fish", icon = "item_large_fish.png", default = 23,
    desc = "Once thought extinct, these giant fish are now quite plentiful." },
  { slot = 1, name = "Small Fish", singular = "Small Fish", icon = "item_small_fish.png", default = 8,
    desc = "A lovely, little fish." },
  { slot = 2, name = "Red Snapper", singular = "Red Snapper", icon = "item_red_snapper.png", default = 4,
    desc = "Oooo! A Red Snapper! Very tasty!" },
  { slot = 3, name = "Switch", singular = "Switch", icon = "item_switch.png", default = 0,
    desc = "It's a switch with two prongs, but it's not attached to anything." },
  { slot = 4, name = "Grandpa's Key", singular = "Grandpa's Key", icon = "item_grandpas_key.png", default = 0,
    desc = "The key to Grandpa Gohan's house." },
  { slot = 5, name = "Headdress of Totenhotep", singular = "Headdress of Totenhotep", icon = "item_headdress_of_totenhotep.png", default = 0,
    desc = "The headdress of an ancient pharaoh. Some say it's cursed!" },
  { slot = 6, name = "Key", singular = "Key", icon = "item_key.png", default = 1,
    desc = "An old key." },
  { slot = 7, name = "Ninja Key", singular = "Ninja Key", icon = "item_ninja_key.png", default = 1,
    desc = "The key to the Boss Ninja's inner sanctum" },
  { slot = 8, name = "Old Shoes", singular = "Old Shoe", icon = "item_old_shoes.png", default = 10,
    desc = "An old shoe? What are you going to do with this?" },
  { slot = 9, name = "Hercule Exhibit #1", singular = "Hercule Exhibit #1", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 10, name = "Hercule Exhibit #2", singular = "Hercule Exhibit #2", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 11, name = "Hercule Exhibit #3", singular = "Hercule Exhibit #3", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 12, name = "Hercule Exhibit #4", singular = "Hercule Exhibit #4", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 13, name = "Hercule Exhibit #5", singular = "Hercule Exhibit #5", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 14, name = "Hercule Exhibit #6", singular = "Hercule Exhibit #6", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 15, name = "Hercule Exhibit #7", singular = "Hercule Exhibit #7", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 16, name = "Hercule Exhibit #8", singular = "Hercule Exhibit #8", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 17, name = "Hercule Exhibit #9", singular = "Hercule Exhibit #9", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 18, name = "Hercule Exhibit #10", singular = "Hercule Exhibit #10", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 19, name = "Hercule Exhibit #11", singular = "Hercule Exhibit #11", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 20, name = "Hercule Exhibit #12", singular = "Hercule Exhibit #12", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 21, name = "Hercule Exhibit #13", singular = "Hercule Exhibit #13", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 22, name = "Hercule Exhibit #14", singular = "Hercule Exhibit #14", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 23, name = "Hercule Exhibit #15", singular = "Hercule Exhibit #15", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 24, name = "Hercule Exhibit #16", singular = "Hercule Exhibit #16", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 25, name = "Hercule Exhibit #17", singular = "Hercule Exhibit #17", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 26, name = "Hercule Exhibit #18", singular = "Hercule Exhibit #18", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 27, name = "Hercule Exhibit #19", singular = "Hercule Exhibit #19", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 28, name = "Hercule Exhibit #20", singular = "Hercule Exhibit #20", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 29, name = "Hercule Exhibit #21", singular = "Hercule Exhibit #21", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 30, name = "Hercule Exhibit #22", singular = "Hercule Exhibit #22", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 31, name = "Hercule Exhibit #23", singular = "Hercule Exhibit #23", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 32, name = "Hercule Exhibit #24", singular = "Hercule Exhibit #24", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 33, name = "Hercule Exhibit #25", singular = "Hercule Exhibit #25", icon = "item_hercule_exhibit.png", default = 0,
    desc = "A crate with Hercule's logo on it." },
  { slot = 34, name = "Z-Fighter Exhibit #1", singular = "Z-Fighter Exhibit #1", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 35, name = "Z-Fighter Exhibit #2", singular = "Z-Fighter Exhibit #2", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 36, name = "Z-Fighter Exhibit #3", singular = "Z-Fighter Exhibit #3", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 37, name = "Z-Fighter Exhibit #4", singular = "Z-Fighter Exhibit #4", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 38, name = "Z-Fighter Exhibit #5", singular = "Z-Fighter Exhibit #5", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 39, name = "Z-Fighter Exhibit #6", singular = "Z-Fighter Exhibit #6", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 40, name = "Z-Fighter Exhibit #7", singular = "Z-Fighter Exhibit #7", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 41, name = "Z-Fighter Exhibit #8", singular = "Z-Fighter Exhibit #8", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 42, name = "Z-Fighter Exhibit #9", singular = "Z-Fighter Exhibit #9", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 43, name = "Z-Fighter Exhibit #10", singular = "Z-Fighter Exhibit #10", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 44, name = "Z-Fighter Exhibit #11", singular = "Z-Fighter Exhibit #11", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 45, name = "Z-Fighter Exhibit #12", singular = "Z-Fighter Exhibit #12", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 46, name = "Z-Fighter Exhibit #13", singular = "Z-Fighter Exhibit #13", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 47, name = "Z-Fighter Exhibit #14", singular = "Z-Fighter Exhibit #14", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
  { slot = 48, name = "Z-Fighter Exhibit #15", singular = "Z-Fighter Exhibit #15", icon = "item_z_exhibit.png", default = 0,
    desc = "A crate with a Z logo on it." },
}

-- The game's goal flags are not mapped yet, so the Journal shows a notice instead of invented goals.
local COMPLETED_GOALS = {
  "Goals are not read yet.",
}

-- Credits (condensed into readable cards matching the game's credit roll) ---
local CREDITS = {
  { "Cliff Davies", { "AI Programming", "Network Programming" } },
  { "Jim Grant", { "Lead Game Scripting, Design, Art" } },
  { "Andrew Myers", { "Lead Character Production, Design, Art" } },
  { "Gerry Swanson", { "Lead Level Design, Dialog, Design, Art" } },
  { "Mandi Paugh", { "Character Art" } },
  { "Alisa Kober", { "Portrait Art" } },
  { "Brian Babendererde", { "Level Art" } },
  { "Character Animation:", { "Devon Browne", "Adny Angrand", "Rafael Toledo", "Luis Lopez" } },
  { "Yannis Brown", { "Music, Sound Effects" } },
  { "Scripting:", { "Pascal Pochol", "Erik Hermansen", "Dana Dominiak" } },
  { "Dana Dominiak", { "Producer, President" } },
  { "Pascal Pochol", { "Director of Software Engineering" } },
  { "Testers:", { "Peter DiLillo", "Ben Vitoff", "Scott Grant", "Andrew Osborn" } },
  { "Testers:", { "Charlie Bry", "Ben Mohrbacher", "Peter Mohrbacher", "Dana Pellegrini", "Debra Osborn" } },
  { "Project Director", { "Atari, Inc." } },
  { "Mark Flitman", { "Senior Producer" } },
  { "Jim Boone", { "Executive Producer" } },
  { "Matt Collins", { "Senior Brand Manager" } },
  { "Tom Nichols", { "Director of Marketing" } },
  { "Nancy MacIntyre", { "V.P. of Marketing" } },
  { "Wim Stocks", { "Executive V.P. of Sales and Marketing" } },
  { "Steve Martin", { "Director of Creative Services" } },
  { "Elizabeth Mackney", { "Director of Editorial & Documentation Services" } },
  { "Kelly Wolnik", { "Graphic Designer" } },
  { "Kurt Carlson", { "Documentation Specialist" } },
  { "Paul Collin", { "Copywriter" } },
  { "Michael Gilmartin", { "Director of Publishing Support" } },
  { 'Ezequiel "Chuck" Nunez', { "QA Supervisors" } },
  { "Christopher D. Reimer", { "QA Lead" } },
  { "Howell Selburn", { "Assistant Lead" } },
  { "Testers", { "Ray Cicero", "Leo Trac", "Libert Viray", "Ed Toribio" } },
  { "Testers", { "Joel Yabrudy", "Brian Tiangco", "Felix Gunawan", "Angel Marquez" } },
  { "Special Thanks:", { "Peter Armstrong", "Mike Cucchiarella", "Amy Jordan", "Chris Lundeen" } },
  { "FUNimation Productions, Ltd.", { "Gen Fukunaga", "President", "Daniel Cocanougher", "Executive Vice-President", "Cindy Brennan Fukunaga" } },
  { "Bob Brennan", { "Director of Licensing" } },
  { "Jeremy Snead", { "Licensing Account Manager" } },
  { "Jeremy Carlile", { "Script Writer" } },
  { "Special Thanks:", { "SHUEISHA Inc.", "Toei Animation" } },
  { "Akira Toriyama", { "Original Author" } },
  { "Chapter 1", { "The Other World" } },
}

local function uget(ui, key, default)
  local v = ui and ui[key]
  if v == nil then return default end
  local n = tonumber(v)
  if n == nil then return default end
  return n
end


local function activeItems(slot, dropMask)
  local out = {}
  local list = EQUIP[slot] or {}
  for i = 1, #list do
    if math.floor(dropMask / (2 ^ (i - 1))) % 2 == 0 then out[#out + 1] = i end
  end
  return out
end


function update(ui)
  ui = ui or {}
  local st = readState()
  if not st then
    -- Nothing started in RAM yet (title / file select). OPEN (ui.openEarly) opens the pages with the game's defaults.
    if tostring(ui.openEarly) ~= "1" then return { waiting = true, ready = false } end
    st = {
      zennie = 0, clock = "0:00", list = { 1 }, chars = {},
    }
    for i = 1, 6 do
      local r = ROSTER[i]
      st.chars[i] = { name = r.name, lower = r.lower, levelX = r.levelX, level = 50, nextXp = 0, hp = 0, hpMax = 0, ep = 0, epMax = 0,
        xp = 0, pts = 0, str = 0, pow = 0, end_ = 0, spd = 0, tot = { 0, 0, 0, 0 }, gear = { 0, 0, 0, 0 }, skLv = { 1, 1, 1 } }
    end
  end
  local live = st ~= nil
  local chars = st.chars
  local zennie, clock = st.zennie, st.clock

  -- roster = joined characters (struct index 1-based); c is the struct index - 1
  local roster = st.list
  local c = clamp(uget(ui, "c", 0), 0, 5) + 1
  local isJoined = false
  for _, v in ipairs(roster) do if v == c then isJoined = true end end
  if not isJoined then c = 1 end
  local ch = chars[c]

  -- allocation state -------------------------------------------------------
  local alloc = uget(ui, "alloc", 0) == 1
  local allocSel = clamp(uget(ui, "allocSel", 0), 0, 3)
  local committed, pending = {}, {}
  for s = 0, 3 do
    committed[s] = uget(ui, "b_" .. (c - 1) .. "_" .. s, 0)
    pending[s] = alloc and uget(ui, "p_" .. (c - 1) .. "_" .. s, 0) or 0
  end
  local spent = 0
  for s = 0, 3 do spent = spent + committed[s] + pending[s] end
  local ptsLeft = math.max(0, (ch.pts or 0) - spent)
  local baseStats = { ch.str, ch.pow, ch.end_, ch.spd }
  local stats = {}
  for s = 0, 3 do stats[s] = ch.tot[s + 1] + committed[s] + pending[s] end

  local out = {}
  out.ready, out.waiting = true, false
  out.notReady = not live

  -- shared state exposed for action placeholders ---------------------------
  out.c = tostring(c - 1)
  out.allocSel = tostring(allocSel)
  out.b0, out.b1, out.b2, out.b3 = tostring(committed[0]), tostring(committed[1]), tostring(committed[2]), tostring(committed[3])
  out.p0, out.p1, out.p2, out.p3 = tostring(pending[0]), tostring(pending[1]), tostring(pending[2]), tostring(pending[3])
  out.ptsLeft = tostring(ptsLeft)
  out.alloc = alloc and "1" or "0"

  -- Status page ------------------------------------------------------------
  out.stBg = "asset:ui/status_bg.png"
  out.stPortrait = "asset:ui/portrait_" .. ch.lower .. ".png"
  -- tab strip: the game shows the joined characters in a window that fits the strip, centred
  do
    local n = #roster
    local pos = 1
    for i = 1, n do if roster[i] == c then pos = i end end
    local function width(a, b)
      local w = 0
      for i = a, b do w = w + TAB_W[roster[i]] end
      return w + TAB_GAP * (b - a)
    end
    local s = pos
    while s > 1 and width(s - 1, pos) <= TAB_LIMIT do s = s - 1 end
    local e = pos
    while e < n and width(s, e + 1) <= TAB_LIMIT do e = e + 1 end
    local x = 120 - math.floor(width(s, e) / 2)
    for k = 0, 3 do
      local i = s + k
      local on = i <= e
      out["tab" .. k .. "On"] = on
      if on then
        local ri = roster[i]
        out["tab" .. k .. "X"] = tostring(x)
        out["tab" .. k .. "W"] = tostring(TAB_W[ri])
        out["tab" .. k .. "Name"] = ROSTER[ri].name
        out["tab" .. k .. "Sel"] = ri == c
        out["tab" .. k .. "C"] = tostring(ri - 1)
        x = x + TAB_W[ri] + TAB_GAP
      else
        out["tab" .. k .. "X"], out["tab" .. k .. "W"], out["tab" .. k .. "Name"] = "0", "0", ""
        out["tab" .. k .. "Sel"], out["tab" .. k .. "C"] = false, "0"
      end
    end
    local ids = {}
    for i = 1, n do ids[i] = tostring(roster[i] - 1) end
    out.roster = table.concat(ids, ",")
  end
  out.stName = ch.name
  out.stLevel = "LVL " .. tostring(ch.level)
  out.stLevelX = tostring(ch.levelX or 58)
  out.stHp = tostring(ch.hp) .. "/" .. tostring(ch.hpMax)
  out.stEp = tostring(ch.ep) .. "/" .. tostring(ch.epMax)
  local function digitWidth(str)
    local w = 0
    for _ in tostring(str):gmatch("%d") do w = w + 6 end
    return w
  end
  local hpa, hpb = out.stHp:match("^(%d+)/(%d+)$")
  local epa, epb = out.stEp:match("^(%d+)/(%d+)$")
  out.stHpA, out.stHpB = hpa or tostring(ch.hp), hpb or ""
  out.stEpA, out.stEpB = epa or tostring(ch.ep), epb or ""
  out.stHpSlashX = tostring(99 + digitWidth(out.stHpA))
  out.stHpBX = tostring(99 + digitWidth(out.stHpA) + 5)
  out.stEpSlashX = tostring(98 + digitWidth(out.stEpA))
  out.stEpBX = tostring(98 + digitWidth(out.stEpA) + 5)
  out.stXp = tostring(ch.xp)
  out.stNext = tostring(ch.nextXp or 0)
  out.stZenie = tostring(zennie)
  out.stTime = clock
  out.stStr = tostring(stats[0])
  out.stPow = tostring(stats[1])
  out.stEnd = tostring(stats[2])
  out.stSpd = tostring(stats[3])
  out.stStrUp = stats[0] > baseStats[1]
  out.stStrDn = stats[0] < baseStats[1]
  out.stPowUp = stats[1] > baseStats[2]
  out.stPowDn = stats[1] < baseStats[2]
  out.stEndUp = stats[2] > baseStats[3]
  out.stEndDn = stats[2] < baseStats[3]
  out.stSpdUp = stats[3] > baseStats[4]
  out.stSpdDn = stats[3] < baseStats[4]
  out.stPts = tostring(ptsLeft)
  out.stLevelUpOn = ptsLeft > 0 and not alloc
  out.stPtsOn = ptsLeft > 0
  out.stFooterNormal = ptsLeft <= 0
  out.stFooterPts = ptsLeft > 0 and not alloc
  out.stFooterAlloc = alloc
  for s = 0, 3 do
    out["stAllocCur" .. s] = alloc and allocSel == s
  end

  -- Skills -----------------------------------------------------------------
  local c0 = c - 1
  local sk = SKILLS[c]
  local skSel = clamp(uget(ui, "skSel", 0), 0, 3)
  local skDetail = clamp(uget(ui, "skDetail", 0), 0, 3)
  out.skBg = "asset:ui/skills_" .. ch.lower .. ".png"
  out.skSel = tostring(skSel)
  for k = 0, 3 do
    local sdata = sk[k + 1]
    out["sk" .. k .. "Name"] = sdata.name
    out["sk" .. k .. "Sel"] = skSel == k
    out["sk" .. k .. "Wrap"] = sdata.wrap
    out["sk" .. k .. "NameTop"] = sdata.wrap and "84" or (k < 2 and "33" or "85")
    local lv = sdata.lvSlot and ch.skLv[sdata.lvSlot] or nil
    out["sk" .. k .. "LevelOn"] = lv ~= nil
    out["sk" .. k .. "Level"] = lv and ("Level " .. lv) or ""
    out["sk" .. k .. "LevelTop"] = tostring(sdata.levelTop or 0)
    out["sk" .. k .. "Left"] = (k % 2 == 0) and "13" or "109"
  end
  local sd = sk[skDetail + 1]
  out.detSkillIcon = "asset:ui/" .. sd.icon
  setIconDims(out, "detSkillIcon", out.detSkillIcon)
  out.detSkillTitle = sd.name
  out.detSkillDesc = sd.desc
  out.skDetail = tostring(skDetail)
  local skCol, skRow = skSel % 2, math.floor(skSel / 2)
  out.skCurX = tostring(skCol == 1 and 96 or 0)
  out.skCurY = tostring(skRow == 1 and 84 or 32)
  out.skCurOn = true
  local detLv = sd.lvSlot and ch.skLv[sd.lvSlot] or nil
  out.detLevelOn = detLv ~= nil
  out.detLevel = tostring(detLv or 1)

  -- Inventory --------------------------------------------------------------
  local itab = uget(ui, "itab", 1) == 2 and 2 or 1
  local invDetail = clamp(uget(ui, "invDetail", 0), 0, 999)
  local fullList = itab == 1 and SUPPLIES or STORY_ITEMS
  local function rawCount(it)
    local base = it.default
    if live then
      local lv = itab == 1 and liveSupplyCount(it.slot + 1) or liveStoryCount(it.slot + 1)
      if lv then base = lv end
    end
    local used = uget(ui, "u" .. itab .. "_" .. it.slot, 0)
    return math.max(0, base - used)
  end
  local vis = {}
  for _, it in ipairs(fullList) do
    local count = rawCount(it)
    if count > 0 then vis[#vis + 1] = { it = it, count = count } end
  end
  local maxTop = math.max(0, #vis - 5)
  local itop = clamp(uget(ui, "itop", 0), 0, maxTop)
  local invSel = clamp(uget(ui, "invSel", 0), 0, 999)
  local selVisible = false
  for _, v in ipairs(vis) do if v.it.slot == invSel then selVisible = true end end
  if not selVisible and #vis > 0 then invSel = vis[1].it.slot end
  out.itab = tostring(itab)
  out.itop = tostring(itop)
  out.invSel = tostring(invSel)
  out.invDetail = tostring(invDetail)
  out.invCount = tostring(#vis)
  out.invBg = "asset:ui/inventory_" .. (itab == 1 and "supplies" or "story") .. ".png"
  for k = 0, 4 do
    local v = vis[itop + k + 1]
    out["i" .. k .. "On"] = v ~= nil
    if v then
      local label = v.count > 1 and (v.it.name .. " x " .. v.count) or v.it.singular
      out["i" .. k .. "Text"] = label
      out["i" .. k .. "Icon"] = "asset:ui/" .. v.it.icon
      setIconDims(out, "i" .. k .. "Icon", out["i" .. k .. "Icon"])
      out["i" .. k .. "Sel"] = invSel == v.it.slot
      out["iAbs" .. k] = tostring(v.it.slot)
      out["iIdx" .. k] = tostring(v.it.slot)
    else
      out["i" .. k .. "Text"] = ""
      out["i" .. k .. "Icon"] = ""
      setIconDims(out, "i" .. k .. "Icon", "")
      out["i" .. k .. "Sel"] = false
      out["iAbs" .. k] = "-1"
      out["iIdx" .. k] = "-1"
    end
  end
  local detItem = fullList[1]
  for _, it in ipairs(fullList) do if it.slot == invDetail then detItem = it break end end
  local detCount = rawCount(detItem)
  out.detIcon = "asset:ui/" .. detItem.icon
  setIconDims(out, "detIcon", out.detIcon)
  out.detName = detItem.singular or detItem.name
  out.detDesc = detItem.desc
  out.iUsed = tostring(uget(ui, "u" .. itab .. "_" .. detItem.slot, 0))
  out.iHealHp = tostring(detItem.healHp or 0)
  out.iHealEp = tostring(detItem.healEp or 0)
  out.iSlot = tostring(detItem.slot)
  out.iCount = tostring(detCount)
  out.iSingular = detItem.singular or detItem.name
  out.iDetailAbs = tostring(detItem.slot)

  -- Equipment --------------------------------------------------------------
  local eslot = clamp(uget(ui, "eslot", 1), 1, 4)
  local dropMask = uget(ui, "dr" .. eslot, 0)
  local act = activeItems(eslot, dropMask)
  local erow = clamp(uget(ui, "erow", 0), 0, math.max(0, #act - 1))
  local etop = clamp(erow - 3, 0, math.max(0, #act - 4))
  local selItem = act[erow + 1] or -1
  local eqs = {}
  -- equipped items come straight from the character's gear ids (id = slot base + position in the catalogue)
  for s = 1, 4 do
    local pos = (ch.gear[s] or 0) - GEAR_BASE[s] + 1
    eqs[s] = (pos >= 1 and pos <= #EQUIP[s]) and pos or -1
  end
  out.eslot = tostring(eslot)
  out.erow = tostring(erow)
  out.eqCount = tostring(#act)
  out.eqCurY = tostring(31 + 16 * (erow - etop))
  out.eqCurOn = true
  out.eqSelItem = tostring(selItem)
  out.eqDropMask = tostring(dropMask)
  out.eqEquipped = tostring(eqs[eslot])
  for k = 0, 3 do
    local absIdx = etop + k
    local idx = act[absIdx + 1]
    local on = idx ~= nil
    out["eqRow" .. k .. "On"] = on
    out["eqRow" .. k .. "Sel"] = on and absIdx == erow
    out["eqAbs" .. k] = tostring(absIdx)
    if on then
      local it = EQUIP[eslot][idx]
      out["eqRow" .. k .. "Name"] = it.name
      out["eqRow" .. k .. "Icon"] = "asset:ui/" .. it.icon
      setIconDims(out, "eqRow" .. k .. "Icon", out["eqRow" .. k .. "Icon"])
    else
      out["eqRow" .. k .. "Name"] = ""
      out["eqRow" .. k .. "Icon"] = ""
      setIconDims(out, "eqRow" .. k .. "Icon", "")
    end
  end
  -- main equipped totals and slots
  local mainTotals = { ch.tot[1], ch.tot[2], ch.tot[3], ch.tot[4] }
  local BASE_STATS = { ch.str, ch.pow, ch.end_, ch.spd }
  local CAT_BASE = { 200, 200, 200, 50 }
  for s = 1, 4 do
    local it = EQUIP[s][eqs[s]]
    if it then
      out["slot" .. s .. "Icon"] = "asset:ui/" .. it.icon
      setIconDims(out, "slot" .. s .. "Icon", out["slot" .. s .. "Icon"])
      out["slot" .. s .. "Name"] = it.name
    else
      out["slot" .. s .. "Icon"] = "asset:ui/" .. SLOT_ICONS[s]
      setIconDims(out, "slot" .. s .. "Icon", out["slot" .. s .. "Icon"])
      out["slot" .. s .. "Name"] = "-None- (" .. SLOT_NAMES[s] .. ")"
    end
  end
  local mainNames = { "Str", "Pow", "End", "Spd" }
  for j = 1, 4 do
    local v = mainTotals[j]
    out["main" .. mainNames[j]] = tostring(v)
    out["main" .. mainNames[j] .. "Up"] = v > BASE_STATS[j]
    out["main" .. mainNames[j] .. "Dn"] = v < BASE_STATS[j]
  end
  -- list preview: base + other equipped slots + selected item
  local prev = { BASE_STATS[1], BASE_STATS[2], BASE_STATS[3], BASE_STATS[4] }
  for s = 1, 4 do
    if s ~= eslot then
      local it = EQUIP[s][eqs[s]]
      if it then for j = 1, 4 do prev[j] = prev[j] + (it.stats[j] - CAT_BASE[j]) end end
    end
  end
  local selData = selItem > 0 and EQUIP[eslot][selItem] or nil
  if selData then
    for j = 1, 4 do prev[j] = prev[j] + (selData.stats[j] - CAT_BASE[j]) end
  end
  for j = 1, 4 do
    local v = prev[j]
    out["eq" .. mainNames[j]] = tostring(v)
    out["eq" .. mainNames[j] .. "Up"] = v > BASE_STATS[j]
    out["eq" .. mainNames[j] .. "Dn"] = v < BASE_STATS[j]
  end
  out.eqReq = selData and tostring(selData.req) or ""
  out.eqDesc = selData and selData.desc or ""
  out.eqDescOn = selData ~= nil
  out.eqReqOn = selData ~= nil
  out.confName = selData and selData.name or ""
  out.confIcon = selData and ("asset:ui/" .. selData.icon) or ""
  setIconDims(out, "confIcon", out.confIcon)

  -- Journal ----------------------------------------------------------------
  local jtab = uget(ui, "jtab", 0) == 1 and 1 or 0
  local jtop = clamp(uget(ui, "jtop", 0), 0, jtab == 1 and 1 or 0)
  out.jtab = tostring(jtab)
  out.jtop = tostring(jtop)
  out.jBg = "asset:ui/journal_" .. (jtab == 1 and "completed" or "goals") .. ".png"
  for k = 0, 2 do
    local idx = jtop + k
    local on = idx < #COMPLETED_GOALS
    out["j" .. k .. "On"] = on
    out["j" .. k .. "Text"] = on and COMPLETED_GOALS[idx + 1] or ""
  end

  -- Options ----------------------------------------------------------------
  local optSel = clamp(uget(ui, "optSel", 0), 0, 4)
  -- live: the game keeps the three settings as 0..7 steps (IWRAM 0x03001915 SFX, 0x03001916 music, 0x03001914 text speed)
  local optVals = { 39, 39, 52 }
  if live then
    optVals = {
      clamp(G:ram("optSfx"), 0, 7) * 13,
      clamp(G:ram("optMusic"), 0, 7) * 13,
      clamp(G:ram("optText"), 0, 7) * 13,
    }
  end
  out.optSel = tostring(optSel)
  local curX, curY = 0, 31 + 18 * optSel
  if optSel == 3 then curX, curY = 38, 103
  elseif optSel == 4 then curX, curY = 142, 103 end
  out.optCurX = tostring(curX)
  out.optCurY = tostring(curY)
  out.optCurOn = true
  for k = 0, 2 do
    out["opt" .. k] = tostring(optVals[k + 1])
    out["optW" .. k] = tostring(math.floor(optVals[k + 1] * 1.05 + 0.5))
    out["optSel" .. k] = optSel == k
  end

  -- Map pan offsets --------------------------------------------------------
  local mapLX = clamp(uget(ui, "mapLX", 0), 0, 39)
  local mapLY = clamp(uget(ui, "mapLY", 0), 0, 27)
  local mapWX = clamp(uget(ui, "mapWX", 0), 0, 39)
  local mapWY = clamp(uget(ui, "mapWY", 0), 0, 29)
  out.mapLX = tostring(mapLX)
  out.mapLY = tostring(mapLY)
  out.mapWX = tostring(mapWX)
  out.mapWY = tostring(mapWY)
  out.mapLImgX = tostring(-mapLX)
  out.mapLImgY = tostring(-mapLY)
  out.mapWImgX = tostring(-mapWX)
  out.mapWImgY = tostring(-mapWY)

  -- Credits ----------------------------------------------------------------
  local credit = clamp(uget(ui, "credit", 0), 0, #CREDITS - 1)
  local card = CREDITS[credit + 1]
  out.credit = tostring(credit)
  out.crTitle = card[1]
  for k = 0, 4 do
    local line = card[2][k + 1]
    out["cr" .. k .. "On"] = line ~= nil
    out["cr" .. k] = line and string.upper(line) or ""
  end

  return out
end

-- Actions -------------------------------------------------------------------
actions = {}

function actions.openItem(idx)
  local i = tonumber(idx) or 0
  return { set = { invSel = tostring(i), invDetail = tostring(i) }, navigate = "item_detail" }
end

function actions.invOpen(sel)
  local i = tonumber(sel) or 0
  return { set = { invSel = tostring(i), invDetail = tostring(i) }, navigate = "item_detail" }
end

function actions.useSupply(tab, idx, used, c, healHp, healEp, count, slot)
  local t, i = tonumber(tab) or 1, tonumber(idx) or 0
  if t ~= 1 or not readState() then return { navigate = "inventory" } end
  local cnt = tonumber(count) or 0
  if cnt <= 0 then return { navigate = "inventory" } end
  pcall(function()
    local si = tonumber(slot) or i
    local ci = tonumber(c) or 0
    local hp, ep = tonumber(healHp) or 0, tonumber(healEp) or 0
    mem.write8(G:addr("supplies") + si, cnt - 1)
    if hp > 0 then
      local cur, mx = G:at("charHp", ci + 1), G:at("charHpMax", ci + 1)
      mem.write16(G:addr("charHp") + 104 * ci, math.min(mx, cur + hp))
    end
    if ep > 0 then
      local cur, mx = G:at("charEp", ci + 1), G:at("charEpMax", ci + 1)
      mem.write16(G:addr("charEp") + 104 * ci, math.min(mx, cur + ep))
    end
  end)
  return { navigate = "inventory" }
end

function actions.invScroll(tab, top, delta, count)
  local _, p, d, cnt = tonumber(tab) or 1, tonumber(top) or 0, tonumber(delta) or 0, tonumber(count) or 0
  local maxTop = math.max(0, cnt - 5)
  local np = clamp(p + d, 0, maxTop)
  return { set = { itop = tostring(np) } }
end

-- Skill levels belong to the game (read from the character block); the +/- on the detail page only browses.
function actions.skillLevel()
  return nil
end

function actions.enterAlloc(c)
  local ci = tonumber(c) or 0
  local set = { alloc = "1", allocSel = "0" }
  for s = 0, 3 do set["p_" .. ci .. "_" .. s] = "0" end
  return { set = set }
end

function actions.allocMove(_, cur, dir)
  local sel = clamp((tonumber(cur) or 0) + (tonumber(dir) or 0), 0, 3)
  return { set = { allocSel = tostring(sel) } }
end

function actions.allocAdd(c, stat, cur, left)
  local ci, s, p, l = tonumber(c) or 0, tonumber(stat) or 0, tonumber(cur) or 0, tonumber(left) or 0
  if l <= 0 then return nil end
  local set = { allocSel = tostring(s) }
  set["p_" .. ci .. "_" .. s] = tostring(p + 1)
  return { set = set }
end

function actions.allocAccept(c, b0, b1, b2, b3, p0, p1, p2, p3)
  local ci = tonumber(c) or 0
  local ps = { tonumber(p0) or 0, tonumber(p1) or 0, tonumber(p2) or 0, tonumber(p3) or 0 }
  local spent = ps[1] + ps[2] + ps[3] + ps[4]
  local set = { alloc = "0" }
  for s = 0, 3 do set["p_" .. ci .. "_" .. s] = "0" end
  if spent > 0 and readState() then
    pcall(function()
      local pts = G:at("charPts", ci + 1)
      if spent > pts then return end
      local base = { "charStr", "charPow", "charEnd", "charSpd" }
      local tot = { "totStr", "totPow", "totEnd", "totSpd" }
      for s = 1, 4 do
        if ps[s] > 0 then
          mem.write8(G:addr(base[s]) + 104 * ci, G:at(base[s], ci + 1) + ps[s])
          mem.write16(G:addr(tot[s]) + 104 * ci, G:at(tot[s], ci + 1) + ps[s])
        end
      end
      mem.write32(G:addr("charPts") + 104 * ci, pts - spent)
    end)
  end
  return { set = set }
end

function actions.allocCancel(c)
  local ci = tonumber(c) or 0
  local set = { alloc = "0" }
  for s = 0, 3 do set["p_" .. ci .. "_" .. s] = "0" end
  return { set = set }
end

function actions.openSkill(idx)
  local i = tonumber(idx) or 0
  return { set = { skSel = tostring(i), skDetail = tostring(i) }, navigate = "skill_detail" }
end

function actions.equipOpen(slot)
  local s = tonumber(slot) or 1
  return { set = { eslot = tostring(s), erow = "0" }, navigate = "equip_list" }
end

function actions.equipPick(row)
  local r = tonumber(row) or 0
  return { set = { erow = tostring(r) }, navigate = "equip_confirm" }
end

function actions.equipOpenConfirm(count, row)
  local n, r = tonumber(count) or 0, tonumber(row) or 0
  if n <= 0 then return nil end
  return { set = { erow = tostring(r) }, navigate = "equip_confirm" }
end

function actions.equipMove(_, cur, count, delta)
  local n = tonumber(count) or 0
  if n <= 0 then return nil end
  local r = clamp((tonumber(cur) or 0) + (tonumber(delta) or 0), 0, n - 1)
  return { set = { erow = tostring(r) } }
end

-- Equipping and dropping stay in the game's own menu: the pack shows what is worn, it does not write gear.
function actions.equipApply()
  return { navigate = "equip" }
end

function actions.equipDrop()
  return { navigate = "equip_list" }
end

function actions.pickChar(idx)
  return { set = { c = tostring(tonumber(idx) or 0), alloc = "0" } }
end

function actions.stepChar(c, dir, roster)
  local ids = {}
  for v in tostring(roster or "0"):gmatch("%d+") do ids[#ids + 1] = tonumber(v) end
  if #ids == 0 then return nil end
  local pos = 1
  for i, v in ipairs(ids) do if v == (tonumber(c) or 0) then pos = i end end
  pos = (pos - 1 + (tonumber(dir) or 0)) % #ids + 1
  return { set = { c = tostring(ids[pos]), alloc = "0" } }
end

function actions.equipCancel()
  return { navigate = "equip_list" }
end

function actions.jMove(tab, top, delta)
  local t, p, d = tonumber(tab) or 0, tonumber(top) or 0, tonumber(delta) or 0
  local maxTop = t == 1 and 1 or 0
  local np = clamp(p + d, 0, maxTop)
  return { set = { jtop = tostring(np) } }
end

function actions.optRow(i)
  return { set = { optSel = tostring(tonumber(i) or 0) } }
end

function actions.optOpenCredits()
  return { set = { optSel = "3" }, navigate = "credits" }
end

function actions.optOpenSleep()
  return { set = { optSel = "4" }, navigate = "sleep" }
end

local OPT_FIELDS = { "optSfx", "optMusic", "optText" }

-- one step is 13 % of the bar; the game keeps 0..7
local function optStep(f, cur, steps)
  local name = OPT_FIELDS[f + 1]
  if not name or not readState() then return end
  local now = math.floor((tonumber(cur) or 0) / 13 + 0.5)
  local nv = clamp(now + steps, 0, 7)
  mem.write8(G:addr(name), nv)
end

function actions.optAdj(field, cur, delta)
  local f, d = tonumber(field) or 0, tonumber(delta) or 0
  optStep(f, cur, d > 0 and 1 or -1)
  return { set = { optSel = tostring(f) } }
end

function actions.optSelect(sel, v0, v1, v2)
  local s = tonumber(sel) or 0
  if s == 3 then return { set = { optSel = "3" }, navigate = "credits" } end
  if s == 4 then return { set = { optSel = "4" }, navigate = "sleep" } end
  if s < 0 or s > 2 then return nil end
  local vals = { tonumber(v0) or 0, tonumber(v1) or 0, tonumber(v2) or 0 }
  local cur = vals[s + 1]
  -- A in the game steps up and wraps from full back to zero
  if cur >= 91 then cur = -13 end
  optStep(s, cur, 1)
  return { set = { optSel = tostring(s) } }
end

function actions.creditsNext(credit)
  local c = tonumber(credit) or 0
  local n = c + 1
  if n >= #CREDITS then
    return { set = { credit = "0", optSel = "3" }, navigate = "options" }
  end
  return { set = { credit = tostring(n) } }
end

function actions.mapPan(kind, x, y, dx, dy)
  local nx = clamp((tonumber(x) or 0) + (tonumber(dx) or 0), 0, 39)
  local ny = clamp((tonumber(y) or 0) + (tonumber(dy) or 0), 0, 29)
  local set = {}
  if kind == "world" then
    set["mapWX"] = tostring(nx)
    set["mapWY"] = tostring(ny)
  else
    set["mapLX"] = tostring(nx)
    set["mapLY"] = tostring(ny)
  end
  return { set = set }
end

function actions.mapReset()
  return { set = { mapLX = "0", mapLY = "0", mapWX = "0", mapWY = "0" } }
end

function probe()
  if not G then return false, data:unsupported(game) end
  return G:probe()
end
