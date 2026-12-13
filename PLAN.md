# Biter_hive_AI

## Status and scope

v0.4.0 introduced optional hive routing and an independent attack wave multiplier. v0.4.1 sends reinforcements from nearby nests in short batches. v0.4.2 gives individual waves a short wait at their rally point. v0.4.3 exposes the native recruitment cap and pollution cost as separate map settings. The next AI milestone is a live test of adaptation after the player changes their defenses.

The goal is to make existing biter and spitter squads feel like a hive mind. One wave probes an approach, later waves remember where units died or defenses gave way, and the hive adapts when the player reinforces that approach. Start on Nauvis. Let Factorio continue to form waves, choose their units, and apply the existing pollution, spawning, and combat rules. Make the feature optional and off by default for the initial release.

- Mod source is in `biter-health/`. Its display title is **Factorio Quean biters**, its internal ID is `biter-health`, and the repository was at v0.3.5 during this research. The current mod handles unit health and the optional Quean tier at the data stage.
- The six supplied ZIPs are in `game_saves_for_testing/`. Treat them as inputs and copy them into a temporary test directory before running a trial. Keep saves, diagnostic logs, and generated packages out of feature commits.
- Tested with the locally installed Steam build of Factorio 2.1.25. It was located at `D:/Steam/SteamLibrary/steamapps/common/Factorio/bin/x64/Factorio.exe`.

## Research findings

The code review used the exact installed ZIPs in `%APPDATA%/Factorio/mods`. The module names below are paths inside those archives.

| Mod | Relevant behavior and takeaway |
| --- | --- |
| Rampant Fixed `2.03.08` | The closest match to the desired behavior. `libs/PheromoneUtils.lua` tracks signals by chunk and discounts the attraction of fortified areas based on nearby turrets and recent casualties. Death signals decay and victories can make an area more attractive. `libs/SquadAttack.lua` scores neighboring chunks and chooses movement orders. `libs/AIPlanning.lua` already reads evolution per surface to scale its broader planning. Use the idea of shared, fading combat memory in an independent implementation. [Rampant Fixed](https://mods.factorio.com/mod/RampantFixed) |
| Smart Enemies `10.9.20` | `lib/ai/pathing.lua` limits asynchronous path requests and checks detour length and whether a waypoint requires breaking an obstacle. `lib/ai/retreat.lua` tracks losses over a bounded combat window. `lib/ai/coordination.lua` queues nearby reinforcement when a turret falls. Use the path safeguards and breach reaction as design references. Adaptive resistance, raids, and wall changes are separate mechanics. [Smart Enemies](https://mods.factorio.com/mod/smart-enemy-ai) |
| More Enemies `1.0.2` | Its main lever is larger or more numerous groups. `scripts/service/attack-group-service.lua` checks paths before forming proactive groups and backs off after repeated path failures in a chunk. Backoff is useful when every approach to a sector is blocked. [More Enemies](https://mods.factorio.com/mod/more-enemies) |
| Armoured Biters Endgame Evolution Compatibility `1.0.5` | Adds and balances evolution-gated Snapper tiers. `data-updates.lua` changes prototypes and spawn weights. The runtime entry point exposes milestones. It is an example of progression by evolution, with little to borrow for squad tactics. [Compatibility mod](https://mods.factorio.com/mod/ArmouredBitersEndgameEvolutionCompatibility) |

Factorio exposes newly gathered groups, their commands and ownership, and an asynchronous pathfinder. A returned path can include waypoints that require destroying obstacles. Keep native unit movement and combat and use Lua to choose the approach. Treat route feasibility and combat risk as separate questions. [Group API](https://lua-api.factorio.com/latest/classes/LuaCommandable.html) · [Pathfinding API](https://lua-api.factorio.com/latest/classes/LuaSurface.html#request_path) · [Pathfinder waypoints](https://lua-api.factorio.com/latest/concepts/PathfinderWaypoint.html)

## Test results

### Controlled feasibility test

Two identical groups of 16 Medium Biters attacked a test arena with two crossings. The direct group died before touching the target. The manually routed group used the side crossing and destroyed the target at tick 939, about 15.7 seconds into the trial. It was eventually wiped out too. This established that Lua orders can change a battle outcome with the same units.

### Save compatibility

All six supplied saves loaded directly in Factorio 2.1.25 with the test mod set. The map versions below came from Factorio's load log. The evolution values are for Nauvis. All six original ZIPs passed a SHA-256 comparison against their initial contents after testing.

| Save | Saved with | Nauvis evolution | Use in testing |
| --- | ---: | ---: | --- |
| `Base4_64.zip` | 1.1.76 | 91.29% | Load and survey |
| `Base6_80.zip` | 1.1.100 | 92.79% | Load and survey |
| `Base7_50.zip` | 2.0.69 | 93.25% | Load and survey |
| `Base7_62.zip` | 2.0.77 | 96.24% | Late-game attack trials |
| `Base8_12.zip` | 2.0.77 | 68.90% | Mid-game attack trials |
| `Base9_09.zip` | 2.1.25 | 78.82% | Attack and reinforcement trials |

### Attacks on actual bases

Each trial started from a fresh copy. Within each save, waves used the same unit mix and size and staged about 42 tiles outside the selected wall sector. The harness gave the squads explicit attack orders. Each trial ran for about 60 game seconds or until the entire wave died. Other enemy AI mods were off so the harness controlled the tested waves. The isolated mod set enabled Space Age and its dependencies for the 2.x saves. The `Base8_12` and `Base9_09` runs also enabled the installed Fulgoran enemies mod and its graphics pack.

| Save and approach | Wave size | Attackers lost | Wall segments destroyed | Turrets destroyed | Production damage |
| --- | ---: | ---: | ---: | ---: | ---: |
| `Base8_12` east | 96 | 96 | 0 | 0 | 0 |
| `Base8_12` southwest | 96 | 96 | 0 | 2 | 0 |
| `Base9_09` east | 96 | 75 | 9 | 0 | 0 |
| `Base9_09` southeast | 96 | 64 | 80 | 0 | 0 |
| `Base9_09` southwest | 96 | 68 | 63 | 3 | 0 |
| `Base7_62` north | 144 | 133 | 34 | 0 | 0 |
| `Base7_62` west | 144 | 113 | 41 | 65 | 360 HP |

The 96-unit waves used Big Biters and Big Spitters. The 144-unit waves used Behemoth Biters and Behemoth Spitters. Both mixes used two biters for each spitter. On `Base7_62`, the west wave first damaged a production building about 45.6 seconds in. The designated core lab took zero damage.

For replay, stage each squad near the first coordinate, issue `attack_area` with a radius of 17 around the second, and follow it with an attack on the original test target.

| Save | Staging point → approach | Test target |
| --- | --- | --- |
| `Base8_12` | East `(134, -36)` → `(92, -36)` and southwest `(-133, 65)` → `(-103, 35)` | Assembling machine near `(-32.5, -35.5)` |
| `Base9_09` | East `(121, 23)` → `(79, 23)`, southeast `(81, 149)` → `(65, 111)`, and southwest `(-171, 105)` → `(-132, 89)` | Lab near `(28.5, 22.5)` |
| `Base7_62` | North `(-226, -241)` → `(-226, -199)` and west `(-587, -98)` → `(-545, -98)` | Lab near `(-225.5, -97.5)` |

### Reinforcement test on `Base9_09`

The southwest route had the highest initial score using damage to existing defenses divided by `1 + attacker losses`. I placed 21 gun turrets loaded with uranium rounds in that approach on a test copy and replayed the same 96-unit wave. It lost all 96 attackers by the 8.9-second sample, with zero damage to the original defenses. The southeast replay on the reinforced layout still destroyed 70 wall segments at a cost of 64 attackers.

The test rule ranked southwest first before the change, at 669.7 defense damage per adjusted casualty. After the change, southwest scored 0 and southeast scored 543.5. The east score of 176.1 was carried forward from its earlier trial. Routes were assigned by the harness and the ranking was calculated afterward. This validates the feedback signal to use when implementing the learning loop. It leaves live decisions and long-run balance to verify.

## v0.4.0 implementation

- On a `Base9_09` probe with pollution added to nearby nests, 13 native attack groups exposed `attack_area` at the gathering event. The save's attack-group cap was 200. Native groups ranged from 1 to 137 members in that run.
- A separate probe asked Factorio to form an expansion group. It reported `build_base` at gathering. The group later reported `attack_area` when it switched to combat. Eligibility uses the current native command, so the mod can leave the expansion order to Factorio and consider a later attack order independently.
- A 26-member native attack group accepted a reinforcement at the gathering event and remained autonomous. The optional multiplier uses that mechanism and leaves Deathworld map settings intact. The multiplier scales linearly from `1` at 35% evolution to the configured value at 100%, with at most 96 extra units per eligible wave. It defaults to `1`, accepts values up to `3`, and works independently of route choice.
- `biter-health/control.lua` handles group eligibility, reinforcement, and event attribution. It handles native hostile Nauvis biter and spitter groups with at least four members, including Queans. It also checks for Rampant, Rampant Fixed, and Smart Enemies before acting.
- `biter-health/hive_routes.lua` scores the direct approach and up to two flanks using distance, barriers, and nearby turrets with ammo, fluid, or power. The mod considers more waves for planning as evolution rises, keeps a limit of 12 pending path requests, and retains the native order when a result goes stale or the pathfinder is busy.
- From 60% evolution, observed casualties raise the cost of a sector and attributable turret or production kills lower it. Sector memory fades over ten in-game minutes. Route decisions and counters are available via `remote.call("biter-hive-ai", "get_stats")`.

### Native attack benchmarks

These headless Factorio 2.1.25 runs used a fresh copy of the same save for each setting. A temporary test mod added equal pollution to selected nests within each save to accelerate native wave formation. The health multiplier was `1`. The two settings use the natural groups that form during each run, so numbers and composition can diverge after combat starts. Treat the results as single-run observations.

To reproduce the pollution stimulus, add 3,000 pollution to each of up to four nests found within 55 tiles of each `Base9_09` marker `(81, 149)`, `(-24, -105)`, `(-223, 23)`, and `(121, 23)`. Use a 125-tile search around `(-587, -98)`, `(-226, -241)`, `(334, 0)`, and `(-364, 237)` for `Base7_62`. Deduplicate nests before adding pollution. The `Base9_09` harness also asked the engine to form an expansion group near `(145, -142)`. Space Age was enabled for both saves. Fulgoran enemies and its graphics pack were enabled for `Base9_09` only.

| Save and settings | Evolution at start | Duration | Native waves | Extra units | Redirects | Walls destroyed | Turrets destroyed | Average ms per tick |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `Base9_09` baseline | 78.82% | 5 min | 11 | 0 | 0 | 1 | 0 | 0.634 |
| `Base9_09` hive AI | 78.82% | 5 min | 12 | 0 | 1 | 5 | 0 | 0.678 |
| `Base9_09` wave multiplier `2` | 78.82% | 5 min | 8 | 376 | 0 | 2 | 0 | 0.620 |
| `Base9_09` hive AI + multiplier `2` | 78.82% | 5 min | 13 | 779 | 2 | 17 | 18 | 0.879 |
| `Base9_09` hive AI + multiplier `2`, evolution set to 25% | 25.00% | 4 min | 9 | 0 | 0 | 0 | 0 | 0.728 |
| `Base7_62` baseline | 96.23% | 4 min 10 s | 43 | 0 | 0 | 187 | 10 | 1.820 |
| `Base7_62` hive AI + multiplier `2` | 96.23% | 4 min 10 s | 41 | 3,617 | 0 | 193 | 10 | 1.967 |

No run destroyed a production building. On `Base9_09` the combined run recorded 1,596 attributable attacker losses and 18 defense kills. The 25% run included a native expansion group and had zero route plans or reinforcements. On `Base7_62`, 17 route plans left the original approaches in use. Use its successful west approach from the controlled test as a starting point for investigating the difference.

A separate check ran the packaged route scorer in Factorio with fixed paths. The direct route scored 96 versus 123.22 for the flank. Adding 45 casualties to each of two sectors on the direct route raised its cost to 186 at 80% evolution, enough for the flank to win. At 50% evolution and after the memory expired, the direct cost was 96 again. This verifies the scoring and decay. The live reinforcement test below still needs to verify that a later native group takes a different approach.

## v0.4.1 reinforcements from nests

The `Base9_09` probe sampled native groups every 120 ticks before they finished gathering. It saw an expansion group's `build_base` order during gathering. Attack orders became visible at the finished-gathering event in the sampled groups. A test recruit spawned beside a nest and assigned to a gathered group moved 21.6 tiles and came within 1.7 tiles of the original rally point. Some groups started moving while their recruits were still running over. [Gathering event](https://lua-api.factorio.com/latest/events.html#on_unit_group_finished_gathering) · [Joining a group](https://lua-api.factorio.com/latest/classes/LuaCommandable.html#add_member)

`hive_reinforcements.lua` selects nearby same-force nests that list the unit in their spawn roster and finds open ground beside a nest. It sends up to eight recruits every eight ticks, using up to four nests per unit type, with the original 96-recruit limit. Queued batches stop when the group changes orders or moves more than 16 tiles from the rally point. Recruits that have left the nest run to the rally point under a separate movement order. On arrival they join if the group is close enough and still on the same attack, including a flank assigned by this mod. The group keeps its own departure timing.

The first prototype assigned recruits directly to the group while they were still beside the nest. On `Base7_62`, many remained near the nest despite the engine reporting them as members. Giving each recruit a movement order first makes the approach visible and counts a recruit only when it reaches the rally area and joins. The following table records the direct-assignment prototype for comparison.

| Save and settings | Reinforced waves | Recruits that joined | Most recruits in one wave | Redirects |
| --- | ---: | ---: | ---: | ---: |
| `Base9_09`, multiplier `2` | 5 | 263 | 88 | 0 |
| `Base9_09`, hive AI + multiplier `2` | 7 | 394 | 87 | 1 |
| `Base9_09`, hive AI + multiplier `2` at 25% evolution | 0 | 0 | 0 | 0 |
| `Base7_62`, hive AI + multiplier `2` | 38 | 3,129 | 96 | 1 |

The test mod saw every joined recruit appear within six tiles of a nest with a matching spawn roster. The early cutoff run formed eight native attack waves with zero recruits. The combined runs counted one wall and zero turrets destroyed on `Base9_09`, and 119 walls and 12 turrets destroyed on `Base7_62`. This round validates spawning and group membership. The natural wave sequences varied substantially from v0.4.0, so a matched-wave comparison would be needed to isolate an effect on combat strength.

The explicit movement version was tested with an instrumented package that recorded each spawn location and again with the uninstrumented v0.4.1 package. In the five-minute combined `Base9_09` run, all 345 recruits emerged within six tiles of a matching nest and 242 reached the rally and joined across seven waves. Of the 219 successful recruits that started at least 12 tiles from the rally point, 217 recorded at least six tiles of movement before joining. The instrumented and uninstrumented runs measured the same group counts and combat outcomes.

On `Base7_62`, all 2,975 recruits emerged within six tiles of a matching nest. A total of 1,495 reached and joined 35 waves. Of the 1,455 successful recruits starting at least 12 tiles away, 1,449 moved at least six tiles before joining. The run counted 272 walls, 31 turrets, and one production-class building destroyed. The biggest individual wave received 71 recruits. Distance, travel failures, combat and departure timing can reduce the effective multiplier. The 25% evolution run again formed eight native attack waves with zero reinforcements.

## v0.4.2 wait at the rally point

The map-wide gathering and late-member settings apply to all native groups. In a `Base9_09` probe, a finite stop issued as a temporary distraction held an individual group in place while preserving its original attack order and native ownership. Replacing the temporary stop with a one-tick stop released it. For comparison, calling `set_autonomous()` after explicitly reissuing the attack cleared the order in the probe. [Unit group map settings](https://lua-api.factorio.com/latest/concepts/UnitGroupMapSettings.html) · [Group command API](https://lua-api.factorio.com/latest/classes/LuaCommandable.html#set_distraction_command)

The mod applies the temporary stop only after it has a reinforcement roster and an eligible native attack group. It releases the hold as soon as the batches and their arrivals are resolved, with a 12-second maximum. The original attack remains in place. Hive route choice can run once the wait ends. Recruits that are still on the way at the deadline can catch the group while it remains near their rally point. Changing the multiplier releases active holds and cancels unsent batches.

On the packaged build in `Base9_09` at 78.82% evolution and a maximum multiplier of `2`, seven groups waited and resumed their original attack orders. All were autonomous during the hold and none moved its rally point more than eight tiles. One released early and the longest observed hold was 716 ticks. Of 195 recruits that joined, 180 joined during the hold and 15 caught the wave afterward. At 25% evolution, all eight native attack waves proceeded with zero holds and zero reinforcements. The test held the map-wide minimum gathering and late-member settings constant.

With the lighter `1.15` maximum multiplier and hive routing disabled, five waves held and all released early. All 33 recruits joined before release. The longest hold was 676 ticks.

On `Base7_62` at 96.23% with both features active and a maximum multiplier of `2`, 38 groups waited and 37 released before the benchmark ended. All 37 retained their original attack at release. The longest observed hold was 720 ticks. Of 1,779 recruits that joined, 1,721 joined during the hold and 58 caught the wave afterward. The run counted 215 wall segments and 11 turrets destroyed. These are native wave runs with independent encounter sequences.

## Native attack group size research

The **Evolution group size factor** under **Enemy expansion** scales settler parties. The Factorio 2.1.25 base definitions use a random settler size multiplied by the expansion size factor raised to the evolution factor. Enemy-base frequency and size in the map generator control generated nest density and cluster size. [Expansion API](https://lua-api.factorio.com/latest/concepts/EnemyExpansionMapSettings.html) · [2.1.25 map definitions](https://github.com/wube/factorio-data/blob/2.1.25/base/prototypes/map-settings.lua)

For pollution attacks, nests maintain a supply of units under their spawn cooldown, owned-unit limits, and nearby density checks. Pollution reaching a nest pays to send units to a rally point. Evolution influences which units the nests spawn, so it also influences recruitment costs and slot usage through the mix of units. The 2.1.25 gathering timer defaults to one to ten minutes, with up to two additional minutes for stragglers. In these tests the engine also finished gathering full groups before the configured minimum timer. [Pollution and recruitment](https://wiki.factorio.com/Pollution#Native_life) · [Group settings API](https://lua-api.factorio.com/latest/concepts/UnitGroupMapSettings.html)

| Tier | Slots per unit | Base pollution per biter | Base pollution per spitter |
| --- | ---: | ---: | ---: |
| Small | 1 | 4 | 4 |
| Medium | 1 | 20 | 12 |
| Big | 2 | 80 | 30 |
| Behemoth | 3 | 400 | 200 |

These are the stock 2.1.25 prototypes. `ai_settings.size_in_group` sets the slots per unit at prototype load. `absorptions_to_join_attack` sets the unit's pollution cost at prototype load. The Deathworld preset sets the global attack pollution cost multiplier to `0.5` and keeps the default attack-group cap of `200`. The cost of recruiting one stock Behemoth Biter on Deathworld is therefore 200 pollution. [2.1.25 enemy prototypes](https://github.com/wube/factorio-data/blob/2.1.25/base/prototypes/entity/enemies.lua) · [Deathworld preset](https://github.com/wube/factorio-data/blob/2.1.25/base/prototypes/map-gen-presets.lua#L44-L73) · [Unit slot API](https://lua-api.factorio.com/latest/types/UnitAISettings.html#size_in_group)

At runtime, `game.map_settings.unit_group.max_unit_group_size` sets the slot threshold for filling native attack groups. Actual headcount also depends on available recruits and assembly time. `min_group_gathering_time` and `max_group_gathering_time` change the time available for assembly. `game.map_settings.pollution.enemy_attack_pollution_consumption_modifier` changes the recruitment cost. The settings apply across the map. A separate data-stage override can target a specific unit prototype's cost or slot usage. [Map settings API](https://lua-api.factorio.com/latest/classes/LuaGameScript.html#map_settings) · [Pollution settings](https://lua-api.factorio.com/latest/concepts/PollutionMapSettings.html#enemy_attack_pollution_consumption_modifier)

### Factorio 2.1.25 tests on `Base7_62`

Each five-game-minute run loaded a fresh copy at 96.23% Nauvis evolution with Space Age and a temporary measurement mod. The Quean mod and its reinforcements were absent. The test mod changed the indicated native settings, added identical pollution to 11 distinct chunks containing nests, then counted group heads when a native attack finished gathering. It added 3,000 pollution per chunk at start and 2,000 every 600 ticks. Selection used the four `Base7_62` markers from the earlier native benchmark, with up to four nests found within 125 tiles of each marker and deduplication by chunk. The harness counted `build_base` orders independently and did not add units or issue orders. These five-minute runs include waves already gathering when the save was loaded.

| Native settings | Attack waves | Median heads per wave | Largest wave | Total attacker assignments |
| --- | ---: | ---: | ---: | ---: |
| Cap 50, stock unit slots | 133 | 24 | 29 | 3,148 |
| Cap 50, all eight stock units use one slot | 88 | 50 | 50 | 4,356 |
| Cap 200, Deathworld baseline | 45 | 95 | 108 | 4,190 |
| Cap 400, Deathworld pollution cost | 26 | 189.5 | 196 | 4,521 |
| Cap 400, pollution cost multiplier `0.25` | 26 | 187.5 | 200 | 4,467 |
| Cap 400, minimum gathering timer 2.5 min | 24 | 188.5 | 195 | 4,210 |

With the same pollution stimulus, raising the cap from 200 to 400 roughly doubled typical wave headcount and reduced the number of waves in the five-minute window. The runs had similar total attacker assignments. Under this sustained pressure the lower pollution cost reduced the median assembly time of newly created groups at cap 400 from about 56 seconds to 36 seconds, while the median headcount stayed close to 190. Raising the minimum timer did little to headcount in this scenario. These results describe one highly polluted late-game save, and native wave sequences and base damage can diverge after combat starts.

A separate 10,500-tick replay of the baseline recorded the actual slot total for newly created groups. Of 29 such attacks, 25 finished gathering before the configured 3,600-tick minimum. All 25 had 200 to 202 slots filled. One finished after 912 ticks with 94 units using 201 slots. The small excess is consistent with admitting a whole unit when a group is near the threshold. This confirms that the cap is measured in slots and that a full group can finish gathering well ahead of its timer.

The cap is the direct lever for an evolution-scaled native option. An eventual curve could start at the save's current value and increase as Nauvis evolves, using the engine's own recruits and groups. Gathering intervals and recruitment cost are independent controls that also affect attack timing.

### v0.4.3 runtime settings

- **Native attack group cap** is a fixed slot count, with `0` using the map's original value.
- **Native attack pollution cost multiplier** is relative to the map value when the override is first applied. Changing it from `0.5` to `0.25` on Deathworld changes the effective cost from `0.25` to `0.125`. Returning to `1` restores the baseline.
- Both native controls apply at all evolution levels and can be used with the existing optional scripted wave multiplier. The mod records the map values in save storage. When resetting an override, it preserves an external change if the live value has diverged from the mod's last applied value.

A dedicated Factorio 2.1.25 test server loaded a copy of `Base7_62` with v0.4.2, saved it, and upgraded to the exact v0.4.3 archive. The upgrade preserved the default 200 slots and Deathworld's 0.5 cost. Live changes applied each setting independently, and a save created at 400 slots and 0.125 effective cost retained both values after reload. Reset restored 200 slots and 0.5. After simulating external changes to 325 slots and 0.4, reset preserved those external values. The test also verified that the engine accepted a zero cost factor.

The exact v0.4.3 archive reproduced the previous five-minute native benchmark using the default options and then a 400-slot cap with a `0.5` cost factor. The median wave grew from 95 to 187.5 units and the number of waves changed from 45 to 26. The harness measured zero scripted reinforcements in both runs. The test save started at 96.23% Nauvis evolution and used the same pollution injection described above.

## Spitter target and firing-distance research

The stock spitter ranges in Factorio 2.1.25 are 13, 14, 15, and 16 tiles from Small through Behemoth. The v0.4.3 Quean Spitter has range 17 and inherits the Behemoth's distance behavior. Spitters measure range between entity bounding boxes. The ordinary gun turret has range 18 measured center to center, the laser turret has range 24 measured from its center to the target box, and the flamethrower has maximum range 30. Wall-to-turret spacing and entity size determine whether a spitter that can hit a wall is also within turret reach. [Spitter prototypes](https://github.com/wube/factorio-data/blob/2.1.25/base/prototypes/entity/enemies.lua#L495-L697) · [Stock range constants](https://github.com/wube/factorio-data/blob/2.1.25/base/prototypes/entity/enemy-constants.lua#L85-L88) · [Range modes](https://lua-api.factorio.com/latest/types/RangeMode.html) · [Turret prototypes](https://github.com/wube/factorio-data/blob/2.1.25/base/prototypes/entity/turrets.lua)

The API describes `min_attack_distance` as part of the range from which an attacker can choose a stopping distance. The four stock spitters and the Quean use 10 for this field. `attack` sets a specific target and `attack_area` orders a squad to attack an area. Ordinary `by_enemy` distraction can redirect the attack toward closer enemies. Military units and buildings attract targeting priority in normal combat, and walls can take direct hits or acid splash. [Attack parameters](https://lua-api.factorio.com/latest/concepts/AttackParameters.html) · [Group and unit commands](https://lua-api.factorio.com/latest/concepts/Command.html) · [Native defense behavior](https://wiki.factorio.com/Enemies#Defense)

### Controlled spitter tests

The 2.1.25 headless harness loaded a disposable `Base7_62` copy with v0.4.3, the Quean startup setting enabled, and shared health multiplier at `1`. It placed independent lanes on a new surface. Each had a 37-segment wall, with the spitter starting 34 tiles across the wall line. Gun turrets used piercing ammunition. Laser turrets had a working electric network. The harness recorded the first shot and first acid damage on walls and turrets over about 22 seconds. The positions in this table are center-to-center measurements.

| Case | Repeats | What happened |
| --- | ---: | --- |
| Behemoth explicitly ordered to attack a wall near a gun turret | 5 | Fired from 16.6 tiles from the wall and 19.1 from the gun. No gunfire in these lanes. |
| Behemoth explicitly ordered to attack the gun in the same layout | 4 | Stepped to 17.0 tiles from the gun to fire. All four spitters took return fire. |
| Quean ordered to attack a wall with a gun farther behind it | 5 | Fired from 17.6 tiles from the wall and 24.1 from the gun. No gunfire. |
| Behemoth ordered to attack a wall with a powered laser behind it | 4 each | The laser hit every spitter at the 23.1-tile firing position. The laser with a larger setback could not hit the spitter at 28.1 tiles. |
| Three Behemoth Biters and one Behemoth Spitter ordered to attack an area behind the wall | 10 | Acid hit the gun turret first in all ten lanes. The turret fired at the melee units. |
| Same mixed composition with the spitter ordered separately to attack the wall | 4 | The spitter hit the wall first from 23.1–23.2 tiles from the gun. The melee group engaged the turret in all four lanes. |

The lone cases used explicit targets with distraction disabled. The mixed squads used the same `attack_area` command and `by_enemy` distraction as an ordinary area attack. The temporary comparison also set `min_attack_distance` equal to maximum range for Behemoth and Quean spitters. It produced the same firing positions and combat observations in these lanes. This suggests that target selection and group orders are the levers to investigate first for this behavior.

### Native waves on `Base7_62`

In an 11,200-tick replay of the native Deathworld case at 96.23% evolution, the harness tracked the stock spitters assigned to 39 attack waves. Of the 152 spitters with attributable first acid damage, 117 hit only walls on the first damage tick, 30 hit a wall and another entity, and five hit other entities alone. For the 147 whose first acid damage included walls, the median distance from the spitter to the nearest wall it damaged was 1.94 tiles. A second run instrumented launch positions. It reproduced the same damage counts and matched all 147 wall impacts to a recent launch by the same spitter, with a median launch distance of 1.94 tiles from a damaged wall. Twenty-one of those spitters took player damage within two seconds of the first hit. Acid can splash onto other entities. These counts describe the first observed damage and omit events that could not be tied to a tracked spitter.

### Possible hive behavior

At higher evolution, test giving a few spitters separate wall targets only when they can reach a firing point outside the combined ranges of ready turrets. Use actual turret range modes and collision footprints, and allow for powered, loaded, and fueled defenses. Retain the melee squad's native objective and its route. If a safe shot opens a useful breach, have the spitters reassess and rejoin. Compare breach time, attacker survival, turret losses, and production reached against an equal native wave. A safe wall attack can preserve spitters, while choosing a turret first can still be effective when melee units draw fire.

## Design and remaining work

### 1. Observe and classify native squads

The runtime checks intent and ownership in `on_unit_group_finished_gathering`. Groups with unknown intent keep their native orders. If future tests miss an important class of attacks, inspect whether the engine sets their attack command after gathering and whether a short delayed recheck would help. [Group event](https://lua-api.factorio.com/latest/events.html#on_unit_group_finished_gathering) · [Command types](https://lua-api.factorio.com/latest/concepts/Command.html)

### 2. Choose reachable approaches

Keep the native target as the starting point. For a managed squad, evaluate the direct approach and a small set of lateral waypoints near its current objective. Check reachability with `LuaSurface.request_path` using a representative unit's collision bounds. Limit the number of candidate requests and total pending requests. Use path length and required destruction as costs, and retain the current command if the pathfinder is busy, the results are stale, or no better route is available.

Estimate exposure using recent combat and nearby defenses. Count usable coverage along the approach when information is available. Include overlapping turret ranges, walls, water and cliffs, and firing readiness where it can be sampled cheaply. A low turret count at the first wall can still hide a tougher second line. Use sparse local queries around actual squads and decisions. A production version needs a bounded workload on bases with thousands of turrets or tens of thousands of walls.

### 3. Share what waves learn

Keep a small, fading record per surface, attacking force, and approach sector. A 32-tile chunk is a reasonable starting unit for sharing outcomes, with the pathfinder handling finer terrain and openings. Track squad casualties, how far the group got, and meaningful damage to defenses or production. Keep turret destruction and breaches distinct from repeatedly damaging a repaired wall. Attribute events to the managed units where Factorio provides a valid cause. Retain the last observation tick and reduce the confidence of stale records so previously blocked approaches get tested again.

Combine path cost, recent losses, and successful progress when ranking routes. Try an alternate approach occasionally so the hive can learn about changed defenses. Keep squad-level cooldowns and a small penalty for repeatedly choosing the same sector. Issue short waypoint sequences when the benefit is clear. Start with one redirection per wave and release ownership or restore the native command on timeout, disable, or stale state as appropriate. Clean up completed groups, stale path requests, and old sector records. Verify that save/load retains the learning state and that multiplayer peers make the same decisions. [Damage, death, and AI completion events](https://lua-api.factorio.com/latest/events.html) · [Persistence and lifecycle](https://lua-api.factorio.com/latest/auxiliary/data-lifecycle.html)

### 4. Increase tactical complexity with evolution

The first three bands describe v0.4.0. Coordination at 85% is a future milestone. Evolution is read per surface using `LuaForce.get_evolution_factor(surface)`.

| Evolution | Behavior |
| --- | --- |
| Below 35% | Factorio directs the waves. |
| 35% to below 60% | A small share of native squads occasionally tries a reachable second approach. |
| 60% to below 85% | Shared combat memory influences more squads. Later waves avoid recent costly approaches and probe alternatives as old information fades. |
| 85% and up | Add coordination after the first three stages work. An existing nearby squad can exploit a fresh breach, or two existing squads can approach from different sides. |

[Per-surface evolution API](https://lua-api.factorio.com/latest/classes/LuaForce.html#get_evolution_factor)

## Resume here

1. Recreate an isolated headless harness in a temporary directory. Copy a save, supply separate `--config` and `--mod-directory` paths, and load it with `--benchmark`. Prior temporary fixtures were deleted after inspection. For an optional visual replay, use `--benchmark-graphics` and `game.take_screenshot()` in the test fixture. [Factorio command-line options](https://wiki.factorio.com/Command_line_parameters)
2. Repeat natural waves around the southwest and southeast of `Base9_09`. Fortify southwest during the run, then verify that observed failures make a subsequent wave choose and follow a different approach. Compare against identical turret changes with shared memory disabled so the experiment isolates learning from static turret scoring.
3. Inspect the `Base7_62` route candidates and check whether native goals let a wave discover its western approach. Record causes for rejected candidates and approach angles before tuning the scorer or considering more distant goals. Run matched, fixed-size waves to measure routing on its own. Use `Base8_12` for a test where both approaches can repel a wave.
4. Compare time to first defensive hit, attackers lost, walls and turrets destroyed, production reached, and game update time. Include blocked paths, a player repairing a breach, fuel or power changes, toggling the setting, save/reload, and another AI mod enabled. Add coordinated attacks after a live wave changes course in response to recent outcomes.
