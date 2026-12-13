local routes = {}
local memory_lifetime = 10 * 60 * 60
local turret_types = {"ammo-turret", "electric-turret", "fluid-turret"}
local turret_weight = {["ammo-turret"] = 1, ["electric-turret"] = 2, ["fluid-turret"] = 3}

function routes.distance(a, b)
  return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

local function sector_key(position)
  return math.floor(position.x / 32) .. ":" .. math.floor(position.y / 32)
end

local function remaining_memory(entry, tick)
  return entry and math.max(0, 1 - (tick - entry.tick) / memory_lifetime) or 0
end

function routes.remember(memory, position, loss, success, tick)
  local key = sector_key(position)
  local entry = memory[key]
  local remaining = remaining_memory(entry, tick)
  memory[key] = {
    loss = math.min(60, (entry and entry.loss or 0) * remaining + loss),
    success = math.min(24, (entry and entry.success or 0) * remaining + success),
    tick = tick,
  }
end

function routes.prune(memory, tick)
  for key, entry in pairs(memory) do
    if tick - entry.tick >= memory_lifetime then
      memory[key] = nil
    end
  end
end

local function is_ready(turret)
  if not turret.active then
    return false
  end
  if turret.type == "ammo-turret" then
    local ammo = turret.get_inventory(defines.inventory.turret_ammo)
    return ammo and not ammo.is_empty()
  end
  if turret.type == "fluid-turret" then
    return turret.get_fluid_count() > 0
  end
  return turret.energy > 0
end

local function threat_at(surface, position)
  local threat = 0
  for _, turret in ipairs(surface.find_entities_filtered{
    position = position, radius = 36, force = "player", type = turret_types, limit = 48,
  }) do
    local attack = turret.prototype.attack_parameters
    local distance = routes.distance(turret.position, position)
    if attack and distance <= attack.range and distance >= (attack.min_range or 0) and is_ready(turret) then
      threat = threat + turret_weight[turret.type]
    end
  end
  return threat
end

function routes.waypoints(surface, unit_name, origin, target)
  local distance = routes.distance(origin, target)
  local forward_x = (target.x - origin.x) / distance
  local forward_y = (target.y - origin.y) / distance
  local offset = math.min(80, math.max(28, distance * 0.4))
  local setback = math.min(60, distance * 0.4)
  local waypoints = {}
  for _, side in ipairs({-1, 1}) do
    local candidate = {
      x = target.x - forward_x * setback - side * forward_y * offset,
      y = target.y - forward_y * setback + side * forward_x * offset,
    }
    local position = surface.find_non_colliding_position(unit_name, candidate, 12, 2)
    if position then
      waypoints[#waypoints + 1] = position
    end
  end
  return waypoints
end

function routes.cost(surface, start, path, memory, evolution, tick)
  local travel, barriers, threat, memory_cost, sample_count = 0, 0, 0, 0, 0
  local stride = math.max(1, math.ceil(#path / 9))
  local sectors = {}
  local previous = start
  for index, step in ipairs(path) do
    local position = step.position
    travel = travel + routes.distance(previous, position)
    previous = position
    if step.needs_destroy_to_reach then
      barriers = barriers + 1
    end
    if index % stride == 0 or index == #path then
      threat = threat + threat_at(surface, position)
      sample_count = sample_count + 1
      local key = sector_key(position)
      local entry = memory[key]
      if evolution >= 0.60 and entry and not sectors[key] then
        memory_cost = memory_cost + (entry.loss - entry.success) * remaining_memory(entry, tick)
        sectors[key] = true
      end
    end
  end
  -- Measure exposure per tile so two path legs are comparable with one direct path.
  local coverage = threat / math.max(1, sample_count)
  return travel * (1 + coverage * evolution / 12) + barriers * 3 + memory_cost
end

return routes
