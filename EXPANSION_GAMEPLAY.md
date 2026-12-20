# StepCity Valley Expansion

This document describes the implemented valley-expansion loop and the design rules for extending it. The visual direction is an original, bright, tactile mobile village-builder: readable isometric land, chunky shapes, warm materials, cheerful color, and clear resource decisions. It is genre-inspired rather than a copy of any existing game's art, characters, interface, or content.

## Player fantasy

Walking does more than fill a meter. It helps the player push past the village fence, survey new corners of the valley, restore old landmarks, clear overgrown ground, and turn that ground into a personal town.

The expansion loop is:

1. Walk and play normal town actions.
2. Earn Strides and expansion supplies.
3. Choose a visible bordering parcel.
4. Choose the unlock route that fits the player's play style.
5. Open the parcel and discover obstacles and a landmark.
6. Clear, restore, decorate, and build.
7. Raise parcel mastery and reach the next ring of land.

## World layout

The playable world is a 16 × 16 build grid split into sixteen 4 × 4 parcels. The four central village parcels are owned at the start. Every other parcel has:

- A unique name, biome, color treatment, level requirement, and description.
- Grid bounds used by placement, drawing, obstacle generation, and save validation.
- Neighbor dependencies, preventing disconnected land purchases.
- One or more unlock routes.
- A deterministic obstacle theme.
- A restorable landmark and long-term bonus.

The current outer-valley themes include pine woods, orchards, sunflower fields, creek banks, lakeside ground, gardens, meadow, stone terraces, and harbor bluffs.

## Five ways to unlock a plot

### 1. Supplies

The classic builder route. Spend a parcel-specific combination of:

- Land Deeds
- Marker Stakes
- Mallets
- Saws
- Shovels
- Coins or Strides at higher tiers

This route is immediate when the player has enough stock.

### 2. Movement milestone

Some parcels recognize weekly walking progress. This route turns consistent movement into land access without requiring the same tool mix as the supplies route. The expansion service tracks the weekly total and awards a ladder of supplies along the way.

### 3. Landmark restoration

Instead of buying empty land, the player contributes resources to recover a neglected place. Restoration has a timer and a claim step. This route supports anticipation and gives the opened parcel a stronger story.

### 4. Neighbor cooperation

Friendly visits and curated reactions produce neighbor progress and tokens. These can satisfy cooperative route requirements or be exchanged in the supply market. No exact step totals are exposed to friends.

### 5. Timed survey

Spend a Survey Ticket to send out a crew. The player can wait or spend Strides to rush. Completion is persisted as an absolute timestamp, so closing the game does not stop the job.

## Supply economy

Expansion supplies come from several places to avoid a single repetitive bottleneck:

- Weekly walking milestone rewards.
- Obstacle-clear rewards.
- Parcel and landmark rewards.
- Permit fragments combined into Land Deeds.
- Rotating supply-market offers.
- Town actions and future delivery-board contracts.
- Neighbor visits and reactions.

The market uses data-driven offers with level gates, weights, per-day purchase limits, and deterministic daily rotation. Offers may trade primary resources for materials or swap one material family for another. Primary resources are committed by `StepCityState`; materials are committed by the expansion inventory so one transaction cannot spend twice.

## Obstacles after unlocking

Opening land does not make it blank. Deterministic generation places biome-appropriate obstacles on unused cells:

- Brush: tall grass, wildflowers, thorny bushes, berry brambles.
- Wood: branches, stumps, logs, windfallen trees.
- Stone: loose stones, boulders, outcrops.
- Ruins: old walls, crates, carts, forgotten structures.
- Wetland: reeds, driftwood, ditches, muddy pools.
- Special finds: dens, fossils, buried supply boxes, survey markers.

Each obstacle has a footprint, clearing time, tool cost, reward, visual family, color palette, and minimum mastery tier. Active obstacles block construction. They now render as chunky procedural isometric props and open a touch-friendly clearing sheet when tapped.

Clearing states are:

```text
idle -> clearing -> ready -> cleared
```

The player may wait, rush with Strides, or claim when ready. Clearing contributes parcel mastery and may return Coins, supplies, XP, or food-like future resources.

## Parcel mastery and landmarks

Every owned parcel can gain mastery from building, clearing, restoring, and future contracts. Mastery gives long-term purpose to already opened land and can unlock harder obstacles or stronger bonuses.

Landmarks are separate from the initial land route. A parcel can be open while its feature is still neglected. Examples include a windmill, orchard tree, footbridge, dock, arbor, lookout, stone ford, and harbor beacon. Repairs consume resources, use timers, grant rewards, and expose a permanent data-driven bonus.

## Modern visual system

The implemented interface uses:

- A full-bleed, animated isometric city rather than a boxed board.
- A 16 × 16 valley with fences, biome decoration, locked-land tint, and state badges.
- One visually prominent recommended expansion instead of equal visual weight everywhere.
- An illustrated Valley Map hero card generated specifically for StepCity.
- Rounded layered sheets, bright resource chips, icon-led navigation, and large touch targets.
- Resolution-independent procedural glyphs instead of emoji or platform-dependent symbols.
- Procedural obstacle props that share the board's lighting and palette.
- Reduced-motion support for ambient animation.

## Save and migration behavior

Save schema version 2 stores expansion inventory, unlocked plots, route timers, restoration jobs, obstacle state, mastery, landmarks, and the market rotation. Version 1 cities migrate from the old 8 × 8 coordinates into the center of the new 16 × 16 valley by adding four to both axes.

Unlocking is committed before the UI celebrates it. Obstacle seeding uses a stable seed and excludes occupied cells. Timer state uses timestamps rather than decrementing counters. These choices keep reloads deterministic and make future server authority practical.

## Recommended next milestones

1. Add native texture atlases or a lightweight 3D-to-sprite pipeline for buildings while keeping the deterministic board API.
2. Add a delivery board that awards targeted missing expansion materials.
3. Add drag-to-preview parcel borders and camera focus when selecting a map parcel.
4. Add short landmark restoration animations and ambient audio layers per biome.
5. Add server-authoritative cloud persistence before live friends or trading.
6. Add analytics for route selection, time-to-first-expansion, tool bottlenecks, and abandonment—never exact friend-visible step totals.
7. Balance progression through simulation so walking helps meaningfully without making sedentary or disabled players unable to progress.
8. Add accessibility alternatives for every movement-derived reward path.

## Content-extension checklist

When adding a parcel:

1. Add its bounds, biome, gate, neighbors, and route definitions to `plot_expansion_catalog.gd`.
2. Add or reuse biome obstacles in `expansion_content_v2.gd`.
3. Add its landmark definition and permanent bonus.
4. Validate every route has a reachable resource source.
5. Confirm no footprint leaves the 16 × 16 grid.
6. Confirm at least one owned or reachable neighbor can expose it.
7. Test poor, average, and highly active player progression.
8. Test save/reload during every timer state.
9. Verify locked, available, active, ready, and owned states are visually distinct without relying only on color.
10. Keep all names, shapes, art, and interface treatment original.
