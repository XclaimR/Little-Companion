# Onboarding: "Who's coming home with you?"

Agreed with Nishanth on 28 December 2026. Planned for **v0.5.0**, Mac and Windows together.

**Why:** today the first launch quietly puts Ollie on the desktop. Nobody chooses a pet, names it, or hears about the 🐾 menu or the other 21.

**The idea:** a small garden opens once. A few pets come in, you pick one and name it, and it jumps or flies out of the window onto your real desktop, where its home is waiting.

## Who sees it
- By itself: only people with no saved pets, once.
- Anyone, when they ask: **Adopt a new pet…** in the 🐾 menu, which takes the place of **Change pet** (Nishanth, 28 December 2026).
- People who are updating see nothing new unless they look: **Rename…** and **Adopt a new pet…** in the 🐾 menu.

## 1. The garden
- A small window on the main display. Taking focus is fine here: you've just opened the app.
- A fence (cat), a tree (bird, owl), a rock (lizard), grass and a ball (dog).
- Sunny by day; dusk with a lantern and fireflies in the evening, by your clock.
- **Five pets come in, one of each species.** "Show me others" sends them off, each its own way (the cat along the fence, the dog over the lawn, the lizard off its rock, the bird and owl through the air), and five new ones come in the same way (asked for by Nishanth on 28 December 2026). Each is replaced by a different one of its species, so five looks show all 22. No species is ever missing.
- Pets are the same size as on the desktop: what you see is what you get, and the way out is seamless.
- **Pointing at a pet makes it happy.** No name or breed is shown. Each in its own way: a dog wags and faces you, a cat puts its tail up and blinks slowly, a bird raises its crest and hops, an owl tilts its head, a lizard looks up and flicks its tongue.
- **While they wait, they're busy with their own things** (asked for by Nishanth on 28 December 2026): the dog noses the ball, sniffs, scratches or glances back; the cat strolls along the fence, washes, swishes its tail or loafs; the bird sidles, preens, stretches or looks behind it; the owl looks right round, fluffs up or stretches; the lizard wanders over its rock, does push-ups or basks. All but the lizard blink (it has no eyes-shut frame, and most geckos have no eyelids). It is by chance, never the same thing twice running, with no more than two busy at once (blinking, loafing and basking don't count).
- None of it looks like the happy reaction, so pointing stays special. The place you can click moves with the pet; pointing at one in the middle of something makes it happy where it stands, and it goes back to its spot afterwards.
- Reduce Motion: they stay on their spots and only blink; the lizard keeps still.
- Clicking one brings it to the front. The others leave their own way while you name it; on **Choose again** it walks, jumps or flies back to its spot and they come back too. Nobody ever just appears or vanishes, except with Reduce Motion. The others wander off, unhurried and not sad.

Words: "Who's coming home with you?" · **Show me others** · **Skip**

## 2. The name
- A round brass tag, the same for everyone, with a small mark for the species: a paw, a feather or a leaf. Letters are stamped into it as you type.
- Its usual name is filled in already. Up to 14 characters, any language, no emoji. Empty keeps the usual name.
- Meanwhile its home fades in on the real desktop.

Words: "What will you call them?" · **Choose again** · **Bring them home**

## 3. The way out
| Pet | How it leaves |
|---|---|
| Dog | Takes a run-up, jumps over the bottom edge, lands on the desktop and shakes itself off. A clumsy one stumbles. |
| Cat | Hops onto the window's top edge, looks down, drops to the desktop. |
| Bird | Flies out, loops once, lands in its tree. |
| Owl | Glides out silently to its oak. |
| Lizard | Crawls over the window's edge and down the wallpaper to its rock. |

- The window closes behind it, and the tag is hung on its home: kennel, cat tree, tree, oak or rock. Never on the pet, where it couldn't be read.
- A new pet stays up for about its first five minutes, whatever the time, then keeps its species' hours. So an owl adopted at noon is seen before it goes to bed.
- Reduce Motion: it fades across instead.

Words, as it leaves: "They do their own thing. Just let them settle in."

## 4. The 🐾
After it lands, a small note beside the real 🐾: "Change, hide or say goodbye here." with a tick box, **Open at login**. It closes when you click it, or by itself after about 15 seconds. On Windows it says to look under the **^** if the 🐾 is hidden there.

## Skipping and stopping
- **Skip**, Esc or closing the window: the pet you'd picked arrives with its usual name, or Ollie if you hadn't picked.
- Quitting before you choose: the garden opens again next time. After you've picked: that pet arrives with its usual name.

## Afterwards
- The 🐾 menu uses your name for the pet. **Rename…** opens just the tag.
- **Your pets** in the 🐾 menu, by the names you gave them, goes back to a pet you've had before (agreed 29 December 2026). It shows once you've had two.
- Adopting another brings the ones you've never had first, and never the one on your desktop. The pet you have stays until you press **Bring them home**; then it walks, runs or flies off the side of the screen as the new one sets out, and its life is kept. Skip or Esc changes nothing.

## Not in it
- No "play with it" practice: the cursor doesn't control our pets.
- No personality quiz or reveal: you find out by watching.
- No sound, no network, no adoption paper.

## Later, if there are spare credits at the end of a week
**The pet's card**, opened from the 🐾 menu: its portrait, its tag and "Together since 28 December". Perhaps, after that, a few moments it adds quietly ("First time on a window"). No stats, no streaks, no personality, no notifications. For this, v0.5.0 only has to save the date you met.

## Order of work
1. **Art first**, in Pixelwright: the garden by day and dusk, the tag, the ways out. The art critic reviews it, it's fixed, then Nishanth approves it. **Done: approved on 28 December 2026**, stills and waiting loops. What there is and which frames are reused: `tools/art/README.md`, Onboarding.
2. Mac. **Built on 29 December 2026.** What happens in the garden is `Sources/PetCore/Garden.swift` (tested), and what it does with the app and the desktop is `Sources/LittleCompanion/Garden.swift`. Both are shared with Windows; the Mac's own window, typing and note are `GardenWindow.swift`.
3. Windows. **Built on 29 December 2026**: its own window, typing and note are `Windows/GardenView.swift`.
4. Nishanth tries it, then merge and release as v0.5.0.
