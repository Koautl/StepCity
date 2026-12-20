# Testing StepCity

## Fastest way to play-test

1. Install Godot 4.4 or newer. The project is verified with Godot 4.7.
2. Open this folder in Godot by selecting `project.godot`.
3. Press **F6/F5**, or run:

   ```bash
   godot --path .
   ```

4. The game opens in a 540 × 960 portrait window.
5. Complete onboarding, open **Daily activity**, choose a simulated total, and deliver Strides.
6. Open **Build**, select a building you can afford, and tap a free isometric tile.
7. Tap a building to inspect it, then test upgrade, move, and rotate.
8. Place a **Crop Field**, open **Farm**, plant wheat, water it, and use Strides to rush one timer.
9. Build a **Feed Mill** and **Chicken Coop**, then test maker queues and animal care.
10. Open every Farm tab: Orders, Market, Stories, Book, Barn, Fair, and Goals.
11. Tap the map icon above the city, choose **Sunrise Acres**, and inspect its unlock routes.
12. Test expansion using one of the paths in the expansion checklist below.
13. Claim a completed goal and visit Maya's city from **Friends**.

Desktop uses the safe simulator because HealthKit and Health Connect are mobile-only.

## Resetting the prototype

Godot stores local data in its `user://` application directory. The least destructive reset is to run with a new temporary application-data folder:

```bash
XDG_DATA_HOME=/tmp/stepcity-fresh-data \
XDG_CACHE_HOME=/tmp/stepcity-fresh-cache \
XDG_CONFIG_HOME=/tmp/stepcity-fresh-config \
godot --path .
```

Use a different temporary folder name for another clean run. This preserves your normal save.

## Automated Godot tests

Run all game tests:

```bash
godot --headless --path . --script res://tests/test_runner.gd
```

In a restricted environment:

```bash
XDG_DATA_HOME=/tmp/stepcity-test-data \
XDG_CACHE_HOME=/tmp/stepcity-test-cache \
XDG_CONFIG_HOME=/tmp/stepcity-test-config \
godot --headless --path . --script res://tests/test_runner.gd
```

Expected result:

```text
PASS: 642 assertions
```

The suite covers the legacy playable loop and modern systems including:

- Reward curves and idempotent step credit.
- Catalog validation and rotated footprints.
- Atomic wallet spending, grants, reservations, and restore.
- Corrected and duplicated health totals.
- Daily/weekly quests and tiered achievements.
- Inventory capacity and reservations.
- Placement validation and nearest valid location.
- Privacy-safe city snapshots and forbidden-field rejection.
- Name safety, curated reactions, blocking, and rate limits.
- Offline queue retries and remote-config clamps.
- Daily rewards, season tiers, and district expansion.
- Live-event validation, tutorial progression, and localization.
- Isometric pan/zoom coordinate transforms.
- Main-scene creation and settings navigation.
- Sixteen-parcel adjacency, level gates, route availability, and five unlock paths.
- Walking milestone rewards, permit crafting, surveys, restoration jobs, and timer claiming.
- Deterministic obstacle spawning, costs, clearing, rushing, movement, and persistence.
- Supply-market offer generation, purchase limits, refreshes, and save restoration.
- Parcel mastery tiers, landmark repair, route recommendations, and parcel stories.
- Rural catalog consistency across 15 crops, 45+ goods, five animals, recipes, buildings, and unlock levels.
- Barn capacity, reservations, overflow safety, sales, upgrades, idempotency, and save restoration.
- Physical field registration, planting, level gates, water bonuses, timers, harvests, mastery, and upgrades.
- Multi-slot maker queues, ingredient consumption, waiting/active/ready states, rushing, collection, and restoration.
- Animal purchase gates, habitat capacity, feed consumption, affection, persistent production timers, and products.
- Delivery generation, movement reward multipliers, pinning, replacement, help requests, completion, and daily bonuses.
- Farm XP, levels, unlocks, daily chores, ribbons, perks, weather modifiers, forecasts, boosts, and country fairs.
- Roadside-market pricing bounds, escrowed goods, deterministic visitors, advertising, cancellation, proceeds, upgrades, and offline restoration.
- Multi-stage farm stories, metric baselines, stage claims, combined final rewards, replacement, and save restoration.
- Collection discovery, lifetime item mastery, themed set claims, farm-layout adjacency, production chains, and milestone rewards.
- All eleven Farm tabs plus the main navigation and city-to-farm building flow.

## Rural gameplay play-test checklist

Use a disposable profile:

```bash
XDG_DATA_HOME=/tmp/stepcity-rural-play-data \
XDG_CACHE_HOME=/tmp/stepcity-rural-play-cache \
XDG_CONFIG_HOME=/tmp/stepcity-rural-play-config \
godot --path .
```

Then verify:

1. Deliver simulated activity first so the wallet has additional Strides.
2. Place two adjacent Crop Fields and confirm both render as tilled isometric plots rather than generic houses.
3. Open **Farm → Fields**. Plant wheat in one field and corn in the other. Confirm seed Coins are charged once.
4. Water one crop. Its remaining time must decrease and the Water button must become disabled.
5. Rush or wait for one field, harvest it, and confirm the Barn used-capacity number rises.
6. Relaunch while the other crop is growing. Its crop, progress, and target completion time must survive.
7. Place a Feed Mill. Queue Chicken Feed and confirm wheat/corn are consumed immediately.
8. Let the job complete, collect it, and confirm Chicken Feed appears in the Barn and Collection Book.
9. Place a Chicken Coop. Purchase one hen, pet it, feed it, and collect an egg after its timer.
10. Confirm a second pet on the same local day is rejected without charging anything.
11. Open **Orders**. An understocked order must show shortages and disable Send Truck; a stocked order must complete and rotate to a replacement.
12. Pin an order and verify Replace is rejected until it is unpinned. Ask for help and confirm only requested goods—not step totals—are exposed.
13. Open **Market**, stock a crate, and confirm the barn quantity drops into escrow. Advertising must cost Strides and shorten the visitor timer.
14. Cancel an unsold crate and confirm every listed item returns. Collect a sold crate and confirm Coins arrive once.
15. Open **Stories**, accept a contract, perform its named action, and claim the ready stage. Relaunch between stages and confirm progress persists.
16. Open **Fair**, submit a good from an accepted category, and confirm points, placement, and milestone progress update.
17. Open **Book**. Confirm every collected good remains discovered after selling or delivering it.
18. Complete Starter Harvest and claim it once. Reach 10 lifetime Wheat and claim mastery tier one once.
19. Inspect the layout panel with adjacent fields, then move a field away. The current bonus score must fall while the best score remains.
20. Place a Feed Mill beside a Coop, and a Windmill beside a Bakery. Confirm the named production-chain bonuses appear.
21. Fill the Barn near capacity. A harvest or collection that cannot fit must fail atomically without deleting output.
22. Relaunch and inspect Fields, Makers, Animals, Orders, Market, Stories, Book, Barn, Fair, and Goals for identical saved state.

## Expansion play-test checklist

Use a disposable save folder so balance experiments do not affect your normal city:

```bash
XDG_DATA_HOME=/tmp/stepcity-expansion-data \
XDG_CACHE_HOME=/tmp/stepcity-expansion-cache \
XDG_CONFIG_HOME=/tmp/stepcity-expansion-config \
godot --path .
```

Then verify:

1. Finish onboarding and open the map icon above the city.
2. Confirm the map shows 16 named parcels, four central parcels marked owned, and bordering parcels as available.
3. Select **Sunrise Acres**. Its supplies route should be the first practical unlock target.
4. Open **Market** and confirm offers show what you give, what you receive, affordability, and remaining daily purchases.
5. Return to the map and use **Make deed** after collecting three permit fragments.
6. Deliver simulated steps several times at increasing totals. Confirm only newly eligible Strides and milestone supplies are awarded.
7. Start a survey or restoration route. Confirm the map shows a countdown, preserves it after relaunch, and allows claiming only when ready.
8. Unlock a parcel. Return to the city and confirm the fence/lock treatment disappears for that 4 × 4 section.
9. Confirm the opened parcel contains visible grass, brush, logs, stones, or ruins.
10. Tap an obstacle. Verify the clearing sheet shows its parcel, time, tool cost, possible finds, and a disabled action when tools are missing.
11. Start a free or affordable clearing job. Confirm the obstacle displays a timer badge and still blocks construction.
12. Rush with Strides or wait, claim the result, then confirm the obstacle disappears and the tile accepts a building.
13. Relaunch during a survey, restoration, or obstacle job and confirm its timer and spent resources survive.
14. Attempt to place a building on locked land. Confirm the Valley Map opens instead of spending resources.

## Development server tests

The development server requires Node 20 or newer and no third-party packages.

```bash
cd server
npm test
```

Expected result: 6 passing tests.

The HTTP integration test opens a temporary loopback port. If a sandbox blocks local sockets, run it in an environment that permits binding to `127.0.0.1`.

To test manually:

```bash
cd server
npm start
```

In another terminal:

```bash
curl http://127.0.0.1:8787/health
```

Expected response:

```json
{"ok":true,"service":"stepcity-development-server"}
```

See `server/README.md` for wallet and daily-step requests.

## Visual regression captures

Run this with a real desktop display driver:

```bash
godot --path . --script res://tests/capture_screenshot.gd
```

It writes these images to `/tmp`:

- `stepcity_onboarding_screen.png`
- `stepcity_city_screen.png`
- `stepcity_activity_screen.png`
- `stepcity_expansion_screen.png`
- `stepcity_expanded_city_screen.png`
- `stepcity_obstacle_screen.png`
- `stepcity_build_screen.png`
- `stepcity_farm_home_screen.png`
- `stepcity_farm_fields_screen.png`
- `stepcity_farm_market_screen.png`
- `stepcity_farm_book_screen.png`
- `stepcity_quests_screen.png`
- `stepcity_friends_screen.png`
- `stepcity_friend_city_screen.png`

Inspect every image for clipping, unreadable text, incorrect disabled states, overlapping controls, missing roofs, empty textures, unsafe social copy, and touch targets below 48 pixels.

Repeat at these portrait sizes:

- 360 × 640: small Android baseline.
- 390 × 844: common modern phone.
- 430 × 932: large phone.
- 540 × 960: project reference viewport.

Also test with large text, reduced motion, high contrast, and the lowest adaptive-quality tier.

## Android device testing

The Kotlin code in `native/android/HealthConnectStepReader.kt` is a service foundation, not a compiled Godot plugin yet.

For the native milestone:

1. Install Android Studio, the matching Godot Android build template, and Health Connect.
2. Create a Godot Android plugin exposing the `StepCityHealth` singleton contract from `native/README.md`.
3. Declare only the step read permission required by Health Connect.
4. Build a debug APK/AAB and install it on a physical phone.
5. Test permission denied, permission granted, no data, partial day, 20,000+ steps, timezone change, daylight-saving change, and revoked permission.
6. Compare the aggregate returned to the number shown by the device's health source.
7. Sync the same sample twice and confirm the second request grants zero.
8. Add more steps through a wearable or test provider, sync again, and confirm only the increase is rewarded.
9. Reboot the phone, run offline, reconnect, and verify queued delivery succeeds once.
10. Confirm no exact total appears in friend screens, snapshots, logs, notifications, or telemetry.

Use a test account and synthetic data where possible.

## iOS device testing

The Swift code in `native/ios/HealthKitStepReader.swift` is likewise a service foundation.

For the native milestone:

1. Use Xcode on macOS and add the HealthKit capability to the signed app target.
2. Create a Godot iOS plugin exposing `StepCityHealth`.
3. Add the required health usage description explaining aggregate daily step access.
4. Build to a physical iPhone; HealthKit behavior cannot be fully validated in a desktop Godot build.
5. Repeat the permission, duplicate, late wearable sync, correction, timezone, offline, privacy, and revocation cases from Android.
6. Verify the query uses the user's local calendar day and aggregates all authorized sources without double-counting.
7. Verify tokens and authorization details never enter the JSON game save.

## Save and recovery testing

Before making `StepCityRuntime` authoritative, exercise `StepCitySaveRepository` with:

- Normal save/load.
- Process termination during temporary-file write.
- Corrupt primary file with valid backup.
- Corrupt primary and first backup with valid second backup.
- Save from each older supported schema.
- Save with an unsupported future schema.
- Oversized city and oversized JSON.
- Export containing forbidden token-like keys.
- Device low-storage failure.
- Unicode city/player names.

A failed save must not delete the previous valid primary or backups.

## Social acceptance tests

- A friend snapshot never contains `steps`, `step_count`, `health`, `wallet`, `email`, `token`, `device_id`, or `location`.
- Visitors cannot place, move, upgrade, collect, or spend in another city.
- Only curated reactions can be submitted.
- Blocking removes the relationship locally and prevents reactions.
- Reporting is rate-limited and stores bounded evidence.
- Names containing links or likely contact information are rejected.
- Free-form chat remains disabled.

## Performance targets

Test low, medium, and high quality budgets on physical devices.

- City input remains responsive while construction and production timers update.
- Target 55–60 FPS on representative devices; sustained drops should lower the visual tier.
- No unbounded particle, transaction, event, snapshot, or queue collections.
- Returning after eight offline hours completes jobs without a long frame stall.
- A city at the launch building cap remains selectable and pannable.

Record device model, OS version, build version, city size, quality tier, average FPS, peak memory, and any thermal throttling.

## Release gate

Do not ship real health rewards or online currency until all are true:

- Native permission flows pass on supported OS versions.
- Server idempotency and transaction tests pass under concurrent requests.
- Cloud save recovery and account deletion/export are operational.
- Security and privacy reviews are complete.
- Accessibility review covers text scale, screen reader labels, contrast, motion, haptics, and captions.
- Store disclosures match actual collected data and permissions.
- Economy simulations show bounded sources and meaningful sinks.
- Social blocking/reporting is monitored and has an operational response path.
