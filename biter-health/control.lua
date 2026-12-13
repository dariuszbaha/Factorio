local routes = require("hive_routes")
local reinforcements = require("hive_reinforcements")
local native_attacks = require("native_attack_settings")
local units = require("units")

local ai_setting = "biter-health-hive-ai"
local wave_setting = "biter-health-hive-wave-multiplier"
local minimum_evolution = 0.35
local memory_evolution = 0.60
local max_reinforcements = 96
local reinforcement_rally_distance = 16
local reinforcement_update_interval = 8
local reinforcement_hold_time = 12 * 60
local reinforcement_travel_timeout = 60 * 20
local max_observed_groups = 16
local max_pending_paths = 12
local plan_timeout = 150
local observation_time = 3 * 60 * 60
local command = defines.command
local distractions = defines.distraction
local known_units = {}
for _, unit in ipairs(units) do
  known_units[unit.name] = true
end

local other_ai = script.active_mods["RampantFixed"] or script.active_mods["Rampant"] or script.active_mods["smart-enemy-ai"]
local victories = {
  ["ammo-turret"] = 4, ["electric-turret"] = 4, ["fluid-turret"] = 4, ["artillery-turret"] = 4,
  ["assembling-machine"] = 6, ["furnace"] = 6, ["lab"] = 6, ["rocket-silo"] = 6,
}

local function initialize()
  storage.hive = storage.hive or {
    groups = {}, members = {}, paths = {}, memory = {}, reinforced = {}, group_count = 0, path_count = 0,
    stats = {
      attacks = 0, expansion_groups = 0, waves_scaled = 0, units_added = 0,
      plans = 0, redirects = 0, losses_observed = 0, victories_observed = 0, recent_routes = {},
    },
  }
  storage.hive.reinforcement_waves = storage.hive.reinforcement_waves or {}
  storage.hive.traveling_recruits = storage.hive.traveling_recruits or {}
  native_attacks.initialize()
end

local function cancel_paths(state, group_id)
  for request_id, request in pairs(state.paths) do
    if request.group_id == group_id then
      state.paths[request_id] = nil
      state.path_count = state.path_count - 1
    end
  end
end

local function owns_route(record, order)
  local first = order and order.commands and order.commands[1]
  return record and record.waypoint and first and first.type == command.go_to_location
    and first.destination and routes.distance(first.destination, record.waypoint) < 1
end

local function forget_group(state, group_id, release)
  local record = state.groups[group_id]
  local group = record.group
  if release and group.valid and owns_route(record, group.command) then
    group.set_autonomous()
  end
  cancel_paths(state, group_id)
  for _, number in ipairs(record.member_ids) do
    if state.members[number] == group_id then
      state.members[number] = nil
    end
  end
  state.groups[group_id] = nil
  state.group_count = state.group_count - 1
end

local function track_member(state, record, unit, group_id)
  local number = unit.unit_number
  record.member_ids[#record.member_ids + 1] = number
  state.members[number] = group_id
end

local function request_path(state, record, candidate, start, goal, radius, final_leg)
  local group = record.group
  local id = group.surface.request_path{
    bounding_box = record.unit.collision_box, collision_mask = record.unit.collision_mask,
    start = start, goal = goal, force = group.force, radius = radius, can_open_gates = false,
    pathfind_flags = {low_priority = true},
  }
  state.paths[id] = {group_id = group.unique_id, candidate = candidate, start = start, final_leg = final_leg}
  state.path_count = state.path_count + 1
  record.pending = record.pending + 1
end

local function same_attack(current, original)
  if not current or current.type ~= original.type then
    return false
  end
  if current.type == command.attack then
    return current.target == original.target and original.target.valid
  end
  return current.destination and routes.distance(current.destination, original.destination) < 1
end

local function continuing_attack(group, record, original)
  local current = group.valid and group.command
  return current and (owns_route(record, current) or (not group.is_script_driven and same_attack(current, original)))
end

local function holding_for_recruits(group)
  local order = group.valid and group.distraction_command
  return order and order.type == command.stop and order.ticks_to_wait == reinforcement_hold_time
    and order.distraction == distractions.by_damage
end

local function release_rally(wave)
  if wave.hold_deadline and holding_for_recruits(wave.group) then
    wave.group.set_distraction_command{type = command.stop, ticks_to_wait = 1, distraction = distractions.by_damage}
  end
end

local function forget_recruit(state, number, recruit)
  state.traveling_recruits[number] = nil
  local wave = recruit.wave
  if wave.pending then
    wave.pending = wave.pending - 1
  end
end

local function on_recruit_arrived(event)
  local state = storage.hive
  local recruit = state.traveling_recruits[event.unit_number]
  if not recruit or event.was_distracted then
    return
  end
  forget_recruit(state, event.unit_number, recruit)
  local unit, wave = recruit.unit, recruit.wave
  local group = wave.group
  if not unit.valid or not group.valid or event.tick > recruit.deadline
    or unit.force ~= group.force or unit.surface ~= group.surface
    or event.result ~= defines.behavior_result.success or routes.distance(unit.position, wave.origin) > 7 then
    return
  end
  local group_id = group.unique_id
  local record = state.groups[group_id]
  if not continuing_attack(group, record, wave.order) or routes.distance(unit.position, group.position) > 48 then
    return
  end

  local parent = unit.commandable.parent_group
  if not parent then
    group.add_member(unit)
    parent = unit.commandable.parent_group
  end
  if parent and parent.unique_id == group_id then
    if wave.sent == 0 then
      state.stats.waves_scaled = state.stats.waves_scaled + 1
    end
    wave.sent = wave.sent + 1
    state.stats.units_added = state.stats.units_added + 1
    if record then
      track_member(state, record, unit, group_id)
    end
  end
end

local function choose_route(state, record, tick)
  local group = record.group
  if record.pathfinder_busy or group.is_script_driven or not same_attack(group.command, record.original)
    or routes.distance(group.position, record.origin) > 32 then
    return
  end

  local direct = record.candidates[1]
  local alternative
  for index = 2, #record.candidates do
    local candidate = record.candidates[index]
    if candidate.cost and (not alternative or candidate.cost < alternative.cost) then
      alternative = candidate
    end
  end
  if not alternative then
    return
  end
  local exploring = group.unique_id % 8 == 0
  local threshold = exploring and 1.10 or 0.93
  if direct.cost and alternative.cost >= direct.cost * threshold then
    return
  end

  record.waypoint = alternative.waypoint
  group.set_command{
    type = command.compound, structure_type = defines.compound_command.logical_and,
    commands = {
      {type = command.go_to_location, destination = record.waypoint, radius = 4, distraction = distractions.by_damage},
      record.original,
    },
  }
  local stats = state.stats
  stats.redirects = stats.redirects + 1
  local recent = stats.recent_routes
  recent[#recent + 1] = {tick = tick, origin = record.origin, target = record.target, waypoint = record.waypoint,
    direct_cost = direct.cost, flank_cost = alternative.cost}
  if #recent > 12 then
    table.remove(recent, 1)
  end
end

local function on_path(event)
  local state = storage.hive
  local request = state.paths[event.id]
  if not request then
    return
  end
  state.paths[event.id] = nil
  state.path_count = state.path_count - 1
  local record = state.groups[request.group_id]
  record.pending = record.pending - 1
  if not record.group.valid or event.tick > record.plan_deadline then
    return
  end

  if event.try_again_later then
    record.pathfinder_busy = true
  end
  local candidate = request.candidate
  if event.path then
    local cost = routes.cost(record.group.surface, request.start, event.path, state.memory, record.evolution, event.tick)
    if request.final_leg then
      candidate.cost = (candidate.first_leg_cost or 0) + cost
    else
      candidate.first_leg_cost = cost
      request_path(state, record, candidate, candidate.waypoint, record.target, record.radius, true)
    end
  end
  if record.pending == 0 and settings.global[ai_setting].value then
    choose_route(state, record, event.tick)
  end
end

local function observe_group(state, group, order, members, evolution, tick)
  local target = order.destination or (order.target and order.target.valid and order.target.position)
  if not target or state.group_count >= max_observed_groups or state.groups[group.unique_id] then
    return
  end

  local record = {
    group = group, original = order, origin = group.position, target = target,
    radius = order.radius or 5, evolution = evolution, unit = members[1].prototype,
    deadline = tick + observation_time, member_ids = {}, pending = 0,
  }
  state.groups[group.unique_id] = record
  state.group_count = state.group_count + 1
  for _, unit in ipairs(members) do
    track_member(state, record, unit, group.unique_id)
  end

  local share = math.min(85, 20 + 100 * (evolution - minimum_evolution))
  if routes.distance(record.origin, target) < 30 or group.unique_id % 100 >= share
    or state.path_count > max_pending_paths - 3 then
    return
  end

  local direct = {}
  record.candidates = {direct}
  record.plan_deadline = tick + plan_timeout
  state.stats.plans = state.stats.plans + 1
  request_path(state, record, direct, record.origin, target, record.radius, true)
  for _, waypoint in ipairs(routes.waypoints(group.surface, members[1].name, record.origin, target)) do
    local candidate = {waypoint = waypoint}
    record.candidates[#record.candidates + 1] = candidate
    request_path(state, record, candidate, record.origin, waypoint, 3, false)
  end
end

local function update_rallies(event)
  local state = storage.hive
  for group_id, wave in pairs(state.reinforcement_waves) do
    local group = wave.group
    local attacking = continuing_attack(group, state.groups[group_id], wave.order)
    if wave.hold_deadline and attacking and holding_for_recruits(group)
      and event.tick < wave.hold_deadline and routes.distance(group.position, wave.origin) <= reinforcement_rally_distance
      and not wave.dispatched then
      wave.dispatched = reinforcements.send_batch(wave, function(unit)
        wave.pending = wave.pending + 1
        state.traveling_recruits[unit.unit_number] = {unit = unit, wave = wave, deadline = event.tick + reinforcement_travel_timeout}
        unit.commandable.set_command{
          type = command.go_to_location, destination = wave.origin, radius = 6, distraction = distractions.by_damage,
        }
      end)
    end
    if not wave.hold_deadline or not attacking or not holding_for_recruits(group) or event.tick >= wave.hold_deadline
      or routes.distance(group.position, wave.origin) > reinforcement_rally_distance or (wave.dispatched and wave.pending == 0) then
      release_rally(wave)
      state.reinforcement_waves[group_id] = nil
      if wave.hold_deadline and attacking and settings.global[ai_setting].value then
        local members = group.members
        if #members > 0 then
          observe_group(state, group, wave.order, members, wave.evolution, event.tick)
        end
      end
    end
  end
end

local function on_group_ready(event)
  local enabled = settings.global[ai_setting].value
  local multiplier = settings.global[wave_setting].value
  if other_ai or (not enabled and multiplier <= 1) then
    return
  end
  local group = event.group
  if not group.valid or group.is_script_driven or group.force.name ~= "enemy"
    or group.surface.name ~= "nauvis" or group.surface.peaceful_mode then
    return
  end
  local order = group.command
  if not order then
    return
  end
  local state = storage.hive
  if state.reinforcement_waves[group.unique_id] then
    return
  end
  if order.type == command.build_base then
    state.stats.expansion_groups = state.stats.expansion_groups + 1
    return
  end
  if order.type ~= command.attack and order.type ~= command.attack_area then
    return
  end
  local evolution = group.force.get_evolution_factor(group.surface)
  local members = group.members
  if evolution <= minimum_evolution or #members < 4 then
    return
  end
  for _, unit in ipairs(members) do
    if not known_units[unit.name] then
      return
    end
  end

  state.stats.attacks = state.stats.attacks + 1
  if multiplier > 1 and not state.reinforced[group.unique_id] and not group.distraction_command then
    state.reinforced[group.unique_id] = group
    local growth = (multiplier - 1) * (evolution - minimum_evolution) / (1 - minimum_evolution)
    local count = math.min(max_reinforcements, math.floor(#members * growth + 0.5))
    if count > 0 then
      local wave = reinforcements.prepare(group, order, members, count)
      if wave then
        wave.hold_deadline = event.tick + reinforcement_hold_time - event.tick % reinforcement_update_interval
        wave.evolution = evolution
        wave.pending = 0
        state.reinforcement_waves[group.unique_id] = wave
        group.set_distraction_command{type = command.stop, ticks_to_wait = reinforcement_hold_time, distraction = distractions.by_damage}
        return
      end
    end
  end
  if enabled then
    observe_group(state, group, order, members, evolution, event.tick)
  end
end

local function on_death(event)
  local state = storage.hive
  local entity = event.entity
  local recruit = entity.unit_number and state.traveling_recruits[entity.unit_number]
  if recruit then
    forget_recruit(state, entity.unit_number, recruit)
  end
  if state.group_count == 0 or entity.surface.name ~= "nauvis" then
    return
  end

  local group_id = entity.unit_number and state.members[entity.unit_number]
  if group_id then
    local record = state.groups[group_id]
    state.members[entity.unit_number] = nil
    if record.evolution >= memory_evolution and event.force and event.force.name == "player" then
      routes.remember(state.memory, entity.position, 1, 0, event.tick)
      state.stats.losses_observed = state.stats.losses_observed + 1
    end
    return
  end

  local cause = event.cause
  local value = victories[entity.type]
  if value and entity.force.name == "player" and cause and cause.valid and cause.unit_number then
    local attacking_group = state.members[cause.unit_number]
    local record = attacking_group and state.groups[attacking_group]
    if record and record.evolution >= memory_evolution then
      routes.remember(state.memory, entity.position, 0, value, event.tick)
      state.stats.victories_observed = state.stats.victories_observed + 1
    end
  end
end

local function release_all()
  local state = storage.hive
  for id in pairs(state.groups) do
    forget_group(state, id, true)
  end
end

local function cancel_reinforcements()
  local state = storage.hive
  for _, wave in pairs(state.reinforcement_waves) do
    release_rally(wave)
  end
  state.reinforcement_waves = {}
  state.traveling_recruits = {}
end

script.on_init(initialize)
script.on_configuration_changed(function()
  initialize()
  if other_ai or not settings.global[ai_setting].value then
    release_all()
  end
  if other_ai or settings.global[wave_setting].value <= 1 then
    cancel_reinforcements()
  end
end)
script.on_event(defines.events.on_unit_group_finished_gathering, on_group_ready)
script.on_event(defines.events.on_script_path_request_finished, on_path)
script.on_nth_tick(reinforcement_update_interval, update_rallies)
script.on_event(defines.events.on_ai_command_completed, on_recruit_arrived)
script.on_event(defines.events.on_entity_died, on_death, {
  {filter = "type", type = "unit"}, {filter = "type", type = "ammo-turret"},
  {filter = "type", type = "electric-turret"}, {filter = "type", type = "fluid-turret"},
  {filter = "type", type = "artillery-turret"}, {filter = "type", type = "assembling-machine"},
  {filter = "type", type = "furnace"}, {filter = "type", type = "lab"}, {filter = "type", type = "rocket-silo"},
})
script.on_nth_tick(120, function(event)
  local state = storage.hive
  for number, recruit in pairs(state.traveling_recruits) do
    if event.tick > recruit.deadline or not recruit.unit.valid or not recruit.wave.group.valid then
      forget_recruit(state, number, recruit)
    end
  end
  for id, record in pairs(state.groups) do
    if not record.group.valid or event.tick >= record.deadline then
      forget_group(state, id, true)
    elseif record.pending > 0 and event.tick > record.plan_deadline then
      cancel_paths(state, id)
      record.pending = 0
    end
  end
  if event.tick % 3600 == 0 then
    routes.prune(state.memory, event.tick)
    for id, group in pairs(state.reinforced) do
      if not group.valid then
        state.reinforced[id] = nil
      end
    end
  end
end)
script.on_event(defines.events.on_runtime_mod_setting_changed, function(event)
  native_attacks.on_setting_changed(event.setting)
  if event.setting == ai_setting and not settings.global[ai_setting].value then
    release_all()
  end
  if event.setting == wave_setting then
    cancel_reinforcements()
  end
end)

remote.add_interface("biter-hive-ai", {
  get_stats = function() return storage.hive.stats end,
})
