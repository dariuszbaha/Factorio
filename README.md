# Factorio Quean biters

Factorio Quean biters lets you set the maximum health of biters and spitters in Factorio 2.1 and add an optional late-game Quean tier. It only requires the base game.

## Features

- Set an exact HP value for each small, medium, big, and behemoth biter and spitter.
- Hover over a health setting's info icon to see that enemy's base max HP.
- Leave an individual field at `0` to use the shared multiplier. Any positive value overrides the multiplier for that enemy type.
- The multiplier ranges from `0.1` to `100` and defaults to `2`. Use `1` for the original health or `0.5` for half health on enemies that use the multiplier.

## Install

1. Close Factorio.
2. Copy a `biter-health` release ZIP into your Factorio `mods` folder. Keep the ZIP intact. To package a Git checkout, follow the build command below. [Factorio Wiki guide to installing mods](https://wiki.factorio.com/Modding#Mod_portal_(website))
3. If you're upgrading from an older version, move the older `biter-health` ZIP out of the `mods` folder.
4. Open Factorio, go to **Mods** from the main menu, and enable **Factorio Quean biters**.

Use the `mods` folder under your Factorio user data directory. These are the default locations. [Factorio Wiki guide to the user data directory](https://wiki.factorio.com/User_data_directory)

| Platform | Default mods folder |
| --- | --- |
| Windows | `%APPDATA%\Factorio\mods` |
| macOS | `~/Library/Application Support/factorio/mods` |
| Linux | `~/.factorio/mods` |

### Build a ZIP from Git

Run this from the repository root after committing the mod source. Use the version in [info.json](biter-health/info.json) in both the ZIP name and the folder prefix.

```sh
git archive --format=zip --prefix=biter-health_0.4.3/ --output=biter-health_0.4.3.zip HEAD:biter-health
```

## Configure enemy health

From the main menu, open **Settings → Mod settings → Startup** and find **Factorio Quean biters**. For example, enter `500` in **Big biter max health** and `15` in **Small biter max health**. Those two types will use the exact HP you entered, and any type with a `0` field will use the multiplier. Confirm your changes and restart Factorio to apply them. [Factorio Wiki guide to startup settings](https://wiki.factorio.com/Settings#Mod_settings)

## Quean enemies

Select **Enable Quean biters and spitters** in the startup settings and restart Factorio. The checkbox defaults to off. Queans use yellow Behemoth graphics at 110% scale. Their base health is 5,000 HP for the Quean Biter and 2,500 HP for the Quean Spitter. With a `0` in either health field, the shared multiplier applies. A positive value in the field sets that Quean's exact maximum HP.

The Quean Spitter deals 120 acid damage on impact and 720 acid damage per second from a fresh puddle. Both values are set by `spit.damage_modifier` in [queans.lua](biter-health/queans.lua).

Quean Biters spawn from biter nests and Quean Spitters from spitter nests. With the vanilla nest rosters, Queans account for 5% of spawns at 95% evolution, 15% at 99%, and 17% from 99.9% onward. The share removed from the v0.3.0 Quean curve goes to Behemoths. [Factorio spawn-weight documentation](https://lua-api.factorio.com/latest/types/UnitSpawnDefinition.html)

## Hive AI and attack wave size

In **Settings → Mod settings → Map**, enable **Biter hive AI** to let some native Nauvis attack waves try a less defended approach above 35% evolution. From 60% evolution, squads share fading memories of casualties and defenses they destroyed. Hive AI defaults to off.

**Maximum attack wave multiplier** is independent of route choice. It defaults to `1`, which uses the original wave sizes. The multiplier grows linearly from `1` at 35% evolution to your chosen value at 100%, with room for up to 96 added units per wave. At 80% evolution, a maximum of `2` gives a wave about 69% more units if there is room to place them. Use this with the Deathworld preset to increase late-game wave size while keeping that preset's map settings.

Reinforcements emerge in short batches beside nearby nests and run to the rally point. Eligible waves wait up to 12 in-game seconds for them, then resume the attack. Blocked routes, combat, and destroyed nests can still reduce the number of recruits that join.

Both options apply to native Nauvis biter and spitter attack squads. Rampant, Rampant Fixed, and Smart Enemies take priority when active.

## Native attack recruitment

Two more settings under **Mod settings → Map** change how Factorio assembles its own waves across the map, at every evolution level.

- **Native attack group cap** sets the number of recruitment slots. Small and Medium biters and spitters use one slot each, Big units use two, and Behemoths use three. Use `0` for the map's original cap. Deathworld normally uses 200 slots.
- **Native attack pollution cost multiplier** scales the map's existing cost of sending a unit to attack. Use `1` for the original cost. A value of `0.5` on Deathworld gives an effective multiplier of `0.25`, because Deathworld starts at `0.5`.

For larger native Deathworld waves, try a cap of `400` and a cost multiplier of `0.5`. Leave **Maximum attack wave multiplier** at `1` to use engine recruitment alone. The values apply live to the current map. Reset the two native options to `0` and `1` to restore the previous map values before removing the mod.
