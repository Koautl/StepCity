# StepCity modernization and production implementation

This document describes the modern visual direction and the production systems now present in the repository. It supplements the broader product plan in `STEP_CITY_GAME_BLUEPRINT.md`.

## Product direction

The game should feel like a polished, cheerful mobile village builder: readable at a glance, tactile, colorful, layered, and alive. The implementation borrows general genre traits—an isometric town, chunky silhouettes, warm colors, clear resource feedback, rounded panels, and playful motion—while keeping StepCity's art, names, buildings, economy, and interaction design original.

The central promise remains:

> Move in the real world, receive a fair daily delivery, and use it to build a city that feels personal.

Health activity supports the game. It should never become a source of shame, social ranking, or pressure. Exact step totals remain private from friends.

## Visual design system

The modern presentation is defined in `src/ui/design_tokens.gd`.

### Shape language

- Large rounded cream panels sit above a saturated sky gradient.
- Borders use warm parchment and gold rather than neutral gray.
- Panels and buttons use consistent directional shadows for a raised, tactile feel.
- Primary actions use coral with a darker lower edge.
- Resource balances use compact pills with a resource-specific accent.
- Touch targets are at least 48 logical pixels.
- Disabled controls reduce saturation and contrast without disappearing.

### Color roles

- Coral: primary action and Strides.
- Gold: Coins, rewards, milestones, and celebratory emphasis.
- Blue: sky, water, information, and friend actions.
- Green: nature, completion, and collection-ready states.
- Violet: Gems, levels, and special progression.
- Cream and parchment: readable surfaces above the bright game world.

Important states use labels, shapes, and icons in addition to color.

### Isometric city

`src/ui/isometric_city_board.gd` replaces the flat prototype grid in the main and friend-city screens. It renders directly from deterministic save state and owns no economy logic.

Implemented presentation features:

- Diamond-grid world-to-screen and screen-to-world transforms.
- Layered floating island, grass, cliff faces, and water rim.
- Procedural building bodies, roofs, doors, windows, chimneys, flags, and level badges.
- Specialized renderers for cottages, civic halls, shops, trees, flower beds, benches, fountains, parks, ponds, groves, stalls, monuments, windmills, plazas, and lanterns.
- Soft shadows, highlights, ground details, flowers, sparkles, clouds, and a subtle vignette.
- Ambient citizens with deterministic movement.
- Resource-ready bubbles.
- Placement preview and selected-building feedback.
- Mouse drag, touch drag, wheel zoom, and two-finger pinch zoom.
- Read-only friend snapshots.
- Seasonal palette hooks and reduced-motion behavior.

The board keeps compatibility with the existing vertical-slice building IDs while resolving them to the richer v2 visual catalog.

### Original key art

`assets/art/stepcity_key_art_v1.png` is original StepCity onboarding art generated for this project. It depicts a warm hilltop town with a civic hall, bakery, fountain, cottages, gardens, and walkers. It is used as the onboarding hero image and is not copied from an existing game or franchise.

## Production architecture

The playable prototype still uses `StepCityState` so it remains stable and easy to run. The new domain layer is composed by `src/runtime/game_runtime_v2.gd`, allowing screens to migrate one at a time.

```mermaid
flowchart TD
    UI["Godot screens and isometric board"] --> Runtime["StepCityRuntime"]
    Runtime --> Economy["Wallet, inventory, progression"]
    Runtime --> City["Construction, production, placement, expansion, rating"]
    Runtime --> Engagement["Quests, achievements, daily rewards, season, tutorial"]
    Runtime --> Health["Step reconciliation"]
    Runtime --> Social["Friends, snapshots, social safety"]
    Runtime --> Platform["Save, offline sync, API, config, telemetry"]
    Health --> Native["HealthKit / Health Connect bridges"]
    Platform --> Server["Authenticated backend and ledger"]
```

### Economy and progression

- `resource_wallet.gd`: atomic multi-resource transactions, caps, reservations, idempotency, and audit history.
- `inventory_manager.gd`: stack capacity, goods, reservations, expiration, sales, and serialization.
- `progression_system.gd`: deterministic XP curve, level rewards, unlock discovery, and prestige-ready state.
- `economy_monitor.gd`: aggregate source/sink ratios, affordability, price index, and anomaly detection.

### City loop

- `content_catalog_v2.gd`: versioned buildings, recipes, districts, reactions, and seasons.
- `building_placement_validator.gd`: rotated footprints, occupancy, bounds, district locks, terrain, roads, and adjacency.
- `construction_manager.gd`: builder slots, queued builds and upgrades, cost reservations, cancellation refunds, offline completion, and speed-ups.
- `production_manager.gd`: per-building recipe queues, input reservations, offline completion, collection, cancellation, and rush costs.
- `city_expansion_system.gd`: ordered district requirements, costs, unlocks, and grid growth.
- `city_rating_system.gd`: five-star rating across population, prosperity, beauty, community, variety, activity, and planning.

### Engagement

- `quest_system_v2.gd`: deterministic daily and weekly sets, metric events, idempotency, rerolls, and seasonal points.
- `achievement_system.gd`: permanent tiered achievements, rewards, hidden discoveries, and profile showcase.
- `daily_reward_system.gd`: 28-day calendar, streaks, grace token, server-time support, and rollback detection.
- `season_pass_system.gd`: 30-tier free track plus a future cosmetic premium track with no gameplay power.
- `tutorial_director.gd`: restart-safe contextual chapters driven by real game events.
- `live_event_scheduler.gd`: validated time windows, safe modifier allowlist, banners, and combined event multipliers.

### Health and privacy

`step_reconciliation_service.gd` treats platform data as cumulative daily totals and converts only positive, previously unrewarded differences. It handles duplicate samples, lower corrections, delayed wearable updates, multiple sources, backfill limits, daily caps, and an append-only delivery audit.

The production server must remain authoritative for reward credit. Native tokens belong in Apple/Android secure storage and are intentionally excluded from game saves.

### Social

- Friend profiles expose city presentation fields, not health totals.
- City snapshots are bounded, versioned, cacheable, and presentation-only.
- Snapshot validation rejects wallet, step, health, email, token, device, and location fields.
- Friend visits are read-only.
- Reactions are selected from a positive curated list.
- Blocking, muting, reporting, rate limits, and safe-name validation are built into the client domain.
- Free-form chat is deliberately disabled.

### Persistence and connectivity

- `save_repository_v2.gd`: atomic replacement, checksums, three rolling backups, schema migration, recovery, size limits, and secret scanning.
- `offline_sync_queue.gd`: priority, dependencies, idempotency, retry with jitter, cancellation, expiration, and dead letters.
- `api_client_v2.gd`: typed routes, request IDs, authentication, token refresh, response limits, server time, safe caching, and normalized errors.
- `remote_config.gd`: validated typed defaults, clamped balance ranges, rollout buckets, experiments, cache expiration, and last-known-good fallback.
- `privacy_telemetry.gd`: explicit consent, event/property allowlists, forbidden private fields, batching, and no stable device identity.

### Presentation support

- `component_factory.gd`: reusable premium cards, resource pills, quest cards, friend cards, badges, modals, empty states, and catalog cards.
- `celebration_effects.gd`: bounded confetti, stars, coins, floating rewards, and reduced-motion fallbacks.
- `animation_director.gd`: semantic screen transitions, pop, pulse, shake, number counting, cancellation, and reduced motion.
- `audio_haptic_manager.gd`: semantic cue names, pooled playback, volume policy, and mobile haptics. Missing final audio assets fail quietly.
- `accessibility_manager.gd`: text scaling, contrast/color profiles, motion, haptics, captions, focus helpers, and simplified effects.
- `adaptive_quality.gd`: FPS and memory sampling with conservative visual budgets for mobile devices.
- `localization_service.gd`: launch copy lookup, interpolation, plural hooks, duration formatting, and translation coverage audits.
- `notification_planner.gd`: privacy-safe local notification plans, per-kind settings, quiet hours, deep links, and bounded scheduling.

## Implementation sequence from here

1. Replace the remaining legacy catalog and quest screens with v2 presenters using `StepCityComponents`.
2. Make `StepCityRuntime` the authoritative local composition root and migrate the existing save through `StepCitySaveRepository`.
3. Wrap the Swift HealthKit and Kotlin Health Connect readers as Godot plugins and test cumulative-day reconciliation on devices.
4. Expand the development server into authenticated profile, wallet, city snapshot, friend, safety, and cloud-save endpoints.
5. Move reward credit, purchases, construction, and online mutations to server-authoritative transactions.
6. Produce final building sprites or low-poly models, UI icons, animation frames, VFX textures, music, and semantic sound cues.
7. Add scalable content tooling so buildings, recipes, quests, seasons, and events are edited as validated data.
8. Run device performance, accessibility, privacy, recovery, and store-review test plans from `TESTING.md`.
9. Soft launch without PvP, tune retention and economy using consented aggregate telemetry, and verify health reward fairness.
10. Design PvP only after the cooperative city loop and social safety systems are stable. PvP rewards should not depend on raw activity totals.

## Definition of production-ready

The repository is a substantial foundation, not a shipped mobile service. Production release additionally requires:

- Signed native plugins and entitlements.
- Real authentication and account recovery.
- Server-authoritative wallets and anti-replay enforcement.
- Encrypted transport and secrets in platform secure storage.
- Cloud backup, conflict resolution, deletion/export workflows, and operational monitoring.
- Final licensed art, audio, fonts, privacy policy, terms, age rating, and store disclosures.
- Device coverage, load testing, accessibility review, security review, and incident procedures.

Until those milestones are complete, use the simulator and local friend fixture for development and demos.
