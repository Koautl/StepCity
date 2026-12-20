# StepCity modern playable prototype

StepCity is a mobile-first city builder where daily movement becomes **Strides**, a resource used to build and upgrade a persistent town. This repository contains a playable Godot 4 vertical slice, a polished original isometric presentation, production-oriented domain systems, native health foundations, a development API, and the full product blueprint.

![StepCity city view](docs/screenshots/city_ui_v2.png)

<details>
<summary>More screenshots</summary>

![Building interface](docs/screenshots/build_ui_v2.png)
![Valley expansion interface](docs/screenshots/expansion_ui_v2.png)

</details>

For a first look: install [Godot 4](https://godotengine.org/download/), open `project.godot`, and press **F6/F5**. No account, wearable, API key, or server is required to try the prototype.

| Area | Status |
| --- | --- |
| City building, farming, expansion, and local saves | Playable prototype |
| Step rewards | Simulated input; economy and tests implemented |
| Friend visits | Local example city, not live multiplayer |
| iOS/Android health data | Native service examples; Godot plugins not integrated |
| Online accounts, cloud saves, and PvP | Not implemented |

**Documentation:** [testing guide](TESTING.md) · [game blueprint](STEP_CITY_GAME_BLUEPRINT.md) · [expansion](EXPANSION_GAMEPLAY.md) · [farming](RURAL_GAMEPLAY.md) · [UI implementation](MODERNIZATION_IMPLEMENTATION.md) · [native health handoff](native/README.md) · [development server](server/README.md)

## What is playable now

- An animated 16 × 16 isometric valley with four starter parcels, twelve unlockable parcels, cliffs, water, clouds, citizens, foliage, resource bubbles, pan, and zoom.
- Five distinct land-unlock routes: earned supplies, walking milestones, landmark restoration, neighbor cooperation, and timed surveys.
- A playable parcel loop with deeds, stakes, tools, permit crafting, rotating supply-market offers, restoration jobs, rush choices, parcel mastery, landmarks, and deterministic clearable obstacles.
- A complete rural game loop with physical Crop Fields, 15 crops, five animal families, 25+ maker recipes, persistent timers, watering, rushing, animal affection, barn capacity, and 14 rural buildings.
- A six-slot delivery board with movement bonuses, pins, neighbor-help requests, rotating orders, a daily truck prize, and safe replacement rules.
- Seven-day farm weather, 30 farm levels, daily chores, long-term ribbons, country fairs, multi-stage valley stories, and offline roadside-market visitors.
- A collection book for 45+ goods plus placement synergies that reward connected fields, nearby input/output buildings, shaded habitats, and efficient production chains.
- Twenty-five immediately playable building types plus a validated v2 catalog of 30+ buildings, production recipes, districts, reactions, and seasons.
- Grid-aware placement with footprint validation.
- Building inspection, movement, rotation, and three upgrade levels.
- Coins, Strides, city XP, levels, costs, and passive building income.
- A tiered, capped step-to-Strides reward curve with idempotent daily crediting.
- A prototype step simulator that can model 0–20,000 daily steps.
- Five claimable quests.
- A read-only friend-city visit with safe preset reactions.
- Premium rounded panels, illustrated valley-map art, vector game glyphs, tactile bottom sheets, resource chips, depth, animation, contextual celebrations, original onboarding art, responsive portrait UI, and reduced-motion support.
- Production foundations for construction queues, production, achievements, seasons, inventory, expansion, tutorials, live events, accessibility, localization, notifications, and adaptive visual quality.
- Atomic versioned saves with checksums, rolling backups, migration, recovery, and privacy-safe export/import.
- Offline idempotent sync, token-aware API client, remote configuration, consent-gated telemetry, and economy monitoring.
- Privacy-safe friend profiles, read-only city snapshots, curated reactions, blocking, reporting, and social rate limits.
- A dependency-free development API plus an atomic PostgreSQL reward transaction.
- Native Swift HealthKit and Kotlin Health Connect service foundations.
- 642 Godot assertions plus 6 Node tests covering the city loop, expansion economy, full rural economy, persistence, UI composition, and production foundations.

The simulator is intentional. Desktop Godot cannot read Apple HealthKit or Android Health Connect. The `StepProvider` boundary allows native mobile providers to replace it without changing the city or economy systems.

## Prototype status

StepCity is a playable prototype, not a shipped mobile game. HealthKit and Health Connect readers are integration foundations and are not wired into a distributable mobile build. Friend visits use local example data; the development API is not production-authenticated or suitable for public deployment. PvP is a future idea, not an implemented feature. This project was developed with substantial AI assistance; its code and tests should be reviewed before production use.

## Run the game

Godot 4.4 or newer is recommended; this project is currently tested with Godot 4.7.

From a terminal in the repository:

```bash
godot --path .
```

Or open `project.godot` in the Godot editor and press **F6/F5**.

The game is designed for a 540 × 960 portrait viewport. It can be resized, but portrait is the intended mobile presentation.

## Play the loop

1. Finish the short onboarding.
2. Open **Daily activity**, change the simulated step count, and deliver Strides.
3. Open **Build**, choose a building, and tap a free tile.
4. Tap a placed building to upgrade, move, or rotate it.
5. Build a **Crop Field**, open **Farm**, plant wheat, water it, and harvest it into the barn.
6. Add a **Feed Mill** and **Chicken Coop** to make feed, purchase hens, and collect eggs.
7. Use the Farm tabs to send Orders, stock the Roadside Market, accept Stories, enter the Country Fair, and fill the Collection Book.
8. Place connected fields and related production buildings close together, then open **Book** to inspect active layout bonuses.
9. Tap the map button above the city to open the **Valley Map**. Select a bordering parcel and compare its available unlock routes.
10. Use **Make deed** to combine permit fragments, or open the expansion **Market** to trade for supplies.
11. After opening land, tap visible brush, logs, rocks, or ruins to start a clearing job and collect its rewards.
12. Open **Goals** to claim town goals, or **Friends** to visit Maya's read-only example city.

Save data is written through Godot's `user://` location under the StepCity application folder.

## Run tests

```bash
godot --headless --path . --script res://tests/test_runner.gd
```

In a restricted environment, point Godot's writable application directories to a temporary location:

```bash
XDG_DATA_HOME=/tmp/stepcity-godot-data \
XDG_CACHE_HOME=/tmp/stepcity-godot-cache \
XDG_CONFIG_HOME=/tmp/stepcity-godot-config \
godot --headless --path . --script res://tests/test_runner.gd
```

## Project layout

```text
project.godot
scenes/
  main.tscn
src/
  accessibility/  analytics/  config/  liveops/  localization/
  data/
    building_catalog.gd        # playable vertical-slice catalog
    content_catalog_v2.gd      # production content catalog
    plot_expansion_catalog.gd  # parcels, routes, milestones, resources
    expansion_content_v2.gd    # obstacles, landmarks, market offers
    rural_economy_catalog.gd   # crops, goods, animals, recipes, rural balance
  health/
    step_provider.gd
    simulated_step_provider.gd
    step_reconciliation_service.gd
  network/  notifications/  performance/  persistence/
  runtime/
    game_runtime_v2.gd
  social/
  systems/
    game_state.gd
    plot_expansion_service.gd
    parcel_obstacle_system.gd
    expansion_supply_market.gd
    parcel_mastery_system.gd
    landmark_restoration_system.gd
    farm_field_system.gd
    rural_inventory_system.gd
    rural_workshop_system.gd
    rural_animal_system.gd
    rural_delivery_board_system.gd
    rural_progression_system.gd
    rural_weather_system.gd
    country_fair_system.gd
    roadside_shop_system.gd
    farm_contract_system.gd
    farm_collection_book_system.gd
    farm_layout_bonus_system.gd
    resource_wallet.gd
    construction_manager.gd
    production_manager.gd
    quest_system_v2.gd
    achievement_system.gd
    ...
  ui/
    isometric_city_board.gd
    expansion_screen.gd
    expansion_market_screen.gd
    rural_hub_screen.gd
    game_glyph.gd
    modern_mobile_components.gd
    design_tokens.gd
    component_factory.gd
    celebration_effects.gd
  main.gd
assets/art/
  stepcity_key_art_v1.png
  stepcity_expansion_map_v2.png
tests/
  test_runner.gd
native/
  ios/HealthKitStepReader.swift
  android/HealthConnectStepReader.kt
server/
  migrations/001_initial_schema.sql
  src/economy.mjs
  src/server.mjs
  test/
STEP_CITY_GAME_BLUEPRINT.md
EXPANSION_GAMEPLAY.md
MODERNIZATION_IMPLEMENTATION.md
RURAL_GAMEPLAY.md
TESTING.md
```

## Architecture boundaries

- `StepCityState` owns save data and deterministic economy rules.
- `BuildingCatalog` owns data-driven buildings and quests.
- `StepCityIsometricBoard` renders and interacts with the city without owning currency or save state.
- `StepProvider` defines the narrow health boundary.
- `SimulatedStepProvider` supports the editor, demos, and automated tests.
- `main.gd` composes screens and translates player actions into state operations.
- `StepCityRuntime` composes the v2 wallet, progression, construction, production, quests, achievements, social, save, sync, configuration, and privacy services for incremental migration from the vertical slice.
- `native/` contains the platform services that the future Godot mobile plugins wrap.
- `server/` contains a runnable development API and the production database transaction.

The current save is local and authoritative only for the prototype. Before online friends or competitive features ship, currency and purchases must move to a transactional server ledger as specified in the blueprint.

## Run the development server

The server has no third-party package dependencies:

```bash
cd server
npm test
npm start
```

See [server/README.md](server/README.md) for its endpoints, development authentication header, and PostgreSQL migration. The Godot prototype intentionally stays local by default so it remains playable without a server process. See [TESTING.md](TESTING.md) for desktop, mobile, health-device, visual-regression, and backend test procedures.

## Native health milestone

For production mobile builds:

1. Create a Godot iOS plugin that implements the provider with HealthKit.
2. Request read access only to step count.
3. Query local-day cumulative totals.
4. Create a Godot Android plugin using Health Connect and `READ_STEPS`.
5. Return only a daily aggregate to GDScript.
6. Replace the direct local credit with an authenticated server sync.
7. Re-read today and the previous two days to handle late wearable synchronization.

Reusable native service code and the Godot singleton contract are documented in [native/README.md](native/README.md).

The detailed privacy, store-review, backend, data-model, and synchronization requirements are in [STEP_CITY_GAME_BLUEPRINT.md](STEP_CITY_GAME_BLUEPRINT.md).

## Current prototype limits

- The health source is simulated.
- Saves are local rather than cloud-backed.
- Maya is a local friend-city fixture rather than an online player.
- City structures and land obstacles use an original procedural isometric renderer, supported by original illustrated key art; a complete production sprite/3D asset library and final audio are still future art milestones.
- There is no chat, trading, PvP, real-money purchase, or location tracking.
- No exact step count is shared through the social UI.

These boundaries keep the vertical slice playable while preserving clean seams for the native and online milestones.
