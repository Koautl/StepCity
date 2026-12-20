# StepCity: Game Design and Development Blueprint

> Working title: **StepCity**  
> Document status: concept-to-production plan  
> Platform target: iOS and Android  
> Last updated: August 27, 2026

## 1. The idea in one sentence

StepCity is a cozy mobile city builder where a player's real-world steps become a daily in-game resource used to construct, decorate, and expand a city that friends can visit.

## 2. Product vision

The game should make ordinary movement feel rewarding without turning exercise into punishment. A player walks during the day, their phone collects an aggregate step total with permission, and the next City Hall delivery converts eligible steps into **Strides**, the game's activity currency. The player then spends Strides on buildings, roads, parks, upgrades, and visual customization.

The long-term fantasy is:

> “The life I live outside the game builds a world that feels like mine.”

### Design pillars

1. **Movement creates visible progress.** A walk should produce a satisfying, permanent change in the city.
2. **A cozy game, not a medical app.** Never diagnose, prescribe, shame, or present step goals as medical advice.
3. **Small sessions, long ownership.** A useful session should take 2–5 minutes, while a city can grow for years.
4. **Friends inspire rather than punish.** Visits, reactions, and friendly challenges come before competition.
5. **Privacy is a feature.** Ask only for step access, keep raw health records on the device, and never expose step counts to friends by default.
6. **Fair progress.** Use caps, idempotent server transactions, and gentle anti-abuse systems so honest players are not disadvantaged.

## 3. Target player and market position

### Primary audience

- Players who like cozy builders, collection games, decorating, and gentle progression.
- People who want an extra reason to walk but do not want a serious fitness program.
- Friends or family members who enjoy comparing creative spaces without real-time multiplayer pressure.
- Mobile players who prefer short daily sessions.

### Positioning

Describe the product as an **activity-powered city-building game**. The health connection must be obvious in the store listing, onboarding, privacy policy, and core experience.

Do not position it as:

- A medical device or source of medical advice.
- A guaranteed way to lose weight or improve a health condition.
- A cash-reward or “walk to earn money” product.
- A game that requires dangerous or excessive activity.

## 4. The core game loop

```mermaid
flowchart LR
    A["Walk in real life"] --> B["Phone or wearable records steps"]
    B --> C["Apple Health or Health Connect aggregates steps"]
    C --> D["Game syncs a daily total"]
    D --> E["Server credits Strides"]
    E --> F["Build, upgrade, and decorate"]
    F --> G["Unlock new districts and collections"]
    G --> H["Visit friends and share reactions"]
    H --> A
```

### A typical day

1. The player checks their city in the morning and chooses a construction goal.
2. They walk normally during the day with their phone or wearable.
3. The game reads the day's aggregate steps when it is opened or receives a permitted background opportunity.
4. After the day settles, City Hall converts eligible steps to Strides.
5. The player spends Strides on a visible improvement.
6. The player visits one or two friends, leaves a preset reaction, and sees new ideas for their own city.

### Important product decision: do not depend on an exact midnight sync

iOS and Android do not guarantee that a third-party game will run at midnight. The server also cannot directly pull HealthKit or Health Connect data from a player's phone. Therefore:

- Treat background sync as an optimization, not a requirement.
- Sync whenever the game enters the foreground.
- Settle yesterday's reward on the player's next launch.
- Allow a 48-hour grace window for late wearable synchronization.
- Show “City Hall is finalizing yesterday's delivery” instead of promising an exact time.

This is more reliable than attempting a once-per-day midnight job on the device.

## 5. Step and currency design

### Recommended currencies

| Currency | Source | Main use | Purchasable? |
|---|---|---|---|
| **Strides** | Eligible real-world steps | Construction and meaningful upgrades | No |
| **Coins** | Buildings, quests, and city activity | Routine upgrades, roads, and services | Optional, but avoid pay-to-win |
| **Gems** | Achievements, events, or purchase | Cosmetics and convenience | Yes, if monetization is added |

Keeping Strides separate from purchasable currency preserves the meaning of movement.

### Starting conversion for playtesting

Use a simple, humane curve initially:

| Daily step band | Conversion | Maximum Strides in band |
|---|---:|---:|
| First 5,000 steps | 1 Stride per 100 steps | 50 |
| 5,001–10,000 | 1 Stride per 200 steps | 25 |
| 10,001–20,000 | 1 Stride per 500 steps | 20 |
| Above 20,000 | No additional currency | 0 |

This produces a maximum of **95 Strides per day**. These are game-balance values, not health recommendations. Test them and adjust based on real retention and spending data.

### Why use diminishing returns

- Most progress remains attainable through ordinary activity.
- Extreme activity is not encouraged.
- Step manipulation has a limited payoff.
- Building prices stay readable.
- Players with different routines remain closer together.

### Accessibility and low-activity support

The game should remain playable for people who cannot walk much or who do not grant health permission.

- Give every player a small daily City Grant of Coins.
- Let quests and building production provide non-step progression.
- Never reset a long streak to zero because of one missed day.
- Offer flexible weekly goals instead of one universal daily target.
- Do not make health permission mandatory for trying the tutorial.
- Provide reduced-motion, color, text-size, and haptic settings.

Strides should accelerate expression and growth, not determine a person's worth or social rank.

### Example early-game prices

| Item | Strides | Coins | Build time |
|---|---:|---:|---:|
| Path tile | 1 | 10 | Instant |
| Tree or bench | 3 | 25 | Instant |
| Small home | 15 | 100 | 1 minute |
| Bakery | 25 | 200 | 5 minutes |
| Park | 35 | 300 | 10 minutes |
| Building upgrade | 20–60 | 200–1,000 | 5–60 minutes |
| New district | 250 | 5,000 | Milestone unlock |

Do not finalize these values before completing a 7- and 30-day economy simulation.

## 6. City-builder design

### MVP city rules

- Isometric or three-quarter 2D view.
- A starting grid of 12 × 12 buildable tiles.
- Tap to select; drag or tap to place; rotate; move; store; confirm.
- Roads are decorative in the first release and do not require traffic simulation.
- Buildings have five categories: Homes, Shops, Civic, Nature, and Decorations.
- Buildings can have levels, but upgrades should visibly change the art.
- A city score unlocks districts and cosmetics; it should not be a direct leaderboard of steps.
- Construction continues by server time, but the city remains useful without constant timers.

### Recommended first content set

- 4 homes.
- 3 shops.
- 2 civic buildings: City Hall and Community Center.
- 3 nature pieces: tree, flower bed, small park.
- 6 decorations.
- 3 road/path styles.
- 1 district expansion.
- 5 visual upgrade levels for City Hall and 2 levels for other functional buildings.

This is enough to test the loop without creating an expensive content pipeline too early.

### Progression structure

| Stage | Player fantasy | Unlocks |
|---|---|---|
| Hamlet | “I made a home.” | Basic homes, paths, trees |
| Village | “People live here.” | Shops, upgrades, friend visits |
| Town | “My place has a style.” | District themes, parks, events |
| City | “This is uniquely mine.” | Landmarks, collections, advanced layouts |
| Metropolis | “My city has a history.” | Seasonal prestige and long-term goals |

### Quests

Use quests to teach and vary play:

- Place three path tiles.
- Upgrade a home.
- Add two nature decorations.
- Visit a friend.
- Complete any three movement days this week.
- Finish a themed block such as a park district.

Avoid quests that demand a medically framed step number. Let players choose from broad activity-goal bands if goals are added.

## 7. Social design

### MVP social features

1. Add friends by a short friend code or share link.
2. Require the recipient to accept the request.
3. Visit a read-only snapshot of a friend's city.
4. Leave one preset reaction, such as “Cozy,” “Creative,” or “Amazing park.”
5. See a small visitor log.
6. Block and report another account.
7. Keep exact step totals private by default.

### Features deliberately excluded from the MVP

- Free-text chat or guestbooks.
- Trading resources.
- Public global discovery.
- Location sharing.
- Live co-op building.
- Clans or guilds.
- PvP.

Preset reactions substantially reduce moderation and child-safety risk while still making visits feel social.

### Friend visit behavior

A visit should load a published city snapshot rather than the owner's editable save. Visitors can pan, zoom, inspect buildings, and react, but cannot move or damage anything. Cache snapshots through object storage or a CDN so a popular city does not overload the live database.

## 8. Future PvP direction

PvP should be designed as an optional future layer, not hidden inside the first save format.

The safest thematic options are:

- **City showcases:** players enter themed decorating contests and vote from randomized pairs.
- **Delivery races:** players prepare a caravan, then the server resolves an asynchronous route.
- **Friendly leagues:** weekly points come from city objectives, with steps only charging entry energy.
- **Ghost-city defense:** an attacker plays against a server snapshot rather than the other player live.

Avoid taking or destroying another player's permanent buildings. Cozy players are likely to reject a system in which real-world walking progress can be stolen.

### Architecture hooks to add now

- Give every content item an immutable catalog ID and version.
- Record currency changes in a ledger rather than only storing a balance.
- Save published city snapshots with version numbers.
- Make server simulation deterministic with a recorded random seed.
- Keep combat or contest state separate from the core city save.
- Add feature flags so PvP can be tested with a small audience.

## 9. Connecting health devices

### The device-agnostic strategy

Do **not** integrate Apple Watch, Fitbit, Garmin, Samsung, and every other vendor separately in version one.

Use two platform adapters:

- **iOS:** Apple HealthKit.
- **Android:** Health Connect.

The phone, watch, or wearable's companion app writes steps into the appropriate platform health store. StepCity reads the aggregate step count from that store with explicit permission. This supports many devices through one integration per operating system.

It does not literally support every device. A wearable is compatible only if it or its companion app syncs steps to Apple Health or Health Connect. Publish a compatibility explanation and a troubleshooting screen. Add a direct vendor API later only when demand justifies its cost.

### Shared game interface

The Unity game should depend on one small interface rather than platform-specific code:

```csharp
public interface IStepProvider
{
    bool IsAvailable();
    Task<StepPermissionState> RequestReadPermission();
    Task<DailyStepResult> GetDailySteps(DateTimeOffset day, string timeZoneId);
}
```

Implement it with:

- A Swift HealthKit bridge on iOS.
- A Kotlin Health Connect bridge on Android.
- A fake provider for the Unity Editor and automated tests.

Only expose the aggregate daily result to Unity. Do not pass individual health samples through the game layer unless a specific, reviewed anti-abuse need appears later.

### iOS implementation

1. Add the HealthKit capability in Xcode.
2. Request read access only for `HKQuantityTypeIdentifier.stepCount`.
3. Provide a clear `NSHealthShareUsageDescription` purpose string.
4. Check `HKHealthStore.isHealthDataAvailable()` before requesting permission.
5. Query each local calendar day with `HKStatisticsCollectionQuery` and `.cumulativeSum`.
6. If using observer queries, enable the HealthKit background-delivery entitlement and always call the completion handler.
7. Handle limited-history access and the fact that Apple intentionally does not reveal whether read permission was denied for a specific type.
8. Re-query recent days because users can delete data or a wearable may sync late.

Suggested permission copy:

> “Allow StepCity to read your step count so your daily movement can create Strides for building your city. StepCity does not read heart rate, location, or medical records.”

### Android implementation

1. Add the current Health Connect Jetpack dependency.
2. Declare and request only `READ_STEPS`.
3. Check Health Connect availability and guide the user to install or update the provider when needed on supported older Android versions.
4. Use the aggregate API for a local-day time range so Health Connect performs its source-aware aggregation.
5. Sync when the app enters the foreground.
6. Request background read permission only if the feature materially improves the experience and the store declaration justifies it.
7. Request historical-read access only if the product truly needs data outside the normal history window.
8. Complete Google Play's Data Safety and Health Apps declarations before release.

Suggested prominent disclosure:

> “StepCity reads your aggregate step count from Health Connect to award in-game Strides. Your steps are used for this game feature, are not shown to friends, and are not used for advertising.”

### Permission-denied flow

- Never trap the player on the permission screen.
- Explain the benefit before displaying the operating-system prompt.
- If no data is returned, say that access may be off or no source may have synced; do not falsely say Apple permission was denied.
- Include a “How to reconnect” page that opens the appropriate system settings when the OS permits it.
- Let the tutorial use a one-time starter grant, but do not let manually typed steps enter the competitive economy.

## 10. Reliable daily synchronization

### Daily record

For every player and game day, store:

- Account ID.
- Day key, such as `2026-08-27`.
- IANA time-zone ID used for that day.
- Latest aggregate steps reported.
- Maximum eligible steps already credited.
- Strides credited.
- Settlement state.
- First and latest sync timestamps.
- Platform, app version, and risk flags.

Do not store minute-by-minute routes, GPS data, or health samples.

### Sync algorithm

```text
client reads aggregate daily steps from the system health store
client sends day_key, timezone, reported_total, platform, and idempotency_key

server validates authentication and request shape
server sets eligible_total = min(reported_total, rewardable_daily_cap)
server loads previous_eligible_total from the locked daily record
server sets new_credit = max(0, reward(eligible_total) - reward(previous_eligible_total))
server writes the step-day update and currency-ledger entry in one transaction
server returns the authoritative balance and credited amount
```

`reward(total)` applies the full tiered curve from zero through `total`. Calculating the difference between two cumulative rewards is important: applying the first reward tier independently to each sync would overpay players who sync many times in one day.

### Rules that prevent duplicate rewards

- The client never directly changes the authoritative currency balance.
- Each request has a unique idempotency key.
- A database uniqueness constraint protects each ledger event.
- Only an increase over the maximum credited daily total can award more currency.
- A daily cap limits mistakes and manipulation.
- The conversion-curve version is stored with every credit.
- Repeated syncs with the same total award zero.

### Late data and corrections

Wearables can sync after the day ends. Re-read today and the previous two days. During the 48-hour grace window, credit a positive difference. If a platform later reduces a step total, do not create a negative balance or take back spent items in the MVP; retain the higher credited watermark and log the correction for risk analysis.

### Time zones and travel

- The server owns the accepted day key.
- Save the player's current IANA time zone, not just a numeric UTC offset.
- Prevent two rewarded day records from covering the same instant during a time-zone change.
- Apply a cooldown to repeated manual time-zone changes.
- Test daylight-saving transitions and travel across the international date line.

## 11. Anti-cheat and fairness

No normal mobile app can perfectly prove that HealthKit or Health Connect steps represent genuine walking. Data may be entered manually, written by another app, corrected later, or reported from a modified client. Design the economy with that limitation in mind.

### MVP protections

- Server-authoritative currency and inventory.
- Daily reward cap and diminishing returns.
- App/device attestation where available.
- Signed-in accounts for cloud and social features.
- Rate limits and replay protection.
- Impossible-pattern flags, not immediate automatic bans.
- Separate suspicious accounts from future competitive rankings.
- First-party review tools for ledger history and account flags.

Do not punish a user merely because a long hike or delayed wearable sync creates a large batch. Use risk scores and manual review for meaningful enforcement.

### Before competitive PvP

- Define eligible recording methods and data origins.
- Perform any source filtering on-device and disclose it.
- Introduce league-specific daily caps.
- Require stronger attestation for ranked play.
- Publish clear competition rules and an appeal path.

## 12. Recommended technical architecture

### Client and backend stack

| Layer | Recommendation | Reason |
|---|---|---|
| Game client | Unity using the current supported LTS release | Strong 2D/mobile tooling, asset workflow, and native plugin support |
| iOS health bridge | Swift + HealthKit | Small, auditable native integration |
| Android health bridge | Kotlin + Health Connect | Official platform API and permission model |
| Backend | TypeScript service or serverless functions | Fast iteration and shared request models |
| Database | Managed PostgreSQL | Transactions suit currency ledgers, friendships, and city ownership |
| Auth | Managed auth with Sign in with Apple, Google, and optional email | Avoid building password security from scratch |
| File storage | S3-compatible object storage + CDN | Published city snapshots and content bundles |
| Push | APNs and Firebase Cloud Messaging | Delivery reminders and social notifications |
| Admin tools | Small protected web dashboard | Catalog publishing, moderation, support, and ledger review |

A managed PostgreSQL platform such as Supabase is a practical early choice, but keep game rules inside trusted server functions rather than giving the Unity client direct write access to economy tables.

### High-level architecture

```mermaid
flowchart TB
    subgraph Phone["Player's phone"]
        W["Wearable companion"] --> H["HealthKit / Health Connect"]
        H --> N["Native step adapter"]
        N --> U["Unity game"]
        U --> L["Encrypted local cache"]
    end

    U -->|"Authenticated aggregate sync"| API["Game API"]
    API --> DB["PostgreSQL"]
    API --> OBJ["City snapshot storage / CDN"]
    API --> PUSH["Push provider"]
    ADMIN["Admin and moderation tools"] --> API
```

### Client project structure

```text
Assets/
  Art/
  Audio/
  Content/
  Prefabs/
  Scenes/
    Bootstrap
    Onboarding
    City
    BuildMode
    Friends
  Scripts/
    Application/
    City/
    Economy/
    Health/
    Networking/
    Persistence/
    Social/
    UI/
  Tests/
    EditMode/
    PlayMode/
NativePlugins/
  iOS/
  Android/
```

Keep content definitions data-driven with ScriptableObjects locally and a versioned server catalog for authoritative costs and rewards.

## 13. Core data model

| Table | Important fields | Purpose |
|---|---|---|
| `users` | `id`, `auth_provider`, `created_at`, `status` | Account identity |
| `profiles` | `user_id`, `display_name`, `friend_code`, `time_zone`, `privacy_settings` | Public-safe profile data |
| `step_days` | `user_id`, `day_key`, `time_zone`, `reported_steps`, `credited_steps`, `curve_version`, `status` | Minimal aggregate step state |
| `wallets` | `user_id`, `currency`, `balance`, `version` | Cached current balance |
| `currency_ledger` | `id`, `user_id`, `currency`, `delta`, `reason`, `reference_id`, `created_at` | Auditable source of every balance change |
| `cities` | `id`, `owner_id`, `name`, `level`, `save_version`, `updated_at` | City metadata |
| `building_instances` | `id`, `city_id`, `catalog_id`, `x`, `y`, `rotation`, `level`, `state` | Editable city layout |
| `inventory` | `user_id`, `catalog_id`, `quantity`, `version` | Owned content |
| `catalog_items` | `catalog_id`, `catalog_version`, `type`, `costs`, `rules`, `active` | Versioned game content |
| `friendships` | `requester_id`, `addressee_id`, `status`, `created_at` | Requests, accepted friends, and blocks |
| `city_snapshots` | `city_id`, `snapshot_version`, `storage_key`, `published_at` | Read-only friend visits |
| `visits` | `visitor_id`, `city_id`, `reaction_id`, `created_at` | Rate-limited social activity |
| `risk_events` | `user_id`, `type`, `score`, `evidence`, `created_at` | Private abuse signals |

Use database transactions and unique constraints for purchases, credits, and friendship state changes.

### Initial API surface

```text
POST /v1/step-days/sync
GET  /v1/wallet
GET  /v1/catalog
GET  /v1/city
PUT  /v1/city/layout
POST /v1/buildings/purchase
POST /v1/buildings/upgrade
POST /v1/city/publish
POST /v1/friends/requests
POST /v1/friends/requests/{id}/accept
DELETE /v1/friends/{id}
GET  /v1/friends
GET  /v1/cities/{friendId}/snapshot
POST /v1/cities/{friendId}/reactions
POST /v1/users/{id}/block
POST /v1/reports
DELETE /v1/account
```

## 14. UX and visual design

### Art direction

Recommended direction: **warm miniature diorama**.

- Three-quarter 2D/isometric buildings.
- Rounded shapes and slightly exaggerated proportions.
- Soft daylight with seasonal palette variations.
- Clear silhouettes so a small phone screen remains readable.
- Construction “pops” into place with dust, sparkles, and a short satisfying sound.
- People and vehicles are ambient life, not deeply simulated in the MVP.

### Suggested palette

| Role | Color |
|---|---|
| Sky / calm background | `#BFE8F5` |
| Grass | `#8BCB78` |
| Warm highlight | `#FFD166` |
| Action / Strides | `#FF8A5B` |
| Water / secondary | `#4FB3D8` |
| Deep text | `#263238` |
| Card surface | `#FFF9EE` |

Validate contrast rather than relying on color alone. Currency and building states also need icons and text labels.

### Main city screen wireframe

```text
┌──────────────────────────────────────┐
│ Lv. 7  StepCity       Coins  Strides │
├──────────────────────────────────────┤
│                                      │
│          PLAYER'S CITY VIEW          │
│       pan • pinch • tap building     │
│                                      │
│                       [Daily delivery]│
├──────────────────────────────────────┤
│ Goal: Build a park          2 / 3    │
├──────────────────────────────────────┤
│ City     Build     Quests    Friends │
└──────────────────────────────────────┘
```

### Essential screens

1. **Bootstrap and sign-in:** restore session and load catalog.
2. **Onboarding:** place first home before asking for health permission.
3. **Health connection:** explain benefit, ask permission, show source status.
4. **City:** inspect, collect, and enter build mode.
5. **Build mode:** catalog, placement preview, rotate, confirm, undo.
6. **Daily delivery:** steps processed, curve shown, Strides earned, next suggested project.
7. **Quests:** daily, weekly, and milestone goals.
8. **Friends:** requests, friend codes, city visits, block/report.
9. **Settings and privacy:** health status, notifications, data export, account deletion, accessibility.

### Onboarding sequence

1. Show the city fantasy in ten seconds or less.
2. Let the player place a home using a starter grant.
3. Explain: “Your movement can grow this city.”
4. Show exactly what data is requested and how it is used.
5. Display the system permission prompt only after the player taps Connect.
6. Give a successful first delivery if data exists; otherwise explain how future sync works.
7. Offer sign-in before enabling cloud saves and friends.

## 15. Privacy, safety, and store compliance

Health and fitness data is sensitive even when it is “only steps.” Get legal review before launch in each intended region.

### Privacy requirements for the product

- Request only step-count read access in the MVP.
- Explain the request immediately before the OS permission sheet.
- Store only the minimum daily aggregate and derived ledger state needed for gameplay.
- Encrypt data in transit and at rest.
- Do not send exact step data to advertising, attribution, or third-party analytics tools.
- Redact health values from crash logs and customer-support attachments.
- Do not use health data for targeted ads, marketing profiles, or dynamic pricing.
- Do not show a player's steps to friends without separate, explicit consent.
- Provide in-app account deletion and a documented retention schedule.
- Let users revoke health access without losing purchased content.
- Maintain a public, non-geofenced HTML privacy policy.
- Complete Apple privacy disclosures and Google Play Data Safety/Health Apps declarations accurately.

### Age and community scope

The simplest initial policy is to target a general audience of 13+ or the applicable digital-consent age in each launch region, with no open chat. If children are intentionally included, obtain specialist guidance for parental consent, advertising, analytics, and moderation obligations.

### Apple-specific review risk

Apple requires HealthKit to support a clear health or fitness purpose and restricts advertising and data mining with HealthKit information. Store copy should clearly state that StepCity motivates and rewards everyday activity. Keep the health feature central and beneficial to the player. App approval can never be guaranteed, so test the integration and prepare privacy materials early rather than leaving review work until launch.

### Google-specific requirements

Google explicitly recognizes health-integrated games as a use case, but the game is still subject to health-data policies. Declare each requested Health Connect data type, provide a user-facing benefit explanation, complete the Health Apps form, and keep the privacy-policy URL consistent between the store and Health Connect permission flow.

### Monetization guardrails

- Sell cosmetics, optional themes, or convenience—not step data.
- Never make health-derived offers such as “You walked less, so buy this pack.”
- Do not allow Strides to be cashed out or transferred.
- Avoid randomized paid rewards until age ratings and loot-box rules have been reviewed.
- Do not sell a competitive advantage that invalidates honest activity.

## 16. Analytics and success metrics

Use first-party or privacy-reviewed analytics and avoid putting exact health values in general analytics events.

### Product events

- Tutorial step completed.
- Health explanation viewed.
- Health connection attempted and available/unavailable state.
- Daily sync succeeded or failed, without logging the step number to third parties.
- Delivery claimed by broad reward band.
- Building placed, upgraded, moved, or stored.
- Currency earned and spent by reason.
- Friend request sent/accepted.
- City visited and preset reaction used.
- Account deletion started/completed.

### Key metrics

| Area | Metric |
|---|---|
| Onboarding | Tutorial completion and health-connect funnel |
| Reliability | Successful sync rate and duplicate-credit rate |
| Engagement | D1, D7, D30 retention and active days per week |
| Core loop | Deliveries claimed and builds completed per active day |
| Economy | Strides earned/spent, balance distribution, time to first district |
| Social | Friend acceptance, visits per connected player, blocks/reports |
| Safety | Flag false-positive rate and support tickets per 1,000 users |

Do not optimize for raw step totals. Optimize for enjoyable, sustainable return behavior.

## 17. Step-by-step development roadmap

The schedule below is an illustrative plan for a small experienced team. A solo first-time developer should expect it to take longer and should protect the prototype scope.

### Phase 0 — Validate the concept (1–2 weeks)

Tasks:

1. Write a one-page product pitch from Sections 1–4.
2. Interview 8–12 likely players about city builders, fitness permissions, and friend visits.
3. Make paper or Figma mockups of the city, delivery, and build screens.
4. Simulate 30 days of earnings and prices in a spreadsheet.
5. Decide the age rating, launch countries, privacy stance, and monetization boundaries.
6. Create a risk register covering app review, health permissions, cheating, content cost, and moderation.

Exit criteria:

- At least five target players can explain the loop after seeing the mockup.
- The 30-day economy creates regular choices without exhausting content.
- The team agrees on what is excluded from the MVP.

### Phase 1 — Technical health spike (1–2 weeks)

Build a throwaway Unity scene with one button and one number.

1. Create the Unity project and fake editor step provider.
2. Build the minimal Swift HealthKit bridge.
3. Build the minimal Kotlin Health Connect bridge.
4. Request only step permission.
5. Read today and yesterday as aggregate totals.
6. Test on at least one physical iPhone and one physical Android phone.
7. Test no permission, no data, revoked permission, offline mode, and a late wearable sync.

Exit criteria:

- Both physical devices return sensible daily aggregate values.
- Repeating a query does not double-count sources.
- The UI can explain unavailable and empty states honestly.

Do this early. It addresses the largest platform and review risk before significant art production.

### Phase 2 — Offline city prototype (3–5 weeks)

1. Implement camera pan and zoom.
2. Create grid occupancy and placement validation.
3. Add place, move, rotate, store, undo, and save actions.
4. Add a local wallet and five placeholder buildings.
5. Implement a simple daily delivery using the fake step provider.
6. Add one quest chain and one district unlock.
7. Playtest whether walking reward leads to an interesting building decision.

Exit criteria:

- A new player can connect the delivery to a visible city change within five minutes.
- Save/load survives app termination.
- Placement feels good on a small phone screen.

### Phase 3 — Backend foundation (3–4 weeks)

1. Set up development, staging, and production environments.
2. Add managed authentication.
3. Create migrations for users, step days, wallets, ledger, city, inventory, and catalog.
4. Implement the transactional step-sync endpoint.
5. Implement server-authoritative purchases and upgrades.
6. Add idempotency, rate limiting, request validation, and structured audit logs.
7. Build cloud save with optimistic version checks and conflict handling.
8. Add automated API and database transaction tests.

Exit criteria:

- Replaying any reward or purchase request cannot duplicate currency or items.
- A second device restores the same city and wallet.
- The client cannot set its own balance or item prices.

### Phase 4 — Vertical slice (3–4 weeks)

1. Replace placeholders with one polished building set.
2. Complete onboarding and health disclosures.
3. Implement the daily-delivery animation and reward breakdown.
4. Add sound, haptics, accessibility settings, and failure states.
5. Add first-party telemetry with health-data redaction.
6. Test the full loop for seven consecutive days with an internal group.

Exit criteria:

- The game looks and feels close to shippable for one small district.
- A seven-day test produces no unexplained balance differences.
- Health permission is requested only after an informed user action.

### Phase 5 — Friends and visits (2–3 weeks)

1. Add profiles and unique friend codes.
2. Implement request, accept, remove, block, and report flows.
3. Publish versioned, read-only city snapshots.
4. Add preset reactions and rate limits.
5. Add push notifications with granular opt-in settings.
6. Create moderation and support views in the admin tool.

Exit criteria:

- A blocked player cannot request, visit, react, or notify the blocker.
- A visit never mutates the owner's editable city.
- No exact step count is included in a social payload.

### Phase 6 — Content and economy alpha (3–5 weeks)

1. Produce the full MVP content set.
2. Version the server catalog and asset bundles.
3. Run 7-, 30-, and 90-day economy simulations.
4. Conduct a 20–50 player closed alpha.
5. Tune costs, caps, rewards, construction times, and district pacing.
6. Add recovery tools for stuck construction, missing inventory, and save corruption.

Exit criteria:

- Most alpha players have a meaningful purchase choice on active days.
- No required resource becomes permanently blocked.
- Content lasts through the intended initial retention window.

### Phase 7 — Compliance and release hardening (2–4 weeks)

1. Complete a privacy and security review.
2. Publish privacy policy, terms, support contact, retention policy, and account-deletion instructions.
3. Complete Apple privacy labels and Google Data Safety/Health Apps forms.
4. Add production secrets management, backups, monitoring, and incident alerts.
5. Test account export/deletion and health-permission revocation.
6. Run device-matrix, network-interruption, battery, and accessibility tests.
7. Prepare store screenshots and copy that make the activity-powered purpose clear.
8. Submit early enough to handle review questions.

Exit criteria:

- No critical security, data-loss, duplicate-credit, or crash issues remain.
- Support can inspect a transaction without seeing unnecessary raw health data.
- Store declarations match actual app behavior.

### Phase 8 — Soft launch and live operations (4+ weeks)

1. Release to one or two suitable test markets.
2. Watch sync reliability, retention, economy balance, review feedback, and support volume.
3. Change economy through versioned server config, not emergency client patches.
4. Expand only after reliability and core-loop retention are healthy.
5. Add events, themes, and deeper social systems before considering PvP.

## 18. MVP scope checklist

### Must ship

- [ ] iOS HealthKit step read.
- [ ] Android Health Connect step read.
- [ ] Clear permission, unavailable, and reconnect flows.
- [ ] Today/yesterday sync with late-data grace period.
- [ ] Server-authoritative Stride ledger and purchases.
- [ ] Account, cloud save, and account deletion.
- [ ] Place, move, rotate, store, upgrade, and save buildings.
- [ ] At least 18 buildings/decorations and one expansion.
- [ ] Daily delivery, quests, and basic progression.
- [ ] Friend codes, accepted friendships, read-only visits, and preset reactions.
- [ ] Block/report and basic admin tools.
- [ ] Privacy policy, store declarations, monitoring, and backups.

### Explicitly later

- [ ] Direct integrations with individual wearable vendors.
- [ ] Live multiplayer.
- [ ] Chat, trading, and guilds.
- [ ] Ranked leaderboards.
- [ ] PvP.
- [ ] Location or route tracking.
- [ ] Heart rate, sleep, calories, or other health types.
- [ ] Cash or transferable rewards.

## 19. Testing plan

### Health and time tests

- Permission allowed, declined, limited, revoked, and re-enabled.
- No health store or unsupported OS version.
- Zero-step day and missing-data day.
- Phone-only, watch-only, and multiple contributing sources.
- Wearable syncs one or two days late.
- Health record is edited or deleted after credit.
- App is not opened for 7 or 30 days.
- Offline at midnight and offline during a purchase.
- Daylight-saving start/end.
- Travel east and west across time zones.
- Device clock is changed manually.
- Account is opened on a second device.

### Economy and backend tests

- Same sync request sent 100 times.
- Two purchases arrive concurrently.
- Client submits a negative, enormous, malformed, or old step total.
- Catalog changes while an old client is open.
- Network response is lost after the server commits.
- Save versions conflict between two devices.
- Ledger is rebuilt and matches every wallet balance.

### Social and safety tests

- Request spam and reaction spam.
- Block occurs while a friend visit is open.
- Deleted, suspended, and private accounts.
- Offensive display/city names.
- Snapshot references removed catalog content.
- Visitor uses an older client version.

## 20. First 10 concrete actions

1. Choose a final working title and write a one-page pitch.
2. Decide whether the first visual version is isometric 2D or simple top-down 2D.
3. Create three low-fidelity screens: City, Daily Delivery, and Build Catalog.
4. Build the 30-day economy spreadsheet using the values in Section 5.
5. Create a Unity project with a fake `IStepProvider`.
6. Make one satisfying place-and-upgrade building interaction.
7. Complete the two-device health technical spike.
8. Test the concept with at least eight target players.
9. Freeze the MVP checklist and create a backlog from Phases 2–7.
10. Only then commission or produce the first polished building set.

## 21. Decisions to make before production

Record these in short Architecture Decision Records so they do not keep reopening:

- Isometric 2D or top-down 2D?
- Portrait or landscape? Portrait is recommended for short daily sessions.
- Fully free placement or grid placement? Grid is recommended for the MVP.
- Supabase-style managed PostgreSQL or a custom cloud stack?
- Anonymous tutorial followed by required sign-in, or sign-in first? Anonymous tutorial is recommended.
- Construction timers or instant builds? Use mostly short timers initially.
- Exact launch age range and countries.
- Cosmetic-only monetization or premium purchase.
- First-party analytics and crash-reporting vendors that can be configured to exclude health data.

## 22. Major risks and mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Health permission or App Store review friction | Release delay | Build the health spike first; keep purpose and disclosures clear; request steps only |
| Background sync is unreliable | Missing nightly reward | Settle on next foreground launch; re-read recent days; use grace period |
| Duplicate or manipulated rewards | Broken economy | Server ledger, idempotency, caps, attestation, risk flags |
| City content is expensive to make | Thin long-term game | Start with one modular art kit and data-driven variations |
| Low-activity players feel excluded | Churn and accessibility harm | Non-step Coins, flexible goals, no punitive streaks, diminishing returns |
| Social features create moderation load | Safety and support cost | Friend consent, preset reactions, block/report, no open chat |
| Economy becomes either trivial or grindy | Poor retention | Simulate 30/90 days, closed alpha, versioned tuning |
| Vendor compatibility is misunderstood | Support volume | Use system health hubs, publish compatibility guidance, never promise every device |
| Future PvP corrupts the cozy promise | Audience loss | Keep PvP optional, asynchronous, non-destructive, and separately balanced |

## 23. Definition of a successful first release

The first release is successful if:

- An ordinary player understands the activity-to-city connection without explanation.
- Step syncing is reliable enough that missing or duplicate rewards are rare and recoverable.
- A player can make a visible city improvement on most active days.
- The city remains enjoyable for players with lower activity or no health permission.
- Friends can visit safely without exposing health data.
- The economy is auditable, private, and difficult to exploit at scale.
- The team can add buildings and events without rewriting the client.

## 24. Official implementation references

Requirements change, so re-check these sources before implementation and store submission.

### Apple

- [HealthKit overview](https://developer.apple.com/documentation/healthkit)
- [Authorizing access to health data](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data)
- [Configuring HealthKit access and background delivery](https://developer.apple.com/documentation/Xcode/configuring-healthkit-access)
- [Statistics collection queries for daily step totals](https://developer.apple.com/documentation/healthkit/executing-statistics-collection-queries)
- [Apple health and fitness privacy guidance](https://developer.apple.com/health-fitness/)
- [App Review Guidelines, especially sections 2.5 and 5.1.3](https://developer.apple.com/app-store/review/guidelines/)

### Android and Google Play

- [Get started with Health Connect](https://developer.android.com/health-and-fitness/health-connect/get-started)
- [Read and aggregate Health Connect data](https://developer.android.com/health-and-fitness/health-connect/read-data)
- [Synchronize Health Connect data](https://developer.android.com/health-and-fitness/health-connect/sync-data)
- [Health Connect data types and permissions](https://developer.android.com/health-and-fitness/health-connect/data-types)
- [Publish a health app on Google Play](https://developer.android.com/health-and-fitness/health-connect/publish)
- [Android health permissions guidance, including health-integrated games](https://support.google.com/googleplay/android-developer/answer/12991134)

---

The best next artifact after this blueprint is a small clickable screen prototype plus a 30-day economy spreadsheet. The best next code is not the full game; it is the two-device health technical spike and one polished building interaction.
