# Loved to Death: build brief

You are building a playable Windows demo of a 3D fixed-camera action RPG, from an empty repo to a tested `.exe`. You are on a Linux cloud machine with no screen and no graphics card. John is away from his PC and can't run commands, so you do all of the setup. Do not stop to ask questions: make the sensible choice, note it in `DECISIONS.md`, and carry on.

Read this whole file before starting, and read it again after any context compaction.

---

## 1. The game

**Pitch.** Diablo, but everyone is a cuddly toy. You are Scrap, a small patchwork bear who is always losing stuffing. The only way to stay "alive" is to rip parts off other toys and sew them onto yourself.

**World.** Toys are held together by being loved. The child grew up, the toys went into the attic, and the love ran out. Now their seams are failing and they take from each other. In the dark they have built a cathedral out of felt.

**Tone.** Play it completely straight. Grim narration, gothic architecture, religious dread. Nobody ever jokes or mentions that they are toys. The comedy comes only from how cute everything looks. Violence is stuffing, thread, buttons and squeaks. Never blood.

**Originality.** Every character, name and design is original. Nothing may resemble an existing toy brand, cartoon or game character.

### The core loop
1. You leak stuffing constantly, so you need to kill.
2. Weakened enemies come loose, and you can rip a part off them.
3. You sew that part on, there and then. It changes what one of your buttons does.
4. Parts wear out and fall off, so you need another.

If this loop isn't fun in a grey box, nothing else matters. Build it first.

---

## 2. Demo contents

8 to 12 minutes for a first-time player. Handmade level, not procedural.

### Controls
| Input | Action |
|---|---|
| Hold left mouse on ground, or WASD | Move (WASD overrides mouse) |
| Left mouse on enemy | Right arm attack (walk into range first) |
| Shift + left mouse | Attack on the spot |
| Right mouse | Left arm attack |
| Q | Head ability |
| Space | Legs: dodge |
| E (tap) | Rip a loose enemy |
| E (hold 1.2 s) | Sew on the part you are standing over |
| Esc | Pause: resume, restart, volume, fullscreen, quit |

**One slot, one button.** That is the whole build system: four slots, four buttons.

### Stuffing (health)
- Maximum 100. Leaks 0.8 per second everywhere except the Sewing Room and cutscenes.
- Kills drop fluff worth 8 to 14, pulled in when you are close. A rip gives 20.
- As it drops, Scrap visibly sags and gets thinner. Below 25, the screen edges fray and the heartbeat gets louder.
- You leave a trail of fluff on the floor that lasts 40 seconds. Enemies that cross it follow it to you.
- At 0: "You came apart." Restart from the last checkpoint with your current parts at half stitches.

### Rip and sew
- An enemy below 25% health becomes **Loose**: it wobbles, its seams gape, and a prompt appears.
- **Rip** is a 0.6 s finisher during which you can't be hurt. One of its parts tears off and lands on the floor. Hit-stop, camera kick, a burst of stuffing, a horrible tearing sound. This is the best moment in the game, so spend time on it.
- An ordinary kill drops fluff but no part. That is the choice: finish it safely, or get close and rip.
- **Sew** by holding E over a part. You are vulnerable and being hit interrupts it. The part you had drops to the floor.
- There is no bag and no inventory screen. Standing over a part shows a small panel comparing it with what you're wearing.
- Every part has 100 **stitches**. It loses them when you are hit and when you use its ability. At 0 it falls off and you are left with the bare version of that slot.

### Parts
| Part | Slot | What its button does |
|---|---|---|
| Bare head | Head | Weak headbutt |
| Bare arm (right) / stump (left) | Arm | Feeble slap / nothing. Scrap starts with the left arm missing |
| Bare legs | Legs | Short dodge |
| Rabbit head | Head | Shriek: stuns everything nearby for 1 s |
| Rabbit arm | Arm | Very fast light jabs that cause Unravelling |
| Rabbit legs | Legs | Long hop that passes over enemies |
| Bear head | Head | Bite and shake: heavy single-target damage, restores 10 stuffing |
| Bear arm | Arm | Slow overhead slam, area damage, knockback |
| Bear legs | Legs | Shoulder barge: the dodge knocks enemies down |
| Elephant head | Head | Trunk spray: a cone that Soaks enemies and puts out fire |
| Elephant arm | Arm | Wide sweep, double damage to Soaked enemies |
| Elephant legs | Legs | Stomp shockwave, and you can't be Soaked |
| The Favourite's arm | Arm | Golden thread: strong three-hit combo, never loses stitches |

Arms fit either side.

### Status effects
- **Unravelling:** loses stuffing three times as fast for 4 s, trailing thread.
- **Soaked:** 35% slower for 5 s and visibly heavy, but can't burn.
- **Burning:** heavy damage, spreads to nearby toys. Candles are the source. Luring enemies into candles should be a real tactic.

All three affect the player and enemies in the same way.

### Enemies
| Enemy | Health | Behaviour |
|---|---|---|
| **The Litter** (rabbits) | 24 | Packs of 3 to 5. They circle, then dart in |
| **Hugger** (bear) | 90 | Slow. Opens its arms, charges, grabs and squeezes. Mash to escape |
| **Weeper** (elephant) | 60 | Keeps its distance and sprays water. Flees when alone |

Every attack has a clear wind-up of at least 0.4 s that reads from the game camera.

### Boss: The Favourite
The toy that was loved most and never went in the attic. A huge fox in immaculate cream velvet, satin ribbon at the neck, the shop tag still in its ear. It is the only clean thing in the game.
- **Phase 1 (100 to 60%):** elegant and slow. Sweeping arm combos and a pounce.
- **At 60%:** its arm tears off and lands in the arena. It is sewable, so the player fights the second half wearing it.
- **Phase 2 (60 to 25%):** seams open, faster, knocks over candles, calls The Litter.
- **Phase 3 (below 25%):** desperate, trailing stuffing. It becomes Loose at 10%.
- **The kill** is one last rip: you pull out its heart-shaped squeaker. It squeaks once.
- **Ending:** Scrap sews the heart in. For the first time the leak stops and the music with it. Text: *"You are loved."* Pause. *"For now."* Then a card with time, rips, parts lost and stuffing spilled, and buttons to play again or quit.

### Level: six rooms
1. **The Box.** Scrap wakes in a cardboard box. Movement and leaking, taught without a tutorial popup.
2. **The Nave.** Felt pillars and corduroy pews. The Litter. First rip, first sewing, first left arm.
3. **Candle Chapel.** Huggers and candles. Teaches fire.
4. **The Sewing Room.** The only safe place. Pincushion altar, warm light, no leak, full refill, checkpoint. One of each ordinary arm on hooks to try.
5. **The Font.** Flooded crypt. Weepers with The Litter, and Soaking versus fire.
6. **The High Altar.** The Favourite.

Doors close when a fight starts and open when it is won. Each room has one or two lines of narration as on-screen text. Write them well, and keep them short.

### Not in this demo
Skill tree, more classes, save files, procedural levels, multiplayer, inventory, voice acting, gamepad. Do not build them or leave stubs for them.

---

## 3. Toolchain facts

All of this was tested on a Linux cloud machine before the brief was written. Trust it over memory.

**Setup.** Save this as `tools/setup.sh` and run it first. It is safe to run again, which matters because the machine can be replaced mid-project. Run it in the background if it might exceed the command time limit.

```bash
#!/usr/bin/env bash
set -euo pipefail
V=4.8
T="$HOME/tools"; TPL="$HOME/.local/share/godot/export_templates/$V.stable"
URL="https://github.com/godotengine/godot/releases/download/$V-stable"
mkdir -p "$T" "$TPL"
if [ ! -x "$T/godot" ]; then
  curl -fsSL -o "$T/godot.zip" "$URL/Godot_v$V-stable_linux.x86_64.zip"
  unzip -oq "$T/godot.zip" -d "$T"
  mv "$T/Godot_v$V-stable_linux.x86_64" "$T/godot"
fi
if [ ! -f "$TPL/windows_release_x86_64.exe" ]; then
  curl -fsSL -o "$T/templates.tpz" "$URL/Godot_v$V-stable_export_templates.tpz"   # 1.35 GB
  unzip -ojq "$T/templates.tpz" templates/version.txt \
    templates/windows_release_x86_64.exe templates/windows_debug_x86_64.exe \
    templates/linux_release.x86_64 templates/linux_debug.x86_64 -d "$TPL"
fi
if ! command -v xvfb-run >/dev/null || ! ls /usr/share/vulkan/icd.d/lvp_icd* >/dev/null 2>&1; then
  apt-get update -qq && apt-get install -y -qq xvfb mesa-vulkan-drivers >/dev/null
fi
"$T/godot" --version
uv run --no-project --python 3.13 --with bpy==5.3.1 python -c "import bpy; print('Blender', bpy.app.version_string)"
echo SETUP OK
```

**Blender** runs as its official Python package, `bpy`. It is the full Blender engine without the window. Run every asset script like this:
`uv run --no-project --python 3.13 --with bpy==5.3.1 python tools/assets/build.py --only bear`
It comes with numpy, so use the same environment for textures and audio. The exporter prints that Draco and MeshOptimizer are not available, which is harmless. The Blender API changes between versions, so inspect the installed one when a call fails rather than guessing. Cycles on the processor renders a 640-pixel preview in about 15 seconds at 24 samples.

**Godot's exit codes lie.**
- `--import` exits 0 even when a script has a parse error, and doesn't mention it.
- A runtime script error still exits 0.
- **Release builds don't report runtime script errors at all.** Error checks must run on the editor or debug build.
- So capture all output and fail on any `SCRIPT ERROR`, `Parse Error`, `Compile Error` or `ERROR:` line. Never rely on the exit code alone. Any ignored line needs an exact-match allowlist entry with a reason.

**Loading tests.** `--script foo.gd` and `--check-only` can't see autoloads and give false errors. Run tests as a scene instead: `godot --headless --path . res://tests/run.tscn -- <args>`. One test must `load()` every `.gd` and `.tscn` in the project.

**Speed.** `--headless --fixed-fps 60` runs much faster than real time, so full bot playthroughs are cheap. Use them often.

**Screenshots.** Headless mode has no renderer and returns a null image. Use a virtual screen with software rendering, which runs the real Forward+ renderer:
`xvfb-run -a -s "-screen 0 1920x1080x24" ~/tools/godot --path . --rendering-method forward_plus --audio-driver Dummy --resolution 1920x1080 res://tests/shots.tscn`
It is slow (allow 30 seconds or more per launch), so take many shots per launch. It looks right, but its frame rate means nothing.

**Exports.** The Windows exe exports fine from Linux. Flags such as `--headless`, `--fixed-fps` and `--log-file`, plus your own arguments after `--`, work in the exported game. Read results through `--log-file`. JSON files are only packed if the preset's `include_filter` has `*.json`. Set `binary_format/embed_pck=true` and `binary_format/architecture="x86_64"`.

**GitHub.** The exported exe is about 104 MB before any game data, and GitHub refuses files over 100 MB. Gitignore `build/` and `.godot/`. Do commit `.import` and `.uid` files. Zipped, the exe is about 37 MB, so deliver it as a zip on its own branch, `demo-build`, to keep `main` clean. From this machine you can push branches but not tags, and `gh api` works where `gh pr` does not.

**Facing.** A model whose face points to -Y in Blender faces **+Z** in Godot. Godot's `look_at` aims -Z, so characters will walk backwards unless you pass `use_model_front = true`. Fix this once, in the base class.

**Collision.** Naming a Blender object `Name-col` gives a visible mesh with collision. `Name-colonly` gives collision only. Empties import as `Node3D`, which suits sockets and spawn points.

---

## 4. Architecture

Godot 4.8, typed GDScript, Forward+, 1080p. It will be played on a Windows 11 laptop with an RTX 3050 Ti and 4 GB of video memory, at a target of 60 fps.

**Jointed teddies: no skeletons, no skinning.** Real vintage teddy bears have separate limbs on joints, and so do these. A body is a torso with sockets `head`, `arm_l`, `arm_r`, `legs`. Each part is its own rigid GLB with its origin exactly at the joint. Sewing a part on means swapping a child node. Keep every part's joint cross-section compatible so anything fits anywhere.

**One `Plush` class for everyone.** Player, enemies and boss share the same body assembly, stuffing, statuses, damage, squash and stretch and death. A rabbit's arm on Scrap is the same scene as on the rabbit.

**Animation in code.** Rotate and scale the sockets: waddle, idle breathing, wind-up, strike, hit squash, wobble when Loose, collapse on death as the stuffing goes out of them. Weight and bounce sell the plush look more than detail does.

**Tuning in one file.** Every gameplay number lives in `data/balance.json`, so John can tweak it without touching code.

**Camera.** Fixed angle: yaw 45°, pitch about 50°, narrow field of view (about 30°), gentle follow. Build rooms with tall walls at the back and low walls on the two sides nearest the camera, so nothing hides the player.

**Layout.** `assets/` (generated), `data/`, `scenes/`, `scripts/`, `tests/`, `tools/`, `shots/`, `build/`.

---

## 5. Art and sound

Everything is generated by scripts in this repo. Download no models, textures, fonts or sounds. One command rebuilds all of it from nothing.

**Shapes.** Join overlapping spheres, voxel remesh, smooth, decimate, smooth shade. The appendix has working code. Aim for 1,500 to 3,000 triangles per part and 15,000 for the whole boss. Use enough overlapping spheres that limbs read as one stuffed shape rather than a string of beads.

**What makes it plush**
- Seams where the halves meet: a pinched groove with raised stitches in contrasting thread.
- Mismatched button eyes. Muzzles, bellies and paw pads in a second fabric.
- Slight asymmetry and sag. New, perfect toys look wrong. Only The Favourite is perfect.
- Scrap is visibly made of leftovers, and every sewn part keeps its own fabric.
- No fur. It costs too much and isn't needed at this distance.

**Fabric.** Generate tileable albedo, normal and roughness maps for felt, fleece, corduroy, velvet and cardboard. Use triplanar mapping so nothing needs UVs: **object-space** for characters so the fabric sticks to them as they move, world-space for the level. Add rim light and soft diffuse wrap for a fuzzy edge.

**Palette.** Dark and warm. Deep plum, soot and moss surroundings, candle amber light, cold moonlight from high windows. Characters are lighter and more saturated than the floor so they always stand out. Stuffing is the brightest thing on screen.

**Lighting.** One shadowed directional light and at most four shadowed point lights in view. Glow on, light fog, no SDFGI.

**Sound.** Synthesise WAVs with numpy: tear, stitch, squeak, soft thump, footsteps, water, fire, heartbeat, and a slow detuned music-box loop with a low organ drone. The boss gets its own faster version. Vary the pitch each time a sound plays.

**HUD.** Minimal. A stitched heart that empties of stuffing, and a small paper doll of Scrap showing the four slots, their buttons and remaining stitches. Boss health is a ribbon that frays.

**Art review loop.** Render every part, every assembled character and every room from the actual game camera angle and look at the images yourself. Score each from 1 to 5 on:
1. Reads instantly as a cuddly toy
2. Silhouette differs from the others at game distance
3. Cute
4. No gaps, floating bits or bad overlaps

Anything below 4 gets reworked, up to five rounds. If it still falls short, simplify the design. Record scores in `shots/REVIEW.md`, and be honest.

---

## 6. Build order

Commit and push to `main` after each stage, because anything not pushed is lost if the machine is replaced. Keep `PROGRESS.md` current: done, next, known problems. Start by creating a `CLAUDE.md` that says to re-read `BRIEF.md` and `PROGRESS.md` at the start of any session and after compaction.

1. **Toolchain.** Run the setup, create the project, make one plush part, import it, take a screenshot, export for Windows and Linux, run the Linux one. Prove the whole path before building on it.
2. **Grey-box loop.** Capsules for characters. Move, attack, leak, Loose, rip, sew, stitches, falling off. Rule tests. Tune until it feels good.
3. **Bot.** See section 7. From here on it runs after every stage.
4. **Plush kit.** Scrap and all parts, through the art review loop. Swap out the capsules.
5. **Enemies.** All three, with statuses and fire.
6. **Level.** Modular kit, six rooms, doors, checkpoint, narration.
7. **Boss and ending.**
8. **Feel.** Sound, particles, hit-stop, camera, lighting, HUD, title screen, pause.
9. **Balance and performance.**
10. **Ship.** Full check, release export, and `LovedToDeath-win64.zip` pushed to `demo-build`. The zip holds the exe, `Benchmark.bat` and a short `READ ME.txt` with the controls and a note that Windows may warn about an unsigned app (More info, then Run anyway). README on `main` with a direct download link.

---

## 7. Proving it works

Write `tools/check.py`. It runs everything below, prints one line per check as `PASS`, `FAIL` or `NOT RUN` with the measured value, and exits non-zero if any fail. Run it in the background with its output saved to a log, because it will outlast the command time limit.

| ID | Check |
|---|---|
| C1 | All assets rebuild from an empty `assets/` folder with one command |
| C2 | Every script and scene loads, with no error lines |
| C3 | Rule tests pass: leaking, safe room, rip threshold, sewing and interruption, stitches and falling off, each status, every part on every valid slot |
| C4 | The bot finishes the demo on three different seeds in the debug build, with no error lines |
| C5 | A player who does nothing dies of leaking |
| C6 | The bot finishes the demo in an exported **release** build for Linux, and the Windows exe exported from the same commit is a valid 64-bit Windows program |
| C7 | In the busiest room and in the boss fight at 1080p: at most 800 draw calls, 600,000 triangles and 1 GB of video memory, and script plus physics time averages under 6 ms |
| C8 | Screenshots exist for all six rooms, all enemies, the boss in each phase, a rip, a sewing, the HUD and the ending. Every score in `shots/REVIEW.md` is at least 4 |
| C9 | The real Windows exe finishes a bot run on Windows, using GitHub Actions (below) |

**C9, Windows for real.** Add a workflow that runs on `windows-latest`, checks out `demo-build`, unzips the game and runs it with `--headless --fixed-fps 60 --log-file run.log -- --autoplay --seed=1`. Start it with `Start-Process -Wait -PassThru`, because a windowed program doesn't otherwise block or print. Fail the job unless the log shows the bot reached the ending. Read the result with `gh api`. If GitHub refuses the workflow file or Actions isn't available, mark C9 `NOT RUN` with the exact error. That is the only check allowed to be `NOT RUN`.

**Frame rate** can't be measured without a graphics card, so don't claim it. Instead add `-- --benchmark`, which plays through the busiest room and the boss fight for 60 seconds with v-sync off and writes average and 1% low fps to `benchmark.txt` beside the exe. `Benchmark.bat` runs it. John will run that on his laptop. Also add an fps counter on F3.

**The bot** (`-- --autoplay --seed=N`) plays through the same input actions a person uses. No teleporting, no invincibility, no changed numbers, no calling game functions directly. It logs time taken, rips, parts sewn, parts lost, deaths and lowest stuffing.

Use those numbers to balance. A healthy run takes 6 to 15 minutes of game time, sews on at least four parts, loses at least two to wear, and drops below 40 stuffing at least twice. If the bot never feels pressure, a person won't either.

**Don't fake it.** Never weaken, skip, stub or special-case a check to make it pass. If a check is wrong, fix it and explain why in `DECISIONS.md`. If something can't be done, say so plainly in the final report.

---

## 8. Final report

When the checks pass, print in the conversation:
1. The full output of a fresh `tools/check.py` run on the final commit
2. `git status --short` (empty), and the commit hash matching `origin/main`
3. The direct download link for the zip on `demo-build`, with its size
4. The bot's stats for each seed
5. What hasn't been tested on a real PC
6. What you are least happy with, and the three things you would do next

---

## Appendix: tested plush recipe

This ran on Blender 5.3.1 and its parts imported into Godot 4.8 with joints aligned. Start from it and improve it.

```python
import bpy
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, colour, rough=0.95):
    m = bpy.data.materials.new(name)
    if not m.node_tree:
        m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = (*colour, 1)
    b.inputs['Roughness'].default_value = rough
    return m

def tri_count(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)

def blob(spheres, material, voxel=0.018, tris=2500):
    """Merge overlapping spheres [(location, scale), ...] into one stuffed shape."""
    bpy.ops.object.select_all(action='DESELECT')
    obs = []
    for loc, scale in spheres:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, location=loc)
        o = bpy.context.object
        o.scale = scale
        obs.append(o)
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    o = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    r = o.modifiers.new('remesh', 'REMESH')
    r.mode = 'VOXEL'
    r.voxel_size = voxel
    s = o.modifiers.new('smooth', 'SMOOTH')
    s.factor, s.iterations = 0.6, 8
    bpy.ops.object.modifier_apply(modifier='remesh')
    bpy.ops.object.modifier_apply(modifier='smooth')
    d = o.modifiers.new('decimate', 'DECIMATE')
    d.ratio = min(1.0, tris / tri_count(o))
    bpy.ops.object.modifier_apply(modifier='decimate')
    bpy.ops.object.shade_smooth()
    o.data.materials.append(material)
    return o

def detail(loc, scale, material, rot=(0, 0, 0)):
    """Buttons, noses, muzzles, single stitches."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, location=loc, rotation=rot)
    o = bpy.context.object
    o.scale = scale
    o.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return o

def stitches(host, x, z0, z1, count, thread):
    """Lay stitches on the front surface by ray casting along +Y."""
    bpy.context.view_layer.update()
    out = []
    for i in range(count):
        z = z0 + (z1 - z0) * i / (count - 1)
        hit, p, n, _ = host.ray_cast(Vector((x, -3, z)), Vector((0, 1, 0)))
        if hit:
            out.append(detail(p + n * 0.004, (0.035, 0.009, 0.009), thread,
                              (0, 0.35 * (-1) ** i, 0)))
    return out

def export_part(name, objs, joint, folder):
    """Join, put the origin at the joint, export at the world origin."""
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.object
    o.name = name
    bpy.context.scene.cursor.location = joint
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    o.location = (0, 0, 0)
    bpy.ops.export_scene.gltf(filepath=f'{folder}/{name}.glb', use_selection=True,
                              export_format='GLB', export_apply=True)
    o.location = joint
    print('PART', name, tri_count(o), 'tris')
    return o

# Example: a bear's head. The face points to -Y.
fur = mat('fur', (0.42, 0.20, 0.09))
pale = mat('pale', (0.75, 0.55, 0.35))
button = mat('button', (0.01, 0.01, 0.015), 0.25)
thread = mat('thread', (0.70, 0.08, 0.06))

head = blob([((0, 0, 1.28), (0.40, 0.36, 0.36)),
             ((-0.3, 0.02, 1.58), (0.14, 0.08, 0.14)),
             ((0.3, 0.02, 1.58), (0.14, 0.08, 0.14))], fur)
extras = [detail((0, -0.32, 1.20), (0.17, 0.13, 0.12), pale),
          detail((0, -0.45, 1.24), (0.05, 0.03, 0.035), button),
          detail((-0.15, -0.325, 1.36), (0.055, 0.025, 0.055), button),
          detail((0.15, -0.325, 1.36), (0.075, 0.025, 0.075), button)]
extras += stitches(head, 0, 1.42, 1.62, 5, thread)
export_part('bear_head', [head] + extras, (0, 0, 0.98), '.')
```
