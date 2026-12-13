local native_attacks = {}

local overrides = {
  ["biter-health-native-attack-group-cap"] = {
    section = "unit_group", field = "max_unit_group_size", default = 0,
  },
  ["biter-health-native-attack-pollution-cost"] = {
    section = "pollution", field = "enemy_attack_pollution_consumption_modifier", default = 1, relative = true,
  },
}

local function apply_setting(name, override)
  local values = storage.native_attack_settings
  local map_settings = game.map_settings[override.section]
  local current = map_settings[override.field]
  local choice = settings.global[name].value
  local previous = values[name]
  local owns_value = previous and current == previous.applied

  if choice == override.default then
    if owns_value then
      map_settings[override.field] = previous.baseline
    end
    values[name] = nil
    return
  end

  -- Keep recalculations relative to the original map value until another mod changes it.
  local baseline = owns_value and previous.baseline or current
  local target = override.relative and baseline * choice or choice
  if current ~= target then
    map_settings[override.field] = target
  end
  values[name] = {baseline = baseline, applied = map_settings[override.field]}
end

function native_attacks.initialize()
  storage.native_attack_settings = storage.native_attack_settings or {}
  for name, override in pairs(overrides) do
    apply_setting(name, override)
  end
end

function native_attacks.on_setting_changed(name)
  local override = overrides[name]
  if override then
    apply_setting(name, override)
  end
end

return native_attacks
