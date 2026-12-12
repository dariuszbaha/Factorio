local units = require("units")
local multiplier = settings.startup["biter-health-multiplier"].value

if settings.startup["biter-health-enable-queans"].value then
  require("queans")
end

for _, unit in ipairs(units) do
  local prototype = data.raw.unit[unit.name]
  if prototype then
    local health = settings.startup["biter-health-" .. unit.name].value
    if health > 0 then
      -- Prototype health is a float, so keep tiny overrides from rounding to zero.
      prototype.max_health = math.max(health, 1.1754943508222875e-38)
    else
      local base_health = unit.quean and unit.base_health or prototype.max_health
      prototype.max_health = base_health * multiplier
    end
  end
end
