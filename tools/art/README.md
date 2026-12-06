# Art tools

Pixel art for Little Companion is composed here and then mirrored into the Pixelwright project "Little Companion".

- `compose.py` — parametric 48×36 side-view dog composer (breeds × poses: stand, walk, sit, sleep, bow, run, zoomies, paw-up, shake).
- `front.py` — front-facing and back-facing sits.
- `ollie_sheet.py` — builds a dog's 81-frame sheet (poses, sleep positions, 4 toys × 8, tail wags, jump, trip and tumble, grooming): `python3 ollie_sheet.py tools/art <breed>` (pudding = Ollie, biscuit, mochi, bean, pepper) writes `tools/art/build/<name>.png`; copy it to `Sources/LittleCompanion/Resources/`.
- `palette.json` — token → hex for every colour in the Pixelwright palette.
- `objects_grids.json` — the home objects as pixel grids (source of `Resources/objects.png`).
- `sleepers.py` — the curled, side and belly-up sleeping positions and their dream twitches.
- `kennel.py` — the side-on cabin (front walls + lit interior) and the object atlas: `python3 kennel.py ../../Sources/LittleCompanion/Resources`.
- `kennel_options.py` / `kennel-options.png` — the four kennel styles considered (A cabin was chosen).
- `bird_sheet.py` — the birds (Mango, Pearl, Kiwi, Sunny), 39 frames of 32×32 each on one rig: `python3 bird_sheet.py tools/art [name…]` writes `build/<name>.png` (+ `<name>_preview.png`, `birds_lineup.png`); copy them to `Sources/LittleCompanion/Resources/`.
- `bird_home.py` — a bird's tree (branches, birdhouse), swing, bell and dishes; packed into the objects atlas by `kennel.py`. `python3 bird_home.py` writes `build/bird_home_preview.png` with Mango on each perch. Perch heights are mirrored in `enum Tree` in `Sources/PetCore/Bird.swift`.
- `owl_sheet.py` — the owls: Moth (barn owl), Pip (little owl), Hedwig (snowy owl), Bramble (long-eared owl), 32 frames of 32×32 each on an owl rig built on the bird helpers: `python3 owl_sheet.py tools/art` writes `build/<owl>.png` + `<owl>_preview.png`; copy them to `Sources/LittleCompanion/Resources/`.
- `owl_home.py` — the owls' hollow oak and toys (mouse, pinecone, feather, lantern lit and unlit, log perch), packed into the objects atlas by `kennel.py`; `python3 owl_home.py tools/art` writes `build/owl_home_preview.png`. Perch heights are mirrored in `enum Oak` in `Sources/PetCore/Bird.swift`.
- `cat_sheet.py` — the cats (Miso, Inky, Clover, Earl): a 48×36 region-letter rig facing right, only the near eye side-on, plus a front-facing sit. `python3 cat_sheet.py tools/art` writes `build/<cat>.png` (53 frames in the order of `SHEET`), `build/cats_preview.png`, `build/cats_new_poses.png` and `build/cat_rows.json`; copy the four sheets to `Sources/LittleCompanion/Resources/`.
- `cat_home.py` — the cat tree (and its cubby front, drawn over a cat inside), the feather wand swinging, cardboard boxes (back + front layers, small and tipped), yarn ball + trail, crinkle ball, butterfly, landing dust and small dishes; packed into the objects atlas by `kennel.py`. `python3 cat_home.py tools/art` writes the mock-up scenes to `build/cat_*_mock.png`. Stand heights are in `TREE` (floor, cubby roof, perch).
