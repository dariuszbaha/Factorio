local units = require("units")

local startup_settings = {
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
}

for index, unit in ipairs(units) do
  startup_settings[#startup_settings + 1] = {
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

data:extend(startup_settings)
