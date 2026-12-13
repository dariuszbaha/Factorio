local units = require("units")

local mod_settings = {
  {
    type = "double-setting",
    name = "biter-health-multiplier",
    setting_type = "startup",
    order = "a",
    default_value = 2,
    minimum_value = 0.1,
    maximum_value = 100,
  },
  {
    type = "bool-setting",
    name = "biter-health-enable-queans",
    setting_type = "startup",
    order = "c",
    default_value = false,
  },
  {
    type = "bool-setting",
    name = "biter-health-hive-ai",
    setting_type = "runtime-global",
    order = "a",
    default_value = false,
  },
  {
    type = "double-setting",
    name = "biter-health-hive-wave-multiplier",
    setting_type = "runtime-global",
    order = "b",
    default_value = 1,
    minimum_value = 1,
    maximum_value = 3,
  },
  {
    type = "int-setting",
    name = "biter-health-native-attack-group-cap",
    setting_type = "runtime-global",
    order = "c",
    default_value = 0,
    minimum_value = 0,
    maximum_value = 4294967295,
  },
  {
    type = "double-setting",
    name = "biter-health-native-attack-pollution-cost",
    setting_type = "runtime-global",
    order = "d",
    default_value = 1,
    minimum_value = 0,
    maximum_value = 1,
  },
}

for index, unit in ipairs(units) do
  mod_settings[#mod_settings + 1] = {
    type = "double-setting",
    name = "biter-health-" .. unit.name,
    setting_type = "startup",
    order = string.format("%s-%02d", unit.quean and "d" or "b", index),
    default_value = 0,
    minimum_value = 0,
    maximum_value = 3.4028234663852886e38,
    localised_name = {"biter-health.unit-max-health", {"entity-name." .. unit.name}},
    localised_description = {"biter-health.unit-max-health-description", tostring(unit.base_health)},
  }
end

data:extend(mod_settings)
