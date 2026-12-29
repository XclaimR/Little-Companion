# Lizards: agreed design (grilled 2026-12-06 → 12-08)
Five lizards that can stick to glass and walls, under **Change pet ▸ Lizards**:
- **Zest**: giant day gecko, lime green with red spots, sun-lover, active by day.
- **Rumble**: tokay gecko, blue-grey with orange spots, feisty, active at night, silent "to-KAY!" bubble.
- **Gremlin**: gargoyle gecko, knobbly and mottled, active at night.
- **Disco**: green anole, pink throat fan, active by day.
- **Duchess**: crested gecko, eyelash crests, regal, active at night. Her tail regrows very slowly.
Chameleons (with colour change) come later as their own family, like the owls. Lizards have no colour change.

## Three surfaces, three views
- **Grass** (a bottom strip): seen side-on. It's the hub between the other two surfaces.
- **Wall** (wallpaper): seen from above, showing the back. It's behind windows, and gets there by climbing up from the back of the grass.
- **Glass**: belly pressed flat, in front of windows. It gets there by turning toward you and rearing up from the front of the grass. The view turns from side-on to belly-flat.
- **Moving between them**: glass and wall don't connect directly; it comes down to the grass to switch. It climbs down the way it went up. It never jumps or drops (see the changes of 2026-12-29).
- **Glass rules**: at most ~15% of its body may cover a window, never the frontmost window. It crawls off if you move a window under it, and stays off the glass while you're busy (typing or full screen). It never climbs window tops.

## Home and warmth
- A flat rock under a heat lamp, plus a half-log hide.
- Warmth is a need, like hunger. Day lizards (Zest, Disco) are sluggish in the morning until they've basked. Night lizards (Rumble, Gremlin, Duchess) sleep in the hide by day, peek out in the evening, are lively at night, and love the warm rock at dusk.

## Enrichment and food
- A potted plant to climb and hide in, a branch leaning on the wall, and water droplets on the glass and wall to lick. No toys.
- Food is mostly hunting: crickets hop on the grass and moths land on the wallpaper; it freezes, stalks, then flicks its tongue. A mealworm dish is the backup when it's hungry and no bugs have come.

## You and the lizard
- **Taming**: wild at first, tame over days (the same mechanism as the cats' earned affection).
- **Cursor**: fast cursor movement nearby makes it freeze, or dash a short way. When the cursor is still and close, it slowly turns its head to look, and a tame one licks toward it. It never follows the cursor.
- **Clicking it**:
  - Tame: head turn and an air lick; Disco flashes his throat fan.
  - Wary: it freezes, then scuttles off.
  - Asleep: one eye opens, then the gecko licks its eye and goes back to sleep.

## Special moments
- Shedding every few days: it goes dull, peels in patches, and is brighter afterwards.
- Throat fan, push-ups and head bobs.
- The gecko eye lick.
- Sleeping flat on a warm spot or in the hide.
- Rumble's "to-KAY!" bubble at night.

## Tail drop
- **Trigger**: it takes a lot. Only a big fright, such as several fast cursor swipes right next to it plus clicks within a few seconds while it's already nervous. A tame lizard almost never drops it. At most once every few weeks.
- **What happens**: the tail drops off and wiggles on the ground for ~10 s, then fades. The lizard dashes to its hide and sulks.
- **Regrowth**: a stubby, off-colour tail that regrows over ~4 days. Duchess takes ~3 weeks.

## Clumsy and Reduce Motion
- **Clumsy lizards** sometimes slip a little down the glass and grip again, or miss a lunge at a bug and bump their nose on the glass.
- **Reduce Motion**: slow crawling only. No dashes or lunges. A dropped tail doesn't wiggle.

## Build order
1. Models and assets in Pixelwright, critiqued by the art-critic agent and fixed, then shown to the user for approval.
2. Sprite sheets.
3. Behaviour + tests.
4. The user looks at it in the running app.
5. Merge, then one release v0.4.0 covering cats + lizards (README sections and GIFs).

## Changes after the art review (2026-12-08)
- **Home objects**: a big wild rock (a flat slab on two stones) with a crevice under it, a branch growing in mid-air from the side of the screen to lounge on (reached by climbing the wallpaper), the basking dome clipped under that branch and warming the rock below, a cork-bark tube hide beside the half log, and a bromeliad growing from the grass instead of the potted plant (they climb it and drink from its cup).
- **Where they sleep by day**: no fixed bed. Each lizard picks its spot (rock crevice, cork tube, half log, bromeliad leaves, the high branch) through the learned-preferences engine, the same way the dogs learn favourites: each develops its own favourite over time, with an occasional change. This replaces "sleep in the hide by day".

## Changes after living with them (2026-12-29)
- **Lizards never jump.** They climb up and down everything: up the side of the rock instead of popping onto it, down the glass instead of letting go (at a run if you get busy), and up the rock when they come home from the garden. Their toes stay on the grass until they have hold of the wall or the glass.
- **The ceiling**: a fourth place to be, the top of the desktop (just under the menu bar). It climbs the wallpaper to the top, turns over and walks along upside down, hanging by its toes. It's behind the windows, like the wall, and is only reached by way of the wall. It picks a stretch no window covers, and doesn't go if there is none.
- **Walking in bursts**: very quick dashes of only a few steps (16–36 points, about half that when it's cold), then a dead stop, mostly short, with a longer look about and a lick of the air now and then.
