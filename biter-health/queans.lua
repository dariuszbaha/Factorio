local size_multiplier = 1.0
local dark_yellow = {0.64, 0.46, 0.05, 1}
local bright_yellow = {1, 0.89, 0.08, 0.85}

local function copy_quean(name, behemoth_name, order)
  local unit = table.deepcopy(data.raw.unit[behemoth_name])
  local corpse = table.deepcopy(data.raw.corpse[unit.corpse])
  corpse.name = name .. "-corpse"
  unit.name = name
  unit.order = order
  unit.corpse = corpse.name
  unit.factoriopedia_simulation = nil
  return unit, corpse
end

local biter, biter_corpse = copy_quean("quean-biter", "behemoth-biter", "b-a-e")
biter.icons = biter.icons or {{icon = biter.icon, icon_size = biter.icon_size}}
biter.icon = nil
for _, layer in ipairs(biter.icons) do
  layer.tint = {r = 1, g = 0.76, b = 0.42, a = 1}
end

local biter_scale = behemoth_biter_scale * size_multiplier
local bite = biter.attack_parameters
biter.run_animation = biterrunanimation(biter_scale, dark_yellow, bright_yellow)
bite.animation = biterattackanimation(biter_scale, dark_yellow, bright_yellow)
bite.ammo_type.action.action_delivery.target_effects.damage.amount = 180
bite.range = 1.5
bite.cooldown = 50
biter.water_reflection = biter_water_reflection(biter_scale)
for _, resistance in ipairs(biter.resistances) do
  if resistance.type == "physical" or resistance.type == "explosion" then
    resistance.decrease = 15
    resistance.percent = 10
  end
end

local spitter, spitter_corpse = copy_quean("quean-spitter", "behemoth-spitter", "b-b-e")
local spitter_scale = scale_spitter_behemoth * size_multiplier
local spit = spitter.attack_parameters
local stream = table.deepcopy(data.raw.stream["acid-stream-spitter-behemoth"])
stream.name = "acid-stream-quean-spitter"
for _, action in ipairs(stream.initial_action) do
  if action.type == "area" then
    action.radius = 2
  end
end

spitter.run_animation = spitterrunanimation(spitter_scale, dark_yellow, bright_yellow)
spit.animation = spitterattackanimation(spitter_scale, dark_yellow, bright_yellow)
spit.projectile_creation_parameters = spitter_shoot_shiftings(spitter_scale, spitter_scale * scale_spitter_stream)
spit.ammo_type.action.action_delivery.stream = stream.name
spit.range = 17
spit.cooldown = 100
-- The modifier sets acid damage on impact and per puddle damage tick.
-- A fresh puddle deals damage six times per second.
spit.damage_modifier = 120
spitter.water_reflection = spitter_water_reflection(spitter_scale)
for _, resistance in ipairs(spitter.resistances) do
  if resistance.type == "explosion" then
    resistance.decrease = 0
    resistance.percent = 60
  end
end

data:extend({
  biter,
  spitter,
  stream,
  add_biter_die_animation(biter_scale, dark_yellow, bright_yellow, biter_corpse),
  add_spitter_die_animation(spitter_scale, dark_yellow, bright_yellow, spitter_corpse),
})

-- Use the v0.3.0 total weights for vanilla nests so the other tiers keep their share.
local total_weight_at_99 = 0.9525
local total_weight_at_99_9 = 0.99525
local quean_curve = {
  {0.95, 0.61 * 0.05 / 0.95},
  {0.99, total_weight_at_99 * 0.15},
  {0.999, total_weight_at_99_9 * 0.17},
  {1, 0.17},
}
local behemoth_bonus = {
  {0.95, 0},
  {0.99, total_weight_at_99 * 0.05},
  {0.999, total_weight_at_99_9 * 0.03},
  {1, 0.03},
}

local function spawn_weight_at(points, evolution)
  local previous_evolution, previous_weight
  for _, point in ipairs(points) do
    local point_evolution = point.evolution_factor or point[1]
    local weight = point.spawn_weight or point[2]
    if point_evolution == evolution then
      return weight
    end
    if point_evolution > evolution then
      if not previous_evolution then
        return 0
      end
      local fraction = (evolution - previous_evolution) / (point_evolution - previous_evolution)
      return previous_weight + fraction * (weight - previous_weight)
    end
    previous_evolution, previous_weight = point_evolution, weight
  end
  return previous_weight or 0
end

local function add_behemoth_bonus(points)
  local breakpoints = {}
  for _, point in ipairs(points) do
    breakpoints[point.evolution_factor or point[1]] = true
  end
  for _, point in ipairs(behemoth_bonus) do
    breakpoints[point[1]] = true
  end

  local result = {}
  for evolution in pairs(breakpoints) do
    result[#result + 1] = {evolution, spawn_weight_at(points, evolution) + spawn_weight_at(behemoth_bonus, evolution)}
  end
  table.sort(result, function(left, right) return left[1] < right[1] end)
  return result
end

local spawners = data.raw["unit-spawner"]
for _, kind in ipairs({"biter", "spitter"}) do
  local roster = spawners[kind .. "-spawner"].result_units
  local behemoth_name = "behemoth-" .. kind
  for _, entry in ipairs(roster) do
    if entry.unit == behemoth_name then
      entry.spawn_points = add_behemoth_bonus(entry.spawn_points)
    elseif entry[1] == behemoth_name then
      entry[2] = add_behemoth_bonus(entry[2])
    end
  end
  table.insert(roster, {"quean-" .. kind, table.deepcopy(quean_curve)})
end
