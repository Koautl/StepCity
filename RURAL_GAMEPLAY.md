# StepCity rural gameplay implementation

This document describes the playable farm vertical slice, its player-facing loop, technical boundaries, balance model, and the safest path from local prototype to an online mobile game.

## Player fantasy

Walking grows the valley in two connected ways. Daily activity awards Strides for deliberate choices such as construction, expansion, and optional timer rushes. The farm supplies a second, slower economy: plant crops, care for animals, turn ingredients into crafted products, trade with the town, and use those rewards to open more land.

The design is original and uses the approachable readability of cozy mobile farming games without copying another game's characters, interface, assets, map, balance, or content.

## Complete playable loop

1. Place a rural building on an unlocked, cleared city parcel.
2. The building automatically registers with its authoritative farm system.
3. Plant crops or queue production; input costs are removed atomically.
4. Timers persist as Unix timestamps and finish while the game is closed.
5. Collect output into the capacity-limited Barn.
6. Spend goods on delivery orders, country-fair entries, animal feed, maker recipes, or roadside-market crates.
7. Earn Coins, Strides, farm XP, expansion materials, collection progress, and contract progress.
8. Use rewards to upgrade storage, improve buildings, and expand to new parcels.
9. Rearrange related buildings into efficient chains for small layout bonuses.

## Farm buildings

| Building | System | First purpose |
|---|---|---|
| Crop Field | Fields | Plant and harvest crops |
| Feed Mill | Makers | Produce feed for animals |
| Chicken Coop | Animals | Raise hens and collect eggs |
| Windmill | Makers | Turn wheat into flour |
| Cow Pasture | Animals | Raise cows and collect milk |
| Dairy | Makers | Produce cream, butter, and cheese |
| Sugar Mill | Makers | Refine sugarcane |
| Preserves Kitchen | Makers | Produce jam and sauce |
| Sheep Pen | Animals | Raise sheep and collect wool |
| Weaver's Loom | Makers | Produce yarn and textiles |
| Farm Kitchen | Makers | Prepare seasonal dishes |
| Goat Yard | Animals | Raise goats for goat milk |
| Sunflower Press | Makers | Press sunflower oil |
| Honeybee Garden | Animals | Produce honey and pollinate fields |

Buildings remain physical parts of the shared 16 × 16 city. Moving or upgrading one updates the matching farm field, machine, habitat, and layout analysis. Farm UI actions never create invisible duplicate buildings.

## Economy systems

### Crops

Fifteen crops unlock over 15 farm levels. Every crop defines its seed Coin cost, base growth time, base yield, XP, color, icon, and traits. Watering is free once per cycle and shortens the timer. Fertilizer and rushing are optional Stride sinks. Field levels improve time or yield, while crop mastery rewards repeated harvesting.

### Barn

The Barn is one shared, capacity-limited inventory for crops, feed, animal products, ingredients, and finished products. Additions and removals are atomic. Reservations prevent the same item from being committed to multiple future operations. Capacity upgrades use Coins and expansion tools. Overflow is bounded and explicit rather than silently deleting goods.

### Makers

Each production building owns a multi-slot queue. Inputs are consumed when a job is queued. Jobs can be waiting, active, or ready. Outputs remain claimable until the Barn has room. Weather, farm-level perks, building upgrades, and layout chains multiply production duration through clamped modifiers.

### Animals

Habitats have permanent animal capacity. Animals are purchased once, fed as a group, and produce goods on persistent timers. Petting is limited by local calendar day and raises affection. Affection and building upgrades reduce future cycle times. Output collection is atomic with Barn capacity.

### Delivery board

Six deterministic orders rotate without a network connection. Each order shows required, contributed, and player-owned quantities. Pinning preserves important orders; replacement has a cooldown and bounded Coin cost. Neighbor help shares requested goods only. Weekly movement adds a modest reward multiplier, never a competitive step leaderboard.

### Roadside market

Goods placed in a roadside crate leave the Barn as escrow. Price bounds prevent accidental zero pricing and obvious local exploits. A deterministic valley visitor and purchase time are generated from the listing. Advertising spends Strides to shorten the arrival time. Unsold goods can be cancelled or recovered; sold proceeds can be collected exactly once.

The visitor abstraction is deliberately replaceable. A future server can match real friends or public buyers while preserving listing states and UI contracts.

### Country fair

A three-day fair chooses a theme and accepted categories, features bonus goods, simulates friendly competitor scores, and offers seven claimable milestones. Entries permanently consume submitted goods. The system does not pretend simulated neighbors are live people.

### Valley stories

Three multi-stage contracts appear on the story board. Accepting a contract snapshots lifetime metric baselines. Only actions completed after acceptance count toward its current stage. Stage rewards must be claimed before the next stage begins, and final claims combine the stage and story-finale rewards.

### Collection book

Every produced good is recorded as a permanent discovery with lifetime quantity. Ten themed sets reward breadth. Four mastery tiers per item reward depth. Selling, delivering, feeding, or submitting a discovered good never erases discovery progress.

### Layout bonuses

The layout analyzer reads grid footprints and identifies connected fields and nearby production chains. Examples include Feed Mill → habitat, Field → Windmill → Bakery, Cow Pasture → Dairy, Sheep Pen → Loom, Bee Garden → Field, and nature beside habitats.

Bonuses are intentionally small and multiplicative. Current score can fall when buildings move, but best score and claimed milestones remain. This encourages attractive planning without making one layout mandatory.

## Progression and movement

Farm XP has 30 levels. Levels unlock crops, animals, and production buildings while applying small clamped efficiency perks. Four daily chores provide short sessions; eight ribbon tracks provide long goals.

Movement remains an enhancer rather than an energy gate:

- Steps award capped, idempotent Strides.
- Strides can rush timers or advertise goods, but waiting remains valid.
- Weekly movement adds at most a bounded delivery multiplier.
- Exact step totals are not shown to friends, visitors, orders, fairs, contracts, or telemetry.

## Save architecture

`StepCityState` is the only player-facing mutation boundary. It owns wallet values, buildings, expansion, and every rural subsystem. UI buttons call state wrappers; they do not modify dictionaries directly.

Save version 5 includes:

- Rural inventory and capacity.
- Field crop and timer states.
- Maker machines, queues, and jobs.
- Habitats, animals, affection, and timers.
- Delivery board and help state.
- Farm XP, chores, ribbons, and perks.
- Weather forecast and boosts.
- Country-fair theme, entries, points, and claims.
- Roadside listings, visitors, reputation, and proceeds.
- Valley story stages and metric baselines.
- Collection discoveries and mastery claims.
- Layout best score, synergies, and milestone claims.

Older saves initialize the missing rural sections without discarding the existing city, wallet, steps, or expansion state. Physical rural buildings are resynchronized after load.

## Offline rules

All timers store absolute completion times. Opening the farm polls fields, makers, animals, weather, fairs, and roadside sales. Polling is idempotent: a ready object stays ready, and rewards are granted only by an explicit collection transaction.

No offline action invents player input. Crops do not automatically replant, makers do not automatically consume new ingredients, animals do not automatically consume feed, and market proceeds do not enter the wallet until collected.

## UI structure

The Farm navigation destination contains horizontally scrollable tabs:

- Farm overview
- Fields
- Makers
- Animals
- Orders
- Market
- Stories
- Book
- Barn
- Fair
- Goals

Cards use native Godot Controls, original procedural glyphs, high-contrast status shapes, minimum touch sizes, portrait scrolling, and reduced-motion-compatible feedback. Crop fields and animal habitats also have dedicated isometric renderers and ready/timer badges in the city.

## Production hardening still required

The local prototype is intentionally not a secure online economy. Before cloud friends, trading, purchases, or PvP:

1. Make the server authoritative for wallet, listings, deliveries, rewards, and competitive state.
2. Use authenticated, idempotent transaction keys for every spend and grant.
3. Sign and version content balance; reject unsupported client versions.
4. Replace simulated roadside buyers only when real matching and moderation are operational.
5. Add cloud saves, conflict resolution, account export, and account deletion.
6. Rate-limit friend requests, market operations, help contributions, reactions, and reports.
7. Add fraud controls for impossible health deltas without penalizing legitimate wearable corrections.
8. Keep PvP optional and asynchronous; never make exact step totals the combat stat.
9. Complete native HealthKit and Health Connect Godot plugins on physical devices.
10. Commission a final original sprite or 3D asset library, audio, haptics, localization, and accessibility review.

## Recommended next milestone

Build one native Android Health Connect plugin first, backed by a staging reward endpoint. Keep the current simulator selectable in development builds. At the same time, replace the local friend fixture with authenticated read-only city snapshots. This validates the two riskiest boundaries—health ingestion and social data—without prematurely introducing trading or PvP.

See [TESTING.md](TESTING.md) for the automated command, rural acceptance checklist, device cases, and release gates.
