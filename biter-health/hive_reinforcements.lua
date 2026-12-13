local routes = require("hive_routes")
local reinforcements = {}
local nest_search_radius = 48
local nests_per_unit_type = 4
local units_per_batch = 8

function reinforcements.prepare(group, order, members, count)
  local origin = group.position
  local candidates = {}
  for _, nest in ipairs(group.surface.find_entities_filtered{
    position = origin, radius = nest_search_radius, type = "unit-spawner", force = group.force,
  }) do
    candidates[#candidates + 1] = {nest = nest, distance = routes.distance(nest.position, origin)}
  end
  if #candidates == 0 then
    return
  end
  table.sort(candidates, function(a, b)
    if a.distance == b.distance then
      return a.nest.unit_number < b.nest.unit_number
    end
    return a.distance < b.distance
  end)

  local nests_by_unit = {}
  for _, candidate in ipairs(candidates) do
    for _, result in ipairs(candidate.nest.prototype.result_units or {}) do
      local nests = nests_by_unit[result.unit] or {}
      if #nests < nests_per_unit_type then
        nests[#nests + 1] = candidate.nest
        nests_by_unit[result.unit] = nests
      end
    end
  end

  local roster = {}
  local next_nest = {}
  for index = 1, count do
    -- Sample across the original wave to keep its mix of melee and ranged units.
    local source = members[1 + math.floor((index - 0.5) * #members / count)]
    local name = source.name
    local nests = nests_by_unit[name]
    if nests then
      local first = next_nest[name] or 1
      roster[#roster + 1] = {name = name, quality = source.quality.name, nests = nests, first = first}
      next_nest[name] = first % #nests + 1
    end
  end
  if #roster > 0 then
    return {group = group, order = order, origin = origin, roster = roster, next_unit = 1, sent = 0}
  end
end

local function spawn_position(source, wave, index, surface, force)
  for offset = 0, #source.nests - 1 do
    local nest = source.nests[1 + (source.first + offset - 1) % #source.nests]
    if nest.valid and nest.force == force then
      local p = nest.position
      local angle = math.atan2(wave.origin.y - p.y, wave.origin.x - p.x) + (index % 7 - 3) * 0.45
      local center = {x = p.x + 3.4 * math.cos(angle), y = p.y + 3.4 * math.sin(angle)}
      local position = surface.find_non_colliding_position(source.name, center, 2.5, 0.5)
      if position then
        return position
      end
    end
  end
end

function reinforcements.send_batch(wave, on_spawn)
  local group = wave.group
  local surface, force = group.surface, group.force
  local last = math.min(#wave.roster, wave.next_unit + units_per_batch - 1)
  for index = wave.next_unit, last do
    local source = wave.roster[index]
    local position = spawn_position(source, wave, index, surface, force)
    if position then
      local unit = surface.create_entity{name = source.name, force = force, position = position, quality = source.quality}
      if unit then
        on_spawn(unit)
      end
    end
  end
  wave.next_unit = last + 1
  return last == #wave.roster
end

return reinforcements
