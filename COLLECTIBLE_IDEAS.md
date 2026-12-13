# A new collectable to replace medals

Medals are generic: they could belong to any game. This is a shortlist of replacements that fit STACKERZ's own world. That world is little ink-outlined friends who stack on each other, free caged sprouts, and travel through eight themed worlds. It uses the "cute but sinister" palette, with gold reserved for rewards.

Each idea keeps what works about medals today:

- **3 per level**, hidden, saved per level (`Session.has_medal`, `medal_count`).
- **Shown everywhere medals are shown:** the level card on the map, the lobby, save slots, and the secret vault unlock (every one found).
- **Comes in variants**, like the sprouts:
  - a colour or form per world or per slot (1st, 2nd, 3rd);
  - a "Found" album in the inventory where missing ones are dark silhouettes, the same way the Pets tab works.

---

## The shortlist

### 1. Seeds ⭐ (recommended)
A fat little seed with a leaf on top, which hops in place and has a face.

- **Variants:**
  - Each world has its own kind: acorn (meadow), pinecone (snow), pumpkin pip (haunt), cactus seed (west), coconut (pirate), date stone (desert), and glowing spore (alien).
  - Each level's three are gold, silver and bronze rims, so "find all 3" still reads.
- **Why it fits:** sprouts grow from seeds. Collecting seeds is literally collecting sprouts before they hatch, which ties the two systems together.
- **Reward hook:**
  - Every 10 seeds hatches a **rare sprout variant**, such as a golden or shiny version of a kind you already own.
  - Planting a world's full set grows a tree on that world's map. Seeds always feed back into the pets.
- **Pickup feel:** it pops, spins up, and a tiny sprout peeks out before it vanishes, with a soft "pip!" sound.

### 2. Lanterns
Paper lanterns with a little flame and a painted eye.

- **Variants:** the flame colour per world (red, teal, violet and so on). The lantern shape changes per world: round, square, and skull-shaped in haunt.
- **Why it fits:** it uses the art guide's "hanging things" and "glow around light sources" exactly. Found lanterns can hang on a string across the level card, the map node and the HUD.
- **Reward hook:** light every lantern in a world to light up that world's map at night (a lit-up map overlay) and open its secret level.

### 3. Charms
Hanging trinkets on a cord: a star, a moon, a tooth, a bell, a feather.

- **Variants:** one charm shape per world, in three metals (gold, silver, copper) for the level's three.
- **Why it fits:** it's straight from the style guide's "ropes with stars, moons and charms dangling from above".
- **Reward hook:** wear charms on your hat slot. Each set gives a cosmetic sparkle trail or a hat dangle, so it's visual only and fair online.

### 4. Golden Sprouts
A sprout that's been turned to gold, sitting curled up asleep.

- **Variants:** 58 kinds, the same as the sprouts. Each level has 3 fixed kinds, so the album fills in by kind.
- **Why it fits:** it's the most direct link possible, as a "shiny" version of the pets.
- **Reward hook:** a golden sprout can follow you like a pet, with a shimmer.
- **Risk:** it may blur with the caged sprouts, since there would be two kinds of sprout to find in a level.

### 5. Stacking Stones
Small painted cairn stones, each with a doodle.

- **Variants:** stone colour per world, and a doodle per slot (a dot, two dots, a squiggle).
- **Why it fits:** the game is about stacking. Each level's 3 stones stack into a tiny cairn on the level card, a 3-high stack when complete, which is an instantly readable progress meter.
- **Reward hook:** build big cairns on the world map as you collect, which makes a visible "monument" for each world.

### 6. Crowns
Tiny crowns, wobbly and hand-drawn.

- **Variants:** gem colour per world, and the level's 3 are gold, silver and bronze.
- **Why it fits:** it fits the minigames (King of the Hill and the winner's star) and the cute-tyrant joke.
- **Risk:** it's close to medals (generic "achievement" energy).

### 7. Spirit Wisps
Little teal ghost flames with eyes that drift away if you're slow.

- **Variants:** the wisp's colour and face per world.
- **Why it fits:** it uses the guide's spirit-teal accent and works nicely in haunt. It adds a mechanic: wisps flee for a second when you get close, so you have to corner them, which is fun in co-op ("you go round the other side!").
- **Reward hook:** feed wisps to a world's shrine to unlock costumes.

### 8. Stickers
Peel-off stickers stuck on walls in the level.

- **Variants:** sticker art per world (a cactus, a skull, a UFO) in common, shiny and holographic finishes for the three.
- **Why it fits:** it's playful and suits a party game. A sticker book in the inventory is the album, and your save card can show your favourite.
- **Reward hook:** stick them on your player card in the lobby.

---

## Recommendation

Go with **Seeds**:

- **Ties to the pets:** it's the only idea that links straight into the sprouts system (seeds hatch rare sprouts).
- **Variants:** it has natural per-world variants.
- **Gold, silver and bronze:** the rims keep the readable "3 per level" without looking like medals.
- **Easy to draw:** seeds are simple to generate in the ink style, as a chunky shape, one cel-shade step and a leaf.

Lanterns are the runner-up if you'd rather have something that looks great on the map.

## How the swap would work (for whichever you pick)

- **Code:** it's mostly a rename and new art. The `medal` entity, `Session.has_medal` and `medal_count`, the save data and the vault check stay, under a new display name and sprite.
- **Old saves:** save files keep working, because a found medal just becomes a found seed or lantern.
- **New art:**
  - one sprite sheet per variant (spin and pop frames);
  - an HUD icon, a map-card pip and an album page.
- **Sound:** a new pickup sound replaces `medal`.
- **Text:** the README, tutorial lines and the lobby's "Medals 2/3" become "Seeds 2/3".
