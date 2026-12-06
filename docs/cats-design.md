# Cats: agreed design (grilled 2026-12-01 → 12-06)

Four cats under **Change pet ▸ Cats**: Miso (orange tabby), Inky (tuxedo), Clover (calico), Earl (Siamese).
Base models are drawn: `tools/art/cat_sheet.py` (48×36, faces right, 8 poses: stand, walkA, walkB, sit, loaf, sleep, crouch, stretch;
only the near eye shows, side-on) and in Pixelwright project `prj_94fdece98201cefe` as "Cat Miso/Inky/Clover/Earl".

## Personalities (brain traits)
- **Miso**: food-motivated, warms up fast, hovers by an empty bowl.
- **Inky**: mischievous; most zoomies, most cursor hunting, most knocking toys off.
- **Clover**: independent, slowest to warm up, walks off after clicks, hops off a dragged window.
- **Earl**: chatty and clingy; most "mrrp" bubbles, sits as near the cursor as he dares.

## Home
- **Cat tree** bottom-left (where the dog kennel sits): scratching post, cubby to hide in, top perch to nap on; it is the launch pad for climbing.
- **Cardboard box** turns up every day or two for a few hours somewhere on the floor; the cat always investigates.
  Six "super cute" box moments: peek (ears + eyes over the rim, eyes follow the cursor), squeezed loaf in a too-small box,
  paws over the edge, pop-up when you move nearby, tail poke while asleep, box tip (peeks out sideways). Mock up first.

## Rhythm and food
- Crepuscular: naps lots by day, lively at dusk/dawn, night-time zoomies.
- Smaller bowls, small frequent meals.

## Windows (only when the desktop is visible, like birds)
- **Up**: stepping stones floor → tree → lower window top → higher window, ≤ ~60 px per hop; plus a rare climb up the side edge of a short window (≤ ~200 px).
- **Out of reach**: sits below staring up, tail twitching, gives up.
- **Down**: can jump down much higher than up (~300 px); higher than that, steps down window by window or climbs down the side.
- **Toys up top**: sometimes carries a toy up in its mouth; throwable toys also fade in on the window top while it climbs. It plays with them and knocks them off to watch them fall and bounce, then hops down.
- **Dragged window**: crouches and holds on (grumpy cats hop off).
- **Minimised or closed window**: it falls. Graceful cats twist and land on their feet (dust puff, "meant to do that" groom); clumsy cats splat, then scramble up.
- **Full-screen app**: simply covers it.
- **Clumsy cats**: sometimes come up short on a jump, scrabble at the edge, then pull up or drop.

## You and the cat
- **Earned affection** (learned preferences): ignores you at first; over days slow blinks, sits near the cursor, kneads.
  Fades slowly while you're away, never below a floor; after a long absence a "where were you" snub (turns its back ~1 min), then forgives.
- **Click**: content → slow blink or belly roll (click again → playful swat); grumpy → ear flick, tail lash, walks off; asleep → one eye opens, closes.
- **Cursor hunting**: only when playful and the cursor moves slowly within ~150 px; stalk, rump wiggle, pounce landing short; never follows across the screen; stops if the cursor stops or you're busy; a few times an hour at most.

## Cat-only actions
Kneading, face grooming, loafing, scratching the post, tail moods (up = happy, puffed = startled, flicking = annoyed), the big stretch,
night zoomies, sitting in the box, and **bug catching**: big leaps and pawing at a butterfly/fly; mostly misses, sometimes catches,
cups it, peeks, and it flutters off unharmed. Silent "prrr" purr (small vibrate) and "mrrp" bubbles.

## Toys
Yarn ball that leaves a short yarn trail as it rolls (uses the ball physics), feather wand on the tree, crinkle ball.

## Reduce Motion
No leaps, pounces or zoomies, no window climbing; still walks up the cat tree. Already on a window → climbs down calmly.

## Build order
1. Mock-ups (cat tree, box moments, toys, new poses) → user approval.
2. Sprite sheets. 3. Behaviour + tests. 4. User looks at it in the running app.
5. Merge + release v0.4.0 with a "Meet the cats" README section and GIFs.
