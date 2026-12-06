local Cpu = pack.require("degree_cpu")
local D = {}

-- BFGE v0 uses these routines in Memo (dispatch at 0x080CDE54).
local categories = {
  { "Shipment", 0x0CDEFC, 0x08616E24, 0x08602AD0 }, { "Fishing", 0x0CDF8C, 0x0860EC84, 0x086185A8 },
  { "Animals", 0x0CE030, 0x086F7248, 0x08602990 }, { "People", 0x0CE170, 0x086F7C48, 0x086F7CC8 },
  { "Cooking", 0x0CE25C, 0x0860DE04, 0x086180E8 }, { "Building", 0x0CE3E0, 0x08610D84, 0x084C0994 },
  { "Tools", 0x0CE698, 0x08613EC4, 0x086199E8 }, { "Letters", 0x0CE8A8, 0x08610504, 0x08618AA8 },
  { "Events", 0x0CE8D4, 0x086F87C8, 0x086F8A28 }, { "Heroine", 0x0CFB38, 0x086F7BA8, 0x086F7C28 },
}

local activeBase, job, rows, snapshot, failure

function D.reset()
  activeBase, job, rows, snapshot, failure = nil, nil, nil, nil, nil
end

local function withIcons(result)
  for _, row in ipairs(result or {}) do
    if row.index then
      local category = categories[row.index]
      row.icon = gfx.decode { tiles = category[3], palette = category[4], width = 16, height = 16 }
    end
  end
  return result
end

function D.rows(base)
  if base ~= activeBase then
    D.reset()
    activeBase = base
  end

  if not job then
    local model = mem.read(base, 0x3530)
    if model == snapshot then return withIcons(rows), failure end
    snapshot = model
    local scene = mem.u32(0x0300040C)
    job = { index = 1, total = 0, rows = {}, scene = scene, model = model }
  end

  -- Each refresh evaluates one consistent farm snapshot over several ticks.
  local remaining = 3600
  while remaining > 0 do
    local category = categories[job.index]
    if not job.step then
      job.step = Cpu.start(base, job.scene, job.model, category[2])
    end
    local ok, score, used = pcall(job.step, remaining)
    if not ok then
      log(score)
      job, rows, failure = nil, nil, "Farm Degree unavailable"
      return withIcons(rows), failure
    end
    if not score then break end
    remaining = remaining - used
    job.rows[#job.rows + 1] = { name = category[1], value = score .. " pts", index = job.index }
    job.total = job.total + score
    job.index, job.step = job.index + 1, nil
    if job.index > #categories then
      job.rows[#job.rows + 1] = { name = "Total", value = job.total .. " pts" }
      rows, job, failure = job.rows, nil, nil
      return withIcons(rows)
    end
  end
  return withIcons(rows), not rows and "Calculating Farm Degree…" or nil
end

return D
