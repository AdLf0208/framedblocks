# FramedBlocks — Horizon port (slice: framed cube + block camo)

> **Format (2026-11-18): the port is now a flat SDK `.hmod`.** Horizon retired `.hnmod` in the
> mod-API merge (#16941, launcher ≥ 0.2.70); the bundle this file described (PR **#820**, closed in
> the 2026-11-18 format purge) was migrated to `horizon-mod.toml` + `Cargo.toml` +
> `src/lib.rs` (`impl mod_api::Hooks`) + `assets/`/`data/` at Horizon
> **`0b14f8acfd97fa2c750e42795249dcc981178ca4`** / horizon-mixins
> **`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`**, mod API `0.2`, port version **0.2.0**.
> Read **`## Migration to the SDK format`** first: it is the current state — file map,
> helper→hook table, build/check evidence, gaps and the changelog. Everything above it is the
> history of the retired bundle (pin `1d63e0a5`, `.hnmod`, `mixins/`, the staging ladder) and is
> kept as the record, not as instructions — none of `tools/horizon.py`, `compatibility.json`,
> `mixins/<id>/` or the `.hnmod` exists any more. `src/runtime.rs` was **byte-identical** to the
> retired `mixins/framedblocks/runtime.rs` (sha256 `26616be4…d525f`) from 0.2.0 to 0.2.1; 0.2.2
> renames one variant (`Held::Block` → `Held::BlockItem`, sha256 `d034d5da…8abd`) because the
> `fits` checker reads a bare `Block` as the SDK's non-exhaustive `type:Block` draft struct — see
> [Slice 0.2.2](#slice-022--the-camo-is-a-block-state-2026-11-21).


Ported from **FramedBlocks** (`XFactHD/FramedBlocks`, **LGPL-3.0-only**).
Upstream analysed at branch `26.1` (MC 26.1.2, mod 11.4.0), commit
`4f74728ea3d4f051b1fc96626e22bb04a7f4f8cc`; the ATM10 pack ships 10.6.1 for
1.21.1, whose camo semantics are the same. Analysis only: the port is a
clean-room Rust rewrite, not a translation. **Local-only** until the licence
allows derivatives *and* the maintainer approves publishing (ARCHITECTURE.md
§8).

This slice ships **one full-cube frame whose camo is a real block**: a framed
cube stores another block in its block entity, the client draws that block's
model in the frame's place, a right click with a block item applies it, the
framed hammer removes it, and a player break returns it. There is no fake
camo: the appearance is the camo block's own baked model.

## Probe result (brief step 1)

**Feasible at pin `c9d474d`.** The three needed capabilities exist and were
verified against the pin's source before any port code was written:

| Need | Pin API | Evidence |
|---|---|---|
| block entity (template must own one) | `native_block_entity` (API 15) | pin `native_hooks.rs:1555`, `new_block_entity` `:4200` |
| data to clients | `native_block_entity_update_tag` (45) + `native_block_entity_sync` (52) | pin `native_hooks.rs:1647`, `:3476` |
| draw another block at a position | `native_block_entity_submit` (71) + `native_draw_block` | pin `native_hooks.rs:1666`, `native_block_entity_draw.rs:439` |

The pin's `new_block_entity` refuses a mod block entity on a template with none
("no block entity …, its template has none"); API 129 ("whatever its
template") is a later revision. The port uses `minecraft:spawner` (a
`BaseEntityBlock` with no properties, menu or use). See FINDINGS.md §1.

The full probe with file:line and the upstream behaviour map is in
[`FINDINGS.md`](FINDINGS.md).

## Upstream behaviour extracted (files read)

Repo `XFactHD/FramedBlocks`, branch `26.1`, commit `4f74728e`.

- `src/main/java/io/github/xfacthd/framedblocks/common/block/cube/FramedCubeBlock.java:11`
  — the full-cube frame; default state `alt=false`, `reinforced=false`,
  `solid_bg=false` (those three flags are outside this slice).
- `api/block/IFramedBlock.java:92-107` — frame properties: wood map colour,
  `strength(2F)`, wood sounds, ignited by lava, occluding for a solid camo.
- `api/block/blockentity/FramedBlockEntity.java:112-157` — `handleInteraction`:
  an empty camo takes a camo factory for the held stack; a set camo takes the
  removal tool; otherwise the click falls through.
- `api/camo/block/AbstractBlockCamoContainerFactory.java:23-38,70-79` —
  `applyCamo`: the camo state is `BlockItem.getBlock().defaultBlockState()`;
  a framed block is refused; survival consumes one item.
- `common/data/camo/CamoContainerFactories.java:72-104` — `findCamoFactory`
  (any block item except a framed block's) and `isValidRemovalTool`.
- `api/camo/TriggerRegistrar.java:12` — the default removal tool is the
  framed hammer (or an item with the wrench-empty ability).
- `api/block/blockentity/FramedBlockEntity.java:231-252` — `setCamo` /
  `clearCamo`; a removal keeps the camo when the returned item does not fit.
- `api/block/IFramedBlock.java:148-152`, `FramedBlockEntity.java:682` — a
  frame placed with a block item in the **off hand** takes it as its camo.
- `api/block/IFramedBlock.java:215-224`, `FramedBlockEntity.java:692-716` — a
  break drops the camo item beside the frame.
- `client/model/baked/FramedBlockStateModel.java:106-146` — the client draws
  the camo block's model in the frame's place.

Where the rewrite differs from upstream is listed under **Deviations** below.

## Layout

```text
ports/framedblocks/
  horizon-mod.toml            the only manifest (id, version 0.2.0, api 0.2, [native] pins)
  Cargo.toml                  one crate; the only dependency is horizon-mod-api from .horizon/sdk/
  src/lib.rs                  the one #[mod_api::horizon_mod] impl Hooks, the two Parts, the glue
  src/runtime.rs              pure camo decision model + 12 unit tests (byte-identical, carried)
  assets/framedblocks/        blockstate, item definitions, models, both textures, lang
  data/framedblocks/          block + item facts, loot table, two recipes
  data/minecraft/             the mineable/axe tag
  LICENSE, LICENSE-NOTICE.md  both travel inside the package (LGPL-3.0-only)
  framedblocks.hmod           the delivered package (port root)
  tools/e2e.sh                screenshot differential + drops + save/reopen (needs a launcher build)
  notes.md, FINDINGS.md, VALIDATION.md
```

The retired `mixins/`, `content/`, `compatibility.json`, `rust-toolchain.toml`, `tools/horizon.py`,
`tools/package.py`, the `.hnmod` and the content `.hmod` are under
[`ports/_shared/evidence/framedblocks/retired-hnmod-0.1.0/`](../_shared/evidence/framedblocks/retired-hnmod-0.1.0/).

## Runtime (`runtime.rs`)

The pure model is upstream's interaction decision:

- `Held::{Block, Hammer, Other}`, `CamoAction::{Apply, Remove, None}`,
  `Render::{Camo, Frame}`.
- `camo_action`: a block item on an empty frame applies its block; the hammer
  on a set camo removes it; a block item on a set camo does nothing; a framed
  block and air are never camos.
- `render`: a set camo draws the camo block's default-state model, otherwise
  the frame's own texture.
- `camo_drop`, `consumes` (survival consumes, creative does not).

12 unit tests cover that matrix, including the empty-string camo a removal
writes to clear a client's copy (found by the test: `is_camo_block("")` first
answered true, which made a removed camo draw `Camo("")`).

## Content (inside the flat package)

- Block `framedblocks:framed_cube` on the **`minecraft:spawner`** template
  (hardness 2, resistance 3, wood sounds, no tool requirement; upstream's
  `strength(2F)` + wood). Its blockstate model is **empty** (a particle
  texture only, like vanilla's air model), so the block's own geometry is
  nothing and the block entity renderer is the only source of pixels.
  The spawner template was chosen at `1d63e0a5` because that pin only gave a mod
  block entity to a block whose template owns one; at the SDK the frame's own
  block entity type is declared in `src/lib.rs` (`block_entity_type` +
  `block_entity_part`), so the template is no longer load-bearing. It is carried
  unchanged because no in-game run at `0b14f8a` could confirm a plain template
  (`minecraft:oak_planks`, the pattern `justdirethings` uses) — the next in-game
  slice should try it and record the result.
- Item `framedblocks:framed_hammer` (`minecraft:stick` template, stack 1); the
  frame block has its own item (the content format adds one by default).
- Assets carried from the upstream repo (LGPL, local-only):
  `textures/block/framed_block.png`, `textures/item/framed_hammer.png`; the
  item model is a `cube_all` of the frame texture (upstream's item model shows
  the camo of the item's component, which this slice does not have).
- Recipes and loot are upstream's (`framed_cube`: planks + sticks → 4;
  `framed_hammer`: frame + sticks), the block is in `minecraft:mineable/axe`,
  and the loot table drops the frame; the camo is added by the native drop
  hook.

## Game glue (`src/lib.rs`)

- `BlockEntityPart::block_entity` gives the frame an empty saved compound on
  both sides; the frame's block entity type is declared for
  `framedblocks:framed_cube` in `register`.
- The camo compound is `Camo` (block id) + `CamoItem` (the item a break gives
  back). A removal writes **empty strings**, not absent keys: a client merges
  an update tag field by field, so an absent key would leave the old camo on
  screen.
- `block_entity_submit` draws the camo with `draw.block`; when no camo is set,
  or the camo block is not in this client's resources, it draws the frame with
  `draw.cube` and the frame sprite.
- A right click with a block item writes the camo through
  `BlockEntityRef::merge_data` (the `/data merge block` path, which also marks
  it changed and syncs it), consumes one in survival with
  `LivingRef::set_hand_item`, and answers `InteractionResult::SuccessServer`.
- The hammer puts the camo item into the first free main-inventory slot
  (`PlayerRef::set_inventory_slot`) and only clears the camo when it went in;
  with no room the camo stays, as upstream's `removeCamo`.
- A frame placed with a block item in the off hand takes it as its camo in the
  frame item's `ItemPart::on_block_placed_by` (upstream
  `tryApplyCamoImmediately`), consuming one in survival.
- A player break reads the camo in `BlockPart::on_destroyed_by_player`, while
  the block entity still exists, and `loot_drops` adds the item to the same
  tick's roll. The tick's end forgets a break whose loot never rolled
  (creative). This is the retired bundle's shape because `loot_drops` is the
  only drop hook with a full `ServerHost` (it can resolve an `ItemKey` for an
  arbitrary camo item); `block_drops` provides the block entity but only a
  `LevelHost`, which has no item-key lookup.

## Deviations and gaps

1. **One frame shape only** (the full cube). Panels, pillars, doors,
   double blocks, waterlogging, `alt`/`reinforced`/`solid_bg`, glowstone,
   intangibility and overlays are not ported. (Wrench frame rotation,
   screwdriver camo rotation and the cube-family item camo preview shipped
   in 0.2.9 / 0.2.8 below; the framed blueprint shipped in 0.2.10 as a
   stamp-on-frame subset, the camo applicator in 0.2.12 as a chest-menu
   subset, the framed slope in 0.2.13 as a stepped wedge, the framed
   slope panel in 0.2.14 as half that wedge, the framed extended
   slope panel in 0.2.15 as the front panel plus the fixed north panel
   and the framed panel in 0.2.16 as the fixed half-depth panel (which
   also unblocked the extended panel's jar recipe — see those slices;
   panels are no longer in the not-ported list), and the framed double
   panel in 0.2.17 as the two panels back to back with a camo on each
   half, including the panel placement replacement (see that slice;
   double panels are no longer in the not-ported list either), and the
   framed corner pillar in 0.2.18 as the quarter box turned by facing
   (see that slice; the corner pillar is no longer in the not-ported
   list either — the adjustable and divided double panels, the other
   double blocks, the straight/threeway pillars and doors still are).
2. ~~**Default-state block camos.**~~ **Superseded by 0.2.2**: the camo is a
   block **state** (`minecraft:grass_block[snowy=true]`), drawn with its
   properties; a *block item* still gives its block's default state (there is no
   item that carries a state). The wrench (frame rotation) and screwdriver
   (camo rotation) shipped in 0.2.9; the blueprint shipped in 0.2.10 (copy a
   frame's camo onto the item, stamp it on another frame); the applicator
   shipped in 0.2.12 (load camo stacks inside it through its menu, stamp
   them on empty frames). None of those routes carries a non-default state
   (a block item gives the default), so a specific state is still set by
   `/framedblocks camo <x> <y> <z> <state>` (a command).
3. **The camo returns on a player break, on an explosion break, on a
   level-side break, and on a mob break that drops loot.** The player path
   reads the block entity in `on_destroyed_by_player`; the explosion path
   pre-captures it in `explosion_detonate` (before any block is hit) into the
   same one-tick stash, and the blast's loot roll hands it back beside the
   frame (0.2.4, below). A level-side break (`/setblock … destroy`, a removed
   support) is never asked `loot_drops`, so its camo returns in `block_drops`
   instead (0.2.5, below): block entity present and no breaker named, with
   the camo item's key from a cache primed on a `ServerHost` — a `LevelHost`
   has no `item_key` (direct resolution is
   `blocked(LevelHost::item_key)`; the only resolver at that host is the
   hidden `mod_api::__private` re-export, which this port does not use). A
   mob break that drops loot (a wither's block break) passes `loot_drops`
   without a stash, so its camo returns in `block_drops` too (0.2.6, below):
   no player breaker, the mob named as breaker entity, block entity still
   live (the block is set to air only after its drops spawn) — widening the
   discriminator to `breaker`-none-only there cannot double-add, because the
   player path names its breaker and the explosion path's block entity is
   already gone. The alternative pre-capture in `living_destroy_block` is
   `blocked(living_destroy_block by:None coverage)` as a sole route: the pin
   asks it only for `by: Some` mob breaks, never for the `by: None` loot
   breaks (ravager crop trample, villager harvest). A piston break does not exist for
   these frames at all: the cube's PushPull reaction plus the block-entity
   rule mean a piston refuses the structure and destroys nothing
   (`blocked(PushReaction::Popped)`, measured in the camopiston slice
   below). Upstream returns the camo for any break that rolls its loot (a loot
   dynamic drop, `IFramedBlock.getCamoDrops`).
4. ~~**No frame overlay around a camo.**~~ **Corrected premise (overlay slice,
   2026-12-11): `blocked(Geometry::generateOverlayParts for
   FramedCubeGeometry/FramedSlabGeometry)`.** Upstream draws no frame border
   over a camo for any shipped shape (cube, slab, stairs, fence, fence gate),
   so there is no overlay to port: the frame texture is drawn only when no
   camo is set, exactly as upstream's camo model replaces the base model.
   The overlay mechanisms upstream does have belong to shapes this port does
   not ship (marked slime/redstone cubes, stone-button / marked-pressure-plate
   / shelf generated overlays, carpet `BlockOverlay`s) — **except the marked
   cubes, shipped in slice 0.2.7 below**. See the overlay slice
   at the end of this file.
5. **No apply/remove sound or particle.**
6. **A camo block with its own block entity** (a chest) is drawn as its baked
   block model, without the block entity animation (`draw.block` draws the
   block model only).
7. ~~The item model does not preview a camo.~~ **Cube-family preview shipped
   in 0.2.8** (below): a camo'd framed-cube / bouncy / redstone item renders
   its camo in the hotbar, inventory and hand. What remains:
   `blocked(SpecialModelPart cut to frame shape)` — a slab/stairs/fence/gate
   item cannot preview a camo cut to its shape (a special-model part is one
   whole resource model), and the item preview draws the camo block's
   default model, not its stored state's properties.
8. **The camo returns only into an empty main-inventory slot.** Upstream merges
   it into a partial matching stack too; with no empty slot the port keeps the
   camo even if a partial stack would have taken it (see the migration section,
   behaviour change 2).
9. **`/framedblocks camo` is registered by the SDK's command tree** and answers
   through `Commands::feedback`. The line is the same; `parse_camo_command` is
   kept and tested but the live path uses typed arguments, so a malformed line
   never reaches the mod (the dispatcher refuses it first). Since 0.2.11 the
   readout and the write are split usages: the readout is level 0 and the
   write form is `Command::op(..., 2)`, re-checked in the handler — see the
   0.2.11 slice below.

Skills: superpowers/using-superpowers,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

## Verification

Upstream analysed: `XFactHD/FramedBlocks`, branch `26.1`, commit
`4f74728ea3d4f051b1fc96626e22bb04a7f4f8cc` (MC 26.1.2, mod 11.4.0). The clone
is analysis-only and was deleted after this section was written.

### Runtime tests

| Run | Command | Result |
|---|---|---|
| standalone | `cargo test --workspace --locked --offline` | 12 passed, 0 failed |
| embedded (pin) | `horizon.py test` (`game::framedblocks::tests`) | 12 passed, 0 failed, 531 filtered |

The test matrix covers apply/remove/none, the framed-block and air refusals,
occupied-frame block items, render choice, the drop, survival vs creative
consumption, and the `/framedblocks camo` parser. Mutation check: changing the
command root name made `the_camo_command_takes_three_integers` fail; restored.

### Campaign-pin migration `1d63e0a5` (2026-11-10)

`compatibility.json` and the mixin plan now name Horizon
`1d63e0a5a37a7a708eb0b32b49bf0dfeb28ed8a9` (`game.rs` SHA-256 `64813cf4…cef80f`)
/ horizon-mixins `5a64af938ec86b00d53d16a408aabc0038fb3e57`; `tools/horizon.py`
is the campaign template's wrapper (`--lib game::framedblocks::`). The built
content mod is carried inside the one delivered `.hnmod` at
`mixins/framedblocks/data/framedblocks-content.hmod` and the `embedded-content`
injection at `content_root` writes it to `.horizon-cache/` (the AE2 one-file
pattern), so the e2e launches with no `--dev-mod`.

| Check | Result |
|---|---|
| `cargo fmt --all --check` + `rustfmt --edition 2024 --check mixins/framedblocks/*.rs` | clean |
| `cargo clippy --all-targets --locked --offline -- -D warnings` | exit 0, **0 warnings** |
| `cargo test --locked --offline` | **12 passed**, 0 failed |
| `tools/horizon.py stage/check/test/build --horizon …/pins/horizon-1d63e0a` | `cargo_exit: 0`, **0 warnings**, 12 embedded tests, fast build |
| `EMBEDDED=1 tools/e2e.sh` (control + camo + save/reopen) | **PASS**, `EXIT:0` — `ports/_shared/evidence/framedblocks/e2e.log` |
| control leg, same binary, `.horizon-cache` unusable | no framedblocks item, the block stayed `minecraft:air` — so the ids come from the embedded file |
| embedded file | written 7,612 B, byte-identical to `content/framedblocks.hmod` |
| `EMBEDDED=1 COUNTERFACTUAL=1 tools/e2e.sh` | **COUNTERFACTUAL PASS**, `EXIT:0` (diamond, not gold) — `e2e-counterfactual.log` |
| `content/framedblocks.hmod` | **7,612 B**, SHA-256 `6fd279ee4497…1960d`, 16 entries, content only |
| `framedblocks.hnmod` | **19,799 B**, SHA-256 `008508dbf22d…430e`, 16 entries incl. `mixins/framedblocks/data/framedblocks-content.hmod`; reproducible |

The slot's `stage/modded` tree is shared between ports that lease the slot, and
an earlier port's injected modules can survive there; this run cleared it first
and verified the staged `game.rs` named only `framedblocks` (2 modules) before
building, so the binary under test is this bundle.

### Ladder (pin `c9d474d`, `CARGO_INCREMENTAL=0`, `CARGO_BUILD_JOBS=2`)

Run in one `flock -w 3600 /tmp/opencode/campaign-build.lock` chain
(`target/logs/*.exit`, `target/horizon-*.log`):

| Step | Exit | Evidence |
|---|---|---|
| `cargo fmt --all --check` | 0 | clean |
| `cargo test --workspace --locked --offline` | 0 | 12 passed |
| `cargo clippy --workspace --all-targets --locked --offline -- -D warnings` | 0 | 0 warnings |
| `horizon.py stage` | 0 | `stage_changed: true`, staging 71.4 s (final sources) |
| `horizon.py check` | 0 | `cargo_exit: 0`, cargo 16.3 s, 0 warnings |
| `horizon.py test` | 0 | `cargo_exit: 0`, cargo 24.3 s, 12 tests, 0 warnings |
| `horizon.py build` | 0 | `cargo_exit: 0`, cargo 210.4 s, `target/horizon-cargo/fast/horizon-client` |
| ctl build (`--bin horizon-ctl`, fast) | 0 | `target/horizon-cargo/fast/horizon-ctl` |

The first, cold ladder run (before the final readout wording) also passed every
step: stage 184.4 s, check 86.4 s, test 195.5 s, build 310.4 s, all
`cargo_exit: 0`, 0 warnings. The final ladder re-staged the readout change and
rebuilt `horizon-client` in 3 m 30 s; the binary used by the final e2e is that
build (`target/horizon-cargo/fast/horizon-client`, 81,646,096 bytes).

### In-game e2e (`tools/e2e.sh`, offscreen renderer)

`/tmp/opencode/framedblocks-e2e-final.log`, exit 0. Survival accounting on a
5×5 stone platform at y=199, the frame at (100,200,100), the player at
(100,200,102):

- before: **66,059** frame-brown pixels in the central crop, **0** gold;
  `/framedblocks camo 100 200 100` reads `none`.
- right click with a gold block: one gold consumed (4 → 3), the block entity
  reads `minecraft:gold_block (item minecraft:gold_block)`, the client draws
  **54,468** gold pixels.
- break: drops `framedblocks:framed_cube` ×1 and `minecraft:gold_block` ×1.
- framed hammer on a second camo: the block entity reads `none`, the gold
  block comes back (3 → 4), and the break drops only the frame.
- an uncamo'd frame: break drops only the frame.
- save + quit + reopen: the block entity still reads the gold camo and the
  reload screenshot has **67,495** gold pixels; the break returns frame + camo.

Counterfactual (`COUNTERFACTUAL=1`, `/tmp/opencode/framedblocks-e2e-counterfactual.log`,
exit 0): the identical scenario with `minecraft:diamond_block` reads and draws
diamond (**57,094** cyan pixels) and drops diamond; no gold. A renderer that
ignored the stored camo, or one hard-coded to gold, fails one of the two runs.

### Content (`.hmod`)

`content/framedblocks.hmod`: **7,612 bytes**, SHA-256
`6fd279ee4497390870021d3483c7671e790d00ee288837d0450c6a2b9221960d`,
built by `cargo horizon-mod build`, `cargo horizon-mod check`:
`framedblocks 11.4.0 (mod, API 0.2, both) … no code: content only, nothing to run`.

### Cleanup

Only this port's build state was removed (`target/horizon-cargo`,
`target/mixins`, `target/staged`, and the `/tmp/opencode/framedblocks-hmod-target`
cache); the campaign-wide `clean-targets.sh` was not run while other ports were
building. The upstream clone was deleted.

### Fail-capable legs re-run at the same pin (2026-11-10)

The embedded run is the deliverable proof; the two differential legs were re-run
at the same pin against the same one-file bundle:

| Run | Result |
|---|---|
| `EMBEDDED=1 tools/e2e.sh` (control + camo + save/reopen) | **PASS**, `EXIT:0` — `evidence/framedblocks/e2e-embedded.log` |
| `EMBEDDED=1 COUNTERFACTUAL=1 SKIP_RELOAD=1 tools/e2e.sh` | **COUNTERFACTUAL PASS** (diamond, not gold), `EXIT:0` — `e2e-counterfactual.log` |
| `EMBEDDED=1 SELFTEST=1 SKIP_RELOAD=1 CONTROL=0 tools/e2e.sh` | **FAIL** as intended: the stored camo is asserted to be a diamond block after a gold click, `EXIT:1` — `e2e-selftest.log` |

A second `tools/package.sh` run reproduced `framedblocks.hnmod` byte for byte
(SHA-256 `008508db…430e`).

## Review repairs (PR #579, 2026-11-11)

Review: `ports/_shared/horizon-mods/reviews/pr-579-framedblocks.md` (COMMENTED, 3 items).

| Reviewer's item | This job |
|---|---|
| LGPL source-review limitation | not a defect: the port is LGPL-3.0-only like the original, with the licence and the complete corresponding source in the repository and archive |
| artifact not staged | **orchestrator** (no write access) |
| relative link `(XFactHD/FramedBlocks)` | already absolute; re-checked |
| (prose) the description was a source-reading journal ("Repo …, commit …, `src/main/java/…:11`") | **rewritten** for players: the full-cube frame, its properties, the camo interaction, then the one-shape and default-state limitations |

Artifact: `framedblocks.hnmod` **25,179 B** `2c0f21fd059b75b866831cb6acf679fa13b298e149b5a547ba8c5e27f87a7451`
(content `framedblocks.hmod`).

## Migration to the SDK format (2026-11-18, SDK `0b14f8a`)

Horizon's mod-API merge (#16941, launcher ≥ 0.2.70) retired the `.hnmod` container, and the
registry closed this port's submission (**PR #820**) with *"republish this as a native `.hmod`
with the SDK from the next Nightly"*. The port is now one flat package.

- **Pin:** Horizon **`0b14f8acfd97fa2c750e42795249dcc981178ca4`** (nightly 2026-11-18),
  horizon-mixins **`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`**, mod API **`0.2`**,
  launcher 0.2.78. The SDK is fetched into `.horizon/sdk/` and never packed.
- **Version:** the port's own **0.2.0** (the retired bundle was 0.1.0; a resubmission is always
  a new version).
- **Class + tier** unchanged: class **content**, tier **deep** (`ports/ledger.csv`;
  `atm10-sources.csv`). This slice is still the one full-cube frame, its camo block entity, the
  client renderer, the hammer and the two recipes — no machine/deep feature is added.

### Files created, files deleted

| Created | What it holds |
|---|---|
| `horizon-mod.toml` | the only manifest: `id`, `version = "0.2.0"`, `api = "0.2"`, `side = "both"`, the required `capabilities`, `[native]` with the exact `game`/`horizon`/`mixins` |
| `Cargo.toml` | the crate: `horizon-mod-api` from `.horizon/sdk/` and nothing else |
| `src/lib.rs` | the one `#[mod_api::horizon_mod] impl Hooks`, the `Frame`/`FrameItem` Parts and the glue, 4 glue tests |
| `src/runtime.rs` | the old `mixins/framedblocks/runtime.rs`, **byte-identical** (sha256 `26616be44389b2411e8f4da12652482d1f7676c064f8f1b10bb6d0bbb46d525f`, 240 lines; `cmp` clean against the retired copy and against the file inside the package) |
| `assets/framedblocks/`, `data/framedblocks/`, `data/minecraft/` | the old `content/` tree, moved to the package root and byte-identical (`cmp` per file ran in the same `mv`) |
| `LICENSE-NOTICE.md` | licence provenance + the carried-content statement; travels inside the package with `LICENSE` |
| `.gitignore` | `/target`, `/.horizon`, `/Cargo.lock` (trap 5) |
| `framedblocks.hmod` | the delivered package, port root |

| Deleted | Why | Where it went |
|---|---|---|
| `mixins/framedblocks/` (`horizon-mixin.toml`, `runtime.rs`, `support.rs`, one helper per hook, `data/framedblocks-content.hmod`) | the plan/injection schema and per-hook helpers are not part of any SDK package; the embedded content is unnecessary because `assets/`/`data/` ship in the flat package | `runtime.rs` → `src/`; the helper bodies → the Parts in `src/lib.rs`; the tree at `evidence/framedblocks/retired-hnmod-0.1.0/mixins/` |
| `framedblocks.hnmod` | retired container (launcher ≥ 0.2.70 cannot load it) | `evidence/.../framedblocks.hnmod` |
| `content/horizon-mod.toml`, `content/framedblocks.hmod`, `content/target/…hmod` | the second package; the flat package carries content itself | the manifest merged into the root `horizon-mod.toml`; the built files at `evidence/.../` |
| `compatibility.json`, `rust-toolchain.toml` | `[native]` in the manifest is the pin; the pinned Horizon decides the toolchain | `evidence/.../` |
| `tools/horizon.py`, `package.py`, `package.sh`, `notice.py`, `test_stage.py`, `test_template.py`, `tools/audit/`, `tools/__pycache__`, `.github/workflows/ci.yml` | the staging/packaging/ladder machinery; none of it applies to the flat package | `evidence/.../tools/`, `evidence/.../.github/` |
| `Cargo.lock` | not needed without registry deps and it changes the artifact (trap 5) | not kept |

**Kept:** `tools/e2e.sh` (the scenario is still the only in-game oracle; its header now says it
needs a launcher-built game and that the embedded-cache legs are retired), `notes.md`,
`FINDINGS.md`, `VALIDATION.md`, `README.md`, `LICENSE`.

**Build tooling note:** `ports/tools/build-slot.sh` speaks the retired staged tool (`stage`,
`plan`, the mixins CLI). For an SDK package every command runs **directly in the port** inside a
lease, which only supplies the slot and `CARGO_INCREMENTAL=0`:
`BUILD_LOCAL=1 ports/tools/build-slot.sh run --job sdk-fb --port ports/framedblocks --step test
-- bash -c 'cd ports/framedblocks && cargo test --offline'`. The `--port` is a label, not a `cd`
(RTV trap 1), and there is no stage, no `--target-dir` and no mixins pin in the build.

### Helper → hook table

| Retired injection (pin `1d63e0a5`) | SDK 0.2 | Where |
|---|---|---|
| `[[module]] runtime` | `src/runtime.rs` as an ordinary module (`pub mod runtime;`) | `src/lib.rs` |
| `[[module]] state` (`support.rs`) + `static STATE` | the Parts below; no shared mutable session state except the one-tick broken-frame stash | `src/lib.rs` |
| `block_entity` HEAD (`native_block_entity`, API 15/129) | `BlockEntityPart::block_entity`, `Some(Compound::new())`; the type is declared with `Registrar::block_entity_type("framed_cube").blocks(&["framed_cube"])` and attached with `block_entity_part` | `Frame` |
| `block_entity_update_tag` (API 45) | `BlockEntityPart::block_entity_update_tag` returning both keys, always (empty for a removal) | `Frame` |
| `block_entity_submit` (API 71) | `BlockEntityPart::block_entity_submit`; `native_draw_block` → `draw.block(BlockKey, &[])`, `native_draw_cube` → `draw.cube(…, [CubeFace::new(FRAME_SPRITE); 6], 0xFFFFFF)` | `Frame` |
| `use_item_on` HEAD (API 13), `claimed = true` | `BlockPart::use_item_on` returning `Some(InteractionResult::SuccessServer)`; `native_with_mod_block_entity` writes → `BlockEntityRef::merge_data`; `consume_held` → `LivingRef::set_hand_item`; `native_give_stack` → `PlayerRef::set_inventory_slot` | `Frame` |
| `place_block` HEAD (API 14) | `ItemPart::on_block_placed_by` on the `framedblocks:framed_cube` **item** (the upstream `setPlacedBy` moment); the placer's off hand is `LivingRef::hand_item(host, Hand::Off)` | `FrameItem` |
| `destroy_block` HEAD (API 14) | `BlockPart::on_destroyed_by_player`, reading the block entity while it is still in the world | `Frame` |
| `loot_drops` HEAD (API 75) | `Hooks::loot_drops` (full `ServerHost`, so an arbitrary camo item resolves to an `ItemKey`) | `Mod` |
| `server_tick` HEAD (API 1): inventory resend | **gone**: `set_hand_item` is a cell write with the engine's own slot sync, so no resend is needed | — |
| `server_tick` HEAD: stale break cleanup | `Hooks::server_tick`, `ServerTickEnd`, clears the one-tick stash | `Mod` |
| `register_commands` HEAD (API 8) | `Hooks::register_commands`, `Command::new("framedblocks camo <x:integer> <y:integer> <z:integer>")` | `Mod` |
| `perform_command` (API 8) | `Hooks::run_mod_command`: typed `CommandInvocation` (`literals`, `argument("x")`), `Commands::feedback` for the reply, `Flow::Cancel` when answered | `Mod` |
| `embedded_content.rs` + `data/framedblocks-content.hmod` | **gone**: `assets/` and `data/` are inside the flat `.hmod` | — |
| item tag / lang / recipes / loot | unchanged; carried at the package root | `assets/`, `data/` |

`runtime.rs` is untouched: `camo_action`, `render`, `camo_drop`, `consumes`,
`parse_camo_command`, `is_camo_block`, the constants and the 12 tests are called exactly as
before. `parse_camo_command` is still unit-tested, but the live command path now uses the SDK's
typed arguments (`CommandInvocation::argument`), which is why the glue has its own
`is_camo_command`/`camo_position` with tests.

### Behaviour changes caused by the mapping

1. **`SuccessServer` instead of `SUCCESS`.** A block Part runs on the server only, so it cannot
   swing a client prediction; `SuccessServer` swings the server's hand, the same visible result
   the retired `swing_arm()` had.
2. **The camo returns only into a free main-inventory slot.** Upstream's `Inventory.add` also
   merges into a partial stack; the SDK has no public "add to inventory" that reports whether
   everything went in (its `player_give_stack` throws the overflow at the player, which is
   *not* the "keep the camo" rule). The port therefore looks for an empty slot 0–35 and keeps
   the camo otherwise; with a partial matching stack and no empty slot it keeps the camo where
   upstream would merge (recorded as a deviation).
3. **No inventory resend hook.** `set_hand_item` writes the slot and the engine's tick sync
   sends it; the retired port's tick-end resend existed because its own `held_mut` write was
   invisible to the hub's slot diff.
4. **The camo write is transactional.** `merge_data` is `/data merge block`: it loads, marks
   the chunk changed and sends the update, so the explicit `native_block_entity_sync` call and
   the "mark the chunk modified" workaround are both gone.
5. **The readout checks the block entity type** (`BlockEntityRef::kind(host).id(host)`) instead
   of matching a `BlockEntity::Mod(id)` variant; a vanilla block entity at the position now
   answers "another block entity" rather than being mistaken for the frame.

### Build and check (verbatim)

```sh
# runtime + glue tests, and the lint gate, in a lease that only supplies the slot
BUILD_LOCAL=1 ports/tools/build-slot.sh run --job sdk-fb --port ports/framedblocks --step test \
    -- bash -c 'cd ports/framedblocks && cargo test --offline'
# → test result: ok. 16 passed; 0 failed  (12 runtime + 4 glue)

BUILD_LOCAL=1 ports/tools/build-slot.sh run --job sdk-fb --port ports/framedblocks --step lint \
    -- bash -c 'cd ports/framedblocks && cargo fmt --check && cargo clippy --all-targets --offline -- -D warnings'
# → Finished `dev` profile … (0 warnings, exit 0)

rm -f Cargo.lock
BUILD_LOCAL=1 ports/tools/build-slot.sh run --job sdk-fb --port ports/framedblocks --step build \
    -- bash -c 'cd ports/framedblocks && cargo horizon-mod build'
# → SDK 0b14f8a (build 0b14f8acfd97fa2c750e42795249dcc981178ca4) in ./.horizon/sdk
# → Built ./target/horizon-mod/framedblocks.hmod

BUILD_LOCAL=1 ports/tools/build-slot.sh run --job sdk-fb --port ports/framedblocks --step check \
    -- bash -c 'cd ports/framedblocks && cargo horizon-mod check framedblocks.hmod &&
        cargo horizon-mod fits framedblocks.hmod --build nightly'
# → framedblocks 0.2.0 (native-mod, format native-1/0b14f8ac…/e59da909…, for 26.3)
# → 31432 bytes, SHA-256 82fb24e0…7a7e, unsigned        CHECK_EXIT:0
# → FramedBlocks: / 0b14f8a  made for                    FITS_EXIT:0
```

`BUILD_LOCAL=1` on every step: the automatic forward would sync the port to the far box, and
the SDK package needs its `.horizon/sdk` beside it; the local lease is the supported path here.

### Package

`framedblocks.hmod` — **31,432 B**, SHA-256
`82fb24e0051b77cf7d3b2eb76e3694077602c09cb0800b150aad3802c0857a7e`, **23 entries**:
`horizon-mod.toml`, `Cargo.toml`, `LICENSE`, `LICENSE-NOTICE.md`, `README.md`, the 13 carried
`assets/`+`data/` files, `src/lib.rs`, `src/runtime.rs`, `uses.json`. Built twice with identical
bytes (the same hash both times). The licence files travel **inside** the package (the LGPL
condition). `src/runtime.rs` inside the package hashes to `26616be4…d525f`, the retired file.

The package's own `uses.json` (324 entries) names the hooks and methods the Parts implement:
`hook:block_entity`, `hook:block_entity_update_tag`, `hook:block_entity_submit`,
`hook:use_item_on`, `hook:on_block_placed_by`, `hook:on_destroyed_by_player`, `hook:loot_drops`,
`hook:register_commands`, `hook:run_mod_command`, `hook:server_tick`; the matching
`method:BlockEntityPart::*`, `method:BlockPart::*`, `method:ItemPart::on_block_placed_by` and
`method:Hooks::*`; `handle:BlockEntityRef::merge_data`/`data`/`kind`,
`handle:ItemKey::id`/`BlockKey::id`, `handle:LivingRef::set_hand_item`/`hand_item`,
`handle:PlayerRef::is_creative`/`inventory_slots`/`set_inventory_slot`,
`handle:BlockEntityDrawContext::block`/`cube`, `handle:Registrar::block_entity_type`/
`block_entity_part`/`item_part`. It also lists `hook:blocks`, `hook:command` and
`method:Hooks::blocks`/`command`, which the mod does **not** implement — the checker
over-approximates from names in the source (`Command`, `.blocks(...)`); `cargo horizon-mod
check` passes with them, so they are not a subscription claim. Never read that file as the
hook list; the table above is.

Evidence: [`ports/_shared/evidence/framedblocks/sdk-0b14f8a/`](../_shared/evidence/framedblocks/sdk-0b14f8a/)
(`unit.log`, `lint.log`, `build.log`, `check.log`, `fits.log`, `sha256.txt`,
`package-entries.log`, `runtime-carry.log`, `sdk-uses.json`).

### Traps this migration cost

1. **The SDK must be beside the port.** `cargo test` needs `.horizon/sdk/`; a fresh clone gets it
   from the first `cargo horizon-mod` command. Here it was copied from the already-migrated
   `ports/imfast/.horizon/sdk` (same pin, gitignored, 21 MB) so the build stayed offline.
2. **`BlockEntityPart` is a supertrait pair.** The type needs **both** `#[mod_api::horizon_part]
   impl BlockPart for …` and `impl BlockEntityPart for …`; a `BlockEntityPart` alone does not
   attach. `Registrar::block_entity_part` also returns `Result<(), BlockEntityPartError>` — an
   unchecked call is an `unused_must_use` warning at `-D warnings`.
3. **`BlockEntityPart` needs a declared type.** Attaching a Part to an undeclared block entity
   type is refused at load (`attached … to undeclared native block entity type`); declare it first
   with `r.block_entity_type("<path>").blocks(&["<block path>"]).build()`.
4. **Handle methods, not host methods.** The inventory and level reads are on `PlayerRef`:
   `player.inventory_slots(host)`, `player.set_inventory_slot(host, slot, stack)`,
   `player.level(host)`, `placer.level(host)`. Calling `host.player_inventory_slots(...)` does not
   exist.
5. **`item_key` takes an `Identifier`, not a `&str`.** `host.item_key(&Identifier::parse(id).ok()?)`
   for a camo item id; `host.block_key(id)` is the `&str` one.
6. **`JavaString` has no `From<String>`.** NBT keys and string values take
   `str.into()`/`as_deref().unwrap_or("").into()`; a `String` must be borrowed first.
7. **A Part is not the mod.** Parts are `Send + Sync + 'static` structs built in `register`; the
   `Hooks` methods (the command, the loot hook, the tick) live on the `Mod` instance. State shared
   between them is a module `static` (the one-tick broken-frame stash), not a field.
8. **`CommandInvocation` is `#[non_exhaustive]`.** It cannot be built in a unit test; the glue's
   helpers take `&[String]`/`&[CommandArgument]` so they stay testable.
9. **`cargo fmt --all` would format the fetched SDK.** Use `cargo fmt` / `cargo fmt --check`
   (RTV trap 4). The SDK path dependency is a sibling of the crate, not a workspace member.
10. **The old layout is refused before the first build.** `mixins/`, `content/`, the `.hnmod` and
    `compatibility.json` had to move out of the project root first (`unexpected package path`).
11. **`cargo horizon-mod build` packs; it does not compile against the game.** The real native
    build is `horizon-launcher native-build . --instance <i> --trust-native-code`, which is not
    installed here and has no game build at `0b14f8a` (the shared binaries are at `1d63e0a5` and
    `41f822b6`). Compile evidence is `cargo clippy --all-targets` / `cargo test` against the
    pinned SDK API crate — the crate the launcher builds against — plus `check`/`fits`.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

### Verification (SDK `0b14f8a`)

| Check | Command | Result |
|---|---|---|
| Runtime tests first, before glue | `cargo test` with only `src/runtime.rs` in the crate | **12 passed**, 0 failed |
| Runtime + glue | `cargo test --offline` | **16 passed**, 0 failed (`evidence/…/unit.log`) |
| Lints | `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings` | exit 0, 0 warnings (`lint.log`) |
| Package | `cargo horizon-mod build` | `target/horizon-mod/framedblocks.hmod`, exit 0 (`build.log`) |
| Reproducible | second `cargo horizon-mod build` after `rm -f Cargo.lock` | same 31,432 B, same sha256 `82fb24e0…7a7e` |
| Registry check | `cargo horizon-mod check framedblocks.hmod` | `framedblocks 0.2.0 (native-mod, format native-1/0b14f8ac…/e59da909…, for 26.3)`, **31,432 B**, sha256 `82fb24e0…7a7e`, **exit 0** (`check.log`) |
| Fits the pinned build | `cargo horizon-mod fits framedblocks.hmod --build nightly` | `0b14f8a  made for`, exit 0 (`fits.log`) |
| `runtime.rs` untouched | `cmp src/runtime.rs <retired>` and `unzip -p framedblocks.hmod src/runtime.rs \| sha256sum` | `26616be4…d525f`, both clean (`runtime-carry.log`) |
| Skills line | `python3 ports/tools/check-skills.py --notes ports/framedblocks` | `Skills line present`, **SKILLS GATE: PASS** |

### Gaps after the migration

1. **No in-game run at `0b14f8a`.** No `horizon-launcher` and no game binary at this build; the
   `tools/e2e.sh` scenario was last proved on the retired bundle (`e2e-embedded.log`). The
   behaviour claims here are the *mapping* (each retired hook to a typed Part at the same vanilla
   call site), the type-checked glue, the package check, and the carried rules — not a gameplay
   run. The first slice at a launcher-capable box builds the game with the `.hmod` installed and
   records the transcript (the script's `EMBEDDED=1` path already launches with no `--dev-mod`).
2. **No log service in the SDK.** The retired hook's per-reset log line does not exist, so the
   e2e's assertions lean on the block entity readout (`/framedblocks camo`), the inventory counts
   and the screenshots (they already do).
3. **The spawner template is legacy** (see Content): it no longer decides block entity creation,
   but swapping it for a plain template is a content change that needs the in-game run to confirm.
4. ~~**State-specific camos are still not expressible from an item**~~ — **closed by 0.2.2**
   (2026-11-21): the block entity stores the full state string and the renderer draws it with its
   properties, so `/framedblocks camo <x> <y> <z> minecraft:grass_block[snowy=true]` works and is
   drawn (see [Slice 0.2.2](#slice-022--the-camo-is-a-block-state-2026-11-21)). What stays open is
   the *player* route to a non-default state: upstream's wrench rotation and camo applicator, and
   the blueprint, are still not ported.

### Changelog for the resubmission

> Supersedes #820, closed because Horizon retired `.hnmod` (#17992). Changes: the port is now one
> flat SDK package (`api = "0.2"`, `[native]` pinned to `0b14f8a` / `e59da90`, version 0.2.0)
> with its content (`assets/`, `data/`) inside it, so the embedded-content injection and the
> AEo-style cache write are gone. The hooks are typed Parts against hosts and events:
> `BlockEntityPart` on `framedblocks:framed_cube` for the block entity, its update tag and the
> client renderer, `BlockPart::use_item_on` for the camo interaction, `ItemPart::on_block_placed_by`
> for the off-hand camo on placement, and `Hooks::loot_drops`/`on_destroyed_by_player` for the camo
> return. The camo write is `BlockEntityRef::merge_data` (the `/data merge block` path with its own
> `setChanged` and client sync) instead of a pin-internal block-entity write, and the hand item is
> consumed with `LivingRef::set_hand_item` instead of the hub's inventory resend. `runtime.rs` and
> its 12 tests are byte-identical to the retired bundle's.

## Review fixes (2026-11-18) — registry source review #1209

Skills: superpowers/using-superpowers,systematic-debugging,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

File: `var/review-all/1209-framedblocks.md`. Package **0.2.1**, `framedblocks.hmod` 32,045 B,
sha256 `c1fa1450fd3a25b8335a55bd0bec5c3c58544caa85140e7b4772fe89cdc2a225`.

1. **`src/lib.rs:251`/`:144`/`:172` an off-hand camouflage consumed a block item but stored only
   its block and item ids, so a component-bearing block item (a filled shulker box) came back as
   a plain item on removal or break.** The frame now refuses such a camo instead of storing it
   lossily: `runtime::may_be_camo(components, damage)` is false for a stack with a component patch
   or damage, and `camo_plan` returns `Plan::None` for it (the click is left to the game, nothing
   is consumed). Pinned by
   `a_camo_item_that_carries_data_is_refused_rather_than_come_back_plain` (unit). `cargo test`:
   **17 passed**. Clippy also caught one pre-existing `!x.is_none()` in the placement path, fixed.

**In-game leg.** `ports/tools/launcher-game.sh run framedblocks` → `PASS` + `E2E EXIT:0`
(`ports/_shared/evidence/framedblocks-e2e/e2e-launcher.log`); the package-less Nightly fails at the
first phase (`…-control.log`, `EXIT:1`). The camo tests still store and return a plain block item;
a component-bearing one is refused by the unit test above.

## Slice 0.2.2 — the camo is a block state (2026-11-21)

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `0a875da91dbb0fdcb7ba8c42c11341aa229af51a` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, launcher 0.2.92, game 26.3.
**Version 0.2.2.** Class **content**, tier **deep** (unchanged): the slice changes what the
block-entity renderer draws and what the block entity stores, and adds no machine or menu.

### The gap it comes from

The port's own gap list, verbatim:

> 4. **State-specific camos are still not expressible from an item** (inherited): a block item
> gives its block's default state; the port stores the block id and draws that default state. An
> SDK `BlockState` *could* be stored in the saved data (a block id plus properties), but the item
> path only ever supplies the default; a later slice should store a full state for a camo placed
> by a command/blueprint.

The jar's own vocabulary agrees that a camo is a state, not a block: `desc.framedblocks.stored_camo
= Camo: %s` and `tooltip.framedblocks.camo_rotation.true = The targetted camo can be rotated`
(FramedBlocks 10.6.3), and upstream's apply path reads
`BlockItem.getBlock().defaultBlockState()` into a camo container that holds a `BlockState`. Until
0.2.2 the port threw the properties away, so a stair camo could never face east and a log camo
could never lie down — and every later family that moves a state (the wrench's rotation, the camo
applicator, the blueprint) had nothing to move.

Tier: this is the deep half the ledger already assigns (custom renderer input + block-entity
data), not a new tier. The item path is unchanged; the state route is a command (and, later, a
blueprint).

### What changed

| File | Change |
|---|---|
| `src/camo_state.rs` (new) | the pure rule: `CamoState::parse` splits a `/setblock` state (`minecraft:oak_stairs[facing=east,half=top]`) into the block and its properties, and refuses anything a canonical state cannot be (no block, unclosed list, empty list, a property without a name or value, an empty property, text after the list). 8 tests. |
| `src/lib.rs` | the camo write stores the **state string**; `block_entity_submit` draws `event.draw.block(key, state.properties())`; a block item contributes `block_state_default` + `block_state_string` (exactly the old default-state camo); the readout canonicalises through `block_state_string` and says `(no item)` for a block with none; `/framedblocks camo <x> <y> <z> [state:text]` reads without a state and **sets** with one, refusing (`'…' is not a block state`) anything `block_state_id` will not parse, and `never a camo` for a framed block. |
| `src/runtime.rs` | the rules and their tests unchanged; one variant renamed `Held::Block` → `Held::BlockItem` (see the trap below). sha256 `d034d5da760d9480364dd10fa85b030e3f73c496a17e00dc4a0f51e1b9478abd`. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.2; `[native]` moved to `0a875da` / `e59da909`; the description names state camos and the command. |
| `tools/e2e.sh` | phase 7 (the state: default → no snow, `snowy=true` → snow, refusal, drop), phase 8 (both carried recipes crafted through the table grid), `SELFTEST_STATE=1`, `SELFTEST_RECIPE=1`, `KEEP=1`, a `snow` colour counter; phase 9 is the old save/reopen. |

**Old worlds still load**: a stored bare block id (`minecraft:gold_block`) *is* a state string (the
block's default), so no migration is needed and the readout prints it unchanged.

### Red → green (TDD)

The tests came first, against a stub that kept the whole stored string as the block and no
properties — 0.2.1's behaviour. Verbatim failure (evidence `sdk-0a875da/red.log`):

```
---- camo_state::tests::the_properties_after_a_block_id_are_kept_in_order stdout ----
thread 'camo_state::tests::the_properties_after_a_block_id_are_kept_in_order' (3791854) panicked at src/camo_state.rs:64:9:
assertion `left == right` failed
  left: "minecraft:oak_stairs[facing=east,half=top]"
 right: "minecraft:oak_stairs"

test result: FAILED. 19 passed; 6 failed; 0 ignored; 0 measured; 0 filtered out
```

`the_properties_after_a_block_id_are_kept_in_order`, `a_state_without_a_block_is_refused`,
`an_unclosed_property_list_is_refused`, `a_property_must_have_a_name_and_a_value`,
`an_empty_property_is_refused` and `text_after_the_property_list_is_refused` were the six. After the
parser: `test result: ok. 26 passed; 0 failed`.

### Ladder (0a875da)

`BUILD_LOCAL=1` on every step (the port's `.horizon/sdk` is the 0a875da SDK copied from an
already-migrated port; the automatic remote forward does not sync it).

| Step | Result |
|---|---|
| `cargo fmt --check` | clean (`sdk-0a875da/clippy.log`: `FMT_CLEAN`) |
| `cargo clippy --all-targets --offline -- -D warnings` | exit 0, **0 warnings** |
| `cargo test --offline` | **26 passed**, 0 failed (17 carried + 8 `camo_state` + 1 new glue test) (`sdk-test.log`) |
| `cargo horizon-mod build` twice, `rm -f Cargo.lock` before each | **36,119 B**, sha256 `aea0763a00cc2239a3e014ef1554b8af85f3e9133c361008336b680666887983`, `cmp`-identical (`build.log`) |
| `cargo horizon-mod check framedblocks.hmod` | `framedblocks 0.2.2 (native-mod, format native-1/0a875da…/e59da909…, for 26.3)`, 36,119 B, `CHECK_EXIT:0` |
| `cargo horizon-mod fits framedblocks.hmod --build 0a875da` | `0a875da  made for`, exit 0 |
| `cargo horizon-mod fits framedblocks.hmod --build 0b14f8a` | `0b14f8a  fits`, exit 0 (the pin run is a tautology; this one is not) |
| `python3 ports/tools/verify-sdk-package.py framedblocks` | **1/1** |

### The trap this slice hit: a bare `Block` (and how the state argument had to be `text`)

Three in-game rounds and one `fits` run taught the slice's API edges; each is recorded because the
next port will meet them:

1. **`fits --build 0b14f8a` failed on 0.2.1's shape** — *"the type `Block` can no longer be built
   with a literal, and `src/lib.rs:310` builds it"*. The trigger is the *variant* `Held::Block
   { .. }`: `uses.json` reads a bare `Block` as the SDK's `type:Block` draft struct, which is
   `non_exhaustive` and not constructible (the same false positive that hit `sushigocrafting`,
   `toolbelt` and `mekanism`). Renaming the variant to `Held::BlockItem` cleared it; the 0.2.1
   evidence only ran `fits --build nightly`, which is the `made_for` build and cannot see it.
2. **A `set` literal after the arguments is not in the tree at this pin.** Two usages (`… <z>` and
   `… <z> set <state>`), which is how `ironjetpacks` registers a longer form, gave
   `Incorrect argument for command` at `set` in game.
3. **`word` cannot carry a state.** `minecraft:grass_block` in a `:word` argument answered
   `Expected whitespace to end one argument, but found trailing data` — brigadier's unquoted
   reader stops at `:`, `[`, `]` and `=`.
4. **What works**: one usage, `framedblocks camo <x:integer> <y:integer> <z:integer>
   [state:text]` — a greedy `text` argument as the optional last node (the shape `rftoolsbase`'s
   `[nonce:word]` proved and this slice extends to `text`). Measured in game.

### In game (launcher build at 0a875da)

`ports/tools/launcher-game.sh run framedblocks` → **PASS**, `EXIT:0`
(`ports/_shared/evidence/framedblocks-e2e/e2e-launcher-0.2.2.log`). Phases 1–6 and 8 are 0.2.1's
(gold camo by right click, the readout, the draw, the break drop, the hammer, an uncamo'd frame,
save/reopen); phase 7 is the new family, verbatim:

```
== 7. the camo is a block state and the client draws its properties ==
  read: framedblocks camo 100 200 100 = minecraft:grass_block[snowy=false] (item minecraft:grass_block)
  snow pixels in state-plain.png: 153
  read: framedblocks camo 100 200 100 = minecraft:grass_block[snowy=true] (item minecraft:grass_block)
  snow pixels in state-snowy.png: 20870
  snow pixels: 20870 with the state, 153 without
  refusal: framedblocks camo 100 200 100 = 'minecraft:stone[nope=1]' is not a block state
  read: framedblocks camo 100 200 100 = minecraft:grass_block[snowy=true] (item minecraft:grass_block)
  break: … "drops":{"framedblocks:framed_cube":1,"minecraft:grass_block":1} …
```

Phase 8 crafts both carried recipes through the crafting table's own grid (the parity rule's
sharpest case — a carried recipe that is never crafted is dead data):

```
== 8. the carried recipes craft (frame, then hammer) ==
  frame grid result: framedblocks:framed_cube 4
  framed_cube: 1 -> 5; planks 0 -> 0; sticks 0 -> 0
  hammer grid result: framedblocks:framed_hammer 1
  framed_hammer: 1 -> 2; sticks left 0
```

The grid is filled one item at a time (`fill_grid` picks the stack up and right-clicks one into
each slot), the **result slot 200** is asserted to hold the right id and count *before* it is
taken, and the post-craft counts prove the ingredients were consumed (planks 4→0, sticks 4→0 and
0 for the hammer, frames 4→2).

Each assertion can fail, and each was watched failing:

| Leg | Result |
|---|---|
| main (`e2e-launcher-0.2.2.log`) | **PASS**, `EXIT:0` |
| control — the same Nightly **without** the package (`GAME=$CONTROL_GAME`) | `EXIT:1` at phase 1 (there is no `framedblocks:framed_cube` to place) (`e2e-launcher-control-0.2.2.log`) |
| `SELFTEST=1` (the stored camo asserted to be diamond after a gold click) | **FAIL**, `EXIT:1` (`e2e-selftest-0.2.2.log`) |
| `SELFTEST_STATE=1` (the stored state asserted to be `snowy=true` after `snowy=false` was set) | **FAIL**, `EXIT:1` (`e2e-selftest-state-0.2.2.log`) |
| `SELFTEST_RECIPE=1` (the frame grid asserted to give a framed hammer) | **FAIL**, `EXIT:1` (`e2e-selftest-recipe-0.2.2.log`) |
| `python3 ports/tools/check-e2e-logs.py framedblocks-e2e --strict` | `logs=7 ok=7 missing-exit=0 bad-exit=0`, exit 0 |

The snow is the differential: the two screenshots are the same scene and differ only in the stored
state's `snowy` property, so a renderer that ignored the properties (0.2.1: 153 vs 153) fails
`expect_more_colour`, and one that drew nothing fails `expect_colour`. A `snow` colour counter is
used instead of `white` because the survival HUD and the command's own chat line are white in
*both* shots (2,601/2,466 measured) — the background cancels out, the state does not.

### Coverage (ruling 2026-11-20)

| Family (jar) | State | Where it is proved |
|---|---|---|
| the framed cube block, its item, its block entity | `tested` | e2e phase 1 (`setblock`, texture), phase 2 (empty compound), phase 7/8 (state preserved) |
| applying a camo with a block item | `tested` | phase 3 (one item consumed, readout, 54,469 gold px) |
| removing a camo with the framed hammer | `tested` | phase 5 (item back, readout `none`) |
| the camo item returned on a player break | `tested` | phases 4, 6, 7 (state camo drops `minecraft:grass_block`), 8 |
| the camo as a **block state** (new) | `tested` | phase 7 (readout + 153 → 20,870 snow px + refusal + `SELFTEST_STATE`) |
| `/framedblocks camo … [state]` | `tested` | phases 2–8 (read), phase 7 (set, refuse) |
| the two recipes (`framed_cube`, `framed_hammer`) | `tested` | phase 8: the 3x3 grid crafts each with its declared pattern, the result slot holds `framed_cube 4` / `framed_hammer 1`, the ingredients are consumed (planks 4→0, sticks 4→0 and 0, frames 4→2), and `SELFTEST_RECIPE=1` fails when the frame grid is asserted to give a hammer |
| `/framedblocks` tab completion | `tested` | implicitly: the tree's kinds are what the refusal and the set prove |
| every other frame shape, the frame flags, waterlogging | `not ported` | out of this slice (gap 1) |
| the wrench, camo rotation, camo applicator, blueprint, item camo preview | `not ported` | gap 1/2; the state now exists, the tool does not |
| frame overlay, sounds/particles, camo rotation overlay | `not ported` | deviations 4/5 |
| a camo that is itself a block entity | `blocked(draw.block draws the baked model only)` | deviation 6 |
| the camo on a non-player break (explosion, mob, piston) | `blocked(block_drops carries a LevelHost, which cannot resolve an arbitrary ItemKey)` | deviation 3; the *explosion* pre-capture via `explosion_detonate` is the route a later slice should try |

### Deviations this slice adds

1. **The state route is a command.** Upstream's non-default states come from the wrench (rotation),
   the camo applicator (a clicked block's state) and the blueprint; none of the three exists yet,
   so a player can only *read* a state the port already stores, and set one with
   `/framedblocks camo <x> <y> <z> <state>`.
2. **A state whose block has no item** (`minecraft:wheat`) stores and draws, and its break drops
   nothing (`block_item` is None, so `CamoItem` is empty and the readout says `(no item)`); upstream
   would drop the block's item, which does not exist.
3. **The readout is canonical**: `block_state_string` writes every property the block has
   (`minecraft:grass_block[snowy=false]`), where 0.2.1 printed the bare id. The e2e's gold
   assertions still match because a property-less block serialises as its bare id.

### Changelog for the resubmission

> Version 0.2.2 (supersedes 0.2.1, which superseded #820). The camo is now a full **block state**:
> the block entity stores `/setblock`'s serialised state (`minecraft:grass_block[snowy=true]`) and
> the client draws it with those properties, so a stair's facing and a log's axis are expressible.
> A block item still applies its block's default state; `/framedblocks camo <x> <y> <z> [state]`
> reads the stored state and sets one (a property the block does not have is refused and the old
> camo stays), and a break drops the state's item. `src/camo_state.rs` is the new pure parser (8
> tests); `src/runtime.rs`'s rules are unchanged apart from renaming `Held::Block` to
> `Held::BlockItem` (`fits --build` read the bare name as the SDK's non-constructible `type:Block`).
> The `[native]` pins move to `0a875da` / `e59da909`.

## Slice 0.2.3 — four more frames, camo cut to shape, the invisible-frame fix (2026-12-10)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.3.**
Class **content**, tier **deep** (unchanged). Licence LGPL-3.0-only (rank 1).

This slice re-cuts the port to `11cd443` and adopts the sound part of NatzxXT's offer on
`AdLf0208/framedblocks` issue #1 (four new frames, shape-cut camo, invisible-frame fix,
geometry tests), converted from the attached legacy `.hnmod` zip to the flat `.hmod` layout.
The offer was built against Horizon `9f42064`; its `.hnmod` structure is retired, so the
conversion is: extract the embedded `framedblocks-content.hmod` to flat `assets/`+`data/`,
keep the geometry rules in `src/runtime.rs`, and re-express the pin-internal `support.rs`
glue (`native_draw_*`, `native_block_entity_sync`, …) on the SDK's typed Parts. The scratch
inventory is at `var/migration/framedblocks-recut-scratch/` (`framedblocks.zip`, 16 entries;
`offered/`, `jar/` extracts). Full triage with file:line is in
[`var/migration/framedblocks-recut.md`](../../var/migration/framedblocks-recut.md).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMES`/`is_frame_block` for the five frames; `frame_boxes` (+ `turn`, `step_box`, `stairs`, `fence`, `gate`) from a frame state's properties; `is_camo_block` refuses every frame. 10 new geometry tests (red first: `evidence/framedblocks/repin-11cd443/red.log`, 36 compile errors against the stub, then green). |
| `src/lib.rs` | One block entity type (`framed_cube`) declared for all five blocks; `FrameItem` on all five frame items; `block_entity_submit` draws shape-aware: the cube wears the camo state's model, the other shapes wear its faces cut to their boxes (`FaceSprite::quad_on` + `draw.quad`, tinted by `block_tint_color`); a camo whose model shows no face on any side (chest/bed/sign) draws the frame instead — on **both** paths (`camo_model_draws` gates `draw.block`, whose `true` answer for a known-but-empty model is what made cube frames vanish). `is_frame` reads the block part of any frame state. |
| content | Slab/stairs/fence/fence-gate block facts (vanilla `oak_*` templates — the SDK gives a mod block entity to any template), empty-model blockstates, item models, loot, recipes, tags (`slabs`/`stairs`/`fences`/`wooden_fences`/`fence_gates`, mineable/axe ×5), lang (`en_us` extended, `pt_br` taken), one creative tab. Slab loot reworked to the 26.3 `modifier`/`match_block` shape (double → 2) — the offer's `functions[]` shape is the retired 1.21 form. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.3; `[native] horizon` `11cd443`; description now names all five frames. |

### Deviations from the offer (recorded, not silent)

1. **Refusal at apply is not ported; the fallback is at draw.** The offer refuses a
   model-less camo in the click handler (`support.rs:245-249`, `:298-300`). At this SDK the
   empty-model test needs the client's resolved sprites (`block_sprites` is a `ClientHost`
   read), which the server's `use_item_on` cannot call. So a chest camo is stored (by click
   or command) and the break returns it, but the client draws the frame — never nothing. The
   user-visible difference from the offer: the item is consumed/stored instead of the click
   being refused.
2. **`Held::Block` stays `Held::BlockItem`** (the offer's variant name trips `fits`, see
   0.2.2). The geometry tests were kept, adapted to the rename.
3. **Fence/gate recipe categories** are the offer's (`misc`/`redstone`); the jar's are
   `building`. Patterns, keys and counts are jar-identical; category only groups the recipe
   book.
4. The cube keeps its legacy `minecraft:spawner` template; the four new frames prove plain
   templates carry the block entity at this pin.

### Ladder (11cd443, evidence `ports/_shared/evidence/framedblocks/repin-11cd443/`)

| Step | Result |
|---|---|
| `cargo test --offline` | **38 passed**, 0 failed (26 carried + 10 geometry + 2 glue) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings |
| `cargo horizon-mod build` twice, `rm -f Cargo.lock` before each | **54,700 B**, sha256 `e882a3b92164be1d1622779248edc750a214503a6741cc707bf5c3988ee4bf8e`, 68 entries, `cmp`-identical |
| `cargo horizon-mod check` / `fits --build 11cd443` | `CHECK_EXIT:0` / `FITS_EXIT:0` (`11cd443 made for`) |
| `verify-sdk-package.py framedblocks` | 1/1 |

### In game (launcher build at 11cd443, `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-0.2.3.log`: **PASS**, `EXIT:0`. Phases 1–8 and 12 are 0.2.2's; the
new phases, verbatim counts:

```
== 9. the four new shapes wear the camo cut to their own shape ==
  slab gold: 65497; full cube from the same aim: 110668; allowed at most 85%
  stairs gold: 88997; full cube from the same aim: 110696; allowed at most 90%
  fence gold: 22750; full cube from the same aim: 111093; allowed at most 50%
  gate gold: 46521; full cube from the same aim: 111535; allowed at most 75%
  double slab break: … "drops":{"framedblocks:framed_slab":2} …
== 10. a camo whose model draws nothing (a chest) falls back to the frame ==
  read: framedblocks camo 100 200 100 = minecraft:chest[facing=north,type=single,waterlogged=false] (item minecraft:chest)
  brown pixels in vanish-chest.png: 69473
== 11. the four new carried recipes craft ==
  slab grid result: framedblocks:framed_slab 6
  stairs grid result: framedblocks:framed_stairs 4
  fence grid result: framedblocks:framed_fence 3
  gate grid result: framedblocks:framed_fence_gate 1
```

Each shape's count is measured over a wide crop against a full cube shot from the same aim
immediately after (the central crop cuts a cube's top off, which is why the first version of
this phase, measured against phase 3's count, failed on a correct half-height slab). The
screenshots were also read visually: slab half-height, stairs stepped, fence a lone post
(no connections set), gate posts-and-bars with its two gaps, and the chest camo drawn as the
brown frame lattice — see the kept scratch screenshots named in the log.

Fail-capable legs on the same bytes: `SELFTEST_VANISH=1` (`e2e-selftest-vanish-0.2.3.log`,
**FAIL** `EXIT:1` — a chest camo asserted to draw no frame texture, saw 69,473 brown) and
`SELFTEST_SHAPE=1` (`e2e-selftest-shape-0.2.3.log`, **FAIL** `EXIT:1` — the slab grid
asserted to give stairs). The vanish phase also caught a real defect on its first runs: the
cube path trusted `draw.block`'s `true` for a chest and drew nothing (0 brown pixels);
`camo_model_draws` now gates it, and the 69,473 count is the fixed behaviour.

Harness fixes this slice needed (all in `tools/e2e.sh`): re-teleport before measured shots
(breaks knock the player about), settle waits between crafting clicks, a plain click (not
shift-click) to put a cursor stack down in the crafting menu, and clearing ground item
entities before the double-slab count.

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| slab/stairs/fence/gate frames + block entities on oak templates | `tested` | phase 9 (readout `none`, camo stored, break drops frame + camo) |
| camo drawn cut to each shape | `tested` | phase 9 wide-crop ratios vs same-aim cube + screenshots read visually |
| double slab drops 2 | `tested` | phase 9 (`drops: framed_slab 2`) |
| model-less camo (chest) falls back to the frame | `tested` | phase 10 (69,473 brown px; `SELFTEST_VANISH` fails) |
| slab/stairs/fence/gate recipes | `tested` | phase 11 (grid result + ingredient counts) |
| fence connection bars (north/east), outer stair corners | `tested` (2026-12-10 slice below) | phase 12: wide-crop bars vs post-only from south and east; NE-quadrant corner differential vs the mirror and the straight control |
| fence south/west bars, inner_left/top-half stairs | `tested` (2026-12-11 slice below) | phase 13 (perpendicular bars +114%/+67%; inner NW 2100 vs outer 467; top-half NW 2103 vs bottom 467, NE parity 2399=2399) |
| inner_right corner, gate open/in-wall | `unit-tested only` | `runtime.rs` geometry tests; not yet drawn in game |
| tags (`slabs` etc.), creative tab | `in package, not asserted in game` | carried content, entries in the delivered `.hmod` |
| refusal of a model-less camo at click time | `blocked(server has no sprite read)` | deviation 1 above |
| everything from 0.2.2's table | unchanged | phases 1–8, 12 |

### Changelog for the resubmission

> Version 0.2.3 (supersedes 0.2.2). Re-cut to Horizon `11cd443`. Four new frames — slab,
> stairs, fence, fence gate — each with its own block entity, recipe, loot and lang, adopting
> NatzxXT's issue #1 offer (converted from its legacy `.hnmod` to the flat `.hmod` layout).
> The camo is now drawn cut to the frame's own shape (`FaceSprite::quad_on`), and a camo
> whose block has no model of its own (a chest, a bed, a sign) draws the frame instead of
> vanishing — the invisible-frame fix, at draw time on both the cube and the shaped paths
> (the SDK's server host cannot read sprites, so the click-time refusal is not ported). A
> double slab drops two framed slabs. `src/runtime.rs` gains the five-frame geometry
> (`frame_boxes`, 10 tests); the package is 54,700 B, sha256 `e882a3b9…4bf8e`.

## Slice: connected fence bars + outer corner stairs drawn in game (2026-12-10, evidence-only on 0.2.3)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version stays 0.2.3** — no
package byte changed (see below), so this is an evidence-only slice: the geometry was already
correct and already shipped in 0.2.3; only its in-game proof was missing. Class **content**, tier
**deep** (unchanged). Licence LGPL-3.0-only (rank 1).

### The gap it comes from

0.2.3's coverage row: *"fence connection bars, stair corners/top half, gate open/in-wall —
unit-tested only; in game only post / straight-bottom-east / closed-south were drawn."* This slice
closes the brief's two families — north+east connected fence bars and the outer corner stairs —
in the same deep tier. Same-shape siblings drawn here too: each bar direction proven from its own
viewpoint (south sees the east bars, east sees the north bars), the `outer_right` mirror and the
straight stair as controls. Left unit-only: south/west bars, inner corners, top-half stairs,
gate open/in-wall.

### Geometry derivation (no guessed thresholds)

Fence (`runtime.rs` `fence`): the post is 4×16×4 texels; each connection adds two bars of
2×3×6. Seen square-on, the post's face toward the viewer is 4·16 = 64 texels² and two bars toward
that viewer add their 6·3 end/side faces, 18 each — 36 more. Frontal-area prediction: a connected
fence reads **+56%** over post-only from a connected side. The harness requires only **+25%**
(under half the prediction), so a draw with the bars missing (100% of post) fails.

Stairs (`runtime.rs` `stairs`): `outer_left` facing east puts its upper-layer step quarter in the
north-east (`[8,8,0]–[16,16,8]`), `outer_right` in the south-east. From the elevated south
viewpoint the aim centres the block on the crosshair; in the kept shots the block spans
x 0.44–0.56, y 0.41–0.65, so the NE quadrant box (x 0.50–0.56, y 0.42–0.50) holds the step's top
face for `outer_left` and only exposed base top for its mirror — the step quarter over the base
quarter predicts roughly double the top-face gold; the harness requires **≥1.4×** the mirror.
The SE quadrant (base front face, common to both) is printed but deliberately not asserted
between the mirrors: its expected margin is small and the two measured runs read +6% and −10%
under aim jitter.

### In game (phase 12, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-connected.log`: **PASS**, `EXIT:0`. Verbatim counts:

```
== 12. connected fence bars and the corner stair step draw in place ==
  post fence from the south: 16985 goldwide pixels in conn-fence-post-south.png
  post fence from the east: 16985 goldwide pixels in conn-fence-post-east.png
  connected fence from the south: 33853 goldwide pixels in conn-fence-connected-south.png
  connected fence from the east: 33580 goldwide pixels in conn-fence-connected-east.png
  connected vs post-only, south: 33853 vs 16985; east: 33580 vs 16985 (+99% / +98%, required +25%)
  outer_left regions in conn-stair-outer_left.png: NE=2252 SE=4892 NW=866 SW=4735
  outer_right regions in conn-stair-outer_right.png: NE=707 SE=4375 NW=689 SW=4017
  straight regions in conn-stair-straight.png: NE=2399 SE=4375 NW=945 SW=3917
  (outer_left NE 2252 vs mirror NE 707 = 3.2×, required 1.4×; straight NE 2399 at/above outer_left)
```

The fence bars read above the frontal-only prediction (+99%/+98% vs +56%) because the bars'
side and top faces also project from the slightly elevated aim; the +25% requirement is the
geometry-derived floor, and post-only controls read 16,985 from both viewpoints. Every phase-12
screenshot was opened with `read` and compared with the counts: from the south the connected
fence shows the post with two bars running screen-right (east); from the east the bars run
screen-right again (north from that viewpoint); the post-only shots show a lone post.
`outer_left` shows the raised gold cube at the far-right (north-east) of the base, `outer_right`
at the near-right (south-east), and the straight stair's tall half over the whole east side.
Vision and parsed counts agree on all five shots; no discrepancy. Screenshots:
`ports/_shared/evidence/framedblocks-e2e/connected-screens/` (7 PNGs).

Counterfactual: `SELFTEST_CONNECTED=1` (`e2e-selftest-connected.log`) asserts the connected
fence stayed at the post-only count from the south → **FAIL**, `EXIT:1`, at that assertion.
Controls at baseline: post-only fence 16,985 goldwide from both viewpoints; straight stair NE
2,399 (above outer_left's 2,252, as a whole-east-half step requires).

### Harness fix this slice needed (no production change)

The first phase-12 draft asserted `outer_left` NE ≥ 1.6× its own SE with wide region boxes
(x 0.50–0.80). That failed on a correct drawing (NE=2257, SE=4892): the wide SE box mostly
captures the base slab's front face, which every stair has, and the block only spans
x 0.44–0.56 in the elevated shot. The regions were re-derived from the kept screenshots' block
bbox (above) and the assertion changed to the cross-shape NE differential. This was a harness
defect, not a geometry defect — `runtime.rs`/`lib.rs` are untouched, no TDD red was needed
because no production code changed, and the package did not bump.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **38 passed**, 0 failed |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **54,700 B**, sha256 `e882a3b92164be1d1622779248edc750a214503a6741cc707bf5c3988ee4bf8e` both times, `cmp`-identical to the delivered 0.2.3 bytes |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` |
| `verify-sdk-package.py framedblocks` | 1/1 |
| in game, main (`e2e-launcher-connected.log`) | **PASS**, `EXIT:0` |
| in game, `SELFTEST_CONNECTED=1` (`e2e-selftest-connected.log`) | **FAIL**, `EXIT:1` |

Evidence-only: the package is byte-identical to 0.2.3, so there is no new version to publish; the
orchestrator appends this evidence to PR #1946. Publishable as a new version: **no** (nothing to
publish — the 0.2.3 bytes on PR #1946 already carry this geometry).

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| fence north+east connection bars | `tested` | phase 12: +99% (south) / +98% (east) wide gold over post-only 16,985; screenshots read |
| outer_left / outer_right corner steps (east, bottom) | `tested` | phase 12: NE 2252 vs mirror 707 (3.2×); straight control NE 2399; screenshots read |
| fence south/west bars, inner corners, top-half stairs, gate open/in-wall | `unit-tested only` | `runtime.rs` geometry tests (unchanged) |
| everything from 0.2.3's table | unchanged | phases 1–11, 13 on the same bytes |

## Slice: inner-corner + top-half stairs, south/west fence bars drawn in game (2026-12-11, evidence-only on 0.2.3)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version stays 0.2.3** — no
package byte changed (build ×2 `cmp`-identical to the delivered bytes), so this is an
evidence-only slice: the geometry was already correct and already shipped in 0.2.3. Class
**content**, tier **deep** (unchanged). Licence LGPL-3.0-only (rank 1).

### The gap it comes from

The connected slice's `## Next slice`, verbatim in substance: *"`inner_left` east bottom stair
raises the NW quadrant over `outer_left`'s NW (866) by the added north-west quarter's top-face
share; a top-half straight east stair moves east gold from the top band to the lower front band
(NE falls toward base-top-only, SE/SW front rises over bottom-half straight's) at the same
viewpoint; `framed_fence[south=true]` from the north and `[west=true]` from the east beat
post-only wide gold by the same +25%-floor derivation; one inverted quadrant assertion via a
`SELFTEST_SHAPE2`-style leg."* Two of those expectations do not survive the box geometry and are
corrected below with the measured numbers; the shapes themselves draw correctly.

### Geometry derivation (corrected where the brief's parenthetical was wrong)

Stairs (`runtime.rs` `stairs`), east bottom: `inner_left` = base `[0,0,0]-[16,8,16]` + east step
`[8,8,0]-[16,16,16]` + NW corner `[0,8,0]-[8,16,8]`; `outer_left` = base + NE `[8,8,0]-[16,16,8]`.
In the NW quadrant box (phase 12's boxes, same elevated south viewpoint) `outer_left` shows the
exposed base top (y=8) alone; `inner_left` shows the NW step's top (y=16). Phase 12's mirror
measured a step quarter over base-top-only at 3.2×; this phase requires 1.4×.

Top-half straight east = base `[0,8,0]-[16,16,16]` + east-low step `[8,0,0]-[16,8,16]`. Its east
top face (y=16, east half, full depth) is **identical** to the bottom-half straight's east step
top, so NE parity (≥70% of the bottom control, the phase-12 jitter floor) is the derived
expectation — a fall toward base-top-only (~707 in phase 12) would mean the top slab's east top
face was missing. Measured NE is **parity, 2399 = 2399**, in three separate runs. The west top
face moves from base top (y=8) to the full top slab (y=16), so NW must rise by the same 1.4×
derivation. SE/SW carry no threshold: the front faces move up-image for the top half (vision
shows the top slab's front band higher, the east-low strip below it), and measured SE/SW are
−14%/−22% against the bottom control, not a rise.

Fence: phase 12's derivation (post face 64 texels², two bar faces 18 each toward a side viewer,
+56% frontal, +25% floor). A bar is proven from a **perpendicular** viewpoint (south bar from the
east, west bar from the south), asserted at +25%. From the **opposite** viewpoint (south from
north, west from east) the 2-texel bar sits centred behind the 4-texel post — frontal share
zero — so those counts are printed against same-viewpoint post-only baselines, not asserted:
measured +2.1% (south from north) and +12% (west from east, top-face sliver over the post).

### In game (phase 13, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-connected2.log`: **PASS**, `EXIT:0`. Verbatim phase-13 counts:

```
post-only (phase 13): south=13001 east=1794 north=12796
south bar: from-east 3841 vs post-east 1794 (+114%, required +25%); from-north 13070 vs post-north 12796 (+2%, opposite, printed)
west bar:  from-south 21707 vs post-south 13001 (+67%, required +25%); from-east 2014 vs post-east 1794 (+12%, opposite, printed)
outer_left (phase 13, re-shot): NE=2252 SE=3939 NW=467 SW=3636
inner_left:                      NE=2399 SE=4375 NW=2100 SW=3652   (NW 2100 vs outer 467 = 4.5x, required 1.4x)
straight bottom (control):       NE=2399 SE=5208 NW=467 SW=4562
straight top:                    NE=2399 SE=4487 NW=2103 SW=3573   (NE parity 2399=2399; NW 2103 vs 467 = 4.5x, required 1.4x)
```

East-viewpoint post counts are low (1794) because the post's east face is dim at the centre-landing
pitch (visible in the shot); the bar ratios compare same-viewpoint, same-landing baselines.
Every phase-13 screenshot (11) was opened with `read` and compared with the counts: south bar
sideways-left from the east and west bar sideways-left from the south; both bars occluded behind
the post from the opposite views (a top sliver only); `inner_left`'s raised step across the whole
back with NW filled; top-half's full-width top slab with the east-low front strip below-right.
Vision and parsed counts agree on all eleven; no discrepancy. Screenshots:
`ports/_shared/evidence/framedblocks-e2e/connected2-screens/` (11 PNGs).

Counterfactual: `SELFTEST_SHAPE2=1` (`e2e-selftest-shape2-connected2.log`) asserts the inner_left
NW stayed below 1.4× outer_left's → **FAIL**, `EXIT:1`. Controls at baseline: post-only south
13,001 / east 1,794 / north 12,796 (phase-13 landings); bottom-half straight NW 467, NE 2399.

### Harness defects found and fixed (no production change)

1. **Phase-12 straight control flaked** (NE 2097 vs outer_left 2399, required ≥90%): the straight
   shot was taken at dusk after a long run and dimmer gold faces lose pixels to the predicate.
   `stair_shot` now sets noon (`time set 6000`) before every measured shot, and the control floor
   is 70% (measured +6% one run, −13% the next; still >2× the base-top-only mirror's ~30%).
2. **Fence viewpoints were not taken as labelled** in the first phase-13 drafts: teleports inside
   a `$()` capture and direct-`tp` landings intermittently left the player at the previous
   viewpoint (logged south for an east view), and ground gold drops fell inside the wide crop.
   `fence13_view` now runs in the main shell, teleports by console (`teleport @s`, one centre
   landing for baselines and bars alike), verifies `state`'s `block_pos` before shooting
   (retrying, failing loudly), aims twice, and item entities are cleared before measured shots.
   (`state`'s crosshair `target` is null from these viewpoints even with correct yaw/pitch, so
   position is the gate and the screenshot is the aim evidence.)

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **38 passed**, 0 failed |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **54,700 B**, sha256 `e882a3b92164be1d1622779248edc750a214503a6741cc707bf5c3988ee4bf8e` both times, `cmp`-identical to the delivered 0.2.3 bytes |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` |
| `verify-sdk-package.py framedblocks` | 1/1 |
| in game, main (`e2e-launcher-connected2.log`) | **PASS**, `EXIT:0` |
| in game, `SELFTEST_SHAPE2=1` (`e2e-selftest-shape2-connected2.log`) | **FAIL**, `EXIT:1` |

Evidence-only: the package is byte-identical to 0.2.3, so there is no new version to publish; the
orchestrator appends this evidence to PR #1946. Publishable as a new version: **no** (nothing to
publish — the 0.2.3 bytes on PR #1946 already carry this geometry).

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| inner_left NW quarter (east bottom) | `tested` | phase 13: NW 2100 vs outer_left NW 467 (4.5×, required 1.4×); NE 2399 = straight control; screenshots read |
| top-half straight east | `tested` | phase 13: NE parity 2399 = bottom 2399 (identical east top face, asserted ≥70%); NW 2103 vs bottom 467 (4.5×); SE/SW printed (−14%/−22%, front faces shift up-image); screenshots read |
| fence south bar | `tested` | phase 13: from east (perpendicular) 3841 vs post-east 1794 (+114%, required +25%); from north (opposite) +2% printed — occluded behind post, as derived |
| fence west bar | `tested` | phase 13: from south (perpendicular) 21707 vs post-south 13001 (+67%, required +25%); from east (opposite) +12% printed — occluded, as derived |
| inner_right corner, gate open/in-wall | `unit-tested only` | `runtime.rs` geometry tests (unchanged) |
| everything from 0.2.3's and the connected slice's tables | unchanged | phases 1–12, 14 on the same bytes |

## Slice: inner_right SW quarter + fence gate open/in-wall drawn in game (2026-12-11, evidence-only on 0.2.3)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version stays 0.2.3** — no
package byte changed (build ×2 `cmp`-identical to the delivered bytes), so this is an
evidence-only slice: the geometry was already correct and already shipped in 0.2.3. Class
**content**, tier **deep** (unchanged). Licence LGPL-3.0-only (rank 1).

### The gap it comes from

The connected2 slice's `## Next slice`, verbatim in substance: *"`inner_right` east bottom stair
raises the SW quadrant over `outer_right`'s SW by the same 1.4× derivation; `framed_fence_gate
[facing=south,open=true]` from the south shows the two open leaves against the closed gate's bars,
and `[in_wall=true]` sinks the gate by 3 texels, with one inverted region assertion."* The shapes
draw correctly; one parenthetical does not survive the box geometry and is corrected below with
the measured numbers.

### Geometry derivation (corrected where the brief's parenthetical was wrong)

Stairs (`runtime.rs` `stairs`), east bottom: `inner_right` = base `[0,0,0]-[16,8,16]` + east step
`[8,8,0]-[16,16,16]` + added SW quarter `[0,8,8]-[8,16,16]`; `outer_right` = base + SE quarter
`[8,8,8]-[16,16,16]` only. From the elevated **south** viewpoint that added quarter is the near
one: raising it moves gold rather than adding it (its new front face takes the screen place of
the exposed base top it covers — gold on gold). Measured: south SW 4538 vs 3717 and the SW-top
sub-box 2903 vs 2783 (+4%) — no 1.4× count differential exists in the south SW boxes, and none
can. From the **north** the same quarter is the far quarter, exactly phase 13's NW situation
mirrored: its top face (y=16) fills the image NE box (x 0.50–0.56, y 0.42–0.50) where
`outer_right` shows exposed base top alone. The asserted SW differential is therefore that
far-box count from the north, floored at the same 1.4× (phase 13 measured the mirror at
2100 vs 467 = 4.5×). From the south, `inner_right`'s full east step must still raise NE over
`outer_right`'s base-top-only NE by the same floor; the south SW counts are printed only.

Gate (`runtime.rs` `gate`), facing south: closed = posts `[0,5,7]-[2,16,9]` / `[14,5,7]-[16,16,9]`
plus centre bars `[2,6,7]-[14,9,9]`, `[2,12,7]-[14,15,9]` and the middle `[6,9,7]-[10,12,9]`.
`open=true` folds those bars away to side leaves (bars extending south + end planks at x0–2 and
x14–16), so from the south the centre band (x≈0.47–0.53 of the image) holds the closed bars'
front faces but is empty when open, while the side bands keep the posts. Asserted: closed centre
≥ 1.4× open centre, open side ≥ 50% of closed side. `in_wall=true` drops every box by 3 texels
(posts y5–16 → y2–13), so the topmost gold row at the same verified south viewpoint must sit
≥ 12 px below the closed control's (3 texels is several dozen px at this aim; identical shots
coincide to the row).

### In game (phase 14, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-fencegate.log`: **PASS**, `EXIT:0` (phases 12–13 green in the same run).
Verbatim phase-14 counts:

```
shape3_outer_right (south): NE=707 SE=4375 NW=355 SW=3717
shape3_inner_right (south): NE=2399 SE=5580 NW=467 SW=4538   (NE 2399 vs 707 = 3.4x, required 1.4x; SW-top 2903 vs 2783 printed)
shape3n_outer_right (north): NE=1842 SE=2956 NW=2924 SW=3282   (far box = image NE)
shape3n_inner_right (north): NE=2766 SE=2676 NW=3032 SW=3087   (far-box 2766 vs 1842 = 1.5x, required 1.4x)
closed gate from the south: wide=29224 centre=5798 side=7009 top_row=182
open gate from the south:   wide=13930 centre=0    side=6125 top_row=182   (closed centre >= 1.4x open; open side 87% of closed, required 50%)
in-wall gate from the south: wide=26305 centre=8302 side=10296 top_row=227  (top 45 px below closed, required >= 12 px)
```

Every phase-14 screenshot (7) was opened with `read` and compared with the counts: from the
south `outer_right` shows the raised SE quarter with NE low and `inner_right` the raised east
step across the back; from the north `outer_right`'s far-west quarter is low base top while
`inner_right`'s far quarter is raised and fuller; the closed gate shows posts and centre bars
with its two gaps, the open gate shows only the two side leaves/posts with an empty centre, and
the in-wall gate shows the closed bars sitting visibly lower. Vision and parsed counts agree on
all seven; no discrepancy. An independent recount from the kept PNGs reproduced every region
count and top row above exactly. Screenshots:
`ports/_shared/evidence/framedblocks-e2e/fencegate-screens/` (7 PNGs).

Counterfactual: `SELFTEST_FENCEGATE=1` (`e2e-selftest-fencegate.log`) asserts the open gate's
centre band stayed at or above 1.4× the closed gate's → **FAIL**, `EXIT:1`. Controls at
baseline in the same run: phase-12 fence +70%/+70% over post, phase-13 inner_left NW 2100 vs
467 and south/west bars +114%/+67% over their post-only baselines.

### Harness fixes this slice needed (no production change)

1. The north stair viewpoint uses a console teleport to the pillar at (100,203,97) verified by
   `state` `block_pos`, and an explicit look (yaw 0, pitch 54° down the 3-block/4.12-drop
   geometry) gated on `state`'s reported yaw/pitch: `look-at block` does not land from that
   pillar, and `state`'s crosshair target is null from these viewpoints even when aimed
   correctly (phase 13's fence13 note), so position + reported rotation + the screenshot's gold
   count are the gates.
2. Gate shots reuse the phase-13 `fence13_view` pattern: one console centre landing verified by
   `block_pos` [100,200,102] for closed/open/in-wall alike, double aim, noon reset, and item
   entities cleared before the measured shot.

No production fix was needed, so no TDD red and no 0.2.4 bump: in every case the drawn shape
matches the unit-tested `frame_boxes` geometry; only the expected *viewpoint* derivation for
the SW quarter in the brief was wrong (near quarter from the south is gold-on-gold; the
differential is the far quarter from the north).

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **38 passed**, 0 failed (`fencegate-unit-package.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **54,700 B**, sha256 `e882a3b92164be1d1622779248edc750a214503a6741cc707bf5c3988ee4bf8e` both times, `cmp`-identical to the delivered 0.2.3 bytes |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` |
| `verify-sdk-package.py framedblocks` | 1/1 |
| in game, main (`e2e-launcher-fencegate.log`) | **PASS**, `EXIT:0` |
| in game, `SELFTEST_FENCEGATE=1` (`e2e-selftest-fencegate.log`) | **FAIL**, `EXIT:1` |

Evidence-only: the package is byte-identical to 0.2.3, so there is no new version to publish; the
orchestrator appends this evidence to PR #1946. Publishable as a new version: **no** (nothing to
publish — the 0.2.3 bytes on PR #1946 already carry this geometry).

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| inner_right SW quarter (east bottom) | `tested` | phase 14: north far-box 2766 vs outer_right 1842 (1.5×, required 1.4×); south NE 2399 vs 707 (3.4×); south SW printed (+22% whole box, +4% SW-top — near quarter is gold-on-gold from the south, as derived); screenshots read, recount exact |
| fence gate open=true (facing south) | `tested` | phase 14: centre 5798 (closed) vs 0 (open); open side 6125 ≥ 50% of closed 7009; `SELFTEST_FENCEGATE` fails; screenshots read |
| fence gate in_wall=true (facing south) | `tested` | phase 14: top_row 227 vs closed 182 (45 px sink, required ≥ 12 px for the 3-texel drop); screenshots read |
| gate facings east/west/north, open+in_wall combined, top-half inner corners | `unit-tested only` | `runtime.rs` geometry tests (unchanged) |
| everything from 0.2.3's, connected and connected2 tables | unchanged | phases 1–13, 15 on the same bytes |

## Slice 0.2.4 — camo return on explosion break (2026-12-11)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.4** (real
behaviour change: the package bytes changed). Class **content**, tier **deep** (unchanged).
Licence LGPL-3.0-only (rank 1).

### Gate first — catalog verdicts at `11cd443` (file:line in the SDK mirror)

- **`explosion_detonate` exists and is the route**: `surface.json` `hook:explosion_detonate`
  and `method:Hooks::explosion_detonate`; declaration
  `crates/horizon-mod-vocab/src/hooks/explosion_detonate.rs:21-28` (contract `collect`,
  out `blocks`, version 2, NeoForge `ExplosionEvent.Detonate`), doc `:5-7` — told about the
  blocks *before any block or entity is hit*, so the frame's block entity is still readable
  and the host is a full `ServerHost` (an arbitrary camo item resolves to an `ItemKey`).
  Event fields `dimension/center/entities/blocks` (`generated/mod_api_generated.rs:11379`).
- **`loot_drops` fires for explosion loot**: `hooks/block_drops.rs:4` ("Player, explosion and
  mob block loot passes through `loot_drops` first"); pin implementation
  `crates/horizon-client/src/game/entities/explosion.rs:1896` (`native_block_loot` after the
  roll, `:1878-1895`). So a stash fed in `explosion_detonate` is consumed by the same hook
  the player path already uses.
- **`block_drops` rejected as the primary route**: it fires for explosions, but its
  `block_entity` is none for explosions (`block_drops.rs:4,7`; pin `explosion.rs:1993-1999`
  passes `None, None`) and its `LevelHost` has no `item_key`
  (`host/items.rs:22` is the `ItemsHost` surface; `world/types.rs:1437` `LevelHost`) —
  deviation 3's original finding, still true at this pin.
- **`on_block_exploded` rejected**: listen-only per-block notice with no drops list
  (`hooks/on_block_exploded.rs:3-13`); spawning an item entity from it would bypass loot
  merging. **`can_drop_from_explosion` rejected**: it only gates whether loot runs
  (`hooks/can_drop_from_explosion.rs:4-12`), it adds nothing.

Decay note: the blast's loot roll decays only under `DestroyWithDecay`
(pin `explosion.rs:1874-1891`), and `tnt_explosion_drop_decay` defaults **false**
(`horizon-client-core/src/gamerules.rs:161`), so a primed-TNT blast rolls in full
(`entities/tnt.rs:262-264`). Under that rule set to true the camo handed back by
`loot_drops` would not decay with the frame's roll — recorded difference, not tested.

### Player-break mechanism re-read, and upstream semantics

Today's player break (`src/lib.rs` `Frame::on_destroyed_by_player`): while the block entity
exists, read `CamoItem`, resolve `runtime::camo_drop` to an `ItemKey` on the `ServerHost`,
stash by position; `Hooks::loot_drops` pushes that stack beside the frame's loot; the tick's
end (`server_tick` `ServerTickEnd`) forgets a stash whose loot never rolled (creative).
Upstream (repo `XFactHD/FramedBlocks` commit `4f74728e`, re-read for this slice):
`IFramedBlock.getCamoDrops` appends a dynamic drop whenever the loot context's
`BLOCK_ENTITY` is a framed block entity, and `FramedBlockEntity.addAdditionalDrops`/
`dropCamo` accepts the camo stack into the same drops consumer when the camo is non-empty —
so *any* loot roll carrying the block entity (player, mob, explosion) returns the camo beside
the frame's own loot. That is exactly the surface mirrored here; upstream's retain-camo-tool
exception (`DC_TYPE_RETAIN_CAMO`) stays unported, as it already was on the player path.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `BreakSource::{Player, Explosion}` + `break_camo_drop(source, camo_item)` — the pure drop rule both paths now share (the stored camo item, only when one was applied). 2 tests: explosion gains the camo only when camo'd; player unchanged. |
| `src/lib.rs` | `Hooks::explosion_detonate`: for each block in the blast list, `explosion_camo_stack` (frame block-entity kind check, `read_camo`, `break_camo_drop(Explosion, …)`, `ItemKey` on the `ServerHost`) stashes the camo item by position; `loot_drops` is unchanged. `on_destroyed_by_player` now calls `break_camo_drop(Player, …)` with identical semantics. A frame a later listener spares keeps its camo (no loot rolls; stash forgotten at tick end). |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.4; description now says the camo drops beside the frame "by hand or by blast". |

### TDD red → green

Red first (`evidence/framedblocks/camoexplosion/red.log`): the two tests against the missing
API — 12 errors `E0425 cannot find function 'break_camo_drop'` / `E0433 cannot find type
'BreakSource'`, `UNIT_EXIT:101`. Green after the rule + glue: **40 passed** (38 carried + 2),
`cargo fmt --check` clean, clippy `-D warnings` exit 0 (`unit-lint.log`, `fmt.log`).

### In game (phase 15, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Collection method: ground item entities at the blast site parsed from
`ctl entities 16 minecraft:item` (`.item.item`/`.item.count`) from a vantage outside pickup
range, before anything is picked up. The pad under the frame is bedrock for these legs so the
blast cannot take the floor from under the drops; a TNT block beside the frame is primed by a
redstone signal with the player teleported clear (creative) while it burns. Main leg
`e2e-launcher-camoexplosion.log`: **PASS**, `EXIT:0` (phases 12–14 green in the same run —
connected fence 33601 vs 17003 south, inner_left NW 2100 vs 467, inner_right north far-box
2766 vs 1842, gate centre 5798 vs 0). Verbatim phase-15 readbacks:

```
read: framedblocks camo 100 200 100 = no block entity
ground items near the blast: [{...crafting_table...},{"item":"minecraft:redstone_block","count":1,...},{"item":"framedblocks:framed_cube","count":1,...},{"item":"minecraft:gold_block","count":1,...}]
explosion drops on the ground: framedblocks:framed_cube 1, minecraft:gold_block 1
-- explosion uncamoed (camoed=0) --
explosion drops on the ground: framedblocks:framed_cube 1, minecraft:gold_block 0
```

Counterfactual: `SELFTEST_CAMOEXPLOSION=1` (`e2e-selftest-camoexplosion.log`) asserts the
explosion dropped **no** gold → **FAIL**, `EXIT:1` at that assertion (the log tail also
carries a `build-slot.sh:791` syntax-error line from the wrapper on the non-zero path and
`LAUNCHER_EXIT:2`; the e2e's own `FAIL`/`EXIT:1` verdict lines are intact above it).
Player-break camo return is re-proven unchanged by phases 4, 6, 7 and 9–14 of the same run.
No screenshot is taken in phase 15 (headless parsed assertions, per the brief); phases 12–14
screenshots in the same run are this slice's visual controls and were read in the fencegate
slice — no new visual claim is made here.

Harness traps found with standalone probes (`evidence/framedblocks/camoexplosion/probe*.log`,
probe script deleted after use):

1. **`summon minecraft:primed_tnt` is refused**: *"Can't find element
   'minecraft:primed_tnt' of type 'minecraft:entity_type'"* — primed TNT cannot be summoned
   at this pin, so the leg places a TNT block and primes it instead.
2. **Flint-and-steel ignition works but is flaky here**: it primes reliably (probe4), yet
   `ctl select <item>` only searches the hotbar and the hotbar is full by phase 15 (one leg
   died with "the hotbar never held minecraft:flint_and_steel"). A redstone block beside the
   TNT primes it with no held item (probe5) — that is the shipped method.
3. **A survival teleport into open air is a fatal fall** (probe3's player died and dropped
   the flint): all clearance teleports are creative console teleports, and survival is only
   restored standing on the pad.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped) | **40 passed**, 0 failed (`camoexplosion/unit-lint.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`unit-lint.log`, `fmt.log`) |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **55,845 B**, sha256 `553fccf899dc522dd030b0ab8c23bbce77d4cf09dab1007ea0afafc047b34fc3` both times, `cmp`-identical (`camoexplosion/package.log`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` |
| `verify-sdk-package.py framedblocks` | 1/1 |
| in game, main (`e2e-launcher-camoexplosion.log`) | **PASS**, `EXIT:0` |
| in game, `SELFTEST_CAMOEXPLOSION=1` (`e2e-selftest-camoexplosion.log`) | **FAIL**, `EXIT:1` |

Game legs ran through `ports/tools/launcher-game.sh run framedblocks` with `BUILD_LOCAL`
unset (the first leg with `--rebuild` for the 0.2.4 code); scoped compile/package steps used
`BUILD_LOCAL=1` because the SDK lives in-tree beside the port. Package sha256 **changed**
(behaviour change): publishable **yes** — the orchestrator appends 0.2.4 to PR #1946; this
slice does not publish.

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| camo returned on explosion break | `tested` | phase 15: gold-camo'd `framed_cube` redstone-primed TNT explosion → ground `framedblocks:framed_cube` 1 + `minecraft:gold_block` 1, readout `no block entity` |
| uncamo'd explosion control | `tested` | phase 15: frame 1, gold 0 on the ground |
| player-break camo return (unchanged) | `tested` | phases 4, 6, 7, 9–14 same run (`break_camo_drop(Player)` is the old `camo_drop`) |
| camo on mob/piston break | `blocked(piston_pre destroy-list pre-capture + block_drops ItemDrop untested; level-side breaks not asked loot_drops)` | deviation 3 remainder; next slice below |
| explosion under `tnt_explosion_drop_decay=true` | `not tested` | recorded difference above (default false at this pin) |
| everything from 0.2.3 / connected / fencegate tables | unchanged | phases 1–14, 16 green in the same run |

### Changelog for the resubmission

> Version 0.2.4 (supersedes 0.2.3). The camo now also returns on an **explosion** break: the
> blast pre-captures each destroyed frame's camo in `explosion_detonate` and the blast's loot
> roll hands it back beside the frame, exactly like a player's break (upstream's loot dynamic
> drop). A mob or piston break still loses the camo. `src/runtime.rs` gains
> `BreakSource`/`break_camo_drop` (2 tests, 40 total); the package is 55,845 B, sha256
> `553fccf8…a34fc3`.

## Slice: camo return on piston break — gated `blocked(PushReaction::Popped)` (2026-12-11, no package change)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version stays 0.2.4** —
no package byte changed (delivered `framedblocks.hmod` still 55,845 B, sha256
`553fccf899dc522dd030b0ab8c23bbce77d4cf09dab1007ea0afafc047b34fc3`), so there is no new
version to publish. Class **content**, tier **deep** (unchanged). Licence LGPL-3.0-only
(rank 1). Evidence: `ports/_shared/evidence/framedblocks/camopiston/` (`gate.log`,
`probe.log`); report `var/migration/slice-framedblocks-camopiston.md`.

### Gate verdicts (file:line, SDK mirror + pin)

- **`piston_pre` destroy list exists but is unreachable for a frame.**
  `crates/horizon-mod-vocab/src/hooks/piston_post.rs:21-29` (contract `cancel`,
  NeoForge `PistonEvent.Pre`); generated dispatch hands it a `&dyn LevelHost`
  (`generated/mod_api_generated.rs:2324`). Membership is decided by the pin
  resolver: only `Popped` blocks enter `destroy`
  (`crates/horizon-world/src/level/pistons.rs:360`, `:475-476`, `:563-565`), and a
  refused structure moves/destroys nothing (`:472-480`, `:640`).
- **The frame's reaction is PushPull, and the BE rule refuses it anyway.**
  `data/framedblocks/horizon/block/framed_cube.json:2` (spawner template, no
  `push_reaction`); prepared facts list `minecraft:spawner` with no push
  override; the pin defaults absent push text to PushPull
  (`crates/horizon-world/src/level/data.rs:878-883`). Then
  `pistons.rs:367-374`: a block-entity block is pushable only if
  `piston_carries_block_entity` answers true — this port does not implement it,
  so the frame is not pushable and the piston does nothing.
- **`block_drops` drops list is usable, but there is no event to use it on.**
  `block_drops.rs:4,17-28` (fires for piston breaks; `drops: &mut Vec<ItemDrop>`;
  `ItemDrop::new` at `item/types.rs:214-232`); for a piston destroy the BE is
  still live at drop time (`pistons.rs:706` before `:721`; pin refs via
  `exp_drop.rs:41-76`). Neither `piston_pre` nor `block_drops` gets a
  `ServerHost`: `LevelHost` (`world/types.rs:1437-1542`) has no `block_entity(pos)`
  and no `item_key` (that is `ItemsHost`, `host/items.rs:22`); the only
  host-free resolver is the hidden `mod_api::__private` re-export
  (`exports/registry_keys.rs:18-22`). Double-add on the player path would also
  need a discriminator (`breaker`/`breaker_entity` none + BE present), which
  exists on paper but is moot: no destroy, no event.
- **Upstream agrees — no piston behaviour to port.** Re-read at
  `XFactHD/FramedBlocks` `d048526f` (branch `26.1`; the clone was deleted after
  these findings): `PushReaction.DESTROY` appears only on the torch, button,
  gate and lever frames (`FramedTorchBlock.java:42`, `FramedWallTorchBlock.java:40`,
  `FramedRedstoneTorchBlock.java:36`, `FramedRedstoneWallTorchBlock.java:35`,
  `FramedLanternBlock.java:43`, `FramedLeverBlock.java:34`,
  `FramedButtonBlock.java:50`, `FramedGateBlock.java:44`) — none of them shipped
  here. `FramedCubeBlock.java:11-19` and `IFramedBlock.applyDefaultProperties`
  (`:92-107`) set no reaction; a repo search for pushable/piston-moving finds
  nothing. Upstream's camo return is the loot dynamic drop
  (`IFramedBlock.java:215-224`), which fires only when a loot roll drops the
  block — a piston never rolls it for a cube.

Making the frames `Popped` (destroy-on-push) or carryable (move-with-camo)
would invent piston behaviour upstream does not have, so per the brief's gate
this stops at `blocked(PushReaction::Popped)` with no TDD red (nothing
expressible to test) and no 0.2.5 bump.

### Empirical check (0.2.4 binary, headless probe)

`camopiston/probe.log`: the stone control extended the piston and pushed stone
99 → 100 (`extended=true`, `piston_head` at 99). Against a camo'd frame the
same piston did not extend at all — frame intact at 99 with the gold camo
readout unchanged and zero ground items — in open space, backed by bedrock
(the brief's "crushed" leg: there is no destroy, so there is nothing to drop),
and uncamo'd. Probe ran under `build-slot.sh e2e` with `BUILD_LOCAL=1` scoped
to that leg only (exact launcher binary on this box); no compile/package step
ran in this slice.

### Gates (fresh, this slice)

| Check | Result |
|---|---|
| `python3 ports/tools/check-slice.py framedblocks --strict` | exit 0 |
| `python3 ports/tools/check-e2e-logs.py framedblocks --strict` | `logs=9 ok=9`, exit 0 |
| `python3 ports/tools/check-e2e-logs.py framedblocks-e2e --strict` | `logs=18 ok=18`, exit 0 |
| `python3 ports/tools/check-skills.py --notes ports/framedblocks` | PASS, exit 0 |
| package | unchanged 0.2.4, 55,845 B, sha256 `553fccf8…a34fc3` |

Publishable as a new version: **no** (nothing changed; the 0.2.4 bytes already
on PR #1946 stand).

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| camo on piston break | `blocked(PushReaction::Popped)` | gate.log §§1–4 (resolver + reaction + upstream) and probe.log (stone control pushes; camo'd/uncamo'd/bedrock-backed frames intact, 0 drops) |
| camo on mob / level-side break | `blocked(block_drops ItemKey resolution from LevelHost untested)` | deviation 3 remainder; next slice below |
| player + explosion camo return | unchanged, green | existing 0.2.4 logs re-gated above (both forms exit 0) |

## Slice 0.2.5 — camo return on a level-side break (2026-12-11)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.5**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/camolevelbreak/` (`gate.log`, `red.log`,
`unit-lint.log`, `lint.log`, `package.log`); report
`var/migration/slice-framedblocks-camolevelbreak.md`.

### Gate first — verdicts with citations (`camolevelbreak/gate.log`)

- **Direct `LevelHost::item_key` resolution: absent.** `block_drops` gets
  `&dyn LevelHost` (`hooks/block_drops.rs:17-28`; generated dispatch
  `mod_api_generated.rs:15233-15250`); `LevelHost` (`world/types.rs:1437-1542`)
  has `block_entity_data` (`:1440`) and `state_block` (`:1453`) but no
  `item_key`/`block_key`. `ItemsHost::item_key` (`host/items.rs:22`) is a
  `ServerHost` surface. The only resolver at a `LevelHost` is the hidden
  `mod_api::__private::item_key` (`exports/registry_keys.rs:18-22`) — not used.
  **Public route used instead:** prime every item id → key from a `ServerHost`
  (`KeysHost::item_keys`, `host/keys.rs:56-60`; `ItemKey::id`, generated host
  `:1611-1614`) at command registration, retried at each tick's end until the
  item table completes — the `rftoolsstorage` precedent (`support.rs:175-178`,
  `:209-210`: "block_drops runs with a read-only level host, which cannot name
  an item"). Direct resolution stays `blocked(LevelHost::item_key)`; the
  primed cache is public API only.
- **`block_drops` firing per source: confirmed.** One funnel
  (`spill.rs:812-864` `block_drops_ready`, via `block_dropped:744-792`):
  player (`exp_drop.rs:177-197`, breaker=Some, BE held), `/setblock destroy`
  (`commands/mod.rs:2693-2704` → `level/update.rs:491-507` drops at `:497-499`
  before replacement at `:502` → `level_access.rs:1052-1054` →
  `spill.rs:644-675`, breaker/breaker_entity none, BE live), mob with drops
  (`creatures/mod.rs:3264-3270` → `exp_drop.rs:120-142`), explosion
  (`explosion.rs:1896` loot, `:1992-2004` `block_drops_ready(None, None)`),
  piston-generic (`pistons.rs:706` before `:721`).
- **Discriminator (no double-add): BE present + `breaker` none +
  `breaker_entity` none.** `drop_event_refs` (`exp_drop.rs:41-76`) gives the
  BE from the live generation or the player-held broken generation;
  `loot_drops` hears only player/explosion/mob breaks (`base.rs:4059-4062`)
  and runs before `block_drops` on those paths. Player excluded by breaker,
  explosion by BE-absent (its blocks are gone; `explosion_detonate` owns it),
  mob by `breaker_entity` (piece stays `blocked(mob loot_drops stash)`),
  piston frames never destroyed (`blocked(PushReaction::Popped)` stands).
  Level-side breaks (setblock destroy, removed support, water) are the only
  both-none + BE-present family, and are never asked `loot_drops` — exactly
  upstream's dynamic drop (`IFramedBlock.getCamoDrops`, camoexplosion slice).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `BreakSource::LevelSide` + `level_side_break(breaker, breaker_entity, block_entity)` — the pure discriminator both paths share the drop rule through. 2 tests. |
| `src/lib.rs` | `Hooks::block_drops`: level-side only — frame state check (`LevelHost::state_block`), BE data via `LevelHost::block_entity_data`, `break_camo_drop(LevelSide, …)`, key from the primed cache, `ItemDrop` appended at the first drop's position/velocity (block centre when the roll is empty). `prime_item_keys` fills the cache from `ServerHost::item_keys` at registration and retries each tick end while empty. Player/explosion paths untouched. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.5; description now says the camo drops "by hand, by blast, or when the level itself breaks it (/setblock destroy)". |
| `tools/e2e.sh` | phase 16 (setblock-destroy legs, ground-item parsing as phase 15), `SELFTEST_LEVELBREAK`, reload renumbered 17. |

### TDD red → green

Red first (`camolevelbreak/red.log`): the two tests against the missing API —
7 errors (`BreakSource::LevelSide` variant and `level_side_break` not found),
`UNIT_EXIT:101`. Green after the rule + glue: **42 passed** (40 carried + 2),
`cargo fmt --check` clean, clippy `-D warnings` exit 0 (`lint.log`; one
`borrow_deref_ref` on the prime loop fixed by dropping the reborrow).

### In game (phase 16, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-camolevelbreak.log`: **PASS**, `EXIT:0`, phases 1–17 in
one run (phases 4/15 player + explosion readbacks green in the same run:
player break `drops:{framed_cube:1, gold_block:1}`; explosion ground
`framed_cube 1, gold 1`, uncamo'd `gold 0`). Verbatim phase-16 readbacks —
destroy source is **`/setblock … air destroy`** (mob harness not driven):

```
== 16. a level-side break (/setblock destroy) returns the camo beside the frame ==
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  setblock destroy: {"chat":["Changed the block at 100, 200, 100"],"ok":true}
  read: framedblocks camo 100 200 100 = no block entity
  ground items near the break: [{"item":"minecraft:gold_block","count":1,...},{"item":"framedblocks:framed_cube","count":1,...}]
  level-break drops on the ground: framedblocks:framed_cube 1, minecraft:gold_block 1
  -- levelbreak uncamoed (camoed=0) --
  level-break drops on the ground: framedblocks:framed_cube 1, minecraft:gold_block 0
```

Exactly one gold on the ground: no double-add on the level-side path, and the
player/explosion single-gold readbacks in the same run prove the discriminator
leaks nowhere. Counterfactual: `SELFTEST_LEVELBREAK=1`
(`e2e-selftest-levelbreak.log`) asserts the destroy dropped no gold → **FAIL**,
`EXIT:1`. No screenshot is taken in phase 16 (headless parsed assertions, as
phase 15); phases 1–15/17 screenshots in the same run are its visual controls —
no new visual claim is made here.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **42 passed**, 0 failed (`camolevelbreak/lint.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **58,246 B**, sha256 `cc8110ecbcb6ebd8e87f568841398001fbdf69fc6d2cc8b37dab4e0d82bbebd7` both times, `BUILD2_IDENTICAL` (`package.log`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 |
| in game, main (`e2e-launcher-camolevelbreak.log`) | **PASS**, `EXIT:0` |
| in game, `SELFTEST_LEVELBREAK=1` (`e2e-selftest-levelbreak.log`) | **FAIL**, `EXIT:1` |

Game legs ran through `ports/tools/launcher-game.sh run framedblocks` with
`BUILD_LOCAL` unset (first leg `--rebuild` for the 0.2.5 code); scoped
compile/package steps used `BUILD_LOCAL=1` because the SDK lives in-tree beside
the port. Package sha256 **changed**: publishable **yes** — the orchestrator
appends 0.2.5 to PR #1946; this slice does not publish.

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| camo returned on `/setblock destroy` (level-side) | `tested` | phase 16: gold-camo'd `framed_cube` → ground `framedblocks:framed_cube` 1 + `minecraft:gold_block` 1, readout `no block entity` |
| uncamo'd level-side control | `tested` | phase 16: frame 1, gold 0 |
| player-break camo return, no double | `tested` | phases 4, 6, 7, 9–14 same run (exactly one gold per break) |
| explosion-break camo return, no double | `tested` | phase 15 same run (exactly one gold), discriminator excludes it in `block_drops` (BE none) |
| camo on mob break | `blocked(mob loot_drops stash)` | deviation 3; gate.log §3 (breaker_entity names the mob; loot_drops fires without a stash) |
| camo on piston break | `blocked(PushReaction::Popped)` | camopiston slice, unchanged |
| direct item resolution at a `LevelHost` | `blocked(LevelHost::item_key)` | gate.log §1; worked around by the public primed cache, no `__private` used |
| everything from 0.2.4 / camopiston tables | unchanged | phases 1–15, 17 green in the same run |

### Changelog for the resubmission

> Version 0.2.5 (supersedes 0.2.4). The camo now also returns on a **level-side**
> break (`/setblock … destroy`, a removed support): `block_drops` appends it
> when the block entity is present and no breaker is named — the one break
> family never asked `loot_drops` — with the item key primed from a full
> server host (a level host cannot name an item; no hidden resolver is used).
> Player and explosion returns are unchanged and still single (exactly one
> gold per break, proved in game). A mob break still loses the camo.
> `src/runtime.rs` gains `BreakSource::LevelSide`/`level_side_break` (2 tests,
> 42 total); the package is 58,246 B, sha256 `cc8110ec…bbebd7`.

## Next slice

The camo return on a **mob break** (same deep tier), from deviation 3's mob
remainder: *"a mob break still loses the camo (`blocked(mob loot_drops stash)`,
gate.log §3)"* — mob breaks do pass `loot_drops` (`creatures/mod.rs:3267`)
before `block_drops`, but no pre-capture fills the stash and the event names
`breaker_entity`, so the level-side discriminator excludes them. Gate first on
a mob-break pre-capture with a `ServerHost` (the `living_destroy_block` hook's
host and timing, or a `block_drops` discriminator widened to
`breaker`-none-only now that player/explosion are proved single) — stop
`blocked(<symbol>)` if neither exists without `__private`. Why it fits the
tier: same BE/loot surface as the player, explosion and level-side legs
already shipped (deep: BE data + loot), no new shape; upstream's dynamic drop
fires for any loot roll carrying the BE (`IFramedBlock.java:215-224`), and a
mob's roll carries it. The in-game assertion that would prove it: a
gold-camo'd `framed_cube` destroyed by a mob break that drops loot (the
harness mob named in the gate) drops `framedblocks:framed_cube` 1 **and**
`minecraft:gold_block` 1 parsed from the ground item entities, the uncamo'd
control drops only the frame, player/explosion/level-side legs stay green in
the same run with exactly one gold each, and a `SELFTEST_MOBBREAK` inverted
leg → `FAIL`/`EXIT:1`. Behaviour change again: TDD red first (pure mob-break
drop rule), patch bump, its own counterfactual.

## Slice 0.2.6 — camo return on a mob break (2026-12-11)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.6**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/camomobbreak/` (`gate.log`, `probe.sh`,
`probe.log`, `red.log`, `lint.log`, `package.log`); report
`var/migration/slice-framedblocks-camomobbreak.md`.

### Gate first — verdicts with citations (`camomobbreak/gate.log`)

- **Mob breaks ask `loot_drops`, and the block entity is live at
  `block_drops`.** The `BreakBlock` handler rolls loot, asks `native_block_loot`
  (`loot_drops`, player/explosion `None`), then `entity_block_dropped`, and
  only sets the block to air after the drops spawn
  (`game/mobs/creatures/mod.rs:3264-3270`, `:3299-3303`;
  `game/native_hooks/shared/loot.rs:5-43`). `entity_block_dropped` names the
  mob as `drop_entity` only because this port listens to `BlockDrops`
  (`exp_drop.rs:120-142`, `:127-134`); `drop_event_refs` (`exp_drop.rs:41-76`)
  then gives `breaker_entity = Some(mob)` with the live block-entity
  generation. Breaks with `drop: false` never roll loot at all (`:3264` gate).
- **Route A (`living_destroy_block` pre-capture): feasible for a subset,
  `blocked(living_destroy_block by:None coverage)` as the sole route.** The
  hook is a `ServerHost` cancel hook (`hooks/living_destroy_block.rs:12-19`;
  generated `mod_api_generated.rs:6951`), asked before the roll with the live
  state (`destroy_rules.rs:40-60`, `creatures/mod.rs:3253-3256`) — but only
  when the break event's `by` is `Some`. The `by: None` mob loot breaks
  (ravager crop trample `ravager.rs:168-173`, villager harvest
  `villager_brain.rs:3395-3400`) never ask it, yet roll loot and fire
  `block_drops`. It also fires for non-loot destroys (enderman `TakeBlock`,
  zombie `BreakDoor`), where the stash would just expire at tick end.
- **Route B (widened `block_drops` discriminator): expressible, implemented.**
  `breaker` none + `breaker_entity` some + block entity present is exactly
  the mob family: a player break names its breaker (stash owns it), an
  explosion's blocks are gone (no block entity; `explosion_detonate` owns
  it), a level-side break names neither (its own rule owns it, never asked
  `loot_drops`). `loot_drops` runs first for a mob break but no stash is
  filled, so it adds nothing and `block_drops` appends the camo exactly
  once — no double-add on any path. (If a future pre-capture is ever added,
  this mob rule must be removed in the same change.)
- **Harness mob: the wither.** It is the only mob that breaks arbitrary
  blocks with drops (`mobs/wither.rs:451-500`); ravagers break only
  leaves/crops, silverfish only infested blocks. A *summoned* wither never
  charges (`make_invulnerable` is pattern-spawn only,
  `game/mobs/wither.rs:134-138`), and one hurt once starts its block-break
  clock (`accepts()`, `wither.rs:523-525`). Baseline probe on the 0.2.5
  binary (`camomobbreak/probe.log`): summoned + damaged wither breaks the
  gold-camo'd frame inside a bedrock enclosure → ground `framed_cube 1,
  gold_block 0`, `EXIT:0` — the method drives the block break, not an
  explosion (which already returned the camo on 0.2.5).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `BreakSource::Mob` + pure `mob_break(breaker, breaker_entity, block_entity)`; `break_camo_drop` shared by all four sources. 2 tests (mob drop rule; discriminator table). |
| `src/lib.rs` | `Hooks::block_drops` branches mob vs level-side via the two pure discriminators (block entity presence from the event, not assumed); `levelbreak_camo` → `block_drops_camo(level, event, source)` reusing the primed cache. Player/explosion paths untouched; no `living_destroy_block` subscription. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.6; description now says the camo drops "by hand, by blast, when a mob breaks it, or when the level itself breaks it". |
| `tools/e2e.sh` | phase 17 (wither mob-break legs), `SELFTEST_MOBBREAK`, reload renumbered 18. |

### TDD red → green (`camomobbreak/red.log`, `lint.log`)

Red first: 8 errors (`BreakSource::Mob` variant and `mob_break` missing),
`UNIT_EXIT:101`. Green: **44 passed** (42 carried + 2 new), `cargo fmt --check`
clean, `cargo clippy --all-targets --offline -- -D warnings` exit 0.

### In game (phase 17, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-camomobbreak.log`: **PASS**, `EXIT:0`, phases 1–18 in
one run. Verbatim phase 17 (mob: a summoned wither, hurt once with
`damage … 1`, breaking the frame inside a bedrock enclosure):

```
== 17. a mob break (a hurt wither's block break) returns the camo beside the frame ==
  summon: {"chat":["Summoned new Wither"],"ok":true}
  damage (starts the wither's block-break clock): {"chat":["Applied 1.0 damage to Wither"],"ok":true}
  wither near the frame: [{"kind":"mob","pos":[99.55909706055536,200.0,101.44090293944464]}]
  read: framedblocks camo 100 200 100 = no block entity
  ground items near the break: [{...nether_star...},{"item":"framedblocks:framed_cube","count":1,...},{"item":"minecraft:gold_block","count":1,...}]
  mob-break drops on the ground: framedblocks:framed_cube 1, minecraft:gold_block 1
  -- mobbreak uncamoed (camoed=0) --
  mob-break drops on the ground: framedblocks:framed_cube 1, minecraft:gold_block 0
```

Player (phase 4: `drops:{framed_cube:1, gold_block:1}`), explosion (phase 15:
ground `framed_cube 1, gold 1`) and level-side (phase 16: ground
`framed_cube 1, gold 1`) legs are green in the same run — exactly one gold
per break on every path, no double-add. Counterfactual
`SELFTEST_MOBBREAK=1` (`e2e-selftest-mobbreak.log`): asserts the wither break
dropped no gold → **FAIL**, `EXIT:1`. No screenshot is taken in phase 17
(headless parsed ground-item assertions, as phases 15/16); phases 1–14
screenshots in the same run are its visual controls — no new visual claim
is made here.

Harness trap found and fixed (no production change): the first phase-17 run
broke the frame but read an empty ground — the entities vantage at
(100,200,108) has no floor under it, so during the break waits the player
falls out of the 16-block query radius. The leg now re-teleports to the
vantage before every entities read (the phases 15/16 pattern).

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **44 passed**, 0 failed (`camomobbreak/lint.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **58,780 B**, sha256 `271763f52b27ef33e73449c25578f53f170907ffaafc89771e0972c554f85c44` both times, `BUILD2_IDENTICAL`, delivered copy in the port root hashes the same (`package.log`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 |
| in game, main (`e2e-launcher-camomobbreak.log`) | **PASS**, `EXIT:0` |
| in game, `SELFTEST_MOBBREAK=1` (`e2e-selftest-mobbreak.log`) | **FAIL**, `EXIT:1` |

Game legs ran through `ports/tools/launcher-game.sh run framedblocks` with
`BUILD_LOCAL` unset (first leg `--rebuild` for the 0.2.6 code); scoped
compile/package steps used `BUILD_LOCAL=1` because the SDK lives in-tree
beside the port. Package sha256 **changed**: publishable **yes** — the
orchestrator appends 0.2.6 to PR #1946; this slice does not publish.

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| camo returned on a mob break (wither block break) | `tested` | phase 17: gold-camo'd `framed_cube` → ground `framedblocks:framed_cube` 1 + `minecraft:gold_block` 1 (same position), readout `no block entity`; 0.2.5 probe read gold 0 on the same method |
| uncamo'd mob-break control | `tested` | phase 17: frame 1, gold 0 |
| player-break camo return, no double | `tested` | phases 4, 6, 7, 9–14 same run (exactly one gold per break) |
| explosion-break camo return, no double | `tested` | phase 15 same run (exactly one gold) |
| level-side camo return, no double | `tested` | phase 16 same run (exactly one gold) |
| mob breaks that drop no loot (enderman pickup, turtle egg) | `not tested` | no loot roll at the pin (`creatures/mod.rs:3264` gate), so no dynamic drop exists to return — matches upstream's loot-roll-only drop |
| `living_destroy_block` pre-capture as sole route | `blocked(living_destroy_block by:None coverage)` | gate.log §3 |
| camo on piston break | `blocked(PushReaction::Popped)` | camopiston slice, unchanged |
| direct item resolution at a `LevelHost` | `blocked(LevelHost::item_key)` | camolevelbreak gate; worked around by the public primed cache |
| everything from 0.2.5 / camopiston tables | unchanged | phases 1–16, 18 green in the same run |

### Changelog for the resubmission

> Version 0.2.6 (supersedes 0.2.5). The camo now also returns when a **mob**
> breaks the frame and drops its loot (e.g. a wither's block break): the
> `block_drops` discriminator widens to the mob case (no player breaker, the
> mob named as breaker entity, block entity still live), sharing the
> level-side path and its primed item-key cache. Player, explosion and
> level-side returns are unchanged and still single (exactly one gold per
> break on every path, proved in game, including a hurt summoned wither
> breaking a gold-camo'd cube: frame 1 + gold 1). A piston break still does
> not exist for these frames. `src/runtime.rs` gains
> `BreakSource::Mob`/`mob_break` (2 tests, 44 total); the package is
> 58,780 B, sha256 `271763f5…c44`.

## Next slice

The **frame overlay around the camo** (same deep tier), from deviation 4:
*"No frame overlay around a camo. The frame texture is drawn only when no
camo is set; upstream draws a frame border over the camo too."* Why it fits
the tier: it is the same block-entity renderer surface every shipped shape
already uses (`block_entity_submit` + `draw.cube`/`draw.quad`), no new
shape; upstream draws the frame lattice over the camo's faces
(`FramedBlockStateModel`), so the port's gold-only draw is the remaining
visual deviation on the cube path. The in-game assertion that would prove
it: a gold-camo'd `framed_cube` shot from the phase-3 aim shows frame-brown
pixels in the border band of the block's screen bbox (the outer texel rows
of the visible faces) while the centre band stays gold, an uncamo'd frame
reads unchanged, a shaped frame (slab) shows the border on its own boxes,
and a `SELFTEST_OVERLAY` inverted leg (border asserted gold-only) →
`FAIL`/`EXIT:1`. Behaviour change again: TDD red first (pure overlay-band
rule over the frame boxes), patch bump, its own counterfactual.

## Slice: frame overlay around the camo — gated `blocked(Geometry::generateOverlayParts for FramedCubeGeometry/FramedSlabGeometry)` (2026-12-11, no package change)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version
stays 0.2.6** — no package byte changed (delivered `framedblocks.hmod` still
58,780 B, sha256 `271763f52b27ef33e73449c25578f53f170907ffaafc89771e0972c554f85c44`),
so there is no new version to publish. Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/overlay/` (`gate.log` from the first
attempt, `gate-reverify.log` re-checked this session, `unit-fresh.log`,
`lint-fresh.log`, `package-fresh.log`, `check-fits-fresh.log`, `screens/`);
report `var/migration/slice-framedblocks-overlay.md`. A predecessor attempt
had run the gate and the ladder but written no report or notes section; its
gate verdict was re-checked against the on-disk clone before adoption, and
its ladder legs were re-run fresh below.

### Gate first — verdicts with citations (re-verified, `overlay/gate-reverify.log`)

Upstream re-read at `XFactHD/FramedBlocks` branch `26.1`, commit
`d048526f4d9ea96857155017c9c48a1f0476334a` (the clone at
`ports/_shared/upstream/framedblocks` was left in place, unmodified; a
predecessor `1.21` clone check in `gate.log` was not re-adopted — the 26.1
line is the branch `notes.md` has always analysed):

- **The generated-overlay default produces nothing, and no shipped shape
  overrides it.** `api/model/geometry/Geometry.java:97-99`
  `hasGeneratedOverlay() { return false; }`, `:104-108`
  `generateOverlayParts(...) { }`. `client/model/geometry/cube/FramedCubeGeometry.java:10-20`
  overrides only `transformQuad` (no-op) and `forceUngeneratedBaseModel()=true`.
  `client/model/baked/FramedBlockStateModel.java:122-146` builds camo'd parts
  from the camo model only, and `:305-310` adds generated overlay parts only
  when `geometry.hasGeneratedOverlay(...)` is true.
- **Templated shapes (slab/stairs/fence/gate) have no overlay provider.**
  `client/model/geometry/templated/TemplateSpecs.java:34` (`SLAB`), `:39`
  (`STAIRS`), `:44` (`FENCE`), `:45` (`FENCE_GATE`) never call `.overlay(...)`;
  the only `.overlay(...)` calls in the file are `:229` (marked pressure
  plate), `:264` (stone button) and `:500` (shelf) — shapes this port does not
  ship. `client/model/template/BasicTemplatedGeometry.java:45-52` forwards to
  its overlay field, which is null for the shipped four, so the default
  `false` stands. Registration agrees: `client/FBClient.java:250` registers
  `BLOCK_FRAMED_CUBE` with `FramedCubeGeometry` and `:283` registers
  `BLOCK_FRAMED_SLAB` with `TemplateSpecs.SLAB`, not a marked variant.
- **The frame-over-camo mechanism upstream has is for other shapes.**
  `client/model/geometry/cube/FramedMarkedCubeGeometry.java:17-43` adds the
  aux slime/redstone frame model over a camo'd special cube when
  `ClientConfig` `showSpecialCubeOverlay` is enabled
  (`common/config/ClientConfig.java:203-209`, spec default `true`);
  `client/FBClient.java:390-391` registers it only for
  `BLOCK_FRAMED_BOUNCY_CUBE` and `BLOCK_FRAMED_REDSTONE_BLOCK` — neither is
  shipped. `BlockOverlay` (`api/block/overlay/BlockOverlay.java:26-35`) is a
  separate data-driven carpet/moss/path overlay family, also not shipped.
- **Pin surface: present, but nothing to express.**
  `crates/horizon-mod-vocab/src/host/draw.rs:403` `quad(...)`, `:412-420`
  `cube(...)`, `:427-429` `block(...)` on `BlockEntityDrawContext` (SDK mirror
  in `ports/framedblocks/.horizon/sdk/api`). A border could be submitted over
  the camo; the blocker is upstream behaviour — for cube/slab/stairs/fence/
  gate there is no overlay quad, band width or colour to reproduce. Drawing
  the `framed_block` lattice over a gold camo would invent bordered
  copycat-style behaviour this mod does not have (deviation 4's premise was
  wrong for the shipped shapes).

Per the brief's gate (`blocked(<symbol>)` when absent, no package change),
this stops with no TDD red (nothing expressible as upstream behaviour to
test), no `SELFTEST_OVERLAY` leg (there is no overlay assertion to invert —
the 0.2.6 draw is the upstream draw, proved below), and no 0.2.7 bump.

### In game — 0.2.6 legs green, and the camo draw has no lattice (phase 1/3/9)

Fresh main leg `e2e-launcher-0.2.6` bytes via
`ports/tools/launcher-game.sh run framedblocks --rebuild` with `BUILD_LOCAL`
unset (game leg; scoped compile/package steps this slice used
`BUILD_LOCAL=1` because the SDK lives in-tree beside the port):
`ports/_shared/evidence/framedblocks-e2e/e2e-launcher-overlay.log` —
**PASS**, `EXIT:0`, phases 1–18 in one run (player/explosion/level-side/mob
camo returns green in the same run, exactly one gold each). Verbatim anchor
counts:

```
== 1. the frame draws its own texture ==
  brown pixels in before.png: 72938
  gold pixels in before.png: 0
== 3. a right click with minecraft:gold_block applies the camo ==
  gold pixels in after.png: 67194
  full-cube gold pixels: 67194
  slab gold: 64579; full cube from the same aim: 106679; allowed at most 85%
```

Vision and parsed pixels were compared on the kept shots
(`overlay/screens/`, copied from the `KEEP=1` scratch before it was dropped;
recount in `overlay/screens/pixel-counts.log`, same predicates as
`tools/e2e.sh`):

- `before.png` (uncamo'd cube): the image shows the hollow brown wooden
  lattice frame (border + diagonal braces, see-through centre). Parsed:
  centre-40% brown 72,938, gold 0 — agrees.
- `after.png` (gold camo from the phase-3 aim): the image shows a solid
  vanilla gold block on all visible faces (top, front, side), with only the
  gold model's own thin dark-gold inset edge — no brown lattice, no braces,
  no border band. Parsed: centre-40% gold 67,194, brown-predicate 6,269.
  The residual brown-predicate pixels are the gold model's dark edge pixels
  falling inside the brown predicate's range (the same predicate counts
  72,938 on the lattice), not frame texture: vision and the −91% drop agree
  there is no lattice over the camo.
- `shape-slab.png` (gold camo slab, phase 9): the image shows a half-height
  solid gold slab and no lattice on it (the small brown lattice at the left
  edge of the wide crop is a dropped frame item entity on the platform, with
  the readout lines naming the slab's gold camo). Parsed: wide gold 64,579,
  matching the log — agrees.

No discrepancy between image and count on any of the three. No new visual
behaviour is claimed: this is the shipped 0.2.6 draw, re-proved.

### Ladder (11cd443, fresh this slice)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **44 passed**, 0 failed (`overlay/unit-fresh.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`overlay/lint-fresh.log`) |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **58,780 B**, sha256 `271763f52b27ef33e73449c25578f53f170907ffaafc89771e0972c554f85c44` both times, `BUILD2_IDENTICAL`, `cmp`-identical to the delivered 0.2.6 bytes (`package-fresh.log`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (`HORIZON_SDK_BASE=.../sdk/11cd443/channel`) | `CHECK_EXIT:0` / `FITS_EXIT:0` (`check-fits-fresh.log`) |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 |
| in game, main (`e2e-launcher-overlay.log`) | **PASS**, `EXIT:0` (phases 1–18) |
| `check-slice.py framedblocks --strict` | exit 0 |
| `check-e2e-logs.py framedblocks --strict` / `framedblocks-e2e` | exit 0 / exit 0 |

Publishable as a new version: **no** (nothing changed; the 0.2.6 bytes on
PR #1946 stand, and the orchestrator appends this evidence there).

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| frame border over a camo (cube/slab/stairs/fence/gate) | `blocked(Geometry::generateOverlayParts for FramedCubeGeometry/FramedSlabGeometry)` | gate-reverify.log §§upstream+pin (defaults, no override, templated specs, marked-cube registration) and phase 1/3/9 screenshots: lattice only when uncamo'd (72,938 brown), solid gold when camo'd (67,194 gold centre, no lattice by vision) |
| marked slime/redstone cube overlay (`FramedMarkedCubeGeometry`) | `not ported` (shapes not shipped) | gate citations above; next-slice candidate below |
| carpet/moss `BlockOverlay` applicator family | `not ported` | deviation 1's not-ported list; gate citation above |
| player/explosion/level-side/mob camo return | unchanged, green | phases 4/15/16/17 in the same run (exactly one gold per break) |
| everything from the 0.2.6 tables | unchanged | phases 1–18 green in the same run |

## Next slice

The **marked special cubes** (same deep tier): the framed bouncy cube and the
framed redstone block — the two shapes upstream's
`FramedMarkedCubeGeometry` actually draws a frame over (`client/FBClient.java:390-391`,
`FramedMarkedCubeGeometry.java:17-43`, config `showSpecialCubeOverlay` spec
default `true` at `ClientConfig.java:203-209`). Gap line: deviation 4 as
corrected above — the overlay-over-camo mechanism exists only for shapes this
port does not ship, so porting the shapes is the honest way to ship the
behaviour. Why it fits the tier: same block-entity renderer surface
(`block_entity_submit` + `draw.block` for the camo + `draw.cube` for the aux
slime/redstone frame model over it), one new cube shape at a time; gate first
on the aux models' textures/geometry and on whether the bouncy cube's bounce
physics is in scope or recorded as a deviation (appearance-only first is
acceptable if stated). The in-game assertion that would prove it: a
gold-camo'd framed bouncy/redstone cube from the phase-3 aim shows the
slime-green/redstone frame pixels in the border band of the block while the
centre stays gold, the uncamo'd cube draws its own frame texture, a plain
`framed_cube` gold control still shows no border (this slice's finding), and
a `SELFTEST_MARKED` inverted leg (border asserted gold-only) → `FAIL`/`EXIT:1`.
TDD red first (pure marked-overlay band rule over the cube box), patch bump,
its own counterfactual.

## Slice 0.2.7 — marked special cubes wear their aux frame over a camo (2026-12-12)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.7**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1; upstream `LICENSE` is the LGPLv3 text —
the dispatch brief's "MIT rank 0" context line does not survive that read, and the
ledger/notes licence stands). Evidence:
`ports/_shared/evidence/framedblocks/markedcubes/` (`gate.log`, `red.log`, `unit.log`,
`lint.log`, `package.log`, `package2.log`, `e2e-main.log`, `e2e-selftest.log`,
`screens/`); report `var/migration/slice-framedblocks-markedcubes.md`.

### Gate first — verdicts with citations (`markedcubes/gate.log`)

- **Registration:** `client/FBClient.java:390-391` wraps only
  `BLOCK_FRAMED_BOUNCY_CUBE` (`FramedMarkedCubeGeometry::slime`) and
  `BLOCK_FRAMED_REDSTONE_BLOCK` (`::redstone`); ids at `common/FBContent.java:285-286`.
- **Geometry:** `client/model/geometry/cube/FramedMarkedCubeGeometry.java:17-43` —
  aux model from `ctx.auxModels().getModel("frame")` (`:29`), drawn over the camo
  only when the camo is non-empty (`:40-42`); `:45-57` the marked geometry exists
  only when `ClientConfig.VIEW.showSpecialCubeOverlay()`.
- **Aux models/textures:** generated `models/block/slime_frame.json` /
  `redstone_frame.json` are `cube_all` of `framedblocks:block/slime_frame` /
  `redstone_frame`, transform scale 1.002 about the centre. Both textures (jar
  10.6.3 and the 26.1 clone, byte-identical) are exactly 12 opaque corner texels
  on a transparent centre — the "border band" is those corner ticks; the camo
  centre shows through by construction.
- **Config:** `common/config/ClientConfig.java:203-209` defines
  `showSpecialCubeTypeOverlay` with spec default **true** (`:30` key).
- **Classes/camo application:** `FramedBouncyCubeBlock.java:34-36` extends
  `SlimeBlock` (friction .8), `FramedRedstoneBlock.java:35-37` extends
  `PoweredBlock`; both route `useItemOn` → `handleUse` (`:46-48` / `:47-49`) and
  `setPlacedBy` → `tryApplyCamoImmediately` — the standard framed-cube camo path.
  Recipes/loot/lang re-derived from the pack jar
  (`ports/_shared/licence-cache/FramedBlocks-10.6.3.jar`): cross of slime balls
  around a framed cube; ring of redstone around a framed cube.
- **Pin surfaces:** `draw.rs:403` `quad`, `:412-420` `cube`, `:427-429` `block` on
  `BlockEntityDrawContext` — the aux `cube_all` is exactly `draw.cube` with one
  sprite on six faces, no aux-model registration surface needed. The config is
  expressible as a Horizon setting (`parts/settings.rs:21` `register_setting`,
  `content/mod_settings.rs:127-129` `SettingSpec::toggle`,
  `host/config.rs:223` `setting_bool`). Templates: prepared facts give
  `minecraft:slime_block` = `SlimeBlock` and `minecraft:redstone_block` =
  `PoweredBlock` — upstream's own superclasses.
- **No `blocked(<symbol>)` piece:** every piece is expressible; implemented.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_BOUNCY_CUBE`/`FRAMED_REDSTONE_BLOCK` join `FRAMES` (7); `is_marked_cube`; `SLIME_FRAME_SPRITE`/`REDSTONE_FRAME_SPRITE`; `SHOW_SPECIAL_CUBE_OVERLAY_SETTING`; pure `marked_overlay(block, has_camo, enabled)` (marked + camo + enabled only) and `MARKED_OVERLAY_BOX` (`[-0.016]–[16.016]` texels, the 1.002 centre scale). 5 tests. |
| `src/lib.rs` | BE type covers both marked cubes; `register_setting` toggle (default true, upstream label/tooltip keys); cube-shaped camo draw (`draw.block`) extended to marked cubes; after the camo draw (or its frame fallback, mirroring upstream's camo-non-empty condition) the aux `draw.cube` at `MARKED_OVERLAY_BOX` when `marked_overlay` says so, gated on `host.setting_bool(...).unwrap_or(true)`. |
| content | Two block facts on the `slime_block`/`redstone_block` templates (hardness 2/resistance 3/wood/axe as the other frames; redstone also `"occludes": false` — see defects below), empty blockstate models, item definitions/models, loot, the two jar recipes (concrete `minecraft:slime_ball`/`minecraft:redstone` for the jar's `#c:` tags), mineable/axe tag, creative tab, en/pt lang incl. the config label/tooltip, and the two aux textures (upstream bytes, LGPL). |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.7; description names the seven frames and the overlay setting. |
| `tools/e2e.sh` | phase 18 (marked legs + plain-cube/slab controls + both recipes), `SELFTEST_MARKED`, `slime`/`red` colour predicates, reload renumbered 19. |

### Upstream defects fixed / template defect found

1. **A BER-drawn block on an occluding template renders black.** The redstone
   frame on the `minecraft:redstone_block` template first drew its lattice and
   would draw its camo at light 0 (`world.light(pos)` inside an occluding cell),
   while the slime template (half-transparent) and the spawner template (plain
   cube) pass light. Fix in the port's own fact: `"occludes": false` on
   `framed_redstone_block` (the content docs' own pattern for a block-entity-drawn
   block on a full-cube template; light then passes dampened by 1). What a user
   would notice: none versus upstream — the fix makes the redstone frame visible
   at all. Recorded here rather than silently keeping the darker template.
2. No upstream defect was reproduced: the aux overlay's camo-only condition, the
   setting default, and the corner-tick textures are upstream's as written.

### TDD red → green

Red first (`markedcubes/red.log`): the five tests against the missing API —
22 errors (`marked_overlay`/`is_marked_cube`/`MARKED_OVERLAY_BOX`/constants not
found), `UNIT_EXIT:101`. Green: **49 passed** (44 carried + 5),
`cargo fmt --check` clean, clippy `-D warnings` exit 0 (`unit.log`, `lint.log`).

### In game (phase 18, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-markedcubes.log`: **PASS**, `EXIT:0`, phases 1–19 in one
run (player phase 4, explosion 15, level-side 16, mob 17 green in the same run —
exactly one gold per break). Verbatim phase-18 counts:

```
== 18. the marked special cubes wear their aux frame over a camo ==
  uncamo'd bouncy slime pixels in marked-bouncy-plain.png: 0 (expected at most 50)
  camo'd bouncy: slime wide=6473, red wide=0, gold centre-40%=64058, slime front-centre box=0
  uncamo'd redstone red pixels in marked-redstone-plain.png: 0 (expected at most 50)
  camo'd redstone: red wide=6834, slime wide=0, gold centre-40%=64058, red front-centre box=0
  plaincube control: slime wide=0, red wide=0, gold centre-40%=67749
  slab control: slime wide=0, red wide=0, gold centre-40%=66564
  bouncy grid result: framedblocks:framed_bouncy_cube 1
  redstone-frame grid result: framedblocks:framed_redstone_block 1
```

Vision (phase-3 aim screenshots opened with `read`, kept in
`markedcubes/screens/`; independent recount in `screens/pixel-counts.log` with
the harness predicates reproduces 6473/6834/64058 exactly):

- `marked-bouncy-camo.png`: solid gold cube with a green tick at every visible
  corner (top face corners, front-face corners), gold centre. Parsed slime
  wide 6,473, front-centre box 0. Agrees.
- `marked-redstone-camo.png`: the same gold cube with red corner ticks.
  Parsed red wide 6,834, front-centre 0. Agrees.
- `marked-control-plaincube.png`: solid gold cube, no ticks anywhere
  (slime 0, red 0). Agrees.
- `marked-control-slab.png`: half-height solid gold slab, no ticks
  (slime 0, red 0). Agrees.
- Both uncamo'd marked shots: the brown frame lattice, no ticks (0/0). Agrees.

No vision/parsed disagreement on any shot. Counterfactual:
`SELFTEST_MARKED=1` (`e2e-selftest-marked.log`) asserts the bouncy camo wore no
slime ticks → **FAIL**, `EXIT:1` (`wide=6473`).

Harness defects found and fixed (no production change beyond the fact above):
/tmp filled by 29 stale `framedblocks-home.*` KEEP scratches from earlier slices
(3.9 GB of the 7.5 GB tmpfs) — the first main run died silently at phase 9 with
`No space left on device` in the game log; this port's stale scratches were
removed (kept screenshots already in evidence) and the leg re-ran clean. The
phase-18 recipe leg first tried to place a crafting table by hand and failed
against a full hotbar (the phase-8 table did not survive the phase-15 blast);
it now places the table by console `setblock` and verifies it. The first
red-predicate draft also counted 1,341 pixels of red chat text at the wide
crop's bottom edge; the predicate's g/b bounds were tightened to the aux
texture's shaded range (the failure is recorded in the predicate comment).

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **49 passed**, 0 failed (`markedcubes/unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`markedcubes/lint.log`) |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **70,979 B**, sha256 `ef75a959bedd04d469fff2687e88b9ec727f70eb6ad6198619fb24cc5c673751` both times, `BUILD2_IDENTICAL` (`markedcubes/package2.log`; the earlier `package.log` build at 70,970 B predates the `occludes` fact fix) |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 |
| in game, main (`e2e-launcher-markedcubes.log`) | **PASS**, `EXIT:0` |
| in game, `SELFTEST_MARKED=1` (`e2e-selftest-marked.log`) | **FAIL**, `EXIT:1` |

Game legs ran through `ports/tools/launcher-game.sh run framedblocks` with
`BUILD_LOCAL` unset (first marked leg `--rebuild` for the 0.2.7 code; scoped
compile/package steps used `BUILD_LOCAL=1` because the SDK lives in-tree beside
the port). Package sha256 **changed**: publishable **yes** — the orchestrator
appends 0.2.7 to PR #1946; this slice does not publish.

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| framed bouncy cube + BE + camo storage | `tested` | phase 18: readout `none` → gold stored; break drops `framed_bouncy_cube` 1 + gold 1 |
| framed redstone block + BE + camo storage | `tested` | phase 18: same readbacks on the PoweredBlock template |
| aux slime overlay over a camo (corner ticks, gold centre) | `tested` | phase 18: slime wide 6,473, gold centre-40% 64,058, front-centre 0; screenshot read; `SELFTEST_MARKED` fails |
| aux redstone overlay over a camo | `tested` | phase 18: red wide 6,834, gold centre 64,058, front-centre 0; screenshot read |
| overlay off when uncamo'd | `tested` | phase 18: both plain shots slime/red 0 wide, brown lattice by vision |
| plain cube / slab gold controls wear no ticks | `tested` | phase 18: slime 0/red 0 on both; screenshots read |
| `showSpecialCubeOverlay` setting (default true) | `tested (default path)` | registered toggle + `setting_bool().unwrap_or(true)`; the off path is unit-tested (`marked_overlay(..., false)`) but not exercised in game (no settings-UI drive in the harness) |
| bouncy/redstone recipes | `tested` | phase 18: grid results `framed_bouncy_cube 1` / `framed_redstone_block 1`, slime balls 4 and redstone 8 consumed (counts asserted) |
| camo application by right click / hammer / off-hand on the marked cubes | `unit-tested only` (same `Frame` part as the shipped frames; phases 18 applies by command like the shape phases) | `runtime.rs` camo matrix; no separate in-game click leg for the new blocks |
| bounce physics / constant redstone power | `template-carried, not asserted` | `SlimeBlock`/`PoweredBlock` template classes per upstream superclasses; no fall-bounce or signal assertion in this slice |
| item models show the plain frame (no camo preview / no corner ticks) | `not ported` | deviation 7 as before; upstream item models use the framed-cube base model |
| everything from the 0.2.6 / overlay tables | unchanged | phases 1–17, 19 green in the same run |

### Changelog for the resubmission

> Version 0.2.7 (supersedes 0.2.6). The two marked special cubes ship: the framed
> bouncy cube (on the slime-block template) and the framed redstone block
> (on the redstone-block template), each a full cube frame with the same camo block entity,
> hammer removal, off-hand application and break returns as the other frames,
> crafted by surrounding a framed cube with slime balls (cross) or redstone
> (ring). Over a camo they wear their aux frame model — the slime-green /
> redstone-red corner ticks at the face edges over a transparent centre, so the
> camo (proved with gold) shows through the middle — gated by a client setting
> (`showSpecialCubeTypeOverlay`, on by default, as upstream). The plain cube,
> slab, stairs, fence and gate still draw no border over a camo, exactly as
> upstream. `src/runtime.rs` gains `marked_overlay`/`MARKED_OVERLAY_BOX` (5
> tests, 49 total); the package is 70,979 B, sha256 `ef75a959…751`.

## Next slice

The **item-model camo preview** (same deep tier), from deviation 7: *"The item
model does not preview a camo (no item component in this slice)"* — carried
framed items (cube, slab, stairs, fence, gate and now the two marked cubes)
draw a plain frame texture in the inventory/hand. Gap line: deviation 7.
Why it fits the tier: same block-entity/item-component surface the camo state
already uses — the gated question is whether an item stack can carry the camo
state to the client item renderer at this pin (`ItemPart` item-model submit /
stack components), gate first on that surface with file:line verdicts and
`blocked(<symbol>)` if absent. The in-game assertion that would prove it: a
framed cube item whose stored camo is gold renders gold (not the brown frame
texture) in the hotbar/inventory screenshot from the plain-cube control aim,
an uncamo'd framed item still draws the frame, and a `SELFTEST_ITEMCAMO`
inverted leg (gold item asserted to draw the frame) → `FAIL`/`EXIT:1`. TDD red
first (pure item-camo preview rule), patch bump, its own counterfactual.
Appearance-only fallback if the surface is absent: record `blocked(...)` and
keep the package unchanged.

## Slice 0.2.8 — item-model camo preview (2026-12-12)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.8**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/itemcamo/` (`gate.log`, `red.log`, `unit-lint.log`,
`package.log`, `package2.log`, `check-fits.log`, `e2e-main.log`, `e2e-selftest.log`,
`screens/` with `pixel-counts.log`); report
`var/migration/slice-framedblocks-itemcamo.md`.

### Gate first — verdicts with citations (`itemcamo/gate.log`)

- **Special item model renderer exists** (the upstream-shaped route):
  `crates/horizon-mod-vocab/src/hooks/register_special_model_renderer.rs:4-78`
  (`Hooks::register_special_model_renderer`, NeoForge
  `RegisterSpecialModelRendererEvent`), trait
  `client/special_model_renderers.rs:68-89` (`extract(host, &ItemStack, config)`
  answering resource-model parts in every display context), pin implementation
  `crates/horizon-client/src/item_render.rs:1362-1425` (`prepare_parts` bakes each
  part's model; proof `item_render/special_parts_tests.rs:174-261`).
- **Stack components readable in the renderer:**
  `item/item_stack.rs:263-275` (`get`), `:334-336` (`components()`), `:31-33`
  (`Components::as_nbt`); a `minecraft:custom_data` patch round-trips
  (`item/storage.rs:852`).
- **Client setting:** `register_setting` + `setting_bool`
  (`host/config.rs:223`), already used here for the marked overlay.
- **Upstream:** `client/model/item/FramedBlockItemModel.java:123-124` reads
  `DC_TYPE_CAMO_LIST` from the stack only when
  `shouldRenderItemModelsWithCamo()` (default true,
  `common/config/ClientConfig.java:180-186`); items JSON names the custom type
  `framedblocks:block`; placement reads the same component back
  (`FramedBlockEntity.java:932-940` `applyImplicitComponents`).
- **Break-drop verdict:** this port's breaks drop the plain frame item plus the
  camo item separately (unchanged, upstream's dynamic drop) — no component is
  written on a break, so a break-returned framed item correctly previews the
  frame. A camo'd item stack arrives from component writers (console/blueprint
  class; upstream's applicator recipe is not ported).
- **Shaped cut: `blocked(SpecialModelPart cut to frame shape)`.** A part is one
  whole resource model (`special_model_renderers.rs:16-25`); there is no surface
  to cut a camo's faces to slab/stairs/fence/gate boxes for an item. Cube-family
  frames preview; shaped items keep the frame fallback.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `ItemPreview::{Frame, Camo, CamoOverMarked}` + pure `item_preview(frame, camo_block, render_camo, marked_on)` (cube-family only; marked cubes over-marked only with the overlay setting on); `camo_item_model` (`ns:block/path`) / `frame_item_model` (`ns:item/path`); `ITEM_CAMO_SETTING`/`ITEM_CAMO_TYPE`/`CUSTOM_DATA_COMPONENT`/`ITEM_CAMO_KEY`/`ITEM_CAMO_TAG`; `MARKED_ITEM_AUX_TRANSFORM` (1.002 centre scale in block units). 6 tests. |
| `src/lib.rs` | `FrameItemPreview` special renderer registered for `framedblocks:camo`: reads the carried state from `minecraft:custom_data` `{framedblocks:{camo:"<state>"}}`, gates on both client settings, answers the camo block's model (gated by `camo_model_draws`, falling back to the frame part), plus the aux model part on marked cubes. `item_camo_state`/`item_camo_in_patch` glue (+1 test). Placement: `apply_stack_camo` puts a placed stack's carried camo on its frame before the off-hand path (canonicalised like the command write). `render_item_models_with_camo` setting registered (default true). |
| content | All seven frame item definitions are now `minecraft:special` (`base` = the frame's own item model, `model.type` = `framedblocks:camo`); aux models `models/block/slime_frame.json` / `redstone_frame.json` (cube_all of the existing aux textures); lang keys for the setting in en_us/pt_br (upstream texts). |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.8; description names the item preview. |

Deviations recorded: (1) shaped item preview blocked as above — the shaped
item draws its frame model when camo'd; (2) the preview draws the camo block's
default-variant model file, not its stored state's properties (a part names one
model file, no blockstate-variant selection exists) — the placed frame still
draws the full state; (3) the off paths of both settings are unit-tested
(`item_preview` with `false`) but not driven through the settings UI in game.

### TDD red → green

Red first (`itemcamo/red.log`): 7 new tests against the missing API, 35 errors,
`UNIT_EXIT:101`. Green: **56 passed** (49 carried + 6 runtime + 1 glue),
`cargo fmt --check` clean, clippy `-D warnings` exit 0 (`unit-lint.log`).

### In game (phase 19, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-main.log`: **PASS**, `EXIT:0`, phases 1–20 in one run (player 4,
explosion 15, level-side 16, mob 17, marked 18 green in the same run). Verbatim
phase-19 counts (selected hotbar cell, bbox x[366,425] y[654,713] at 1280x720,
found from its selection frame; independent recount in
`itemcamo/screens/pixel-counts.log` reproduces every count exactly):

```
== 19. a camo'd framed item previews its camo in the hotbar ==
  camo'd cube hotbar cell: gold=863 brown=738 slime=0 red=0 in itemcamo-cube.png
  uncamo'd cube hotbar cell: gold=0 brown=1610 in itemcamo-plain.png
  camo'd bouncy hotbar cell: gold=837 brown=721 slime=33 red=0 in itemcamo-bouncy.png
  break of the placed camo'd item: {"drops":{"framedblocks:framed_cube":1,"minecraft:gold_block":1}, ...}
```

Vision (shots opened with `read`, kept in `itemcamo/screens/`):

- `itemcamo-cube.png`: slot 0 shows a solid gold cube icon, no lattice; the
  held item bottom-right is a large gold cube. Parsed gold 863. Agrees.
- `itemcamo-plain.png`: slot 0 shows the brown frame-lattice cube icon; the
  held item is the lattice cube. Parsed gold 0, brown 1610. Agrees.
- `itemcamo-bouncy.png`: slot 0 shows the gold cube icon; the held gold cube
  carries a green tick at its visible corner. Parsed gold 837, slime 33. Agrees.

No vision/parsed disagreement. Counterfactual: `SELFTEST_ITEMCAMO=1`
(`itemcamo/e2e-selftest.log`) asserts the camo'd cube item drew no gold →
**FAIL**, `EXIT:1` (saw 863).

Harness defects found and fixed (no production change): the first run asserted
a brown-predicate absence on the camo'd icon and failed at 738 brown — at icon
scale the gold model's shaded faces fall inside the brown predicate (vision
shows a solid gold cube; the lattice discriminator is the uncamo'd control:
gold 0 / brown 1610, and a frame-drawing renderer would read like that control
and fail the gold floor), so the bound was removed and the reasoning recorded
in the phase comment. Phase 19 also clears the inventory, which starved phase
20's reload leg of its camo item ("the hotbar never held
minecraft:gold_block"); the leg now gives its camo item first.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **56 passed**, 0 failed (`itemcamo/unit-lint.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **75,990 B**, sha256 `dd760d8c3f0e66c0462cf1fab683ac0da23fd6f831a533462011a1191e4e53d0` both times, `BUILD2_IDENTICAL` (84 entries; `package.log`, `package2.log`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` (`check-fits.log`) |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 |
| in game, main (`itemcamo/e2e-main.log`) | **PASS**, `EXIT:0` |
| in game, `SELFTEST_ITEMCAMO=1` (`itemcamo/e2e-selftest.log`) | **FAIL**, `EXIT:1` |

Game legs ran through `ports/tools/launcher-game.sh run framedblocks` with
`BUILD_LOCAL` unset (first leg `--rebuild` for the 0.2.8 code; scoped
compile/package steps used `BUILD_LOCAL=1` because the SDK lives in-tree
beside the port). Package sha256 **changed**: publishable **yes** — the
orchestrator appends 0.2.8 to PR #1946; this slice does not publish.

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| camo'd framed-cube item previews the camo (hotbar + held) | `tested` | phase 19: gold 863 in the selected cell, gold cube icon + held gold cube by vision; recount exact; `SELFTEST_ITEMCAMO` fails |
| uncamo'd framed item draws the frame | `tested` | phase 19: gold 0, brown 1610; lattice icon + held lattice cube by vision |
| marked-cube item preview with corner ticks | `tested` | phase 19: bouncy gold 837 + slime 33 with the tick visible on the held item; redstone marked item shares the rule (unit-tested, same renderer path) |
| placed camo'd item applies its camo; break returns frame + camo once | `tested` | phase 19 placement leg: readout gold after `ctl place`, break drops exactly `framed_cube 1 + gold_block 1` |
| `renderItemModelsWithCamo` setting off path | `unit-tested only` | `item_preview(..., false, ...)` tests; no settings-UI drive in the harness |
| shaped-frame item preview (slab/stairs/fence/gate cut) | `blocked(SpecialModelPart cut to frame shape)` | gate.log §6; shaped items draw their frame model (runtime tests pin the fallback) |
| camo state properties in the item preview | `not ported` (default model only) | deviation (2) above; placed-frame state draw unchanged (phase 7) |
| component writers upstream has (applicator, frame crafter, saw) | `not ported` | deviation 1 list; the carrier + placement + renderer they would feed now exist |
| everything from the 0.2.7 tables | unchanged | phases 1–18, 20 green in the same run |

### Changelog for the resubmission

> Version 0.2.8 (supersedes 0.2.7). Framed items can now preview a camo: a
> framed cube, bouncy cube or redstone block item carrying a camo (in its
> `minecraft:custom_data` component, key `framedblocks.camo`) renders the
> camo block's model in the hotbar, inventory and hand instead of the frame
> lattice — the marked cubes under their slime/redstone corner ticks —
> gated by a client setting (`renderItemModelsWithCamo`, on by default, as
> upstream). Placing such an item puts the camo on the frame it places.
> Shaped frames (slab, stairs, fence, fence gate) cannot preview a
> cut-to-shape camo yet: an item-model part is one whole model at this pin,
> so they keep drawing the frame. Breaks still drop the plain frame plus
> the camo item separately. `src/runtime.rs` gains `item_preview` and the
> model-id helpers (6 tests, 56 total); the package is 75,990 B, sha256
> `dd760d8c…53d0`.

## Next slice

The **framed wrench** (same deep tier), from deviation 1's not-ported list:
*"the wrench's camo rotation ... are not ported"*. Gap line: deviation 1.
Why it fits the tier: it is the same `use_item_on` click surface as the
hammer (runtime decision over the stored camo state, one new item + recipe),
and the state string the wrench rotates already exists (0.2.2). Gate first
on upstream's rotation semantics per shape (which properties cycle —
facing/axis — and whether the frame itself rotates or only its camo) with
file:line verdicts from the jar/source. The in-game assertion that would
prove it: a gold stair-camo'd `framed_stairs` (state
`minecraft:oak_stairs[facing=east,...]`) right-clicked with the framed
wrench reads `facing=south` in the readout and draws the step turned in the
shot, a log camo's `axis` cycles x to z, an uncamo'd frame is untouched by
the click, and a `SELFTEST_WRENCH` inverted leg (state asserted unchanged)
→ `FAIL`/`EXIT:1`. TDD red first (pure rotation rule over camo states),
patch bump, its own counterfactual.

## Slice 0.2.9 — framed wrench and screwdriver (2026-12-12)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.9**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/wrench/` (`gate.log`, `red.log`, `unit-lint.log`,
`unit-lint2.log`, `package.log`–`package4.log`, `e2e-main.log`, `e2e-selftest.log`,
`e2e-flake-phase19.log`, `screens/` with `pixel-counts.log`); report
`var/migration/slice-framedblocks-wrench.md`.

### Gate first — verdicts with citations (`wrench/gate.log`)

Upstream splits the tools the brief's parenthetical merges, and both halves are
ported (deviation 1 named them separately: "wrench rotation, camo rotation"):

- **The framed wrench rotates the frame.** `IFramedBlock.handleUse`
  (`api/block/IFramedBlock.java:174-192`) checks `isWrenchRotationTool` before the
  block entity interaction; PRIMARY mode (the default stack mode,
  `common/item/FramedWrenchItem.java:24`) Y-rotates the frame state, sneaking
  reverses (`RotationDirection.of`, `api/util/RotationDirection.java:60-62`).
  Per shipped shape: stairs PRIMARY Y-rotates and SECONDARY cycles `HALF`,
  notify = mode default (`FramedStairsBlock.java:138-150`); slab cycles `TOP`
  in both modes/directions, no notify (`FramedSlabBlock.java:92-94`); fence
  returns the state unchanged (`FramedFenceBlock.java:123-125`); fence gate
  Y-rotates, notify always DEFAULT (`FramedFenceGateBlock.java:104-106`); cube
  and the marked cubes have no override and no facing — nothing turns. On
  notify the block entity carrier-rotates the camo
  (`FramedBlockEntity.java:657-675`).
- **The framed screwdriver rotates the camo.** `FramedBlockEntity.java:132-134`:
  camo set, not sneaking, configuration tool (`Utils.java:332-334`) →
  `rotateCamo`. The rotator cycles the first axis/direction property in
  declaration order (`DefaultBlockCamoRotator.java:20-29`), with registered
  single-property rotators for pillar `axis`, directional `facing` and the
  redstone lamp's `lit` (`BlockCamoRotators.java:31-34,73-80`); `FAIL` when
  nothing can rotate.
- **Pin surfaces, all present:** `BlockPart::use_item_on` with the held stack
  (existing hammer path); frame state write `ServerHost::set_block_property`
  ("the block entity stays", `host/block_states.rs:69`); sneak read
  (`player_is_secondary_use_active`, `host/players.rs`); camo definitions with
  legal values in registry order (`host.block_states().definition`,
  `block/block_states.rs:154`) — the faithful cycle source; camo write via the
  existing `merge_data` path; `InteractionResult::Fail` for upstream's
  consumed-click no-ops.
- **SECONDARY wrench mode: not ported (surface present).** The mode toggle
  (sneak-use in air, `FramedWrenchItem.java:28-35`) and stairs' SECONDARY
  half-cycle are deferred: PRIMARY is the default stack mode and covers the
  brief's assertions. The toggle surface exists (`ItemPart::use_item` +
  stack components, as the itemcamo slice reads them) — recorded as deferred,
  not blocked.
- **Sneak delivery needed one more surface, measured in game:** with shift
  physically held, the game skips the block's use before `use_item_on`
  (the frame did not turn at all); with `ctl interact --sneak` alone the hook
  ran but read not-sneaking. `right_click_block`'s `use_block: True overrides
  sneak` (`hooks/right_click_block.rs:13`) is the route: this mod sets it for
  wrench/screwdriver clicks on frames only (`tools_use_while_sneaking`, the
  bibliocraft precedent), after which held-shift clicks reach `use_item_on`
  with the flag set. Both sneak legs then pass in game.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_WRENCH`/`FRAMED_SCREWDRIVER`; `Spin::{Clockwise,Counterclockwise}`; `frame_wrench(block, props, spin) -> Option<FrameSpin{writes, carrier}>` (stairs/gate facing turn + carrier notify, slab `type` flip with no notify — upstream's `TOP` cycle mapped onto this port's slab template, double unchanged — cube/fence/marked `None`); `carrier_rotate(props, defs, spin)` (horizontal facing turns, axis swaps x/z, up/down stay, classification by definition value sets); `camo_cycle(block, props, defs)` (redstone-lamp `lit` special case, else first axis/direction-classified definition property present in the camo, cycled in definition order). 10 tests. |
| `src/camo_state.rs` | `render_state(block, props)` — the inverse of `parse`, for writing a rotated camo back. 1 test. |
| `src/lib.rs` | `use_item_on` branches wrench/screwdriver before the camo plan (upstream's order: wrench in `handleUse` before the BE, screwdriver inside it after the removal tool). Wrench: frame props from `event.state`, writes via `set_block_property`, carrier-rotates the stored camo when notified; no-turn shapes answer `Fail`. Screwdriver: sneaking or uncamo'd falls through, unrotatable camo answers `Fail`, else the cycled camo is written back with its item unchanged. `Hooks::right_click_block` sneak override above. |
| content | `framed_wrench` + `framed_screwdriver` items (stick template, stack 1), handheld models, textures (upstream bytes, byte-identical to the jar), jar recipes (screwdriver's `#c:rods/wooden` as concrete `minecraft:stick`, the marked-cube precedent), en/pt lang, creative tab. The jar's `c:tools/wrench` tag is not carried: `c:` is a foreign namespace this package cannot own. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.9; description names both tools. |
| `tools/e2e.sh` | phase 20 (both recipes crafted, wrench stairs/gold + sneak-reverse + carrier legs, screwdriver log-axis/stairs-facing/sneak/uncamo'd/non-rotatable legs), `SELFTEST_WRENCH`, reload renumbered 21. |

### Upstream defect / measured correction

No upstream defect was reproduced. One brief parenthetical does not survive:
"gold stair-camo'd `framed_stairs` right-clicked with the wrench reads
`facing=south`" holds for the wrench (frame Y-rotation east→south and the
carrier-rotated camo east→south, both proved below), but the screwdriver's
vanilla `cycle` walks definition order `[north,south,west,east]` for a
horizontal facing, so a stairs camo cycles east→**north** (measured in game;
the pin's Direction enum order, `geometry/mod.rs:44-51`). The harness asserts
north with the derivation in its comment.

### TDD red → green

Red first (`wrench/red.log`): the ten new tests against the missing API —
42 errors (`frame_wrench`/`carrier_rotate`/`camo_cycle`/`Spin`/constants not
found), `UNIT_EXIT:101`. Green: **67 passed** (56 carried + 10 runtime + 1
`camo_state`), `cargo fmt --check` clean, clippy `-D warnings` exit 0
(`unit-lint.log`, `unit-lint2.log` — one round fixed an unused import, two
collapsible-`if` sets and a complex-type return).

### In game (phase 20, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-wrench.log` (copy in `wrench/e2e-main.log`): **PASS**,
`EXIT:0`, phases 1–21 in one run (itemcamo phase 19 green in the same run).
Verbatim phase-20 readbacks:

```
== 20. the framed wrench turns a frame, the screwdriver cycles its camo ==
  wrench grid result: framedblocks:framed_wrench 1
  screwdriver grid result: framedblocks:framed_screwdriver 1
  frame block before the wrench: {... "state":"framedblocks:framed_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]"}
  east stair goldwide: 20084 in wrench-stairs-east.png
  frame block after the wrench: {... "state":"framedblocks:framed_stairs[facing=south,half=bottom,shape=straight,waterlogged=false]"}
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  south stair goldwide: 19290 in wrench-stairs-south.png
  frame block after the sneaking wrench: {... "state":"framedblocks:framed_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]"}
  read: framedblocks camo 100 200 100 = minecraft:oak_stairs[facing=east,...] (item minecraft:oak_stairs)
  read: framedblocks camo 100 200 100 = minecraft:oak_stairs[facing=south,...] (item minecraft:oak_stairs)
  read: framedblocks camo 100 200 100 = none
  read: framedblocks camo 100 200 100 = minecraft:oak_log[axis=x] ...
  read: ... = minecraft:oak_log[axis=y] ...
  read: ... = minecraft:oak_log[axis=z] ...
  read: ... = minecraft:oak_log[axis=z] ...   (sneaking screwdriver: unchanged)
  read: ... = minecraft:oak_stairs[facing=north,...]   (screwdriver cycle east -> north)
  read: ... = minecraft:gold_block ...   (nothing to cycle: unchanged)
```

Vision (kept shots in `wrench/screens/`, opened with `read`; independent
recount in `screens/pixel-counts.log` reproduces the earlier run's counts
exactly — 19,263 east / 17,746 south; the PASS run read 20,084 / 19,290):

- `wrench-stairs-east.png`: gold stair with the raised step half toward the
  back-right (east), low step in front. Parsed `facing=east`. Agrees.
- `wrench-stairs-south.png`: the tall half now toward the viewer — full-height
  front face, flat top. Parsed `facing=south`. Agrees. No discrepancy.

Counterfactual: `SELFTEST_WRENCH=1` (`e2e-selftest-wrench.log`) asserts the
turned frame still faces east → **FAIL**, `EXIT:1`.

Harness defects found and fixed (no production change beyond the sneak
override above): the first `frame_is` used `execute if block`'s `.ok`, which
stayed true on a failed test — a vacuous assert the sneaking leg exposed
(frame really read west while the assert passed); it now compares the
`ctl block` `.state` string exactly. `$PRESENTwide` in two echo lines parsed
as one variable under `set -u`. Sneak delivery took the two steps recorded
under the gate (held shift alone skips `use_item_on`; `--sneak` alone leaves
the flag unset at hook time).

**Flake record:** one main run (`wrench/e2e-flake-phase19.log`) failed phase
19 with the placed break dropping `gold_block: 2` where previous packages
read 1; the identical binary re-ran PASS with gold 1 (`e2e-main.log`). The
double-add paths are the loot stash (single per position by construction)
plus `block_drops`' mob discriminator, so that run's `block_drops` breaker
reads differed; the cause was not isolated beyond that — both logs are kept,
and no discriminator code changed in this slice.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **67 passed**, 0 failed |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **85,663 B**, sha256 `c5e375770d0c8f7f954d1773fcafcc7156a7ecb403927e060f3828aa97d748b5` both times, `BUILD2_IDENTICAL` (a third build after a test-only edit reverted confirmed `PACKAGE_UNCHANGED`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 |
| in game, main (`e2e-launcher-wrench.log`) | **PASS**, `EXIT:0` (phases 1–21) |
| in game, `SELFTEST_WRENCH=1` (`e2e-selftest-wrench.log`) | **FAIL**, `EXIT:1` |

Game legs ran through `ports/tools/launcher-game.sh run framedblocks` with
`BUILD_LOCAL` unset (first leg `--rebuild` for the 0.2.9 code; scoped
compile/package steps used `BUILD_LOCAL=1` because the SDK lives in-tree
beside the port). Package sha256 **changed**: publishable **yes** — the
orchestrator appends 0.2.9 to PR #1946; this slice does not publish.

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| wrench turns framed_stairs facing east->south (parsed block state) | `tested` | phase 20: `ctl block` state east→south; gold camo untouched; shots read (step visibly turned), recount exact |
| sneaking wrench turns back south->east | `tested` | phase 20: held-shift click via the `right_click_block` override; parsed state east |
| camo carrier-rotates with a notified frame (oak_stairs camo east->south) | `tested` | phase 20: readout `facing=east` → `facing=south` after one wrench click |
| screwdriver cycles a log camo's axis x->y->z | `tested` | phase 20: readout axis x, y, z on successive clicks |
| screwdriver cycles a stairs camo's facing in definition order (east->north) | `tested` | phase 20: readout `facing=north` (vanilla cycle order; see correction above) |
| screwdriver leaves an uncamo'd frame and an unrotatable camo alone; sneaking screwdriver does not cycle | `tested` | phase 20: readout `none` stays, gold stays, axis=z stays under held shift |
| wrench/screwdriver recipes craft with ingredients consumed | `tested` | phase 20: grid results `framed_wrench 1` / `framed_screwdriver 1`; frame/stick counts consumed (wrench) |
| slab half flip, gate facing turn, cube/fence/marked no-turn | `unit-tested only` | `runtime.rs` frame_wrench tests; no separate in-game click legs for those shapes this slice |
| SECONDARY wrench mode (toggle + stairs half-cycle) | `not ported` (surface present) | gate.log; deferred as recorded there |
| redstone-lamp `lit` screwdriver cycle; datapack/custom camo rotators | `unit-tested only` / `not ported` | `camo_cycle` tests (lamp); no rotator datamaps ship in the jar |
| `c:tools/wrench` tag membership | `not carried` | foreign namespace; recorded under What changed |
| everything from the 0.2.8 tables | unchanged | phases 1–19, 21 green in the same run |

### Changelog for the resubmission

> Version 0.2.9 (supersedes 0.2.8). Two rotation tools ship. The framed
> wrench turns the frame itself: stairs and fence gates turn their facing
> (sneak turns back) and their camo turns with them, a slab flips its half,
> and the cube, fence and marked cubes do not turn — upstream's per-shape
> rules. The framed screwdriver cycles a camo's first axis/direction
> property (a log's axis, a stairs' facing in definition order, a redstone
> lamp's lit state), leaving an uncamo'd frame or an unrotatable camo alone,
> and doing nothing while sneaking. Both tools craft from a framed cube and
> sticks and sit in the creative tab. The wrench's secondary mode (stairs
> half-cycle) is not included. `src/runtime.rs` gains `frame_wrench`,
> `carrier_rotate` and `camo_cycle` (10 tests, 67 total); the package is
> 85,663 B, sha256 `c5e37577…48b5`.

## Next slice

The **framed blueprint** (same deep tier), from deviation 1's not-ported list
(*"the camo applicator, wrench rotation, camo rotation..."* — both rotations
now shipped) and deviation 2's remaining routes (applicator/blueprint). Gap
line: deviation 1/2 as updated in 0.2.9. Why it fits the tier: it is the same
`use_item_on` + stored-state surface this slice used — a blueprint item
carries a copied frame (state + camo) in its stack components, the exact
carrier the itemcamo slice proved (0.2.8), and applies it on click. Gate
first on upstream's blueprint semantics (what it copies — camo only or frame
state and flags too, which clicks apply/remove, sneak variants) with
file:line verdicts, and on the pin's stack-component write surface for the
copy click. The in-game assertion that would prove it: a blueprint copied
from a gold-camo'd `framed_stairs[facing=south]` applied to an empty
`framed_cube` reads the gold camo in the readout and draws it at the cube
aim, a blank blueprint leaves a frame untouched (differential), and a
`SELFTEST_BLUEPRINT` inverted leg → `FAIL`/`EXIT:1`. TDD red first (pure
copy/apply rule over stack data), patch bump, its own counterfactual.

## Slice 0.2.10 — framed blueprint copies a camo and stamps it on a frame (2026-12-12)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.10**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/blueprint/` (`gate.log`, `red.log`, `unit.log`,
`lint2.log`, `lint3.log`, `lint4.log`, `package.log`, `package2.log`, `probe1.log`–
`probe6.log`, `probe-build*.log`, `e2e-main.log`, `e2e-main2.log`, `e2e-selftest.log`,
`screens/`); report `var/migration/slice-framedblocks-blueprint.md`.

### Gate first — verdicts with citations (`blueprint/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f`, cross-checked
against the pack jar (`FramedBlocks-10.6.3.jar` recipe/lang/classes):

- **Copy is sneak-click on a frame:** `FramedBlueprintItem.java:61-63` (sneak bypass
  false), `:87-88,97-109` (requires a framed block entity, writes the component);
  the data is the block plus its one camo (`FramedBlockEntity.java:845-861`). The
  default copy-behaviour copies **no** facing/half/shape for any shipped shape
  (`BlueprintCopyBehaviour.java:46-60` — only alt-slope/shape-lock/copycat-style,
  none shipped).
- **Apply (upstream) places a new block:** `FramedBlueprintItem.java:90-94,126-207`
  — a plain click with a written blueprint places the copied block (dummy stack with
  only the copied properties) at the placement position, stamps the camo on the
  placed block entity (`applyBlueprintData`, `FramedBlockEntity.java:872-884`), and
  in survival consumes the block item and camo items (`:144-261`).
- **Blank and clear:** empty data falls through (`:91-94`); sneak-use in air erases
  the copy (`:66-75`). Recipe (jar and clone identical): 4 framed cubes in a cross
  around a paper → 1 blueprint. Item model switches blank/written on
  `blueprint_has_data` (items JSON condition property).
- **Pin surfaces, re-derived (EI deviation 39 not inherited):** stack-component
  *read* in hooks is proven (0.2.8 itemcamo). The *write* surface exists:
  `ItemStack::apply_components`/`set_components` on an owned clone
  (`item/item_stack.rs:341,387`) written back through `LivingRef::set_hand_item`
  — a direct, final equipment write (pin `native_living_refs.rs:919-943`), the
  same route `consume_one` already persists through. Sneak read and the
  `right_click_block` sneak override are the 0.2.9 surfaces. Per-part verdicts
  and the subset decision are in `gate.log`.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_BLUEPRINT`, `BLUEPRINT_TYPE`, carrier keys (`{framedblocks:{blueprint:{block,camo,item}}}` in `minecraft:custom_data`); `BlueprintCopy` + `blueprint_copy` (frame-only), `BlueprintGesture` + `blueprint_click` (sneak-on-frame Copy, sneak-elsewhere Clear, plain-written-on-frame Apply, else Pass), `BlueprintStamp` + `blueprint_stamp` (camo, or Clear for a copied-empty), `blueprint_model` (written/blank). 4 tests. |
| `src/lib.rs` | Blueprint branch in `Frame::use_item_on` before the camo plan: Copy writes the clone back through `set_hand_item`; Apply canonicalises and stamps (or clears) the clicked frame. `BlueprintItem` (`ItemPart::use_item`) clears on sneak-use; `BlueprintPreview` special renderer answers the blank/written model from the carried copy. The `right_click_block` sneak override covers the blueprint on frames. One glue test (patch decode). |
| content | `framed_blueprint` item (stick template, stack 1), special item definition (`framedblocks:blueprint`), blank/written generated models + textures (jar bytes, sha-identical to the clone's), the jar recipe (cross of 4 framed cubes around paper, concrete items), en/pt lang, creative tab. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.10; description names the blueprint. |
| `tools/e2e.sh` | phase 21 (recipe, blank differential, sneak copy, stamp + draw, sneak clear, copied-empty clears), `SELFTEST_BLUEPRINT`, reload renumbered 22. |

### Deviations (recorded, not silent)

1. **Apply stamps the clicked frame; it does not place a new block or consume
   materials.** Upstream's plain click places the copied block beside the clicked
   face and consumes 1 block item + camo items in survival. This port stamps the
   copied camo onto the clicked frame and consumes nothing (the brief's
   apply-to-an-empty-frame assertion shape). Placement-state computation per
   shape and the material accounting are not reproduced (`place_block` exists at
   the pin; the dummy stack's placement rules per template are the missing work).
2. **No modifier flags, overlay or custom aux data** are carried (glowing /
   intangible / reinforced / emissive / block overlay): this port has no such
   frame state. Behaviour-specific copy behaviours (door, chest, double slab,
   collapsible, flower pot, board, tube, lantern) are for shapes not shipped.
3. **Copy/apply fire only on frames** (the BlockPart surface): upstream's
   item hook fires on any block (copy fails off-frame; apply places). The
   sneak-clear rides `ItemPart::use_item`, which carries no click target, so a
   sneak click that reaches the item (e.g. on stone) also clears — upstream
   clears only on air use.
4. **The same-click clear race (measured, fixed in-port):** a sneak copy click
   continues to the item's own use in the same click, stack refreshed, and
   would erase the just-written copy (`probe3.log`: `gesture=Copy` then
   `use_item sneaking=true written=true`). The copy marks the player for one
   tick window (the two hooks straddle a tick boundary — `probe5.log`
   `marked=false` same-uuid), and the item use stands down once for a fresh
   mark. A genuine clear one tick after copying stands down once; the next
   sneak-use clears.

### TDD red → green

Red first (`blueprint/red.log`): 4 new runtime tests against the missing API —
32 errors, `UNIT_EXIT:101`. Green: **72 passed** (67 carried + 4 runtime + 1
glue), `cargo fmt --check` clean, clippy `-D warnings` exit 0 (`lint2.log`,
`lint3.log`, `lint4.log` — rounds fixed test formatting and the mark types).

### In game (phase 21, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-main2.log` (copy in `blueprint/`): **PASS**, `EXIT:0`, phases
1–22 in one run. Verbatim phase-21 readbacks:

```
== 21. the framed blueprint copies a frame and stamps its camo on another ==
  blueprint grid result: framedblocks:framed_blueprint 1
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  blueprint count after the copy: 1 (copying consumes nothing)
  read: framedblocks camo 100 200 100 = none
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  gold pixels in blueprint-applied.png: 65007
  held after the clear click: {"count":1,"item":"framedblocks:framed_blueprint"}
  read: framedblocks camo 100 200 100 = none
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  read: framedblocks camo 100 200 100 = none
```

Vision (kept shots in `blueprint/screens/`, opened with `read`; independent
recount of the applied shot's central crop reproduces 65,007 gold exactly):
`blueprint-applied.png` shows the previously empty framed cube as a solid
gold block with the readout `= minecraft:gold_block (item
minecraft:gold_block)` in chat — vision and parsed readout agree.
`blueprint-written.png`/`blueprint-blank.png` show the held sheet at the
same aim; at this size the written and blank textures are near-identical,
so the written state is proved by the parsed held components
(`probe6.log`: `{"components":"{\"minecraft:custom_data\":{framedblocks:{blueprint:{block:\"framedblocks:framed_stairs\",camo:\"minecraft:gold_block\",item:\"minecraft:gold_block\"}}}}",...}`)
and the stamp chain, not by pixels. No vision/parsed disagreement on the
applied shot. Counterfactual: `SELFTEST_BLUEPRINT=1`
(`e2e-selftest.log`) asserts the stamped cube kept no camo → **FAIL**,
`EXIT:1`.

Harness/probe defects found and fixed (no production change beyond the
deviation-4 mark): `ctl use-item` in air did not deliver the sneak flag to
the clear (first main run, `e2e-main.log` FAIL at the clear assertion), so
the clear click lands on the stone floor instead, which passes the click to
the item (the held readout after it shows no components). The diagnostic
probe (`tools/probe-blueprint.sh`, deleted after use; logs kept) isolated
the copy loss to the same-click item-use clear above before the fix.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **72 passed**, 0 failed |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **97,990 B**, sha256 `5d8f978cb5e45734fa0f6e30e25a2c370e0c910627aede29a0f33a04cae7088a` both times, `BUILD2_IDENTICAL` |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 |
| in game, main (`e2e-main2.log`) | **PASS**, `EXIT:0` (phases 1–22) |
| in game, `SELFTEST_BLUEPRINT=1` (`e2e-selftest.log`) | **FAIL**, `EXIT:1` |

Game legs ran through `ports/tools/launcher-game.sh run framedblocks` with
`BUILD_LOCAL` unset (first leg `--rebuild` for the 0.2.10 code; scoped
compile/package steps used `BUILD_LOCAL=1` because the SDK lives in-tree
beside the port). Package sha256 **changed**: publishable **yes** — the
orchestrator appends 0.2.10 to PR #1946; this slice does not publish.

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| blueprint recipe crafts, ingredients consumed | `tested` | phase 21: grid `framed_blueprint 1`; 4 framed cubes + 1 paper consumed (counts asserted) |
| blank blueprint click leaves a camo'd frame untouched | `tested` | phase 21: gold readout unchanged after a plain blank click |
| sneak-click copies frame block + camo onto the held stack | `tested` | phase 21 + `probe6.log`: held components carry `{block: framed_stairs, camo: gold_block, item: gold_block}`; count stays 1 |
| plain click stamps the copied camo on an empty frame | `tested` | phase 21: readout `none` → `minecraft:gold_block`, 65,007 gold px, screenshot read, recount exact; frame state unchanged (`framed_cube`) |
| sneak-use clears the carried copy | `tested` | phase 21: held shows no components after the clear click; a later plain click stamps nothing (`= none` stays) |
| copied-empty blueprint clears a target camo | `tested` | phase 21: gold frame reads `none` after applying a copy of an uncamo'd cube |
| written/blank item model switch | `tested (parsed)` | special renderer over the same carrier; held components JSON is the discriminant (vision: sheets near-identical at this size) |
| upstream place-a-new-block apply + material consumption | `not ported` (deviation 1) | gate.log U5/P6; stamp-on-frame instead |
| modifier flags / overlay / aux blueprint data | `not ported` | deviation 2 (no such frame state) |
| behaviour-specific copy behaviours (door/chest/double/etc.) | `not ported` | shapes not shipped |
| blueprint tooltip (contained block/camo list) | `not ported` | no tooltip surface exercised; lang carries the item name only |
| everything from the 0.2.9 tables | unchanged | phases 1–20, 22 green in the same run |

### Changelog for the resubmission

> Version 0.2.10 (supersedes 0.2.9). The framed blueprint ships: sneak-click
> a frame to copy its block and camo onto the blueprint item (carried in
> `minecraft:custom_data`, the sheet drawn written), click another frame to
> stamp the copied camo on it — copying an uncamo'd frame clears instead —
> and sneak-use to blank the blueprint again. It crafts from four framed
> cubes around a paper. Upstream's apply instead places a new block and
> consumes its materials; this port stamps the clicked frame and consumes
> nothing, and the frame modifier flags are not carried. `src/runtime.rs`
> gains the blueprint copy/click/stamp rules (4 tests, 72 total); the
> package is 97,990 B, sha256 `5d8f978c…7088a`.

## Next slice

The **camo applicator** (same deep tier), from deviation 1's remaining
not-ported list (*"the camo applicator"*) and deviation 2's applicator
route. Why it fits the tier: the same `custom_data` stack carrier and
`use_item_on` surfaces the blueprint just proved (0.2.10) — the applicator
holds a camo on the stack and stamps it on frames. Gate first on upstream
applicator semantics with file:line verdicts (how a camo gets onto the
applicator stack — clicked block, item, or both; which clicks apply,
clear or configure; sneak variants; what it consumes), and on the pin
surfaces for the click that loads it. The in-game assertion that would
prove it: load the applicator from a gold block (per the gated semantics),
apply it to an empty `framed_cube` and read the gold camo back in the
readout with the item accounting upstream declares, a blank applicator
leaves a frame untouched, and a `SELFTEST_APPLICATOR` inverted leg →
`FAIL`/`EXIT:1`. TDD red first (pure load/apply rule over stack data),
patch bump, its own counterfactual.

## Slice 0.2.11 — the camo write command is operator-only; a patch refuses a foreign block entity (2026-12-12)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.11**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/camoauthz/` (`red.log`, `unit-lint.log`,
`lint.log`, `package.log`, `package2.log`, `check-fits.log`, `e2e-main.log`,
`e2e-selftest.log`, `screens/`); report
`var/migration/slice-framedblocks-camoauthz.md`. This closes PR #1946 review
item 5 (levzzz agent review); nothing is published by this slice — the
orchestrator appends 0.2.11 to PR #1946.

### Verified current before fixing (not assumed)

- **The write form was level 0.** `src/lib.rs` (pre-fix) `:147-149` registered
  one usage, `Command::new("framedblocks camo <x:integer> <y:integer> <z:integer>
  [state:text]")`; `Command::new` is level 0 (`command/types.rs:46-52` in the
  SDK mirror) and `Command::op(usage, level)` at `:54-60`. With a state, any
  non-op survival player wrote `Camo`+`CamoItem` without consuming an item —
  break or hammer it back, repeat: item duplication.
- **`patch_camo` had no kind check.** Pre-fix `src/lib.rs:1163-1177`: any
  block entity at the position got the camo patch merged in. The readout
  (`describe_camo`, pre-fix `:1074-1076`) already checked
  `entity.kind(host).id(host) == FRAMED_CUBE`; the write path checked nothing.
- **Choice: split read/write, and re-check in the handler.** The SDK merges
  usages of one command into one tree, each keeping its own level
  (`command/types.rs:20-24`: "a public `foo bar` lets everyone traverse
  `foo`, but does not make an operator-only `foo` executable"), so the
  readout stays open to every player while the write needs level 2 — the
  `refinedstorage` split-read/write precedent, plus its body re-check. The
  item routes (right click, off hand, blueprint) are untouched: they consume
  the item they store, so they are not the exploit.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `CAMO_READ_USAGE`, `CAMO_WRITE_USAGE`, `CAMO_WRITE_LEVEL = 2`; pure `may_write_camo_by_command(permission_level)` and `is_frame_block_entity(kind)`. 3 tests. |
| `src/lib.rs` | `register_commands` pushes `Command::new(CAMO_READ_USAGE)` and `Command::op(CAMO_WRITE_USAGE, CAMO_WRITE_LEVEL)`; `run_mod_command` re-checks `event.source.permission().level()` for the write form and answers "only an operator may write a camo (permission level 2)" below it; `patch_camo` returns false unless the block entity's kind is this port's frame type (`is_frame_block_entity`), and `describe_camo`/`explosion_camo_stack` now share that one helper. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.11; description states the write form is operators-only and the readout open to everyone. |
| `tools/e2e.sh` | phase 23 (LAN-guest gate + chest patch refusal), `SELFTEST_CAMOAUTHZ`. |

### TDD red → green

Red first (`camoauthz/red.log`): the three tests against the missing API —
11 errors (`may_write_camo_by_command`/`is_frame_block_entity`/constants not
found), `UNIT_EXIT:101`. Green: **75 passed** (72 carried + 3),
`cargo fmt --check` clean, clippy `-D warnings` exit 0 (`unit-lint.log`,
`lint.log`).

### In game (phase 23, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Game legs ran through `ports/tools/launcher-game.sh run framedblocks` with
`BUILD_LOCAL` unset (`--offscreen` in the harness launch; first leg
`--rebuild`). Scoped compile/package steps used `BUILD_LOCAL=1` because the
SDK lives in-tree beside the port. The low-permission caller is a LAN guest
at level 0 (`ctl lan open 0`, guest commands off): `/deop` cannot make one
on an integrated server (the owner keeps level 4 whatever it says — measured
in other ports), so no deop probe is used; the owner's permission is measured
in the same run by every chat write above (phases 7, 9–18, 21) succeeding.
Main leg `e2e-launcher-camoauthz.log` (copy in `camoauthz/e2e-main.log`):
**PASS**, `EXIT:0`, phases 1–23 in one run. Verbatim phase-23 readbacks:

```
== 23. the camo write command is operator-only, and a patch refuses a foreign block entity ==
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  LAN port 33913 (guest commands off: a guest joins at level 0)
  guest connect: {"ok":true}
  the level-0 guest runs the readout: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  the level-0 guest runs the write -> Incorrect argument for command
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  patch on a chest: framedblocks camo 98 200 98 = no framed block there
  chest data: 98, 200, 98 has the following block data: {components: {}, x: 98, y: 200, Items: [], z: 98, id: "minecraft:chest"}
```

The guest readout is the differential: the same level-0 guest reads the camo,
so its write refusal proves the gate and not a dead guest. The refused write
targeted a distinct emerald camo and the owner's readout afterwards still
reads gold — unchanged. The chest leg: the owner's write onto a chest answers
"no framed block there" (pre-fix code patched any block entity and then
described it as "another block entity"), and the chest's saved data holds no
`Camo` tag. Counterfactual: `SELFTEST_CAMOAUTHZ=1`
(`e2e-selftest-camoauthz.log`) asserts the guest write stored an emerald camo
→ **FAIL**, `EXIT:1` at that assertion.

Vision: the phase 1/3/7 screenshots from the first 0.2.11 main attempt (same
binary; that attempt flaked later at phase 19, below) were opened with `read`
and kept in `camoauthz/screens/`: `before.png` shows the brown frame lattice
(parsed 72,938 brown, 0 gold in the final run), `after.png` a solid gold cube
(parsed 67,061 gold in the final run), `state-snowy.png` the snow-topped grass
block (20,871 snow px vs 153 plain in the final run). Vision and parsed counts
agree on all three; no discrepancy. The final PASS run's scratch was not kept,
so its screenshots are the in-log pixel counts above, not re-opened images.

Flake record (no production change between attempts; same 0.2.11 binary):
five main attempts failed before the PASS — empty break drops at unrelated
phases (19 placed-item break, double slab, chest-camo break; the empty-drop
flake already recorded in the 0.2.9 slice), one guest launch dying on
`No space left on device` when `/tmp` was 100% full of other agents' kept
scratches (guest log in that scratch: "resource packs not applied: No space
left on device"), and their logs are kept as `e2e-main-flake*.log` /
`e2e-main-retry*.log`. The PASS attempt is attempt 3 of the final series;
the SELFTEST leg passed its intended failure on attempt 1.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **75 passed**, 0 failed (`camoauthz/unit-lint.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`lint.log`) |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **99,349 B**, sha256 `20445b7634e1aac30a867746fc2431fc5177d5b703f832ba5fb3ef58979bef00` both times, `BUILD2_IDENTICAL` (`package.log`, `package2.log`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT` clean / `FITS_EXIT` clean (`11cd443 made for`, `check-fits.log`) |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 |
| in game, main (`e2e-launcher-camoauthz.log`) | **PASS**, `EXIT:0` (phases 1–23) |
| in game, `SELFTEST_CAMOAUTHZ=1` (`e2e-selftest-camoauthz.log`) | **FAIL**, `EXIT:1` |

Game legs ran through `ports/tools/launcher-game.sh run framedblocks` with
`BUILD_LOCAL` unset (first leg `--rebuild` for the 0.2.11 code; the export
was reused unchanged after). Package sha256 **changed**: publishable **yes**
— the orchestrator appends 0.2.11 to PR #1946; this slice does not publish.

Respawn adoption check (2026-12-12, prior agent died after the code and game
legs landed): no framedblocks lease or waiter was running (adopt, never
duplicate), so the completed 0.2.11 tree was adopted unchanged except this
paragraph and the missing slice report. Fresh scoped re-verification with
`BUILD_LOCAL=1` (SDK in-tree beside the port; game legs above used
`BUILD_LOCAL` unset via `launcher-game.sh`): `cargo test` **75 passed**,
`cargo fmt --check` and clippy `-D warnings` clean (`LADDER_EXIT:0`,
`camoauthz/redo-unit-lint.log`); `cargo horizon-mod build` twice,
**99,349 B**, sha256 `20445b7634e1aac30a867746fc2431fc5177d5b703f832ba5fb3ef58979bef00`,
`BUILD2_IDENTICAL` (`redo-package.log`); check/fits exit 0 and
`verify-sdk-package.py` 1/1 (`redo-check-fits.log`, `redo-verify.log`). The
in-game legs above were adopted, not re-run. Screenshots in
`camoauthz/screens/` were re-opened on respawn: `before.png` is the brown
frame lattice, `after.png` a solid gold cube, `state-snowy.png` the
snow-topped grass block — vision agrees with the parsed counts.

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| camo write by a non-operator (level-0 LAN guest) refused | `tested` | phase 23: guest write → "Incorrect argument for command" parsed; no emerald readout; owner's stored gold unchanged; `SELFTEST_CAMOAUTHZ` fails |
| camo readout open to a level-0 guest | `tested` | phase 23: guest readout parses `= minecraft:gold_block (item minecraft:gold_block)` (the differential) |
| camo write by the owner (integrated player, level ≥2) | `tested` | phase 23 owner write parsed gold before the guest leg; phases 7/9–18/21 chat writes in the same run |
| camo patch onto a foreign block entity (chest) | `tested` | phase 23: "no framed block there" parsed reply; `data get block` shows the chest compound with no `Camo` tag |
| handler re-check below the dispatcher (console/function source at level <2) | `unit-tested only` | `may_write_camo_by_command` tests (levels 0/1 refused, 2/4 allowed); the dispatcher refuses the guest before the handler is reached in game |
| item-route camo writes (right click / off hand / blueprint) by non-operators | unchanged, green | phases 3/19/21 in the same run (survival consumption asserted there, as before) |
| everything from the 0.2.10 tables | unchanged | phases 1–22 green in the same run |

### Changelog for the resubmission

> Version 0.2.11 (supersedes 0.2.10). Review fix (PR #1946 item 5): the
> `/framedblocks camo` write form is now operator-only. The readout stays
> open to every player, but storing a camo state through the command needs
> permission level 2 (declared on the usage and re-checked in the handler),
> so a survival player can no longer write a camo for free and break or
> hammer it back into an item. A camo patch also now refuses any block
> entity that is not a frame's, instead of merging camo tags into foreign
> saved data. Right-click, off-hand and blueprint camo application are
> unchanged (they consume the item). `src/runtime.rs` gains the command
> level and kind rules (3 tests, 75 total); the package is 99,349 B, sha256
> `20445b76…ef00`.

## Slice 0.2.12 — the camo applicator loads camos inside itself and stamps them on frames (2026-12-13)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.12**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/applicator/` (`gate.log`, `red.log`, `unit3.log`,
`lint.log`, `lint2.log`, `package3.log`, `verify3.log`, `e2e-main.log`, `e2e-selftest.log`,
`screens/`); report `var/migration/slice-framedblocks-applicator2.md`. Nothing is
published by this slice — the orchestrator appends 0.2.12 to the retained PR (#1946).

### Gate first — verdicts with citations (`applicator/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f` (the pack jar
10.6.3 has no applicator entry at all — it is a 26.1 addition):

- **The item is a container tool, not a click loader.** `CamoApplicatorItem.java:23-27`
  (content + config components, default empty/`AUTO_INCREMENT` slot 0 at
  `CamoApplicatorConfig.java:57`); loading is the sneak-opened GUI only
  (`CamoApplicatorItem.java:31-58`, slots accepting camo-factory stacks at
  `CamoApplicatorMenu.java:284-286`). There is no load click on a block.
- **Apply is a plain click on an empty-camo frame only**
  (`FramedBlockEntity.java:116-122` — SUCCESS/FAIL both consume the click so no UI
  opens); on a camo'd frame the applicator is never consulted (`:128-135`).
- **Consumption is exact:** survival extracts exactly 1 from the inside stack
  (`AbstractBlockCamoContainerFactory.java:28-34`; creative extracts nothing), the
  selection then auto-increments when the slot empties
  (`CamoApplicatorUtils.java:28-62`, `CamoApplicatorContent.java:59-68`).
- **Clear is a GUI take-back** (`CamoApplicatorMenu.java:278-281`); frame camo
  removal stays the hammer's. Off-hand placement applies immediately (`:166-170`).
- **Pin surfaces:** apply rides the proven `use_item_on` + hand write-back (0.2.10);
  the load menu rides the pin's native chest menus, whose clicks move nothing and
  reach `menu_clicked` routed by `MenuSlotBacking` (SDK `hooks/notes.rs` "Server
  menus"; proven at this pin by refinedstorage's wireless grid). Blocked parts:
  `blocked(custom applicator screen/payloads)` (mode/modifier buttons, slot-select
  key — no item-GUI screen declared at this pin) and
  `blocked(FrameModifier state)` (glowstone/phantom paste/reinforcement/glow paste
  have no frame state in this port). Full per-part verdicts in `gate.log`.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_APPLICATOR`, carrier keys (`{framedblocks:{applicator:{selected,slot0..15:{item,count}}}}` in `minecraft:custom_data`); `ApplicatorContent` (16 slots + selected) with `applicator_deposit` (merge-then-spill), `applicator_withdraw`, `ApplicatorGesture`/`applicator_click` (empty+loaded Apply, empty+blank Fail, camo'd Pass), `applicator_apply` (survival shrink-by-1 + AUTO_INCREMENT advance, creative no-consume). 8 tests. |
| `src/lib.rs` | Applicator branch in `Frame::use_item_on` (stamp via `applicator_stamp`: frame write, then carrier write-back through the hand, clearing the frame again if the write-back is refused); off-hand applicator applies on placement in `FrameItem`; `ApplicatorItem` sneak-use queues the load menu (next tick) and stands down once after an application in the same click; `menu_clicked`/`menu_closed` router (deposit a clicked player stack whole into the applicator — plain camo-eligible block items only — withdraw a clicked menu slot only as far as the inventory takes, rollback on a refused carrier write); tick open/refresh of the 2-row menu. 1 glue test (patch decode). |
| content | `camo_applicator` item (stick template, stack 1), plain item model + jar-clone model/texture bytes, the upstream recipe with concrete ingredients (IHI/IRI/ICI: iron ingots, framed hammer, redstone block, chest), en/pt lang, creative tab. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.12; description names the applicator. |
| `tools/e2e.sh` | phase 24 (recipe, blank differential, menu load, stamp + exact 3→2 accounting, withdraw), `SELFTEST_APPLICATOR`. |

### Deviations (recorded, not silent)

1. **The load menu is a native chest menu with whole-slot clicks, not upstream's
   applicator screen.** One click on a player stack deposits it whole; one click on
   a menu slot withdraws it. There are no mode/modifier buttons and no slot-select
   key (`blocked(custom applicator screen/payloads)`): the selection changes only
   by the default AUTO_INCREMENT advance, and deposits fill from slot 0, which is
   upstream's default path. Sneak-use opens the menu from the main hand only.
2. **No modifier stacks or modifier application** (`blocked(FrameModifier state)`):
   glowstone, phantom paste, reinforcement and glow paste have no frame state in
   this port (deviation 1), so the applicator neither ingests nor applies them.
3. **No selected-slot icon or tooltip** (upstream's special-model sprite): the item
   wears its plain model; the carried slots are read from the parsed components.
4. **Carrier stores item id + count only**, like the frame's own camo store: a
   deposited stack with components or damage is refused rather than stored lossily.
   Only the block factory is carried (default state, as a block item gives);
   fluid/resource camos have no factory in this port.

### TDD red → green

Red first (`applicator/red.log`): 8 new runtime tests against the missing API —
36 errors, `UNIT_EXIT:101`. Green: **84 passed** (75 carried + 8 runtime + 1 glue),
`cargo fmt --check` clean, clippy `-D warnings` exit 0 (`lint.log`, `lint2.log`).

### In game (phase 24, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-applicator.log` (copy in `applicator/e2e-main.log`):
**PASS**, `EXIT:0`, phases 1–24 in one run. Verbatim phase-24 readbacks:

```
== 24. the camo applicator loads minecraft:gold_block blocks, stamps an empty frame, and takes them back ==
  applicator grid result: framedblocks:camo_applicator 1
  read: framedblocks camo 100 200 100 = none
  read: framedblocks camo 100 200 100 = none
  screen after the sneak-use: {"screen":"container","title":[...,"text":"Camo Applicator"}],"filled":[{"slot":0,"item":"minecraft:gold_block","count":3},{"slot":8,"item":"framedblocks:camo_applicator","count":1}]}
  menu after the deposit click: {"screen":"container","filled":[{"slot":8,"item":"framedblocks:camo_applicator","count":1},{"slot":300,"item":"minecraft:gold_block","count":3}]}
  held applicator components: {"minecraft:custom_data":{framedblocks:{applicator:{selected:0,slot0:{count:3,item:"minecraft:gold_block"}}}}}
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  held applicator components: {"minecraft:custom_data":{framedblocks:{applicator:{selected:0,slot0:{count:2,item:"minecraft:gold_block"}}}}}
  gold pixels in applicator-applied.png: 67495
  held applicator components after the withdraw:
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
```

The blank differential reads `= none` twice (before loading, on the empty cube);
the deposit empties the player's gold (parsed count 0 asserted in the phase) and
shows `count:3` inside the held applicator; the stamp reads gold back from the
block entity and takes exactly one inside (`count:2` parsed, applicator itself
kept, player gold still 0); the withdraw returns exactly 2 to the player (parsed)
and leaves the held components empty, frame camo untouched. Counterfactual:
`SELFTEST_APPLICATOR=1` (`e2e-selftest.log`) asserts the stamped cube kept no camo
→ **FAIL**, `EXIT:1`.

Vision (kept shots in `applicator/screens/`, opened with `read`): `applicator-applied.png`
shows the previously empty framed cube as a solid gold block with the readout
`= minecraft:gold_block (item minecraft:gold_block)` in chat — vision and parsed
readout/pixel count (67,495 gold) agree. `before.png` shows the brown frame lattice
(parsed 72,938 brown, 0 gold at phase 1). No vision/parsed disagreement.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **84 passed**, 0 failed (`applicator/unit3.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0 (`lint.log` first round: fmt diffs only, fixed by `cargo fmt`; `lint2.log` clean) |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **112,059 B**, sha256 `96270780e9dce7d5cea8a536fc56768a82e3abeefe25872bbe44948de1f93ff8` both times, `BUILD2_IDENTICAL` (`package3.log`; the first build packed a lockfile the scoped test had generated — removed, rebuilt) |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` (`package3.log`) |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 (`verify3.log`) |
| in game, main (`e2e-launcher-applicator.log`) | **PASS**, `EXIT:0` (phases 1–24) |
| in game, `SELFTEST_APPLICATOR=1` (`e2e-selftest-applicator.log`) | **FAIL**, `EXIT:1` |

Game legs ran through `ports/tools/launcher-game.sh run framedblocks` with
`BUILD_LOCAL` unset (first leg `--rebuild` for the 0.2.12 code; the selftest leg
reused the export). Scoped compile/package steps used `BUILD_LOCAL=1`. Package
sha256 changed: publishable **yes** — the orchestrator appends 0.2.12 to the
retained PR; this slice does not publish.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| applicator recipe (iron ×6, hammer, redstone block, chest) | `tested` | phase 24 grid result parsed; all four ingredient counts asserted consumed |
| blank applicator on an empty frame | `tested` | phase 24: readout `= none` after the click (differential) |
| load via sneak-opened menu (deposit) | `tested` | phase 24: menu slot shows gold ×3; held components parse `slot0 count:3`; player gold parsed 0 |
| apply loaded applicator to an empty `framed_cube` | `tested` | phase 24: readout `= minecraft:gold_block (item minecraft:gold_block)`; 67,495 gold px; screenshot opened with `read` agrees |
| survival consumption exact (inside 3 → 2, applicator kept, player unchanged) | `tested` | phase 24: held components `count:3` → `count:2` parsed; applicator count 1; player gold 0 |
| withdraw via menu click (exact remainder back) | `tested` | phase 24: player gold parsed 2; held components empty; frame readout still gold |
| creative apply consumes nothing | `unit-tested only` | `applicator_apply` creative test (upstream factory rule); the in-game leg runs survival accounting |
| deposit merge/spill/caps, AUTO_INCREMENT advance | `unit-tested only` | runtime tests (merge to max, spill, full refusal; advance on empty with wrap) |
| off-hand applicator applies on placement | `ported, not asserted in game` | glue mirrors the proved off-hand block-item route (phase 3 family); no dedicated leg this slice |
| mode switching / slot select / modifier buttons | `blocked(custom applicator screen/payloads)` | gate P5: no item-GUI screen surface declared at this pin |
| modifier ingest/apply (glowstone etc.) | `blocked(FrameModifier state)` | gate P6: no frame flag state in this port |
| selected-slot item icon / tooltip | `not ported` | gate P7: plain model carried instead (deviation 3) |
| everything from the 0.2.11 tables | unchanged | phases 1–23 green in the same run |

### Changelog for the resubmission

> Version 0.2.12 (supersedes 0.2.11). The camo applicator: sneak-use to open its
> slots, click a stack to load it inside, click a frame to stamp the selected
> camo on it — in survival each application takes one item from inside the
> applicator, and the selection advances when a slot empties. Click a loaded
> slot in the menu to take its blocks back, or place a frame with a loaded
> applicator in your off hand to apply at once. The upstream recipe crafts it
> (iron, framed hammer, redstone block, chest). Modifier stacks, mode buttons
> and the selected-camo item icon are not ported (no custom screen or frame-flag
> state at this pin). `src/runtime.rs` gains the applicator content rules
> (8 tests, 84 total); the package is 112,059 B, sha256 `96270780…93ff8`.

## Next slice

The **framed slope** (deep tier), from deviation 1's remaining not-ported list
(*"Slopes … are not ported"*) — the next shape family after the cube/slab/stairs/
fence/gate set. Gate first on upstream slope semantics with file:line verdicts
(the slope block's shape/box derivation, its facing property, and how its camo
is cut — the `frame_boxes` cut the shaped frames already prove) and on the pin
surfaces (content template for the slope block, block-entity registration on the
shared frame type). Why it fits the tier: the same block-entity camo carrier and
renderer cut as phases 9/12–14, with the slope's own boxes as the only new
geometry. The in-game assertion that would prove it: place the framed slope,
apply a gold camo, read the gold camo back with `/framedblocks camo`, and assert
in a screenshot (opened with `read`) that the gold region is the slope's wedge —
the upper region gold and the lower-front region frame/sky, against the plain
cube control from the same aim — plus a `SELFTEST_SLOPE` inverted leg →
`FAIL`/`EXIT:1`. TDD red first (pure slope-box rule), patch bump, its own
counterfactual.

## Slice 0.2.13 — the framed slope wears its camo cut to a stepped wedge (2026-12-13)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.13**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/slope/` (`gate.log`, `red.log`, `unit.log`,
`lint.log`, `package.log`, `verify.log`, `e2e-main.log`, `e2e-selftest.log`,
`e2e-main-flake17.log`, `e2e-main-flake25.log`, `e2e-main-flake25b.log`,
`e2e-selftest-flake17.log`, `screens/` with `pixel-counts.log`); report
`var/migration/slice-framedblocks-slope.md`. Nothing is published by this slice —
the orchestrator appends 0.2.13 to the retained PR (#1946).

### Gate first — verdicts with citations (`slope/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f` (pack jar
10.6.3 cross-checked for recipe/loot/lang):

- **Identity/properties:** `FramedSlopeBlock.java:44-53` (FramedBlock +
  SlopeToggleBlock; `FACING_HOR` + `SLOPE_TYPE`), `ALT_SLOPE` added for
  SlopeToggleBlocks (`BlockUtils.java:68-70`, default false `:93-95`).
  `SlopeType.java:12-15` orders BOTTOM, HORIZONTAL, TOP.
- **Placement:** `FramedSlopeBlock.java:56-61` +
  `ExtPlacementStateBuilder.java:41-71` — facing = player horizontal
  direction; clicked DOWN face → TOP, UP face → BOTTOM, side face →
  HORIZONTAL (near-top/bottom side clicks reclassify).
- **Shape:** `SlopeShapes.java:21-26` BOTTOM(north) bands
  `[0,0,0-16,4,16] [0,4,0-16,8,12] [0,8,0-16,12,8] [0,12,0-16,16,4]`;
  `:69-75` TOP = rotateAroundZ(DOWN→UP), HORIZONTAL =
  rotateAroundZ(DOWN→WEST); `:35-44` Y-rotations with base NORTH;
  `:56-64` the shape keys on (dir, type) only — `alt_slope` does not change it.
- **HORIZONTAL sign** (the octahedral tables in `ShapeUtils.java:216-224` are
  opaque): `SlopeFullFacePredicate.java:17-20` gives HORIZONTAL full faces
  `facing` + `facing.getCounterClockWise()`; for north that is north+west
  full, which only the x-band rotation `[4i,0,0-4i+4,16,16-4i]` satisfies.
- **Camo cut:** `FramedSlopeGeometry.java:31-60` rotates the camo's opposite
  quad 45 degrees into the diagonal and cuts the side quads — a smooth
  diagonal upstream; the voxel shape above is the same wedge stepped.
- **Wrench:** `FramedSlopeBlock.java:104-110,127-129` PRIMARY Y-rotates
  facing and notifies (carrier-rotates the camo); SECONDARY cycles slope_type.
- **Recipe/loot/lang (jar):** `F /FF` → 3 slopes; drops itself; "Framed Slope".

Pin verdicts per part (full text in `gate.log`): content-declared properties
exist (`state_properties` in the declaration parser, `mod_content.rs:1496-1569`
at the pin checkout; elevatorid precedent) so the slope declares
`facing`/`slope_type`/`alt_slope` on the stone template; shapes select by the
ordered `(facing,slope_type)` tuple (`content.rs:255`, values joined at
`mod_content.rs:641-674`); the BE carrier and camo cut are the proven
`block_entity_type` + `draw_camo_cut` surfaces. Recorded not ported: the
smooth diagonal (stepped deviation below), the `alt_slope` draw effect
(inert — shape-independent upstream), SECONDARY wrench slope_type cycle,
rail-slope conversion (`FramedSlopeBlock.java:65-102`), waterlogging.
`blocked(SpecialModelPart cut to frame shape)` stands for the item preview
(deviation 7; the slope item draws its stepped frame model).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_SLOPE` joins `FRAMES` (8); `slope(facing, slope_type)` in `frame_boxes` — the SlopeShapes bands for bottom (north-high), top (Y-flip) and horizontal (X-bands), turned by facing; unknown type reads as bottom (the placed default). `frame_wrench` gains the slope facing-turn + carrier (PRIMARY). 5 tests. |
| `src/lib.rs` | `framed_slope` added to the one frame block-entity type's block list (its `FrameItem` arrives via the FRAMES loop). Docs to eight frames. |
| content | `framed_slope` block fact (stone template, declared `facing`/`slope_type`/`alt_slope`, default north/bottom/false, `occludes: false`, 12 shape tuples = the bands above in block units), empty-model blockstate, stepped-bands item model + special item definition, loot, the jar recipe (F/FF → 3), mineable/axe tag, creative tab, en/pt lang ("Framed Slope" / "Rampa Emoldurada"). |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.13; description names the slope wedge. |

### Deviations (recorded, not silent)

1. **Stepped wedge, not the smooth diagonal.** The camo (and the frame
   texture) are drawn on the four SlopeShapes bands — upstream's own voxel
   shape — where upstream rotates the camo quad into a true 45-degree slope
   face (`FramedSlopeGeometry`). `draw.quad` takes arbitrary corners at this
   pin, so the diagonal is expressible; the stepped cut is the shipped
   pattern of every shaped frame here and matches the collision shape
   exactly. Upstream's `alt_slope` (which face feeds the diagonal) likewise
   has no draw effect here: the property is declared for state fidelity and
   the shape does not depend on it upstream either.
2. **Placement type by template default.** A player-placed slope takes the
   declared default (north-facing is re-aimed by the template's facing
   placement; `slope_type=bottom`). Upstream's click-face rule (UP face →
   bottom, DOWN → top, side → horizontal) is not reproduced — there is no
   placement hook reading the clicked face for this block in the port;
   TOP/HORIZONTAL states are settable by command/structure and draw through
   the same boxes (unit-tested; only bottom is proved in game this slice).
3. **No rail-slope conversion, no waterlogging** (gate P7/P8): using a rail
   item on a slope does not convert it, and the stone template carries no
   `waterlogged` property.
4. **Wrench SECONDARY (slope_type cycle) not ported**, as for every shape
   since 0.2.9; PRIMARY facing turn + carrier is ported and unit-tested.

### TDD red → green

Red first (`slope/red.log`): 5 new tests against the missing API — 7 errors
(`FRAMED_SLOPE` not found), `UNIT_EXIT:101`. Green: **89 passed** (84 carried
+ 5), `cargo fmt --check` clean, clippy `-D warnings` exit 0 (`lint.log`).

### In game (phase 25, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-slope.log` (copy in `slope/e2e-main.log`):
**PASS**, `EXIT:0`, phases 1–25 in one run (applicator phase 24 and camoauthz
phase 23 green in the same run). Verbatim phase-25 readbacks:

```
== 25. the framed slope wears its gold camo cut to the wedge ==
  slope grid result: framedblocks:framed_slope 3
  slope state: framedblocks:framed_slope[alt_slope=false,facing=south,slope_type=bottom]
  read: framedblocks camo 100 200 100 = none
  interact: {... "inventory_change":{"minecraft:gold_block":-1} ...}
  applied: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  minecraft:gold_block before the slope click: 2, after: 1
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  slope east profile: high-upper=2260 low-upper=654 wide=24634 in slope-slope.png
  cube east profile: high-upper=1157 low-upper=967 wide=21886 in slope-cube.png
  break: {... "drops":{"framedblocks:framed_slope":1,"minecraft:gold_block":1} ...}
```

The slope is placed by its exact state, its block entity reads `none`, a
survival right click consumes exactly one gold (2 → 1 parsed) and the
readout parses `minecraft:gold_block (item minecraft:gold_block)`. From the
verified east viewpoint (player block_pos `[102,200,100]`, facing west so
the high south side is image-left), the high-side upper box reads 2,260
gold and the low-side upper box 654 (29% — asserted at most 35%); the plain
gold cube from the same viewpoint reads 1,157 / 967 (84% — asserted at
least 50%), so the differential is the wedge, not the viewpoint. The break
drops `framed_slope` 1 + gold 1. Counterfactual: `SELFTEST_SLOPE=1`
(`e2e-selftest-slope.log`) asserts the low side reached half the high side
→ **FAIL**, `EXIT:1` (low 1,073 vs high 2,260 on that run's aim).

Vision (kept shots in `slope/screens/`, opened with `read`; independent
recount in `screens/pixel-counts.log` reproduces 2260/654 and 1157/967
exactly): `slope-slope.png` shows the stepped gold wedge — tall wall at
left, three steps descending right, readout naming the gold camo in chat.
`slope-cube.png` shows the full gold cube. Vision and parsed counts agree
on both; no discrepancy.

Harness defects found and fixed (no production change beyond the slope):
(1) phase 17's ground recount re-read `ctl entities` after the player fell
from its floorless vantage and counted 0/0 under drops the same log printed
as frame 1 + gold 1 (both mobbreak and levelbreak legs now count from the
single printed read); (2) the first phase-25 region boxes straddled the
bright step tops (high=4597 low=5475 on a correctly drawn wedge) and were
re-derived from the screenshot bbox to the tall wall / empty-air boxes
above; (3) a wide-total assertion was dropped after measuring slope wide
25,228 > cube 21,886 — step tops outdraw the cube's faces in the wide crop,
so the region boxes carry the proof. Flakes recorded: one main run died at
phase 17 on that recount race (kept as `e2e-main-flake17.log`), the first
selftest attempt at the wither's break timing (`e2e-selftest-flake17.log`);
both re-ran green/FAIL-as-intended unchanged. Two native-build lock
collisions with other agents' launcher builds preceded the legs (no log
kept; the retry notes are in the slice report).

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (BUILD_LOCAL=1, scoped: SDK in-tree beside the port) | **89 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0, 0 warnings (`lint.log`) |
| `cargo horizon-mod build` ×2 (BUILD_LOCAL=1, scoped) | **116,034 B**, sha256 `c72367d7bf60a99134499625556382f59a6f2be6846a4b005d203b35cbfcd224` both times, `BUILD2_IDENTICAL` (`package.log`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` (`package.log`) |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 (`verify.log`) |
| in game, main (`e2e-launcher-slope.log`) | **PASS**, `EXIT:0` (phases 1–25) |
| in game, `SELFTEST_SLOPE=1` (`e2e-selftest-slope.log`) | **FAIL**, `EXIT:1` |
| `check-slice.py framedblocks --strict` / `check-e2e-logs.py framedblocks{,-e2e} --strict` | exit 0 / exit 0 (43 + 37 logs) |

Game legs ran through `ports/tools/launcher-game.sh run framedblocks` with
`BUILD_LOCAL` unset (first leg `--rebuild` for the 0.2.13 code; the
selftest leg reused the export). Scoped compile/package steps used
`BUILD_LOCAL=1`. Package sha256 changed: publishable **yes** — the
orchestrator appends 0.2.13 to the retained PR; this slice does not publish.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| slope recipe (3 framed cubes → 3 slopes) | `tested` | phase 25: grid result parsed; framed-cube count asserted consumed back to baseline |
| slope block entity + exact state (south/bottom) | `tested` | phase 25: `ctl block` state parsed exact; readout `none` before camo |
| apply gold by right click (survival, exactly 1 consumed) | `tested` | phase 25: interact `inventory_change gold_block:-1`; count 2 → 1 parsed; readout `= minecraft:gold_block (item minecraft:gold_block)` |
| camo drawn cut to the wedge (east profile) | `tested` | phase 25: high-upper 2260 vs low-upper 654 (29%, asserted ≤35%); cube control 1157/967 (84%, asserted ≥50%); screenshots read, recount exact; `SELFTEST_SLOPE` fails |
| break drops slope + camo | `tested` | phase 25: `drops:{framed_slope:1, gold_block:1}` parsed |
| slope boxes for all facings/types (east/south turns, top flip, horizontal full faces) | `unit-tested only` | runtime tests (bottom-north exact bands, south/east top bands, top flip, horizontal boxes); only south/bottom drawn in game |
| wrench PRIMARY turn + carrier on a slope | `unit-tested only` | `frame_wrench` slope test; no in-game wrench leg this slice |
| placement click-face slope_type rule (UP→bottom, DOWN→top, side→horizontal) | `not ported` (deviation 2) | gate U3; template default bottom only |
| smooth 45° diagonal camo face / alt_slope draw effect | `not ported` (deviation 1) | stepped bands drawn instead; alt_slope declared, inert |
| rail-slope conversion | `not ported` | gate U9/P7 |
| waterlogging | `not ported` | gate P8; deviation 1 remainder |
| slope item camo preview (cut to wedge) | `blocked(SpecialModelPart cut to frame shape)` | deviation 7; item draws its stepped frame model |
| everything from the 0.2.12 tables | unchanged | phases 1–24 green in the same run (applicator 24, camoauthz 23 incl.) |

### Changelog for the resubmission

> Version 0.2.13 (supersedes 0.2.12). The framed slope ships: a wedge frame
> (bottom, top and horizontal types, turning with its facing) whose camo is
> drawn cut to the wedge's stepped bands — upstream's own voxel shape —
> instead of a smooth diagonal, with the same block entity, hammer removal,
> off-hand application and break returns as the other frames, crafted from
> three framed cubes. Its `facing`/`slope_type`/`alt_slope` state is
> declared in content; placement always gives the bottom type, and the
> wrench turns its facing (secondary mode not ported). `src/runtime.rs`
> gains the slope bands (5 tests, 89 total); the package is 116,034 B,
> sha256 `c72367d7…224`.

## Next slice

The **framed slope panel** (deep tier), from deviation 1's remaining
not-ported list (*"Panels … are not ported"*) — the slope family's next
shape. Gate first on upstream panel semantics with file:line verdicts
(`FramedSlopePanelBlock` + its shape generator: which half of the slope each
band keeps, its facing/type properties, and how its camo is cut) and on the
pin surfaces (the same declared-properties + tuple-shapes content route and
shared frame block entity this slice proved). Why it fits the tier: same
carrier and box-cut renderer as the slope, with the panel's halved bands as
the only new geometry. The in-game assertion that would prove it: place the
panel, apply a gold camo, read the gold camo back parsed exact, and assert
in a `read`-opened screenshot (east profile, same viewpoint as phase 25)
that gold fills only the panel's half-width wedge against the full slope
control, plus a `SELFTEST_PANEL` inverted leg → `FAIL`/`EXIT:1`. TDD red
first (pure panel-box rule), patch bump, its own counterfactual.

## Slice 0.2.14 — the framed slope panel wears its camo cut to half a slope (2026-12-13)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.14**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/slopepanel/` (`gate.log`, `red.log`, `unit.log`,
`lint.log`, `package.log`, `e2e-main.log`, `e2e-selftest.log`,
`screens/` with `pixel-counts.log`); report
`var/migration/slice-framedblocks-slopepanel.md`. Nothing is published by this slice —
the orchestrator appends 0.2.14 to the retained PR (#1946).

### Gate first — verdicts with citations (`slopepanel/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f` (pack jar
10.6.3 cross-checked for recipe/loot/lang):

- **Identity/properties:** `FramedSlopePanelBlock.java:25-35` (FramedBlock +
  SlopeToggleBlock; `FACING_HOR` + `ROTATION` + `FRONT`, default front=false
  `:28`), `ALT_SLOPE` added for SlopeToggleBlocks (`BlockUtils.java:68-70`,
  default false `:93-95`). `HorizontalRotation.java:19-22` orders UP, DOWN,
  RIGHT, LEFT; serialized names lowercase (`:118-120`).
- **Placement:** `FramedSlopePanelBlock.java:42-49` +
  `ExtPlacementStateBuilder.java:145-173,199-210` — facing = player horizontal
  direction, rotation from the clicked face/cross position, front from the
  click fraction along facing. Not reproduced here (the slope slice's
  template-default deviation stands; setblock-exact states draw identically).
- **Shape (the panel-box rule):** `SlopePanelShapes.java:22-25` base UP_BACK =
  `[0,0,0-16,16,4]` + `[0,0,0-16,8,8]`; `:70,74,78,82` FRONT = the same shape
  moved `(0,0,.5)` blocks (+8px z, before the facing turn); `:66-83` DOWN /
  RIGHT / LEFT = Z-rotations of UP (180deg, UP->EAST, UP->WEST); `:48-61`
  Y-rotations by facing with base NORTH, index = facing|rotation|front —
  `alt_slope` does not change the voxel shape. Occlusion shapes (`:26-31`)
  use fractional bands; the collision boxes are carried instead.
- **Camo cut:** `FramedSlopePanelGeometry.java:43-57,93-101` — a true slope
  face at atan(.5) upstream, cut to half depth; the voxel shape above is the
  same panel stepped, which is what this port draws (the slope pattern).
- **Wrench:** `FramedSlopePanelBlock.java:52-57,81-83` PRIMARY Y-rotates
  facing and notifies (carrier-rotates the camo); SECONDARY cycles the
  HorizontalRotation.
- **Recipe/loot/lang (jar):** `S/S/S` (3 framed slopes) → 6 panels; drops
  itself; "Framed Slope Panel" / "Painel de Rampa Emoldurado".

Pin verdicts per part (full text in `gate.log`): content-declared properties
exist (`state_properties`, pin `mod_content.rs:1496-1569`) so the panel
declares `facing`/`rotation`/`front`/`alt_slope` on the stone template
(64 states); shapes select by the ordered `(facing,rotation,front)` tuple
(`content.rs:242-255`), 32 tuples of the gate boxes; the BE carrier and camo
cut are the proven `block_entity_type` + `draw_camo_cut` surfaces. Recorded
not ported: the smooth diagonal (stepped deviation, as the slope), the
`alt_slope` draw effect (inert — shape-independent upstream), SECONDARY
wrench rotation cycle, the placement click rule, fractional occlusion
shapes, waterlogging, the panel↔slope-slab rotate_shape recipe.
`blocked(SpecialModelPart cut to frame shape)` stands for the item preview
(deviation 7; the panel item draws its stepped frame model).

Rotation derivation note: the Z-rotation octahedral tables
(`ShapeUtils.java:216-224`) are opaque, so DOWN/RIGHT/LEFT boxes are the
plain rotations the names state (180deg / UP->EAST / UP->WEST about Z)
applied to the disjoint decomposition — unit-tested, with only UP proved in
game this slice (the slope slice's precedent for its unproved types).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_SLOPE_PANEL` joins `FRAMES` (9); `slope_panel(facing, rotation, front)` in `frame_boxes` — upstream's two UP_BACK boxes returned disjoint (bottom band + top band), front = +8px z, turned by facing; `frame_wrench` gains the panel facing-turn + carrier (PRIMARY). 6 tests. |
| `src/lib.rs` | `framed_slope_panel` added to the one frame block-entity type's block list (its `FrameItem` arrives via the FRAMES loop). Docs to nine frames. |
| content | `framed_slope_panel` block fact (stone template, declared `facing`/`rotation`/`front`/`alt_slope`, default north/up/false/false, `occludes: false`, 32 shape tuples in block units), empty-model blockstate, disjoint-bands block model, item model + special item definition, loot, the jar recipe (3 slopes → 6 panels), mineable/axe tag, creative tab, en/pt lang. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.14; description names the slope panel as half the slope wedge. |
| `tools/e2e.sh` | phase 26 + `SELFTEST_PANEL`. |

### Deviations (recorded, not silent)

1. **Stepped panel, not the smooth diagonal.** The camo (and frame texture)
   are drawn on the two SlopePanelShapes boxes (returned disjoint) — upstream's
   own voxel shape — where upstream cuts a true atan(.5) slope face
   (`FramedSlopePanelGeometry`). Same deviation as the slope (0.2.13), for
   the same reason; `alt_slope` likewise has no draw effect here (declared,
   inert; shape-independent upstream too).
2. **Placement by template default.** A player-placed panel takes the declared
   default (facing re-aimed by the template; rotation=up, front=false).
   Upstream's click-face/cross rule (`withCrossOrSideRotation` + `withFront`)
   is not reproduced — the same recorded deviation as the slope's placement
   rule. Every (facing,rotation,front) state is settable by command/structure
   and draws through the same boxes (unit-tested; only south/up/back is proved
   in game this slice).
3. **No waterlogging** (gate P8): `withWater` is not declared, as for every
   shape in deviation 1.
4. **Wrench SECONDARY (rotation cycle) not ported**, as for every shape since
   0.2.9; PRIMARY facing turn + carrier is ported and unit-tested. The
   jar's panel↔framed_slope_slab rotate_shape recipe is likewise not ported
   (no slope-slab block ships).
5. **Collision boxes carry the visual shape; fractional occlusion shapes not
   ported** (gate U8/P2): `occludes: false` content shapes are the collision
   boxes, as for the slope.

### TDD red → green

Red first (`slopepanel/red.log`, forwarded `BUILD_LOCAL` unset): 6 new tests
against the missing API — 8 `FRAMED_SLOPE_PANEL` not-found errors,
`UNIT_EXIT:101`. Green: **95 passed** (89 carried + 6), `cargo fmt --check`
clean, clippy `-D warnings` exit 0 (`unit.log`, `lint.log`). The content
shape tuples were generated by a script implementing the same transforms and
cross-checked against the unit-pinned boxes for all six rotation/front anchors.

### In game (phase 26, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-slopepanel.log` (copy in `slopepanel/e2e-main.log`):
**PASS**, `EXIT:0`, phases 1–26 in one run (slope phase 25, applicator 24 and
camoauthz 23 green in the same run). Verbatim phase-26 readbacks:

```
== 26. the framed slope panel wears its gold camo cut to half a slope ==
  slope panel grid result: framedblocks:framed_slope_panel 6
  slope panel state: framedblocks:framed_slope_panel[alt_slope=false,facing=south,front=false,rotation=up]
  read: framedblocks camo 100 200 100 = none
  interact: {... "inventory_change":{"minecraft:gold_block":-1} ...}
  applied: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  minecraft:gold_block before the slope panel click: 3, after: 2
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  panel east profile: high-upper=2301 low-upper=0 low-lower=0 wide=17150 in panel-panel.png
  slope east profile: high-upper=2260 low-upper=654 low-lower=2989 wide=28248 in panel-slope.png
  break: {... "drops":{"framedblocks:framed_slope_panel":1,"minecraft:gold_block":1} ...}
```

The recipe crafts 6 panels (3 slopes consumed back to baseline asserted);
the exact-state panel's block entity reads `none`; a survival right click
consumes exactly one gold (parsed count drops by 1) and the readout parses
`minecraft:gold_block (item minecraft:gold_block)`. From phase 25's verified
east viewpoint (player `[102,200,100]`, facing west so the south side is
image-left): the panel reads high-upper 2,301 with **both** north regions at
0 — its camo fills only the south half — while the full-slope control from
the same viewpoint reads 2,260 / 654 (upper) and **2,989** in the lower-north
region (132% of its high-upper, asserted at least 50%), because the slope's
bottom band spans the whole depth. The break drops `framed_slope_panel` 1 +
gold 1. Counterfactual: `SELFTEST_PANEL=1` (`e2e-selftest-slopepanel.log`)
asserts the panel's lower-north region reached half its upper-south region
→ **FAIL**, `EXIT:1` (low-lower 0 vs high-upper 2,301).

Vision (kept shots in `slopepanel/screens/`, opened with `read`; independent
recount in `screens/pixel-counts.log` reproduces 2301/0/0 and 2260/654/2989
exactly): `panel-panel.png` shows the L-profile — a tall gold wall at left,
one tread stepping down to the right, then empty grey floor where the north
half would be, gold readout in chat. `panel-slope.png` shows the full
four-step gold staircase descending right. Vision and parsed counts agree on
both; no discrepancy.

Build-route record (2026-12-13 tightening): compile/test/lint and the first
package build ran **forwarded** (`BUILD_LOCAL` unset, remote runner); the
forwarded check/fits step failed logged at the exact step
(`target/horizon-mod/framedblocks.hmod: No such file or directory` — the
target artefact is not synced remote), after which check/fits and the second
(reproducibility) build ran scoped `BUILD_LOCAL=1` and produced byte-identical
bytes. Game legs ran `BUILD_LOCAL` unset via `launcher-game.sh` (main leg
`--rebuild`; selftest reused the export). The scoped build waited ~20 min as
an adopted waiter behind other ports' legs (no framedblocks lease existed to
duplicate; status checked first).

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (forwarded, BUILD_LOCAL unset) | **95 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` | exit 0 (`lint.log`; first fmt round showed diffs in the new code only, applied) |
| `cargo horizon-mod build` ×2 (forwarded, then scoped BUILD_LOCAL=1 after the logged forwarded check failure) | **120,438 B**, sha256 `72f7c5cc68d83dbab60c5fff14d9de79b10f646fa0fc4564cbae3ea683f44206` both times, byte-identical (`package.log`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (scoped, HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` (`package.log`) |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 |
| in game, main (`e2e-launcher-slopepanel.log`) | **PASS**, `EXIT:0` (phases 1–26) |
| in game, `SELFTEST_PANEL=1` (`e2e-selftest-slopepanel.log`) | **FAIL**, `EXIT:1` |
| `check-slice.py framedblocks --strict` / `check-e2e-logs.py framedblocks{,-e2e} --strict` | exit 0 / exit 0 (45 + 39 logs) |

Package sha256 changed: publishable **yes** — the orchestrator appends 0.2.14
to the retained PR (#1946); this slice does not publish.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| panel recipe (3 framed slopes → 6 panels) | `tested` | phase 26: grid result parsed; slope count asserted consumed back to baseline |
| panel block entity + exact state (south/up/back) | `tested` | phase 26: `ctl block` state parsed exact; readout `none` before camo |
| apply gold by right click (survival, exactly 1 consumed) | `tested` | phase 26: interact `inventory_change gold_block:-1`; count 3 → 2 parsed; readout `= minecraft:gold_block (item minecraft:gold_block)` |
| camo drawn cut to half depth (east profile vs full slope) | `tested` | phase 26: panel 2301/0/0 (both north regions asserted ≤35% of high); slope control low-lower 2989 (≥50% asserted); screenshots read, recount exact; `SELFTEST_PANEL` fails |
| break drops panel + camo | `tested` | phase 26: `drops:{framed_slope_panel:1, gold_block:1}` parsed |
| panel boxes for all rotations/fronts (down flip, right/left turns, front shift, east turn) | `unit-tested only` | runtime tests (north/up/back exact, front shift, south/east turns, down flip, right/left); only south/up/back drawn in game |
| wrench PRIMARY turn + carrier on a panel | `unit-tested only` | `frame_wrench` panel test; no in-game wrench leg this slice |
| placement click rule (cross/side rotation + front fraction) | `not ported` (deviation 2) | gate U3/P7; template default only |
| smooth atan(.5) diagonal camo face / alt_slope draw effect | `not ported` (deviation 1) | stepped boxes drawn instead; alt_slope declared, inert |
| fractional occlusion shapes | `not ported` (deviation 5) | gate U8; collision boxes carried with `occludes: false` |
| waterlogging | `not ported` | gate P8; deviation 1 remainder |
| panel item camo preview (cut to panel shape) | `blocked(SpecialModelPart cut to frame shape)` | deviation 7; item draws its stepped frame model |
| panel↔slope-slab rotate_shape recipe | `not ported` | gate U11; no slope-slab block ships |
| everything from the 0.2.13 tables | unchanged | phases 1–25 green in the same run (slope 25, applicator 24, camoauthz 23 incl.) |

### Changelog for the resubmission

> Version 0.2.14 (supersedes 0.2.13). The framed slope panel ships: half a
> slope in depth (up, down, right and left rotations, front or back half,
> turning with its facing) whose camo is drawn cut to its two stepped bands
> — upstream's own voxel shape, returned disjoint — with the same block
> entity, hammer removal, off-hand application and break returns as the
> other frames, crafted from three framed slopes into six panels. Its
> `facing`/`rotation`/`front`/`alt_slope` state is declared in content;
> placement always gives the up/back default, and the wrench turns its
> facing (secondary mode not ported). `src/runtime.rs` gains the panel bands
> (6 tests, 95 total); the package is 120,438 B, sha256 `72f7c5cc…06`.

## Next slice

The **framed extended slope panel** (deep tier), the slopepanel family's
next registered shape (`FBContent.java:311` `BLOCK_FRAMED_EXTENDED_SLOPE_PANEL`,
after the slope panel this slice shipped) — same deviation-1 panel family.
Gate first on upstream semantics with file:line verdicts
(`FramedExtendedSlopePanelBlock` + `ExtendedSlopePanelShapes`: which bands
its shape generator keeps beyond the plain panel's two, its
facing/rotation/front properties, and how its camo is cut) and on the pin
surfaces (the declared-properties + tuple-shapes content route and shared
frame block entity this slice proved). Why it fits the tier: same carrier
and box-cut renderer as the slope panel, with the extended bands as the only
new geometry. The in-game assertion that would prove it: place the extended
panel, apply a gold camo, read the gold camo back parsed exact, and assert
in a `read`-opened screenshot (east profile, phase 26's viewpoint) that gold
fills the extended panel's region against the plain slope-panel control from
the same viewpoint, plus a `SELFTEST_EXTPANEL` inverted leg → `FAIL`/`EXIT:1`.
TDD red first (pure extended-panel-box rule), patch bump, its own
counterfactual.

## Slice 0.2.15 — the framed extended slope panel wears its camo cut to panel plus front bands (2026-12-13)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.15**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/extendedslopepanel/` (`gate.log`, `red.log`, `unit.log`,
`lint.log`, `package.log`, `verify.log`, `e2e-main.log`, `e2e-selftest.log`,
`screens/` with `pixel-counts.log`); report
`var/migration/slice-framedblocks-extendedslopepanel.md`. Nothing is published by this slice —
the orchestrator appends 0.2.15 to the retained PR (#1946).

### Gate first — verdicts with citations (`extendedslopepanel/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f` (pack jar
10.6.3 cross-checked for recipe/loot/lang):

- **Registration:** `common/FBContent.java:311` `BLOCK_FRAMED_EXTENDED_SLOPE_PANEL`,
  immediately after the slope panel (`:310`).
- **Identity/properties:** `FramedExtendedSlopePanelBlock.java:25-34` adds ONLY
  `FACING_HOR` + `ROTATION` (`:33`) — **no FRONT** (the plain panel adds FRONT,
  `FramedSlopePanelBlock.java:34`, default false `:28`); `ALT_SLOPE` comes from
  `SlopeToggleBlock` (`api/block/BlockUtils.java:68-70`, default false `:93-95`).
  `HorizontalRotation.java:19-22` orders UP, DOWN, RIGHT, LEFT, lowercase names.
- **Shape (the extended-panel-box rule):** `ExtendedSlopePanelShapes.java:51-58` —
  per rotation, `orUnoptimized(PANEL.get(NORTH), slopePanelCache.get(rot, true))`:
  the fixed north panel (`CommonShapes.PANEL`, `api/shapes/CommonShapes.java:25-28`,
  `Block.box(0,0,0,16,16,8)`) unioned with the plain panel's FRONT variant
  (`SlopePanelShapes.java:22-25` UP_BACK boxes moved (0,0,.5) at `:70,74,78,82`,
  per-rotation Z-rotations at `:72,76,80`). The panel is NOT turned by rotation —
  only by facing (`:61-67`, base NORTH, keyed on (dir, rot) `:42-46,69`). The front
  bands lie at z 8..16 after the move, so panel + front bands are already disjoint
  (3 boxes, north/up volume 3584 texels³ vs the plain panel's 1536).
- **Camo cut:** `FramedExtendedSlopePanelGeometry.java:34-50` cuts the orientation
  quad at .5 along facing.opposite (the back panel half) and `:51-54` turns the
  facing.opposite quad into a true slope face (the front half) — a true diagonal
  upstream in the front half only; the voxel shape above is the same solid stepped,
  which is what this port draws (the slope/panel pattern).
- **Placement:** `FramedExtendedSlopePanelBlock.java:37-43` withHorizontalFacing +
  withCrossOrSideRotation + withWater — no withFront (no FRONT property). Not
  reproduced (template-default deviation, as slope/panel).
- **Wrench:** `:46-51,64-66` PRIMARY Y-rotates facing and notifies (carrier);
  SECONDARY cycles HorizontalRotation.
- **Recipe/loot/lang (jar):** pattern `PS`, P=framedblocks:framed_panel,
  S=framedblocks:framed_slope_panel → 1 extended panel; drops itself;
  "Framed Extended Slope Panel" / "Painel de Rampa Estendido Emoldurado".

Pin verdicts per part (full text in `gate.log`): declared properties exist
(`state_properties`, pin `mod_content.rs:1496-1523`) so the block declares
`facing`/`rotation`/`alt_slope` (no `front`) on the stone template (32 states);
tuple shapes select by `(facing,rotation)` (`content.rs:242-255`), 16 tuples of
3 boxes; the BE carrier and camo cut are the proven `block_entity_type` +
`draw_camo_cut` surfaces. Blocked/not ported per part: the recipe
**`blocked(framedblocks:framed_panel ingredient not shipped)`** (this port ships
no framed_panel, so the jar recipe can never craft and is not carried — no
substitute invented); item preview `blocked(SpecialModelPart cut to frame shape)`
(standing deviation 7); smooth diagonal (stepped deviation); alt_slope draw
effect (inert — shape-independent upstream); SECONDARY wrench cycle; placement
click rule; fractional occlusion shapes (panel ∪ slope-panel occlusion FRONT,
`ExtendedSlopePanelShapes.java:23`); waterlogging.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_EXTENDED_SLOPE_PANEL` joins `FRAMES` (10); `extended_slope_panel(facing, rotation)` in `frame_boxes` — the fixed north panel plus `slope_panel(north, rotation, front=true)` bands, Y-turned by facing; `frame_wrench` gains the extended-panel facing-turn + carrier (PRIMARY). 6 tests. |
| `src/lib.rs` | `framed_extended_slope_panel` added to the one frame block-entity type's block list (its `FrameItem` arrives via the FRAMES loop). Docs to ten frames. |
| content | `framed_extended_slope_panel` block fact (stone template, declared `facing`/`rotation`/`alt_slope`, default north/up/false, `occludes: false`, 16 shape tuples in block units, generated and cross-checked against the unit anchors), empty-model blockstate, three-band block model, item model + special item definition, loot, mineable/axe tag, creative tab, en/pt lang. **No recipe** (gate P7). |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.15; description names the extended panel (panel plus front bands, bottom band full depth). |
| `tools/e2e.sh` | phase 27 + `SELFTEST_EXTPANEL`. |

### Deviations (recorded, not silent)

1. **Stepped bands, not the smooth diagonal.** The camo (and frame texture) are
   drawn on the three ExtendedSlopePanelShapes boxes — upstream's own voxel
   shape — where upstream cuts a true slope face into the front half
   (`FramedExtendedSlopePanelGeometry`). Same deviation as the slope (0.2.13)
   and slope panel (0.2.14); `alt_slope` likewise has no draw effect here
   (declared, inert; shape-independent upstream too).
2. **Placement by template default.** A player-placed extended panel takes the
   declared default (facing re-aimed by the template; rotation=up). Upstream's
   cross/side placement rule is not reproduced (slope/panel deviation). Every
   (facing,rotation,alt_slope) state is settable by command/structure and draws
   through the same boxes (unit-tested; only south/up drawn in game).
3. **No recipe.** The jar recipe's `P` ingredient is `framedblocks:framed_panel`,
   which this port does not ship, so the recipe is not carried
   (`blocked(framed_panel ingredient not shipped)`, gate P7) rather than shipped
   as dead data. The rotate_shape recipe to the elevated slope slab is likewise
   not ported (no elevated slope slab ships).
4. **No waterlogging** (gate P9), **wrench SECONDARY not ported**, **fractional
   occlusion shapes not ported** (`occludes: false`, collision boxes carry) —
   as for the slope panel.

### TDD red → green

Red first (`extendedslopepanel/red.log`, forwarded `BUILD_LOCAL` unset): 6 new tests
against the missing API — 9 `FRAMED_EXTENDED_SLOPE_PANEL` not-found errors,
`UNIT_EXIT:101`. Green: **101 passed** (95 carried + 6), `cargo fmt --check`
clean (first forwarded lint round showed fmt diffs in the new code only, applied
by hand from the diff), clippy `-D warnings` exit 0 (`unit.log`, `lint.log`). The
content shape tuples were generated by a script implementing the same transforms
(`gen_shapes.py`) and cross-checked against the unit-pinned north/up and south/up
anchors exactly.

### In game (phase 27, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-extendedslopepanel.log` (copy in `extendedslopepanel/e2e-main.log`):
**PASS**, `EXIT:0`, phases 1–27 in one run (slope panel phase 26, slope 25,
applicator 24 and camoauthz 23 green in the same run). Verbatim phase-27 readbacks:

```
== 27. the framed extended slope panel wears its gold camo cut to its three bands ==
  extended slope panel state: framedblocks:framed_extended_slope_panel[alt_slope=false,facing=south,rotation=up]
  read: framedblocks camo 100 200 100 = none
  interact: {... "inventory_change":{"minecraft:gold_block":-1} ...}
  applied: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  minecraft:gold_block before the extended slope panel click: 2, after: 1
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  extended east profile: high-upper=1157 low-upper=1047 low-lower=689 wide=23118 in extpanel-extended.png
  panelctrl east profile: high-upper=2301 low-upper=0 low-lower=0 wide=19406 in extpanel-panelctrl.png
  break: {... "drops":{"framedblocks:framed_extended_slope_panel":1,"minecraft:gold_block":1} ...}
```

The exact-state extended panel's block entity reads `none`; a survival right
click consumes exactly one gold (parsed 2 → 1) and the readout parses
`minecraft:gold_block (item minecraft:gold_block)`. From phase 26's east
viewpoint (player `[102,200,100]`, facing west so the south side is
image-left): the extended panel reads high-upper 1,157, low-upper 1,047 (its
front-top band fills z4..8) and **low-lower 689** (60% of its high-upper,
asserted at least 50%) — its bottom band spans the whole depth — while the
plain slope-panel control from the same viewpoint reads 2,301 / 0 / **0**
(both north regions asserted at most 35% of high), its north half empty. The
break drops `framed_extended_slope_panel` 1 + gold 1. Counterfactual:
`SELFTEST_EXTPANEL=1` (`e2e-selftest-extendedslopepanel.log`) asserts the
extended panel's lower-north region stayed at most 35% of its upper-south
(plain-panel-like) → **FAIL**, `EXIT:1` (low-lower 689 vs high-upper 1,157).

Vision (kept shots in `extendedslopepanel/screens/`, opened with `read`;
independent recount in `screens/pixel-counts.log` reproduces 1157/1047/689 =
23118 wide and 2301/0/0 = 19406 wide exactly): `extpanel-extended.png` shows
the tall gold mass at centre-left with the lower gold step extending right
(north) across the full depth and the gold readout in chat;
`extpanel-panelctrl.png` shows the thin gold L at centre-left (tall south
quarter, one tread) with empty grey floor where the north half would be.
Vision and parsed counts agree on both; no discrepancy. (The first main run,
without `KEEP=1`, passed phases 1–27 with the same extended high-upper=1157
and low-lower=689; its log is kept as `e2e-main-first.log`. The kept
screenshots are from the identical-bytes `KEEP=1` re-run.)

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (forwarded, BUILD_LOCAL unset) | **101 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`lint.log`; first round showed fmt diffs in the new code only, applied from the diff) |
| `cargo horizon-mod build` ×2 (forwarded, then scoped BUILD_LOCAL=1 after the logged forwarded check failure) | **124,152 B**, sha256 `1eb9369328fb1f13f45ff28a5aa5d5751213c86f4683533cb7dc6f036afad6c3` both times, byte-identical (`package.log`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (scoped, HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 |
| in game, main (`e2e-launcher-extendedslopepanel.log`) | **PASS**, `EXIT:0` (phases 1–27) |
| in game, `SELFTEST_EXTPANEL=1` (`e2e-selftest-extendedslopepanel.log`) | **FAIL**, `EXIT:1` |
| `check-slice.py framedblocks --strict` / `check-e2e-logs.py framedblocks{,-e2e} --strict` | exit 0 / exit 0 (48 + 41 logs) |

Build-route record (2026-12-13 tightening): test/lint and the first package
build ran **forwarded** (`BUILD_LOCAL` unset); the forwarded check/fits step
failed logged at the exact step (`target/horizon-mod/framedblocks.hmod: No
such file or directory`, CHECK_EXIT:1/FITS_EXIT:2 — the target artefact is
not synced remote), after which check/fits and the second (reproducibility)
build ran scoped `BUILD_LOCAL=1` and produced byte-identical bytes.
Slot status first: no framedblocks lease or waiter was running (nothing to
adopt, none duplicated). Game legs ran `BUILD_LOCAL` unset via
`launcher-game.sh` (first main leg `--rebuild`; the `KEEP=1` re-run and the
selftest leg reused the export).

Package sha256 changed: publishable **yes** — the orchestrator appends 0.2.15
to the retained PR (#1946); this slice does not publish.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| extended panel block entity + exact state (south/up) | `tested` | phase 27: `ctl block` state parsed exact; readout `none` before camo |
| apply gold by right click (survival, exactly 1 consumed) | `tested` | phase 27: count parsed before/after −1; readout `= minecraft:gold_block (item minecraft:gold_block)` |
| camo drawn cut to panel + front bands (east profile vs plain panel) | `tested` | phase 27: extended 1157/1047/689 (low-lower 60% of high, asserted ≥50%) vs plain panel control 2301/0/0 (both north regions asserted ≤35% of high); screenshots read, recount exact; `SELFTEST_EXTPANEL` fails |
| break drops extended panel + camo | `tested` | phase 27: drops parsed |
| extended boxes for all rotations (down flip of front bands only, right/left turns, east turn) | `unit-tested only` | runtime tests (north/up exact + volume, south turn, down, right/left, wrench); only south/up drawn in game |
| wrench PRIMARY turn + carrier on an extended panel | `unit-tested only` | `frame_wrench` extended-panel test; no in-game wrench leg this slice |
| recipe (panel + slope panel → 1 extended) | `blocked(framed_panel ingredient not shipped)` | gate P7; no recipe carried, no substitute invented |
| smooth diagonal camo face / alt_slope draw effect | `not ported` (deviation 1) | stepped boxes drawn instead; alt_slope declared, inert |
| placement click rule (cross/side rotation) | `not ported` (deviation 2) | gate U7/P8; template default only |
| fractional occlusion shapes | `not ported` (deviation 4) | gate U5/P9; collision boxes carried with `occludes: false` |
| waterlogging | `not ported` | gate P9; deviation 1 remainder |
| extended-panel item camo preview (cut to shape) | `blocked(SpecialModelPart cut to frame shape)` | deviation 7; item draws its three-band frame model |
| rotate_shape to elevated slope slab | `not ported` | no elevated slope slab ships |
| everything from the 0.2.14 tables | unchanged | phases 1–26 green in the same run (slope panel 26, slope 25, applicator 24, camoauthz 23 incl.) |

### Changelog for the resubmission

> Version 0.2.15 (supersedes 0.2.14). The framed extended slope panel ships: the
> plain slope panel extended by the fixed half-depth panel behind it (up, down,
> right and left rotations — the front bands turn, the back panel does not —
> turning with its facing), so its bottom band spans the full depth while only
> the top quarter is missing, its camo drawn cut to its three stepped bands —
> upstream's own voxel shape — with the same block entity, hammer removal,
> off-hand application and break returns as the other frames. Its jar recipe
> needs the framed panel, which this port does not ship, so the extended panel
> is not crafted yet. Its `facing`/`rotation`/`alt_slope` state is declared in
> content; placement always gives the up default, and the wrench turns its
> facing (secondary mode not ported). `src/runtime.rs` gains the extended bands
> (6 tests, 101 total); the package is 124,152 B, sha256 `1eb93693…6c3`.


## Slice 0.2.16 — the framed panel wears its gold camo cut to its half depth, and panel plus slope panel craft the extended panel (2026-12-13)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.16**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/framedpanel/` (`gate.log`, `red.log`, `unit.log`,
`lint.log`, `lint2.log`, `package.log`, `package2.log`, `check-forwarded.log`,
`check-fits.log`, `verify.log`, `e2e-main.log`, `e2e-selftest.log`,
`e2e-main-flake27.log`, `e2e-main-flake28cubelolow.log`,
`screens/` with `pixel-counts.log`); report
`var/migration/slice-framedblocks-framedpanel.md`. Nothing is published by this slice —
the orchestrator appends 0.2.16 to the retained PR (#1946).

### Gate first — verdicts with citations (`framedpanel/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f`, pack jar
10.6.3 cross-checked for recipe/loot/lang:

- **Registration:** `common/FBContent.java:185` `BLOCK_FRAMED_PANEL`
  (`FramedPanelBlock`, in `common/block/slab/`).
- **Identity/properties:** `FramedPanelBlock.createBlockStateDefinition` adds ONLY
  `FramedProperties.FACING_HOR` (the vanilla horizontal facing,
  `FramedProperties.java:11`) — facing only, no rotation/front/alt. Placement is
  `withTargetOrHorizontalFacing` + `withWater`; `rotate`/`mirror` go through
  `BlockUtils`, and `shouldNotifyBlockEntityOfWrenchRotation` is `TriState.DEFAULT`,
  so the PRIMARY wrench Y-rotates the facing and carrier-notifies the camo
  (`IFramedBlock.handleUse`, `api/block/IFramedBlock.java:174-192`, default
  `rotate` at `:553`).
- **Shape (the panel-box rule):** `CommonShapes.PANEL`
  (`api/shapes/CommonShapes.java:25-28`) — `Block.box(0,0,0,16,16,8)` for NORTH,
  "indexed by the direction towards the outer face", turned by facing only
  (`PANEL_GENERATOR` at `:64`, keyed on `FACING_HOR` alone at `:89-95`). The same
  box the extended slope panel unions in (0.2.15).
- **Camo cut:** `TemplateSpecs.panel()` (`client/model/geometry/templated/TemplateSpecs.java:89-95`)
  — the slab model rotated X R270, horizontally rotated by facing, copycat predicate
  `ofNotAxis(facing axis)`; registered at `client/FBClient.java:290`. The camo is cut
  to the same half-depth box, which is exactly this port's `frame_boxes` pattern.
- **Special placement (not ported):** placing a panel into an existing panel's inner
  face (or past its centre) replaces it with the framed double panel
  (`FramedPanelBlock.createBlockItem`, `getReplacementState` to
  `BLOCK_FRAMED_DOUBLE_PANEL`, `FBContent.java:186`) — no double panel ships, so the
  replacement is recorded not ported below; a player-placed panel takes the template
  default facing, as for every shape here.
- **Recipes/loot/lang (jar):** `framed_panel` is `F/F/F` (3 framed cubes) → 6 panels;
  `framed_extended_slope_panel` is `PS` (P = `framedblocks:framed_panel`,
  S = `framedblocks:framed_slope_panel`) → 1 — the 0.2.15 gate-P7 recipe, unblocked
  by shipping the panel. Loot drops itself; "Framed Panel" / "Painel Emoldurado".
  The `rotate_shape` recipes (slab to panel, panel to slab) are a custom recipe type
  and are not ported.

Pin verdicts per part (full text in `gate.log`): declared properties exist
(`state_properties`, pin `mod_content.rs:1496-1523` in the prior gates' reading) so
the panel declares `facing` only on the stone template (4 states); shapes select by
`facing` alone, 4 values of one box; the BE carrier and camo cut are the proven
`block_entity_type` + `frame_boxes` surfaces (the extended panel already draws this
box). GREEN for the subset: no `blocked(<symbol>)` piece beyond the standing
`blocked(SpecialModelPart cut to frame shape)` item preview (deviation 7; the panel
is a shaped frame, its item draws its frame model). Not ported: the double-panel
placement replacement, `rotate_shape` recipes, waterlogging (`withWater` upstream;
the stone template carries no `waterlogged`), fractional occlusion shapes
(`occludes: false`, the collision box carries, as for the slope family), and the
target-facing placement rule (template-default deviation, as for every shape).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_PANEL` joins `FRAMES` (11); `panel(facing)` in `frame_boxes` — the fixed north box `Block.box(0,0,0,16,16,8)` turned by facing; `frame_wrench` gains the panel facing-turn + carrier (PRIMARY). 4 tests. |
| `src/lib.rs` | `framed_panel` added to the one frame block-entity type's block list (its `FrameItem` arrives via the FRAMES loop). Docs to eleven frames. |
| content | `framed_panel` block fact (stone template, declared `facing`, default north, `occludes: false`, 4 shape values of the one box, generated and cross-checked against the unit anchors), empty-model blockstate, one-box block model, item model + special item definition, loot, mineable/axe tag, creative tab, en/pt lang. Both jar recipes carried: panel (`F/F/F` → 6) and extended panel (`PS` → 1, gate P7 resolved). |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.16; description names the panel and the PS craft. |
| `tools/e2e.sh` | phase 28 + `SELFTEST_FRAMEDPANEL`. |

### Deviations (recorded, not silent)

1. **Placement by template default, no double-panel replacement.** A player-placed
   panel takes the declared default (facing re-aimed by the template). Upstream's
   target-facing placement and its place-into-panel replacement by the double panel
   are not reproduced (no double panel ships); every facing state is settable by
   command/structure and draws through the same box (unit-tested; only south drawn
   in game).
2. **No waterlogging** (gate P9 in the slope slices' numbering): `withWater` is not
   declared, as for every shape in deviation 1.
3. **Fractional occlusion shapes not ported** (`occludes: false`; the collision box
   carries the visual shape), as for the slope family.
4. **No `rotate_shape` recipes** (slab↔panel conversions): a custom recipe type with
   a wrench tool; not carried, as for the slope family's conversions.
5. Deviation 1's list is updated by this slice: panels are no longer in it (the
   framed panel ships); the extended panel's recipe row is resolved (below).

### TDD red → green

Red first (`framedpanel/red.log`, forwarded `BUILD_LOCAL` unset): 4 new tests
against the missing API — 8 `FRAMED_PANEL` not-found errors, `UNIT_EXIT:101`.
Green: **105 passed** (101 carried + 4), `cargo fmt --check` clean (first forwarded
lint round showed fmt diffs in the new code only, applied by hand from the diff),
clippy `-D warnings` exit 0 (`unit.log`, `lint2.log`). The content shape values were
generated by a script implementing the same turn and cross-checked against the
unit-pinned north/south/east/west anchors exactly.

### In game (phase 28, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks-e2e/`)

Main leg `e2e-launcher-framedpanel.log` (copy in `framedpanel/e2e-main.log`):
**PASS**, `EXIT:0`, phases 1–28 in one run (extended panel phase 27, slope panel 26,
slope 25, applicator 24 and camoauthz 23 green in the same run —
"extendedpanel+slope+panel+applicator+camoauthz+earlier legs green same run").
Verbatim phase-28 readbacks:

```
== 28. the framed panel wears its gold camo cut to its half depth, and panel plus slope panel craft the extended panel ==
  framed panel grid result: framedblocks:framed_panel 6
  framed panel state: framedblocks:framed_panel[facing=south]
  read: framedblocks camo 100 200 100 = none
  interact: {... "inventory_change":{"minecraft:gold_block":-1} ...}
  applied: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  minecraft:gold_block before the framed panel click: 3, after: 2
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  panel east profile: high-upper=1157 low-upper=0 low-lower=0 wide=12013 in framedpanel-panel.png
  cube east profile: high-upper=1157 low-upper=967 low-lower=0 wide=21886 in framedpanel-cube.png
  break: {... "drops":{"framedblocks:framed_panel":1,"minecraft:gold_block":1} ...}
  extended panel grid result: framedblocks:framed_extended_slope_panel 1
```

The recipe crafts 6 panels from 3 framed cubes (cube count asserted consumed back
to baseline); the exact-state panel's block entity reads `none`; a survival right
click consumes exactly one gold (parsed 3 → 2) and the readout parses
`minecraft:gold_block (item minecraft:gold_block)`. From phases 25–27's east
viewpoint (player `[102,200,100]`, facing west so the south side is image-left):
the panel reads high-upper 1,157 with **both** north regions at 0 — its camo fills
only the south half — while the plain gold cube control from the same viewpoint
reads 1,157 / 967 (its north top face gold, asserted at least 50% of high). The
break drops `framed_panel` 1 + gold 1. The extended panel then crafts from panel +
slope panel (`PS` → 1 parsed, both ingredient counts asserted consumed) — gate P7
unblocked in the same run. Counterfactual: `SELFTEST_FRAMEDPANEL=1`
(`framedpanel/e2e-selftest.log`) asserts the panel's lower-north region reached
half its upper-south region (a full cube, which it is not) → **FAIL**, `EXIT:1`
(low-lower 0 vs high-upper 1,157).

Vision (kept shots in `framedpanel/screens/`, opened with `read`; independent
recount in `screens/pixel-counts.log` reproduces 1157/0/0 = 12013 wide and
1157/967/0 = 21886 wide exactly): `framedpanel-panel.png` shows the thin gold
panel slab at centre-left (bright top face, gold front face) with empty grey floor
where the north half would be and the gold readout in chat;
`framedpanel-cube.png` shows the full gold cube. Vision and parsed counts agree on
both; no discrepancy.

Harness defects found and fixed (no production change beyond the panel):
(1) the first main run flaked at phase 27's plain-panel control (low-upper 853,
kept as `e2e-main-flake27.log`): the kept screenshot shows the control drawn
correctly (thin gold L, empty north floor) with a dropped gold item entity sitting
in the low-upper region box — the four east-shot helpers (phases 25–28) now clear
ground item entities before the measured shot, the phase-13 pattern; the re-run
reads the control 2301/0/0 as before.
(2) the second run failed at my own cube-control derivation (`e2e-main-flake28cubelolow.log`):
the cube's low-lower box reads 0 on the correctly drawn cube (that box sits on the
cube's dim front face, outside the gold predicate — unlike phase 26's slope control
front band), so the cube differential is the upper pair only, as phase 25 already
had it; low-lower on the cube is printed, not asserted. The panel's own north boxes
assert as derived (both 0).

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (forwarded, BUILD_LOCAL unset) | **105 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`lint2.log`; first round showed fmt diffs in the new code only, applied) |
| `cargo horizon-mod build` ×2 (forwarded, then scoped BUILD_LOCAL=1 after the logged forwarded check failure) | **127,263 B**, sha256 `74aac882b7b5dc5c7654c318af4a772fc7a232aba105b032d89195498cd9c52c` both times, byte-identical (`package.log`, `package2.log`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (scoped, HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` (`check-fits.log`; the forwarded check failed logged at the exact step, `target/horizon-mod/framedblocks.hmod: No such file or directory`, CHECK_EXIT:1/FITS_EXIT:2 — target artefacts are not synced remote) |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 (`verify.log`) |
| in game, main (`e2e-launcher-framedpanel.log`) | **PASS**, `EXIT:0` (phases 1–28) |
| in game, `SELFTEST_FRAMEDPANEL=1` (`e2e-selftest.log`) | **FAIL**, `EXIT:1` |
| `check-slice.py framedblocks --strict` / `check-e2e-logs.py framedblocks{,-e2e} --strict` | exit 0 / exit 0 (52 + 42 logs) |

Build-route record (2026-12-13 tightening): test/lint and the first package build ran
**forwarded** (`BUILD_LOCAL` unset); the forwarded check/fits step failed logged at
the exact step (target artefact not synced remote, above), after which check/fits
and the second (reproducibility) build ran scoped `BUILD_LOCAL=1` and produced
byte-identical bytes. Slot status first: no framedblocks lease or waiter was
running (nothing to adopt, none duplicated). Game legs ran `BUILD_LOCAL` unset via
`launcher-game.sh` (first main leg `--rebuild`; the following legs reused the export).

Package sha256 changed: publishable **yes** — the orchestrator appends 0.2.16
to the retained PR (#1946); this slice does not publish.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| panel recipe (3 framed cubes → 6 panels) | `tested` | phase 28: grid result parsed; cube count asserted consumed back to baseline |
| panel block entity + exact state (south) | `tested` | phase 28: `ctl block` state parsed exact; readout `none` before camo |
| apply gold by right click (survival, exactly 1 consumed) | `tested` | phase 28: count parsed before/after −1; readout `= minecraft:gold_block (item minecraft:gold_block)` |
| camo drawn cut to half depth (east profile vs full cube) | `tested` | phase 28: panel 1157/0/0 (both north regions asserted at most 35% of high) vs cube control 1157/967 (low-upper asserted at least 50% of high; low-lower printed — dim front face, see harness note); screenshots read, recount exact; `SELFTEST_FRAMEDPANEL` fails |
| break drops panel + camo | `tested` | phase 28: drops parsed (`framed_panel` 1 + gold 1) |
| extended panel recipe (panel + slope panel → 1) | `tested` (gate P7 resolved) | phase 28: grid result `framed_extended_slope_panel 1` parsed; both ingredient counts asserted consumed back to baseline |
| panel boxes for all facings (east/west turns) | `unit-tested only` | runtime tests (north exact + volume, south/east/west turns, wrench); only south drawn in game |
| wrench PRIMARY turn + carrier on a panel | `unit-tested only` | `frame_wrench` panel test; no in-game wrench leg this slice |
| double-panel placement replacement (place into a panel's inner face) | `not ported` (deviation 1) | gate: no double panel ships; recorded, no substitute invented |
| placement target-facing rule | `not ported` (deviation 1) | gate; template default only |
| fractional occlusion shapes | `not ported` (deviation 3) | collision box carried with `occludes: false` |
| waterlogging | `not ported` | gate; deviation 2 |
| panel item camo preview (cut to panel shape) | `blocked(SpecialModelPart cut to frame shape)` | deviation 7; item draws its one-box frame model |
| `rotate_shape` recipes (slab to panel, panel to slab) | `not ported` | custom recipe type; gate |
| everything from the 0.2.15 tables | unchanged | phases 1–27 green in the same run (extended panel 27, slope panel 26, slope 25, applicator 24, camoauthz 23 incl.) |

### Changelog for the resubmission

> Version 0.2.16 (supersedes 0.2.15). The framed panel ships: the fixed half-depth
> panel (facing only), its camo drawn cut to that half — upstream's `CommonShapes.PANEL`
> box, the same box the extended slope panel unions in — with the same block entity,
> hammer removal, off-hand application and break returns as the other frames, crafted
> from three framed cubes into six panels. A framed panel plus a framed slope panel
> now craft the framed extended slope panel (the jar `PS` recipe, previously blocked
> on the missing panel). Placing a panel into another panel's inner face does not yet
> make the double panel. Its `facing` state is declared in content; placement always
> gives the template default, and the wrench turns its facing. `src/runtime.rs` gains
> the panel box (4 tests, 105 total); the package is 127,263 B, sha256 `74aac882…9c52c`.

## Slice 0.2.17 — the framed double panel wears a gold camo on each half, crafts from two panels, and a panel placed into a panel makes it (2026-12-13)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.17**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/doublepanel/` (`gate.log`, `red.log`, `unit.log`,
`lint.log`, `lint2.log`, `package.log`, `package2.log`, `check-forwarded.log`,
`check-fits.log`, `verify.log`, `e2e-main.log`, `e2e-main-keep.log`, `e2e-selftest.log`,
`e2e-main-flake-north1.log`, `e2e-main-flake-breakdrops.log`, `screens/` with
`pixel-counts.log`); report `var/migration/slice-framedblocks-doublepanel.md`. Nothing
is published by this slice — the orchestrator appends 0.2.17 to the retained PR
(#1946). Registry entry toml versions were not edited by this slice.

### Gate first — verdicts with citations (`doublepanel/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f`, pack jar
10.6.3 cross-checked for recipe/loot/lang:

- **Registration:** `common/FBContent.java:186` `BLOCK_FRAMED_DOUBLE_PANEL`
  (`FramedDoublePanelBlock`, in `common/block/slab/`).
- **Identity/properties:** `FramedDoublePanelBlock.createBlockStateDefinition`
  (`FramedDoublePanelBlock.java:35-38`) adds ONLY `FramedProperties.FACING_HOR`
  — facing only. Placement from the blueprint sets the horizontal direction
  (`:41-44`); pick-block returns the panel item (`:47-52`);
  `shouldNotifyBlockEntityOfWrenchRotation` is `TriState.DEFAULT` (`:65-67`), so
  the PRIMARY wrench Y-rotates the facing and carrier-notifies both camos
  (`FramedDoubleBlockEntity.applyExternalRotation`).
- **Shape (the double-panel box rule):** two single panels back to back —
  `calculateParts` (`FramedDoublePanelBlock.java:70-80`) returns the panel
  turned by `facing` FIRST and by its opposite SECOND, and `BlockType.java:85`
  gives the block `Shapes.block()`, the full cube. Pure rule:
  `double_panel(facing) = [FULL]`, halves `panel(facing)` / `panel(opposite)`.
- **Camo: TWO.** `FramedDoubleBlockEntity` keeps a second container
  (`getCamoTwo`, `CamoList.of(getCamo(), camoContainer)`), and the merged
  double model (`FBClient.java:291`, `wrapDoubleModel` with the default merger
  over two `TemplateSpecs.panel()` cuts, `TemplateSpecs.java:89-95`) draws each
  camo cut to its own half. Interaction routing is by hit half, not by face
  alone: `hitSecondary` (`FramedDoubleBlockEntity.java:249-275`) clips the
  click ray against both part shapes and takes the nearer; on a side face the
  hit point's half decides. `calculateTopInteractionMode` is `BOTH` (`:83-85`).
- **Placement replacement:** `FramedPanelBlock.canBeReplaced` (`:48-64`) — not
  sneaking, panel item in hand, not state-cycling, and the clicked face is
  the panel's inner face or the click lies past the centre towards it
  (`MathUtils.fractionInDir(click, innerFace) > 0.5`, `:60-61`) — plus
  `getReplacementState` to the double panel with the original facing
  (`:70-75`) and `shouldWriteToCamoTwo = false` (`:78-80`);
  `FramedSpecialBlockItem.tryReplace` (`:39-84`) copies the block entity (the
  first camo stays first), writes a carried item camo to the second slot, and
  the vanilla place consumes one panel item.
- **Recipes/loot/lang (jar):** `framed_double_panel` is `FF` (2 framed panels)
  to 1; loot is two pools each dropping a `framed_panel` carrying one split
  camo (`framedblocks:split_camo`, custom functions); "Framed Double Panel" /
  "Painel Duplo Emoldurado".

Pin verdicts per part (full text in `gate.log`): declared `facing`, tuple
shapes (full box on every facing), the shared frame block entity carrying a
second `CamoTwo`/`CamoItemTwo` pair through the same `merge_data` patch, the
`draw_camo_cut` cut per half, face+hit-point routing (`BlockClick.hit`), and
the vanilla `FF` recipe are all present, so the subset gates GREEN.
`blocked(can_be_replaced)`: the pin's engine replaceable test
(`crates/horizon-world/src/level/place.rs:214-290` — replaceable state and
not the clicked block's own item) has no mod override, and the stone-template
panel is not replaceable, so upstream's vanilla replacement route cannot
fire; the replacement is instead claimed in `Frame::use_item_on` (a panel
item on a panel is never a camo application) and swaps the block with
`LevelRef::set_block` (`NEIGHBORS | CLIENTS`), preserving the first camo.
`blocked(BlueprintData camo list)`: upstream's double-panel blueprint copy
(two panel items carrying both camos,
`DoublePanelCopyBehaviour.java:11-13`) has no form in this port's
single-camo blueprint component, so blueprint clicks on a double panel pass
untouched rather than half-copy it. `blocked(applicator secondary handler)`:
the applicator stamp likewise passes on a double panel. Standing
`blocked(SpecialModelPart cut to frame shape)` item preview (deviation 7).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_DOUBLE_PANEL` joins `FRAMES` (12); `CamoTwo`/`CamoItemTwo` tags; `frame_boxes` full box; `double_panel_halves(facing)` (the two panel boxes); `double_panel_half(facing, face, local)` (hit-half routing); `double_panel_replacement(facing, face, local)` (the inner-face/past-centre rule); `frame_wrench` facing arm. 6 tests. |
| `src/lib.rs` | Double panel on the shared frame block-entity type; second-camo read/write/clear through the same patch (update tag always sends both pairs); renderer draws each camo cut to its half with per-half frame fallback; `use_item_on` routes apply/remove/screwdriver by hit half and carrier-rotates both camos on a wrench turn; blueprint/applicator pass on a double panel (blocked above); panel placement replacement in `use_item_on` (`panel_replacement_click`: not sneaking, replacement rule, `set_block` swap keeping the first camo, carried stack camo to the second slot, one panel consumed in survival); readout prints both halves (`c1 (item i1) / c2 (item i2)`, `none` per empty slot) for a double panel only; break stash holds both camo items (player, explosion and level/mob paths). |
| content | `framed_double_panel` block fact (stone template, declared `facing`, default north, `occludes: false`, 4 shape values of the full box), empty-model blockstate, full-box block model, item model + special definition, loot (2 pools of `framed_panel`, the jar shape adapted — see deviations), mineable/axe tag, creative tab, en/pt lang, recipe `FF` to 1. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.17; description names the double panel, its two halves and the placement replacement. |
| `tools/e2e.sh` | phase 29 + `SELFTEST_DOUBLEPANEL`. |

### Deviations (recorded, not silent)

1. **Placement replacement rides `use_item_on`, not `can_be_replaced`**
   (`blocked(can_be_replaced)` above). Observable differences from upstream:
   the state-cycling placement mode is not reproduced (no shape in this port
   ships it), a carried stack camo on the placed panel goes to the second
   half as upstream's `tryReplace` writes it, and an off-hand block item is
   not applied by the replacement click (the normal placement path's
   `tryApplyCamoImmediately` does not run when no placement happens).
2. **Hit-half routing by hit point, not ray clip.** `hitSecondary` clips a
   look-vector-shortened ray against both half shapes; the pin's click
   carries face and hit point only, so `double_panel_half` takes the half
   the point lies in along the facing axis. They differ only within a
   look-vector sixteenth of the centre plane.
3. **Blueprint and applicator pass on a double panel**
   (`blocked(BlueprintData camo list)`, `blocked(applicator secondary
   handler)`): neither tool half-copies or half-stamps a two-camo frame.
4. **Command write sets the first camo only** (`/framedblocks camo <x> <y> <z>
   <state>` on a double panel); the readout still names both halves.
5. **Off-hand and carried-stack camos on placement land on the first half**
   only, as every frame's placement path does.
6. **Loot adapted:** the jar drops two `framed_panel` items carrying split
   camo components (`split_camo` functions, not ported anywhere in this
   port). Ours drops the same two plain panels from content pools and each
   half's camo item from the native stash, the standing port pattern.
7. **No waterlogging** (the stone template carries no `waterlogged`), as for
   every shape in deviation 1.
8. Deviation 1's list is updated by this slice: double panels are no longer
   in it (the framed double panel and its placement replacement ship); the
   adjustable/divided double panels, the other double blocks, pillars and
   doors still are.

### TDD red → green

Red first (`doublepanel/red.log`, forwarded `BUILD_LOCAL` unset): 6 new
tests against the missing API — 30 not-found errors (`FRAMED_DOUBLE_PANEL`,
`double_panel_halves`, `double_panel_half`, `double_panel_replacement`),
`UNIT_EXIT:101`. Green: **111 passed** (105 carried + 6), `cargo fmt
--check` clean (first forwarded lint round showed fmt diffs in the new code
only, applied from the diff; clippy then caught a 9-argument `wrench_click`,
fixed by grouping the camo pairs, and one needless borrow), clippy
`-D warnings` exit 0 (`unit.log`, `lint2.log`). The content shape values were
generated from the full-box rule (every facing the same box).

### In game (phase 29, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks/doublepanel/`)

Main leg `e2e-main.log`: **PASS**, `EXIT:0`, phases 1–29 in one run
(framedpanel 28, extendedpanel 27, slopepanel 26, slope 25, applicator 24,
camoauthz 23 green in the same run —
"framedpanel28+extended27+slopepanel26+slope25+applicator24+camoauthz23+earlier
legs green same run"). A second main leg with `KEEP=1`
(`e2e-main-keep.log`) passed again with identical counts and kept the
screenshots. Verbatim phase-29 readbacks:

```
== 29. the framed double panel wears a gold camo on each half, crafts from two panels, and a panel placed into a panel makes it ==
  framed double panel grid result: framedblocks:framed_double_panel 1
  framed double panel state: framedblocks:framed_double_panel[facing=south]
  read: framedblocks camo 100 200 100 = none / none
  first-half interact: {... "inventory_change":{"minecraft:gold_block":-1} ...}
  minecraft:gold_block before the first-half click: 3, after: 2
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block) / none
  north viewpoint player: [100,200,98]
  second-half interact: {... "inventory_change":{"minecraft:gold_block":-1} ...}
  minecraft:gold_block before the second-half click: 2, after: 1
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block) / minecraft:gold_block (item minecraft:gold_block)
  double east profile: high-upper=1157 low-upper=967 low-lower=0 wide=21886 in doublepanel-double.png
  panelctrl east profile: high-upper=1157 low-upper=0 low-lower=0 wide=12013 in doublepanel-panelctrl.png
  break: {... "drops":{"framedblocks:framed_panel":2,"minecraft:gold_block":2} ...}
  replacement interact: {... "inventory_change":{"framedblocks:framed_panel":-1} ...}
  replaced state: framedblocks:framed_double_panel[facing=south]
  framedblocks:framed_panel before the replacement click: 1, after: 0
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block) / none
```

The recipe crafts 1 double panel from 2 framed panels (panel count asserted
consumed back to baseline); the exact-state double panel's readout is
`none / none`; a survival click on its south face consumes exactly one gold
(parsed 3 to 2) for the first half and a click on its north face from the
verified north viewpoint `[100,200,98]` consumes exactly one more (2 to 1),
the readout parsing `gold (item gold) / gold (item gold)`. From phases
25-28's east viewpoint (player `[102,200,100]`, south = image-left) the
double panel reads high-upper 1,157 with low-upper 967 (its north half's top
face gold, asserted at least 50% of high) against the single framed panel
control's 1,157 / 0 — the same upper pair the plain gold cube reads in
phase 28. The break drops exactly 2 framed panels plus 2 gold (ground stack
counts plus picked-up, parsed). The replacement leg: a gold-wearing south
panel clicked on its inner north face with a panel item becomes
`framed_double_panel[facing=south]`, consumes exactly one panel (1 to 0),
and its readout keeps the gold as the first camo with the second `none`.
Counterfactual: `SELFTEST_DOUBLEPANEL=1` (`e2e-selftest.log`) asserts the
double panel's upper-north region stayed empty like a single panel's ->
**FAIL**, `EXIT:1`.

Vision (kept shots in `doublepanel/screens/`, opened with `read`;
independent recount in `screens/pixel-counts.log` reproduces 1157/967/0 =
21886 wide and 1157/0/0 = 12013 wide exactly): `doublepanel-double.png`
shows the full gold cube, its bright top face spanning the whole depth, with
`framedblocks camo 100 200 100 = minecraft:gold_block (item
minecraft:gold_block) / minecraft:gold_block (item minecraft:gold_block)`
in chat; `doublepanel-panelctrl.png` shows the thin gold panel slab at
centre-left with empty grey floor where the north half would be and the
single-camo readout in chat. Vision and parsed counts agree on both; no
discrepancy.

Harness defects found and fixed (no production change beyond the double
panel): (1) the first main run's second-half click no-opped
(`e2e-main-flake-north1.log`): the north teleport was unverified there; the
north legs now teleport by command, verify `block_pos` is `[100,200,98]`,
and pass the explicit `north` face to `ctl interact`, which aims the ray at
that face or fails loudly. (2) The break assertion first read the reply's
`drops` map (`e2e-main-flake-breakdrops.log`): that map counts item entities
as first seen, so two panel entities merging into one ground stack read
framed_panel 3 against a ground stack of 2 and nothing picked up; the leg
now asserts the exact total as ground counts plus picked-up counts, which
read 2 + 0 panels and 2 + 0 gold on the correctly dropped break.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (forwarded, BUILD_LOCAL unset) | **111 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`lint.log` first round: fmt diffs in new code only, applied; `lint2.log` clean after the argument grouping) |
| `cargo horizon-mod build` ×2 (forwarded, then scoped BUILD_LOCAL=1 after the logged forwarded check failure) | **135,451 B**, sha256 `94b7ee69aca4c4c20a45e8b39f33612386ecdaab158132398c7bddafab3c1144` (`package.log`, `package2.log`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (scoped, HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` (`check-fits.log`; the forwarded check failed logged at the exact step, `target/horizon-mod/framedblocks.hmod: No such file or directory`, CHECK_EXIT:1/FITS_EXIT:2 — target artefacts are not synced remote) |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 (`verify.log`) |
| in game, main (`e2e-main.log`, `e2e-main-keep.log`) | **PASS**, `EXIT:0` (phases 1–29, twice) |
| in game, `SELFTEST_DOUBLEPANEL=1` (`e2e-selftest.log`) | **FAIL**, `EXIT:1` |
| `check-slice.py framedblocks --strict` / `check-e2e-logs.py framedblocks{,-e2e} --strict` | exit 0 / exit 0 (57 + 44 logs) |

Build-route record (2026-12-13 tightening): test/lint and the first package
build ran **forwarded** (`BUILD_LOCAL` unset); the forwarded check/fits step
failed logged at the exact step (target artefact not synced remote, above),
after which check/fits and the second (reproducibility) build ran scoped
`BUILD_LOCAL=1`. Slot status first: no framedblocks lease or waiter was
running (nothing to adopt, none duplicated). Game legs ran `BUILD_LOCAL`
unset via `launcher-game.sh` (first main leg `--rebuild`; later legs reused
the export).

Package sha256 changed: publishable **yes** — the orchestrator appends
0.2.17 to the retained PR (#1946); this slice does not publish.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| double panel recipe (2 framed panels to 1) | `tested` | phase 29: grid result `framed_double_panel 1` parsed; panel count asserted consumed back to baseline |
| double panel block entity + exact state (south) | `tested` | phase 29: `ctl block` state parsed exact; readout `none / none` before camos |
| apply gold first half (south face, exactly 1 consumed) | `tested` | phase 29: count parsed 3 to 2; readout `= gold (item gold) / none` |
| apply gold second half (north face, exactly 1 consumed) | `tested` | phase 29: verified north viewpoint; count parsed 2 to 1; readout `= gold (item gold) / gold (item gold)` |
| both camos drawn cut to their halves (east profile vs single panel) | `tested` | phase 29: double 1157/967 (low-upper asserted at least 50% of high) vs panel control 1157/0; screenshots read, recount exact; `SELFTEST_DOUBLEPANEL` fails |
| break drops two panels + both camos | `tested` | phase 29: ground 2 panels + 2 gold, picked up 0 + 0, parsed exact |
| placement replacement (panel into inner face) | `tested` | phase 29: state `framed_double_panel[facing=south]` parsed; panel count 1 to 0; readout keeps first camo `gold / none` |
| wrench PRIMARY turn + carrier on a double panel (both camos) | `unit-tested only` | `frame_wrench` double-panel test; no in-game wrench leg this slice |
| screwdriver on the clicked half | `unit-tested only` | routed write in `screwdriver_click`; no in-game leg this slice |
| half routing on side faces (point-half rule) | `unit-tested only` | `double_panel_half` tests (east/west side-face cases); only south/north faces clicked in game |
| blueprint copy/stamp on a double panel | `blocked(BlueprintData camo list)` | gate D13; clicks pass untouched, recorded deviation 3 |
| applicator stamp on a double panel | `blocked(applicator secondary handler)` | gate D14; clicks pass untouched, recorded deviation 3 |
| command write on a double panel | `tested` (first half only) | phase 29 break leg: chat write reads `gold / none`; deviation 4 |
| off-hand / carried-stack camo on placement | `not ported` (second half) | first-half path only, deviation 5 |
| double panel item camo preview (cut to shape) | `blocked(SpecialModelPart cut to frame shape)` | deviation 7; item draws its full-box frame model |
| fractional occlusion shapes | `not ported` | `occludes: false` with the warning shape carried, deviation 7 of the panel slices' numbering |
| waterlogging | `not ported` | gate; deviation 7 |
| adjustable / divided double panels | `not ported` | deviation 1 remainder; no substitute invented |
| everything from the 0.2.16 tables | unchanged | phases 1–28 green in the same run (framedpanel 28, extendedpanel 27, slopepanel 26, slope 25, applicator 24, camoauthz 23 incl.) |

### Changelog for the resubmission

> Version 0.2.17 (supersedes 0.2.16). The framed double panel ships: two
> framed panels back to back (facing only), a full cube wearing a camo on
> each half cut to that half — click one face to camo one half, the other
> face for the other — with the same hammer removal per half, wrench turns
> carrier-rotating both camos, a two-line readout naming both halves, and
> breaks returning two framed panels plus both camo items. Two framed
> panels craft it, and placing a framed panel into another panel's inner
> face replaces that panel with the double panel, keeping its camo as the
> first half's. The blueprint and the camo applicator do not yet touch a
> double panel. Its facing state is declared in content; a crafted or
> placed double panel takes the template default facing, and the wrench
> turns it. src/runtime.rs gains the double-panel box, half-routing and
> replacement rules (6 tests, 111 total); the package is 135,451 B, sha256
> 94b7ee69aca4c4c20a45e8b39f33612386ecdaab158132398c7bddafab3c1144.

## Next slice

The **framed corner pillar** (deep tier), from deviation 1's remaining list
("pillars" still not ported) and the shape family right after the panels:
`FBContent.java` `BLOCK_FRAMED_CORNER_PILLAR` with `CommonShapes.CORNER_PILLAR`
(`api/shapes/CommonShapes.java`, the quarter box `Block.box(0,0,8,8,16,16)`
turned by facing) — the slab-edge half-panel this port's panel and slope
families already imply. Gate first on its properties/shape/camo template
(`TemplateSpecs.cornerPillar()`) and recipe with file:line verdicts, then on
the pin surfaces (declared facing, tuple shapes and the shared frame block
entity — all proved by the panel slices). Why it fits the tier: same carrier
and box-cut renderer, one quarter-depth box as the only new geometry, and it
continues the panel family's own sequence (panel, double panel, corner
pillar). The in-game assertion that would prove it: craft or place the
corner pillar per the gated semantics, apply gold, read the camo back parsed
exact, assert in a read-opened east-profile screenshot (phase 29's viewpoint)
that gold fills only its quarter against the single-panel control, plus a
`SELFTEST_CORNERPILLAR` inverted leg to FAIL/EXIT:1. TDD red first (pure
corner-pillar box rule), patch bump, its own counterfactual.

## Slice 0.2.18 — the framed corner pillar wears its gold camo cut to its quarter (2026-12-13)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.18**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/cornerpillar/` (`gate.log`, `red.log`, `unit.log`,
`lint.log`, `lint2.log`, `package.log`, `package2.log`, `package3.log`,
`check-forwarded.log`, `check-fits.log`, `verify.log`, `e2e-main.log`, `e2e-main-keep.log`,
`e2e-selftest.log`, `e2e-main-flake29replace.log`, `e2e-main-flake29replace2.log`,
`e2e-main-flake30teleport.log`, `screens/` with `pixel-counts.log`); report
`var/migration/slice-framedblocks-cornerpillar.md`. Nothing is published by this slice —
the orchestrator appends 0.2.18 to the retained PR (#1946). Registry entry toml versions
were not edited by this slice.

### Gate first — verdicts with citations (`cornerpillar/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f`, pack jar
10.6.3 cross-checked for recipe/loot/lang:

- **Registration:** `common/FBContent.java:191` `BLOCK_FRAMED_CORNER_PILLAR`
  (`FramedCornerPillarBlock`, in `common/block/pillar/`).
- **Identity/properties:** `FramedCornerPillarBlock.createBlockStateDefinition`
  (`FramedCornerPillarBlock.java:28-31`) adds ONLY `FramedProperties.FACING_HOR`
  — facing only. Placement is `withHalfOrQuarterFacing` + `withWater`
  (`:34-38`); `shouldNotifyBlockEntityOfWrenchRotation` is `TriState.DEFAULT`
  (`:52-54`), so the PRIMARY wrench Y-rotates the facing and carrier-notifies
  the camo (`BlockUtils.rotate`, `:42-44`).
- **Shape (the corner-pillar box rule):** `CommonShapes.CORNER_PILLAR`
  (`api/shapes/CommonShapes.java:36-39`) — `Block.box(0,0,0,8,16,8)` for NORTH
  (the northwest quarter: first outer face north, its counter-clockwise
  neighbour west), turned by facing only (`CornerPillarShapes.java:19-20`
  keys states on `FACING_HOR` alone; `BlockType.java:90` names the generator).
  Note: the 0.2.17 Next-slice text paraphrased the box as `(0,0,8,8,16,16)`;
  the clone at `d048526f` reads `(0,0,0,8,16,8)`, and the clone wins — the
  turn mapping is this port's proven panel turn (north NW -> east NE, south
  SE, west SW).
- **Camo cut:** `TemplateSpecs.cornerPillar()` (`TemplateSpecs.java:97-102`) —
  the slab-edge template rotated Z R90, horizontally rotated by facing;
  registered at `client/FBClient.java:296`. The camo is cut to the same
  quarter box, which is exactly this port's `frame_boxes` pattern.
- **Recipes/loot/lang (jar):** `framed_corner_pillar` is `F/F` (2 framed
  cubes) to 4; loot drops itself; "Framed Corner Pillar" / "Pilar de Canto
  Emoldurado".

Pin verdicts per part (full text in `gate.log`): declared `facing`, tuple
shapes (one quarter box per facing), the shared frame block entity, the
`frame_boxes` camo cut, the wrench facing arm and the vanilla `F/F` recipe
are all present (the panel slice's surfaces), so the subset gates GREEN.
Not ported: the placement quarter-facing rule (template-default deviation,
as for every shape), waterlogging (the stone template carries no
`waterlogged`), and the standing `blocked(SpecialModelPart cut to frame
shape)` item preview (deviation 7; the corner pillar item draws its
quarter-box frame model).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_CORNER_PILLAR` joins `FRAMES` (13); `corner_pillar(facing)` in `frame_boxes` — the north-west quarter box turned by facing; `frame_wrench` gains the corner-pillar facing-turn + carrier (PRIMARY). 4 tests. |
| `src/lib.rs` | `framed_corner_pillar` added to the one frame block-entity type's block list (its `FrameItem` arrives via the FRAMES loop). Docs to thirteen frames. |
| content | `framed_corner_pillar` block fact (stone template, declared `facing`, default north, `occludes: false`, 4 shape values of the one quarter box), empty-model blockstate, quarter-box block model, item model + special item definition, loot, mineable/axe tag, creative tab, en/pt lang, recipe `F/F` to 4. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.18; description names the corner pillar and its two-cube craft. |
| `tools/e2e.sh` | phase 30 + `SELFTEST_CORNERPILLAR`; two harness fixes in earlier phases (below). |

### Deviations (recorded, not silent)

1. **Placement by template default, no quarter-facing rule.** A player-placed
   corner pillar takes the declared default (facing re-aimed by the template).
   Upstream's `withHalfOrQuarterFacing` (the targeted XZ quarter picks the
   facing) is not reproduced, as for every shape in this port; every facing
   state is settable by command/structure and draws through the same box
   (unit-tested; only south drawn in game).
2. **No waterlogging** (`withWater` upstream; the stone template carries no
   `waterlogged`), as for every shape in deviation 1.
3. **Fractional occlusion shapes not ported** (`occludes: false`; the
   collision box carries the visual shape), as for the panel family.
4. Deviation 1's list is updated by this slice: the corner pillar is no
   longer in it (the framed corner pillar ships); the straight pillar, the
   threeway corner pillars, the adjustable/divided double panels, the other
   double blocks and doors still are.

### TDD red → green

Red first (`cornerpillar/red.log`, forwarded `BUILD_LOCAL` unset): 4 new
tests against the missing API — 8 `FRAMED_CORNER_PILLAR` not-found errors,
`UNIT_EXIT:101`. Green: **115 passed** (111 carried + 4), `cargo fmt
--check` clean (first forwarded lint round showed one fmt diff in the new
test, applied from the diff), clippy `-D warnings` exit 0 (`unit.log`,
`lint2.log`).

### In game (phase 30, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks/cornerpillar/`)

Main legs `e2e-main.log` (canonical copy `framedblocks-e2e/e2e-launcher-cornerpillar.log`)
and `e2e-main-keep.log` (identical counts, screenshots kept): **PASS**,
`EXIT:0`, phases 1–30 in one run (doublepanel 29, framedpanel 28,
extendedpanel 27, slopepanel 26, slope 25, applicator 24, camoauthz 23 and
earlier legs green in the same run). Verbatim phase-30 readbacks:

```
== 30. the framed corner pillar wears its gold camo cut to its quarter, crafted from two framed cubes ==
  framed corner pillar grid result: framedblocks:framed_corner_pillar 4
  framed corner pillar state: framedblocks:framed_corner_pillar[facing=south]
  read: framedblocks camo 100 200 100 = none
  south viewpoint player: [100,200,102]
  corner pillar interact: {... "inventory_change":{"minecraft:gold_block":-1} ...}
  minecraft:gold_block before the corner pillar click: 3, after: 2
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  corner east profile: high-upper=1157 low-upper=0 low-lower=0 wide=8074 top-west=90 in cornerpillar-corner.png
  panelctrl east profile: high-upper=1157 low-upper=0 low-lower=0 wide=12013 top-west=217 in cornerpillar-panelctrl.png
  break: {... "drops":{"framedblocks:framed_corner_pillar":1,"minecraft:gold_block":1} ...}
```

The recipe crafts 4 corner pillars from 2 framed cubes (cube count asserted
consumed back to baseline); the exact-state corner pillar's block entity
reads `none`; a survival right click on its south face from the verified
south viewpoint `[100,200,102]` (feet x=100.8, east of centre, so the aim
ray crosses the south face inside the quarter) consumes exactly one gold
(parsed 3 to 2) and the readout parses
`minecraft:gold_block (item minecraft:gold_block)`. From phases 25-29's
east viewpoint (player `[102,200,100]`, south = image-left) the corner
pillar reads high-upper 1,157 with **both** north regions at 0 — its camo
fills only the south-east quarter — and its wide total 8,074 reads strictly
below the single framed panel control's 12,013 from the same viewpoint
(its top face and south face are the panel's halves; its top-west region
box reads 90 against the panel's 217). The break drops
`framed_corner_pillar` 1 + gold 1. Counterfactual:
`SELFTEST_CORNERPILLAR=1` (`e2e-selftest.log`) asserts the corner pillar's
upper-north region reached half its upper-south region (a full cube, which
it is not) -> **FAIL**, `EXIT:1`.

Vision (kept shots in `cornerpillar/screens/`, opened with `read`;
independent recount in `screens/pixel-counts.log` reproduces 1157/0/0/90
and 1157/0/0/217 exactly on the region boxes): `cornerpillar-corner.png`
shows a stubby gold chunk at centre-left — a short bright top square ending
halfway back, gold east face below, empty grey floor where the panel's
west half and the north half would be, gold readout in chat;
`cornerpillar-panelctrl.png` shows the thin gold panel slab with its bright
top strip extending the full depth. Vision and parsed counts agree on
both; no discrepancy.

Harness defects found and fixed (no production change beyond the corner
pillar): (1) phase 29's replacement leg failed twice on the panel recount
(`e2e-main-flake29replace.log`, `e2e-main-flake29replace2.log`): the
interact reply shows `framed_panel:-1` and the state replaced correctly,
but the break-leg ground panels were picked up at the north viewpoint
between the before/after counts (1 -> 2 measured); the leg now kills ground
item entities before counting, the phase-13 pattern. (2) Phase 30's first
south viewpoint teleported into the crafting table cell (101,200,102),
which pushed the player out to `[102,200,102]`
(`e2e-main-flake30teleport.log`); the legs now teleport to feet x=100.8 in
the player's own cell and verify `[100,200,102]`.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (forwarded, BUILD_LOCAL unset) | **115 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`lint.log` first round: one fmt diff in the new test, applied; `lint2.log` clean) |
| `cargo horizon-mod build` ×2 (forwarded, then scoped BUILD_LOCAL=1 after the logged forwarded check/fits failure at the exact step: CHECK against the stale root artefact and FITS_EXIT:2, target artefacts not synced remote) | **138,465 B**, sha256 `18349531d34e1b346dc2e54bb86f9d3294931f807f1b98d36c62b8284df2c8d6` (`package.log`, `package2.log`); a third scoped build is `cmp`-identical (`package3.log`, BUILD2_IDENTICAL) |
| `cargo horizon-mod check` / `fits --build 11cd443` (scoped, HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` (`check-fits.log`; forwarded logged in `check-forwarded.log`) |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 (`verify.log`) |
| in game, main (`e2e-main.log`, `e2e-main-keep.log`) | **PASS**, `EXIT:0` (phases 1–30, twice, identical phase-30 counts) |
| in game, `SELFTEST_CORNERPILLAR=1` (`e2e-selftest.log`) | **FAIL**, `EXIT:1` |
| `check-slice.py framedblocks --strict` / `check-e2e-logs.py framedblocks{,-e2e} --strict` | exit 0 / exit 0 (64 + 46 logs) |

Build-route record (2026-12-13 tightening): test/lint and the first package
build ran **forwarded** (`BUILD_LOCAL` unset, remote runner); the forwarded
check/fits step failed logged at the exact step (it checked the stale
0.2.17 root artefact remotely and fits exited 2 — target artefacts are not
synced remote), after which check/fits and the reproducibility builds ran
scoped `BUILD_LOCAL=1`. Slot status first: no framedblocks lease or waiter
was running (nothing to adopt, none duplicated; 5/5 running, 14 waiting).
Game legs ran `BUILD_LOCAL` unset via `launcher-game.sh` (first main leg
`--rebuild`; later legs reused the export).

Package sha256 changed: publishable **yes** — the orchestrator appends
0.2.18 to the retained PR (#1946); this slice does not publish.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| corner pillar recipe (2 framed cubes to 4) | `tested` | phase 30: grid result `framed_corner_pillar 4` parsed; cube count asserted consumed back to baseline |
| corner pillar block entity + exact state (south) | `tested` | phase 30: `ctl block` state parsed exact; readout `none` before camo |
| apply gold by right click (survival, exactly 1 consumed) | `tested` | phase 30: count parsed 3 to 2 from the verified south viewpoint; readout `= minecraft:gold_block (item minecraft:gold_block)` |
| camo drawn cut to its quarter (east profile vs single panel) | `tested` | phase 30: corner 1157/0/0 wide=8074 (both north regions asserted at most 35% of high; wide asserted strictly below the panel control's 12013) vs panel control 1157/0/0 wide=12013; screenshots read, recount exact; `SELFTEST_CORNERPILLAR` fails |
| break drops corner pillar + camo | `tested` | phase 30: drops parsed (`framed_corner_pillar` 1 + gold 1) |
| corner-pillar boxes for all facings (east/west turns) | `unit-tested only` | runtime tests (north exact + volume, south/east/west turns, wrench); only south drawn in game |
| wrench PRIMARY turn + carrier on a corner pillar | `unit-tested only` | `frame_wrench` corner-pillar test; no in-game wrench leg this slice |
| placement quarter-facing rule (`withHalfOrQuarterFacing`) | `not ported` (deviation 1) | gate U6; template default only |
| fractional occlusion shapes | `not ported` (deviation 3) | collision box carried with `occludes: false` |
| waterlogging | `not ported` | gate; deviation 2 |
| corner pillar item camo preview (cut to shape) | `blocked(SpecialModelPart cut to frame shape)` | deviation 7; item draws its quarter-box frame model |
| everything from the 0.2.17 tables | unchanged | phases 1–29 green in the same run (doublepanel 29, framedpanel 28, extendedpanel 27, slopepanel 26, slope 25, applicator 24, camoauthz 23 incl.) |

### Changelog for the resubmission

> Version 0.2.18 (supersedes 0.2.17). The framed corner pillar ships: the
> quarter box turned by facing (facing only — upstream's
> `CommonShapes.CORNER_PILLAR`, the northwest quarter for north), its camo
> drawn cut to that quarter, with the same block entity, hammer removal,
> wrench turns carrier-rotating the camo, off-hand application and break
> returns as the other frames, crafted from two framed cubes into four
> corner pillars. Its facing state is declared in content; a crafted or
> placed corner pillar takes the template default facing, and the wrench
> turns it. `src/runtime.rs` gains the corner-pillar box (4 tests, 115
> total); the package is 138,465 B, sha256
> `18349531d34e1b346dc2e54bb86f9d3294931f807f1b98d36c62b8284df2c8d6`.

## Next slice

The **framed pillar** (deep tier), from deviation 1's remaining list (the
straight pillar is the next pillar registration after the corner pillar):
`FBContent.java:278` `BLOCK_FRAMED_PILLAR` (`FramedPillarBlock`,
`common/block/pillar/FramedPillarBlock.java`) with
`BlockType.FRAMED_PILLAR` (`BlockType.java:177`, `PillarShapes.PILLAR`) and
`TemplateSpecs.PILLAR` (`createAxisSpec`, `TemplateSpecs.java:68`). Gate
first on its properties/shape/camo template with file:line verdicts — its
state adds `BlockStateProperties.AXIS` (`FramedPillarBlock.java:38-41`), the
wrench cycles the axis in both modes (`:51-53`), placement sets the axis
from the clicked face (`:43-49`), and its jar recipe is shapeless (1 framed
corner pillar -> 1 framed pillar, just unblocked by this slice) — then on
the pin surfaces (declared `axis` property, tuple shapes, shared frame
block entity — all proved by the corner-pillar slice; the axis cycle in
`frame_wrench` is new work, the carrier rotation for axis camos already
exists). Why it fits the tier: same carrier and box-cut renderer, one axis
box as the only new geometry, and it continues the pillar family this slice
started. The in-game assertion that would prove it: shapeless-craft the
framed pillar from a framed corner pillar (ingredient consumed parsed),
place it by exact state, apply gold, read the camo back parsed exact,
assert in a read-opened east-profile screenshot (phase 30's viewpoint) that
gold fills the pillar's full-height box against the corner-pillar control
from the same viewpoint, plus a `SELFTEST_PILLAR` inverted leg ->
`FAIL`/`EXIT:1`. TDD red first (pure pillar axis-box rule), patch bump, its
own counterfactual.

## Slice 0.2.19 — the framed pillar wears its gold camo cut to its central column (2026-12-13/14)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.19**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/pillar/` (`gate.log`, `red.log`, `unit.log`,
`unit2.log`, `lint.log`, `lint2.log`, `lint3.log`, `package.log`, `package2.log`,
`package3.log`, `package4.log`, `check-forwarded.log`, `check-forwarded2.log`,
`check-fits.log`, `verify.log`, `e2e-main-keep.log`, `e2e-main2-keep.log`,
`e2e-main3-keep.log`, `e2e-main.log`, `e2e-main4-keep.log`, `e2e-selftest.log`,
`screens/` with `pixel-counts.log`); report
`var/migration/slice-framedblocks-pillar.md`. Nothing is published by this slice —
the orchestrator appends 0.2.19 to the retained PR (#1946). Registry entry toml versions
were not edited by this slice.

**Adoption record.** The first pillar agent died mid-work (`state=error`) after the
gate, TDD red, the unit/lint/package/check legs and a first main game leg. This
finish-only adoption verified that on-disk state first (gate GREEN, version 0.2.19,
package 142,660 B sha256 `6ef039f7…2fdf2d3`, 119 unit tests), adopted it without
redoing the gate or the Rust code, and found the first main leg red at phase 31
(`e2e-main-keep.log`: `framed pillar grid result: null null`, FAIL, EXIT:1). The
fixes below are the only production/harness changes made during adoption.

### Gate first — verdicts with citations (`pillar/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f`, pack jar
10.6.3 cross-checked for recipe/loot/lang:

- **Registration:** `common/FBContent.java:278` `BLOCK_FRAMED_PILLAR`
  (`FramedPillarBlock::new`, `BlockType.FRAMED_PILLAR`; the same class is used
  for `FRAMED_POST` at `:282`, not this slice).
- **Identity/properties:** `FramedPillarBlock.createBlockStateDefinition`
  (`FramedPillarBlock.java:37-40`) adds ONLY `BlockStateProperties.AXIS`.
- **Placement axis from face:** `:43-49` sets `AXIS` from the clicked face
  (`getClickedFace().getAxis()`).
- **Wrench axis cycle:** `:52-55` cycles `AXIS` in both directions/modes
  (x→y→z→x); no block-entity notification override, so the camo does not
  rotate (`IFramedBlock.java:568-570` default).
- **Shape:** `BlockType.java:177` `PillarShapes.PILLAR`
  (`PillarShapes.java:15,21-24,30-32`): the central 8x8 column
  (min 4, max 12) spanning the full block along its axis, keyed on AXIS.
- **Camo cut:** `TemplateSpecs.java:68` `PILLAR = createAxisSpec(...)` — the
  camo is cut to the same axis box; item model source axis is Y (`:68-70`).
- **Recipes (jar):** `framed_pillar` shapeless 1 framed corner pillar to 1
  framed pillar (`FramedRecipeProvider.java:805-807`), and the reverse
  (`:810-812`). Loot drops itself; framing-saw recipe not carried, as for
  every frame.

Pin verdicts per part (full text in `gate.log`): declared `axis`, tuple
shapes, the shared frame block entity, the `frame_boxes` camo cut, the new
wrench cycle arm, the placement-axis glue (`OnBlockPlacedByEvent` face to
`set_block_property`) and both shapeless recipes are all present, so the
subset gated GREEN. Not ported: structural Rotation X/Z swap (no pin surface
gated), waterlogging, the framing-saw recipe, and the standing
`blocked(SpecialModelPart cut to frame shape)` item preview (deviation 7).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` (adopted) | `FRAMED_PILLAR` joins `FRAMES` (14); `pillar(axis)` in `frame_boxes` — the central column per axis; `pillar_axis_for_face` pure rule; `frame_wrench` gains the pillar axis cycle with carrier `None`. 4 tests. |
| `src/lib.rs` (adopted) | `framed_pillar` added to the one frame block-entity type's block list; placement glue sets `axis` from the clicked face for a placed pillar. |
| content (adopted) | `framed_pillar` block fact (stone template, declared `axis`, default y, `occludes: false`, 3 shape values of the one column box), blockstate/model/item model + definition, loot, mineable/axe tag, creative tab, en/pt lang, both shapeless recipes. |
| `data/framedblocks/recipe/framed_pillar.json`, `framed_corner_pillar_from_pillar.json` (adoption fix) | Ingredients in the vanilla 26.3 string form (`"framedblocks:framed_corner_pillar"`), not the object form (`{"item": ...}`) the first agent shipped. The pin's `Ingredient::parse` fails an object without a `type` key (`ingredient_parser.rs:12-16,192`), so both shapeless recipes were silently dropped at load and the phase-31 craft read `null null`. 264 other ports' shapeless recipes use the string form. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.19; description names the pillar and its shapeless craft. |
| `tools/e2e.sh` (adoption fixes) | Phase 31 + `SELFTEST_PILLAR`; reverse-recipe assertion corrected to pillars-1 (the crafted pillar is consumed from the inventory it was counted in); east-profile boxes moved from phases 25-30's top-face strips (which read 0/0 on the pillar) onto its east face (south half x 0.46-0.50, north half x 0.50-0.54, y 0.26-0.45). |

### Deviations (recorded, not silent)

1. **Structural rotation not ported.** Upstream's `rotate(state, Rotation)`
   swaps X/Z axis under a 90-degree Y turn (`FramedPillarBlock.java:58-65`); no pin
   surface was gated for template rotation, so only the wrench axis cycle
   (the player-visible rotation) is reproduced.
2. **No waterlogging** (`withWater` upstream; the stone template carries no
   `waterlogged`), as for every shape.
3. **Fractional occlusion shapes not ported** (`occludes: false`; the
   collision box carries the visual shape), as for the panel family.
4. Deviation 1's list is updated by this slice: the straight pillar is no
   longer in it (the framed pillar ships, with its placement-axis rule
   ported — unlike the facing templates); the threeway corner pillars, the
   framed post, the adjustable/divided double panels, the other double
   blocks and doors still are.

### TDD red to green

Red first (`pillar/red.log`, forwarded `BUILD_LOCAL` unset): new tests against
the missing API — `FRAMED_PILLAR` / `pillar_axis_for_face` not-found errors
(17 errors, exit 101). Green: **119 passed** (115 carried + 4; `unit.log`
adopted, `unit2.log` re-run forwarded during adoption), `cargo fmt --check`
clean and clippy `-D warnings` exit 0 (`lint.log` first round: one fmt diff,
applied; `lint2.log`, `lint3.log` clean).

### In game (phase 31, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks/pillar/`)

Main leg `e2e-main4-keep.log` (canonical copy `e2e-main.log`): **PASS**,
`EXIT:0`, phases 1-31 in one run (cornerpillar 30, doublepanel 29,
framedpanel 28, extendedpanel 27, slopepanel 26, slope 25, applicator 24,
camoauthz 23 and earlier legs green in the same run). Verbatim phase-31
readbacks:

```
== 31. the framed pillar wears its gold camo cut to its central column, crafted shapelessly from a framed corner pillar ==
  framed pillar grid result: framedblocks:framed_pillar 1
  framed corner pillar (reverse) grid result: framedblocks:framed_corner_pillar 1
  framed pillar state: framedblocks:framed_pillar[axis=y]
  read: framedblocks camo 100 200 100 = none
  south viewpoint player: [100,200,102]
  pillar interact: {... "inventory_change":{"minecraft:gold_block":-1} ...}
  minecraft:gold_block before the pillar click: 3, after: 2
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  framed pillar after the wrench click: framedblocks:framed_pillar[axis=z]
  framed pillar after the sneaking wrench click: framedblocks:framed_pillar[axis=x]
  framed pillar after the second wrench click: framedblocks:framed_pillar[axis=y]
  placed framed pillar state: framedblocks:framed_pillar[axis=x]
  pillar east profile: high-upper=1126 low-upper=1104 low-lower=0 mid-upper=0 wide=6372 top-west=0 in pillar-pillar.png
  cornerctrl east profile: high-upper=2518 low-upper=0 low-lower=0 mid-upper=670 wide=8065 top-west=90 in pillar-cornerctrl.png
  break: {... "drops":{"framedblocks:framed_pillar":1,"minecraft:gold_block":1} ...}
```

Both shapeless directions craft 1-for-1 with the ingredient consumed parsed
(forward: corner pillar back to baseline, pillar +1; reverse: pillar 1 to 0,
corner pillar +1). The exact-state axis=y pillar's block entity reads `none`;
a survival right click from the verified south viewpoint `[100,200,102]`
consumes exactly one gold (parsed 3 to 2) and the readout parses
`minecraft:gold_block (item minecraft:gold_block)`. The wrench cycles the
axis y to z (plain click), z to x (sneaking click, same direction), x to y, with the
gold readout unchanged throughout (no carrier rotation, per upstream). A
pillar placed against a stone block's east face takes `axis=x` off the y
default (`placed framed pillar state: framedblocks:framed_pillar[axis=x]`),
its block entity reading `none`. From phases 25-30's east viewpoint (player
`[102,200,100]`, south = image-left), the pillar's east face fills both
halves in the centred front-face boxes (south 1,126 / north 1,104) against
the south corner-pillar control from the same viewpoint filling only its
south half (2,518 / 0): the north differential proves the central column,
not the view. The break drops `framed_pillar` 1 + gold 1. Counterfactual:
`SELFTEST_PILLAR=1` (`e2e-selftest.log`, identical counts 1126/1104) asserts
the pillar's north half stayed empty like a corner pillar's -> **FAIL**,
`EXIT:1`.

Vision (kept shots in `pillar/screens/`, opened with `read`; independent
recount in `screens/pixel-counts.log` reproduces 1126/1104/6372 and
2518/0/8065 exactly): `pillar-pillar.png` shows a narrow full-height gold
column dead centre — bright top square, gold front face spanning both
halves — with grey floor either side and the gold readout in chat;
`pillar-cornerctrl.png` shows the wider gold chunk shifted to the south
(its top extends left, its front face ends at the centre and the north half
is grey floor). Vision and parsed counts agree on both; no discrepancy.

Defects found during adoption and fixed (red evidence kept): (1) the shipped
shapeless recipes used object ingredients, which the pin drops at load —
phase 31 read `null null` (`e2e-main-keep.log`, the adopted first leg);
fixed to the string form, both directions then craft in game. (2) The
reverse-recipe assertion expected the pillar count to survive its own craft
(`e2e-main2-keep.log`: grid result correct, `before 1, now 0`); corrected to
pillars-1. (3) The east-profile boxes inherited from the panel phases sat on
the top face and read 0/0 on the centred column (`e2e-main3-keep.log`, wide
still 7,297); moved onto the east face (south 1,126 / north 1,104 on the
same kept shot).

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (forwarded, BUILD_LOCAL unset) | **119 passed**, 0 failed (`unit.log` adopted; `unit2.log` re-run forwarded) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`lint.log` first round: one fmt diff, applied; `lint2.log`, `lint3.log` clean, LINT_EXIT:0) |
| `cargo horizon-mod build` x2 (forwarded, BUILD_LOCAL unset) | **142,648 B**, sha256 `b5c1c7acdc264a8751e6ad6358d51f26c62a567a1508b44332dfe0e8725b14e8` both times (`package3.log`, `package4.log`); delivered root bytes are the build output copied to the port root |
| `cargo horizon-mod check` / `fits --build 11cd443` (forwarded first, HORIZON_SDK_BASE set) | `CHECK_EXIT:0` / `FITS_EXIT:0` on the new root bytes (`check-forwarded2.log`); the adopted pre-fix bytes also passed locally (`check-fits.log` on `6ef039f7...`; forwarded attempt `check-forwarded.log` FITS_EXIT:2 on the then-stale 0.2.18 root) |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 (`verify.log`) |
| in game, main (`e2e-main4-keep.log`, canonical `e2e-main.log`) | **PASS**, `EXIT:0` (phases 1-31) |
| in game, `SELFTEST_PILLAR=1` (`e2e-selftest.log`) | **FAIL**, `EXIT:1` |
| `check-slice.py framedblocks --strict` / `check-e2e-logs.py framedblocks{,-e2e} --strict` | exit 0 / exit 0 (re-run fresh after this section; counts in the slice report) |

Build-route record (2026-12-13 tightening): test/lint and both package builds
ran **forwarded** (`BUILD_LOCAL` unset, remote runner) and check/fits ran
forwarded first on the copied root artefact — no scoped `BUILD_LOCAL=1` step
was needed in adoption (the adopted `check-fits.log` from the first agent was
scoped after its forwarded FITS_EXIT:2). Slot status first at adoption: no
framedblocks lease or waiter was running (nothing to adopt, none duplicated;
5/5 running, 9 waiting). Game legs ran `BUILD_LOCAL` unset via
`launcher-game.sh` (main legs `--rebuild` for the fixed recipe, reuse after).

Package sha256 changed during adoption: publishable **yes** — the
orchestrator appends 0.2.19 to the retained PR (#1946); this slice does not
publish.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| pillar shapeless recipe (1 corner pillar to 1 pillar) | `tested` | phase 31: grid result `framed_pillar 1` parsed; corner count asserted back to baseline |
| reverse shapeless (1 pillar to 1 corner pillar) | `tested` | phase 31: grid result `framed_corner_pillar 1`; pillar count asserted 1 to 0, corner +1 |
| pillar block entity + exact state (axis=y) | `tested` | phase 31: `ctl block` state parsed exact; readout `none` before camo |
| apply gold by right click (survival, exactly 1 consumed) | `tested` | phase 31: count parsed 3 to 2 from the verified south viewpoint; readout `= minecraft:gold_block (item minecraft:gold_block)` |
| wrench axis cycle y to z to x to y, camo untouched | `tested` | phase 31: states parsed exact after plain, sneaking and plain clicks; gold readout unchanged each time |
| placement axis from clicked face (east to x) | `tested` | phase 31: placed state `axis=x` parsed exact from `[101,200,100]`; readout `none` |
| camo drawn cut to its central column (east face vs corner control) | `tested` | phase 31: pillar south/north front halves 1126/1104 wide=6372 vs corner control 2518/0 wide=8065; screenshots read, recount exact; `SELFTEST_PILLAR` fails |
| break drops pillar + camo | `tested` | phase 31: drops parsed (`framed_pillar` 1 + gold 1) |
| pillar boxes for all axes (x/z turns) | `unit-tested only` | runtime tests (per-axis exact boxes + volume); axis=y drawn in game, axis=x placed, axis=z reached by wrench |
| structural Rotation X/Z swap | `not ported` (deviation 1) | gate U7; no pin surface gated |
| fractional occlusion shapes | `not ported` (deviation 3) | collision box carried with `occludes: false` |
| waterlogging | `not ported` | gate; deviation 2 |
| pillar item camo preview (cut to shape) | `blocked(SpecialModelPart cut to frame shape)` | deviation 7; item draws its axis=Y frame model |
| framing-saw pillar recipe | `not ported` | gate U10; no framing-saw recipe type anywhere in the package |
| everything from the 0.2.18 tables | unchanged | phases 1-30 green in the same run (cornerpillar 30, doublepanel 29, framedpanel 28, extendedpanel 27, slopepanel 26 incl.) |

### Changelog for the resubmission

> Version 0.2.19 (supersedes 0.2.18). The framed pillar ships: the central
> 8x8 column along its axis (axis only — upstream's `PillarShapes.PILLAR`),
> its camo drawn cut to that column, its axis taken from the clicked face
> on placement and cycled by the wrench in both spins without touching the
> camo, with the same block entity, hammer removal, off-hand application
> and break returns as the other frames, crafted shapelessly from one
> framed corner pillar (and back). `src/runtime.rs` gains the pillar box,
> the face-to-axis rule and the wrench arm (4 tests, 119 total); the
> package is 142,648 B, sha256
> `b5c1c7acdc264a8751e6ad6358d51f26c62a567a1508b44332dfe0e8725b14e8`.

## Next slice

The **framed post** (deep tier), from deviation 1's remaining list and the
next registration after the pillar: `FBContent.java:282` `FRAMED_POST`
(same `FramedPillarBlock` class as the pillar, `BlockType.FRAMED_POST`).
Gate first on its shape/template/recipe with file:line verdicts — its state
is expected to reuse the AXIS property, placement-axis and wrench-cycle
rules gated for the pillar (`FramedPillarBlock.java:37-55`), with its own
box (the post's `BlockType` shape generator) and jar recipe to confirm —
then on the pin surfaces (declared `axis`, tuple shapes, shared frame
block entity — all proved by the pillar slice). Why it fits the tier: same
carrier, box-cut renderer and axis rules, one new box as the only new
geometry, and it continues the pillar family this slice started. The
in-game assertion that would prove it: craft the framed post per its gated
jar recipe (ingredient consumed parsed), place it by exact state, apply
gold, read the camo back parsed exact, cycle its axis with the wrench
parsed exact, assert in a read-opened east-profile screenshot (phase 31's
viewpoint) that gold fills the post's box against the framed pillar
control from the same viewpoint, plus a `SELFTEST_POST` inverted leg to
`FAIL`/`EXIT:1`. TDD red first (pure post box rule), patch bump, its own
counterfactual.

## Slice 0.2.20 — the blueprint stamp consumes one camo item in survival (PR #1946 item 5 fix, 2026-12-14)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.20**
(real behaviour change: the package bytes changed). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/blueprintconsume/` (`gate.log`, `red.log`,
`unit.log`, `lint.log`, `lint2.log`, `package.log`, `package2.log`, `check-fits.log`,
`check-fits-scoped.log`, `verify.log`, `e2e-main.log`, `e2e-main-keep.log`,
`e2e-selftest.log`, `screens/blueprintconsume-stamped.png`); report
`var/migration/slice-framedblocks-blueprintconsume.md`. Nothing is published by this
slice — the orchestrator appends 0.2.20 to the retained PR (#1946) **and performs the
entry surgery this fix needs: drop the pre-fix versions 0.2.10..0.2.19 and the revoked
0.2.2 from the registry entry** (all of them stamp for free in survival). Registry entry
toml versions were not edited by this slice.

### The defect (PR #1946 review item 5, re-grepped at delivered 0.2.19)

The blueprint's plain-click Apply stamped the copied camo and consumed nothing:
`src/lib.rs:967-977` at 0.2.19 (`write_camo(...).then_some(SuccessServer)`, no
`consume_one`, no inventory decrement — the same defect the reviewer cited at
`src/lib.rs:744-753` in 0.2.16). Stamp a frame, break it, and the frame plus the camo
item both come back: unlimited survival duplication of any camo-copyable item. The
comment at `src/runtime.rs:1355-1358` (cited as `:1102-1103` at 0.2.16, lines shifted
since) falsely stated the blueprint route consumes the item it stores: "the item
routes (right click, off hand, blueprint) are untouched — they consume the item they
store." Both are fixed here.

### Gate first — verdicts with citations (`blueprintconsume/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f`:

- **Refusal before apply:** `common/item/FramedBlueprintItem.java:137-139,144-184` —
  `checkMissingMaterials` runs before `tryPlace`; creative (`instabuild`, `:145-148`)
  always passes; survival refuses when `Inventory.countItem(item)` is below the
  required material count (`:167-170`), materials being the copied block item
  (`:250`) plus the merged camo drop stacks (`:252`, `:275-300`).
- **Consume after success, survival only:** `:195-236` — only on a consuming result,
  server-side, and only when not `instabuild` (`:201-203`), `consumeItems` shrinks
  matching inventory stacks by the material counts. One camo = one item.
- **No-item camo is free:** `:279-281` skips empty `dropCamo` stacks, so a camo whose
  block has no drop item costs no inventory item.
- **Port subset:** this port stamps the clicked existing frame (0.2.10 deviation 1),
  so the copied frame's block item is not a material here — the frame already stands.
  The camo item is the material: exactly one in survival, creative exempt, refused
  when none is held. A copied-empty Clear carries no camo material and stays free.

Pin/current-code verdicts (full text in `gate.log`): every other `write_camo` site
consumes its item already (held apply, panel replacement, off-hand placement,
applicator internal stack) or is operator-gated (command write); the blueprint Apply
was the only dupe. The inventory surfaces are present and in-game-proved at this pin:
`PlayerRef::inventory_slots` / `set_inventory_slot` (`src/lib.rs:1505,1516,1558,1579`),
`take_count_from_inventory` (`src/lib.rs:1546`, the applicator undo route),
`PlayerRef::is_creative`, and the applicator's write-then-clear rollback
(`src/lib.rs:1202-1210`). No `blocked(<symbol>)` was needed; the entry-drop fallback
did not apply.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `BlueprintConsume::{StampFree, ConsumeOne, Refuse}` + `blueprint_consume(creative, item, held)` — creative or no-item free, survival with held >= 1 consumes one, survival with none held refuses. The false `may_write_camo_by_command` comment corrected: the blueprint consumes one matching camo item from the inventory, it does not store the held stack. 3 tests. |
| `src/lib.rs` | Blueprint Apply/Camo branch: count the camo item in the main inventory, apply the pure rule, refuse (return `None`, frame untouched) when unavailable, otherwise stamp then take exactly one via new `take_one_from_inventory` (clearing the stamp again if the take fails, the applicator rollback pattern). New `inventory_count_of` helper over `inventory_slots`. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.20; description states the stamp's survival cost and creative exemption. |
| `tools/e2e.sh` | Phase 21 now gives the camo items its stamp consumes and asserts 3 to 2 parsed; new phase 32 (survival consume, survival refusal, creative free) + `SELFTEST_BLUEPRINT_CONSUME`. |

### Deviations (recorded, not silent)

1. **0.2.10 deviation 1 is superseded for the camo item.** "This port stamps the
   clicked frame and consumes nothing" no longer holds: a survival camo stamp
   consumes exactly one matching camo item and is refused without one. What remains
   of that deviation: upstream places a new block and also consumes the copied
   frame's block item; this port still stamps the existing frame and does not
   consume a frame item.
2. **The count/take scan covers the main inventory slots** (`inventory_slots`, the
   `take_count_from_inventory` precedent). A camo stack held only in the off hand is
   not counted, so a stamp that upstream would allow from an off-hand stack is
   refused here until the item moves into the main inventory.
3. **A camo with no item id stamps free in survival** (upstream's empty-drop skip):
   it also returns no item on break, so there is no duplication vector.

### TDD red → green

Red first (`blueprintconsume/red.log`, forwarded `BUILD_LOCAL` unset): 3 new tests
against the missing `blueprint_consume`/`BlueprintConsume` — 12 errors, `UNIT_EXIT:101`.
The tests pin the duplication directly: survival with the camo held must consume one,
with none held must refuse — the pre-fix code did neither. Green: **122 passed**
(119 carried + 3), `cargo fmt --check` clean (first forwarded lint round showed fmt
diffs in the new code only, applied from the diff), clippy `-D warnings` exit 0
(`lint.log`, `lint2.log`).

### In game (phase 32, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks/blueprintconsume/`)

Main leg `e2e-main.log` (canonical copy of `e2e-main-keep.log`): **PASS**, `EXIT:0`,
phases 1–32 in one run (pillar 31, cornerpillar 30, doublepanel 29, framedpanel 28,
extendedpanel 27, slopepanel 26, slope 25, applicator 24, camoauthz 23, blueprint 21
and earlier legs green in the same run). Verbatim phase-32 and phase-21 readbacks:

```
== 32. the blueprint stamp consumes exactly one matching camo item in survival, refuses without one, and is free in creative ==
  minecraft:gold_block held for the stamp: 3
  minecraft:gold_block before the survival stamp: 4
  minecraft:gold_block after the survival stamp: 3
  gold pixels in blueprintconsume-stamped.png: 65007
  refusal parsed: readout = none, emerald_block held = 0, frame unchanged
  creative stamp parsed: readout = minecraft:emerald_block, emerald_block held = 0
```

Phase 21's stamp now reads `minecraft:gold_block before the blueprint stamp: 3` /
`after: 2`. Phase 32's setup count was 3 at give time and 4 at stamp time (a ground
gold item from phase 31's break was picked up during the copy waits); the assertion
is the relative before/after parsed around the stamp — exactly one consumed, readout
`= minecraft:gold_block (item minecraft:gold_block)`, frame state unchanged. The
refusal leg copies an emerald camo with 0 emerald held: the click leaves the empty
cube at `= none` (parsed), the frame state unchanged, the emerald count still 0. The
creative leg stamps the same emerald copy with 0 held: it lands (readout parsed
emerald) and consumes nothing. Counterfactual: `SELFTEST_BLUEPRINT_CONSUME=1`
(`e2e-selftest.log`) asserts the camo count unchanged by the stamp -> **FAIL**,
`EXIT:1` (parsed 3 to 2 in that leg).

Vision (kept shot `screens/blueprintconsume-stamped.png`, opened with `read`): the
previously empty framed cube draws as a solid gold block, the chat readout in frame
reads `framedblocks camo 100 200 100 = minecraft:gold_block (item
minecraft:gold_block)`, and the hotbar shows the gold stack at 3 with the blueprint in
the first slot — vision agrees with the parsed 4 to 3; the in-script colour count is
65,007 gold pixels (asserted >= 3,000). No discrepancy.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (forwarded, BUILD_LOCAL unset) | **122 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`lint.log` first round: fmt diffs in new code only, applied; `lint2.log` clean, LINT_EXIT:0) |
| `cargo horizon-mod build` ×2 (forwarded, BUILD_LOCAL unset) | **144,378 B**, sha256 `7f7c289c2444e408b992f5008a18915d19b35822a426c758b01c7bac29ba7b98` both times, byte-identical (`package.log`, `package2.log`); delivered root bytes are the build output copied to the port root |
| `cargo horizon-mod check` (forwarded, HORIZON_SDK_BASE set) | `CHECK_EXIT:0` on the 0.2.20 root bytes (`check-fits.log`: `framedblocks 0.2.20 (native-mod, format native-1/11cd4438f756aa5ed1fb90802dfde0cf7a9e38be/e59da9094f0c2fdda6c627fe9eff22dec6a906f0, for 26.3)`, 144378 bytes, sha256 `7f7c289c...`) |
| `cargo horizon-mod fits --build 11cd443` (forwarded first, then scoped BUILD_LOCAL=1) | forwarded failed logged at the exact step: `error: no SDK release for a build starting 11cd443`, `FITS_EXIT:2` (`check-fits.log`); scoped re-run `11cd443  made for`, `FITS_EXIT:0` (`check-fits-scoped.log`) |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 (`verify.log`) |
| in game, main (`e2e-main.log`) | **PASS**, `EXIT:0` (phases 1–32) |
| in game, `SELFTEST_BLUEPRINT_CONSUME=1` (`e2e-selftest.log`) | **FAIL**, `EXIT:1` |
| `check-slice.py framedblocks --strict` / `check-e2e-logs.py framedblocks{,-e2e} --strict` | re-run fresh after this section; counts in the slice report |

Build-route record (2026-12-13 tightening): test/lint, both package builds and the
forwarded check ran **forwarded** (`BUILD_LOCAL` unset); the forwarded fits step
failed logged at the exact step (remote runner has no SDK release for 11cd443,
above), after which fits ran scoped `BUILD_LOCAL=1` with `HORIZON_SDK_BASE` set —
the only scoped step. Slot status first: no framedblocks lease or waiter was running
(nothing to adopt, none duplicated; 5/5 running, 16 waiting). Game legs ran
`BUILD_LOCAL` unset via `launcher-game.sh` (main leg `--rebuild`; selftest leg reused
the export).

Package sha256 changed: publishable **yes** — the orchestrator appends 0.2.20 to the
retained PR (#1946) and drops the pre-fix entry versions (0.2.10..0.2.19 and the
revoked 0.2.2); this slice does not publish and did not edit the entry.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| survival blueprint stamp consumes exactly 1 camo item | `tested` | phase 32: counts parsed 4 to 3 around the stamp (3 to 2 in the selftest leg and in phase 21); readout `= minecraft:gold_block (item minecraft:gold_block)`; screenshot read, 65,007 gold px; `SELFTEST_BLUEPRINT_CONSUME` fails |
| survival stamp with no matching camo held refused | `tested` | phase 32: emerald copy, 0 held parsed; readout stays `= none`, frame state `framed_cube` unchanged, emerald count still 0 |
| creative blueprint stamp consumes 0 | `tested` | phase 32: same emerald copy in creative lands, readout parsed emerald, held stays 0 |
| copied-empty blueprint clears (free) | `tested` | phase 21 leg unchanged, green in the same run |
| camo with no item stamps free | `unit-tested only` | `blueprint_consume` None/empty -> StampFree tests; no in-game no-item camo leg |
| off-hand-held camo item counted for a stamp | `not ported` (deviation 2) | main-inventory scan only, the `take_count_from_inventory` precedent |
| upstream place-a-new-block apply + frame-item material | `not ported` | 0.2.10 deviation 1 remainder (deviation 1 above); stamp-on-frame instead |
| blueprint/applicator on a double panel | `blocked(BlueprintData camo list)` | unchanged (gate C6); clicks pass untouched |
| everything from the 0.2.19 tables | unchanged | phases 1–31 green in the same run (pillar 31, cornerpillar 30, doublepanel 29, framedpanel 28, extendedpanel 27, slopepanel 26, slope 25, applicator 24, camoauthz 23, blueprint 21 incl.) |

### Changelog for the resubmission

> Version 0.2.20 (supersedes 0.2.19). Review fix (PR #1946 item 5): the framed
> blueprint's stamp now consumes its camo. In survival, stamping a copied camo
> takes exactly one matching camo item from your inventory, and with none held
> the stamp is refused and the frame is left unchanged; in creative the stamp is
> free, as upstream. Before this version a survival player could stamp any copied
> camo onto a frame for free and break it back into an item without limit — the
> pre-fix versions 0.2.10 to 0.2.19 (and the revoked 0.2.2) are dropped from the
> entry by the maintainer. `src/runtime.rs` gains the `blueprint_consume` rule
> (3 tests, 122 total) and its false comment is corrected; the package is
> 144,378 B, sha256
> `7f7c289c2444e408b992f5008a18915d19b35822a426c758b01c7bac29ba7b98`.

## Next slice

The **framed post** (deep tier), from deviation 1's remaining list and the next
registration after the pillar: `FBContent.java:282` `FRAMED_POST` (same
`FramedPillarBlock` class as the pillar, `BlockType.FRAMED_POST`). Gate first on
its shape/template/recipe with file:line verdicts — its state is expected to
reuse the AXIS property, placement-axis and wrench-cycle rules gated for the
pillar (`FramedPillarBlock.java:37-55`), with its own box (the post's `BlockType`
shape generator) and jar recipe to confirm — then on the pin surfaces (declared
`axis`, tuple shapes, shared frame block entity — all proved by the pillar
slice). Why it fits the tier: same carrier, box-cut renderer and axis rules, one
new box as the only new geometry, and it continues the pillar family the pillar
slice started. The in-game assertion that would prove it: craft the framed post
per its gated jar recipe (ingredient consumed parsed), place it by exact state,
apply gold, read the camo back parsed exact, cycle its axis with the wrench
parsed exact, assert in a read-opened east-profile screenshot (phase 31's
viewpoint) that gold fills the post's box against the framed pillar control from
the same viewpoint, plus a `SELFTEST_POST` inverted leg to `FAIL`/`EXIT:1`. TDD
red first (pure post box rule), patch bump, its own counterfactual.

## Slice 0.2.21 — the framed post wears its gold camo cut to its narrow column (2026-12-14)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.21**
(real behaviour change: the package bytes changed; verified unused before the bump —
the port was at 0.2.20, and the only other `0.2.21` in the tree is an unrelated
dependency in the SDK/target caches). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/post/` (`gate.log`, `red.log`, `unit.log`,
`lint.log`, `lint2.log`, `package.log`, `package2.log`, `check-fits.log`,
`check-fits-scoped.log`, `verify.log`, `e2e-main-keep.log`, `e2e-main.log`,
`e2e-selftest.log`, `screens/post-post.png`, `screens/post-pillarctrl.png`,
`screens/pixel-counts.log`); report `var/migration/slice-framedblocks-post.md`.
Nothing is published by this slice — 0.2.20 was just published and its entry surgery
done by the orchestrator (PR #1946); the publisher appends 0.2.21. Registry entry
toml versions were not edited by this slice.

### Gate first — verdicts with citations (`post/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f`, pack jar
10.6.3 cross-checked for recipe/loot/lang:

- **Registration VERIFIED, same class (read, not assumed):**
  `common/FBContent.java:282` `BLOCK_FRAMED_POST`
  (`FramedPillarBlock::new`, `BlockType.FRAMED_POST`) — the identical
  constructor reference as `FRAMED_PILLAR` at `:278`.
- **Identity/properties:** `FramedPillarBlock.createBlockStateDefinition`
  (`FramedPillarBlock.java:37-40`) adds ONLY `BlockStateProperties.AXIS`,
  shared with the pillar. The constructor (`:29-33`) differs only in
  `pillarConnection` (POST vs PILLAR), reported to neighbours by
  `getPillarConnection` (`:85-87`) and consumed by other blocks' shapes.
- **Placement axis from face:** `:43-49` (`getClickedFace().getAxis()`),
  shared verbatim with the pillar; the port reuses `pillar_axis_for_face`.
- **Wrench axis cycle:** `:52-55` cycles AXIS in both directions/modes,
  no block-entity notification (`IFramedBlock.java:568-570` default), so
  the camo does not rotate; the port's pillar wrench arm is reused.
- **Shape (the post box rule):** `BlockType.java:181` `FRAMED_POST`
  (`PillarShapes.POST`); `PillarShapes.java:16` `POST = new
  PillarShapes(4)`, `:21-24` min 6 / max 10, `:30-32` X
  `Block.box(0,6,6,16,10,10)`, Y `(6,0,6,10,16,10)`, Z `(6,6,0,10,10,16)`,
  keyed on AXIS — the central 4x4 column (256 texels^3; the pillar is 8
  thick, 1024).
- **Camo cut:** `TemplateSpecs.java:380-384` `post()` — the POST template
  turned by the axis (`applyAxisRotation`), i.e. cut to the same box.
  Item model source axis Y (`FramedPillarBlock.java:68-70`).
- **Recipes (jar, SHAPELESS — the brief's "shaped" wording is superseded
  by the artefact):** `framed_post` shapeless 1 framed fence to 1 framed
  post (jar `data/framedblocks/recipe/framed_post.json`), and the reverse
  `framed_fence_from_post` shapeless 1 post to 1 fence, also in the jar.
  Loot drops itself; framing-saw recipe not carried, as for every frame.
- **Mesh inventory (zero builtin/entity):** the block model is a plain
  elements JSON with NO parent, one element `[6,0,6]` to `[10,16,10]`
  (axis=y), texture `framedblocks:block/framed_block` (already carried);
  blockstate `{"" -> framedblocks:block/framed_cube}` (jar verbatim, the
  pillar pattern); item model parented on the post's own block model;
  `items/framed_post.json` special-camo (pillar pattern). Every parent
  already ships with the pillar slice.

Pin verdicts per part (full text in `gate.log`): declared `axis`, tuple
shapes, the shared frame block entity, the `frame_boxes` camo cut, the
wrench cycle arm, the placement-axis glue and both shapeless recipes are
all present (the last three as new work on the pillar routes), so the
subset gated GREEN. Not ported: structural Rotation X/Z swap (shared
with the pillar, deviation 1 below), waterlogging, the framing-saw
recipe, pillar-connection reporting to neighbours, and the standing
`blocked(SpecialModelPart cut to frame shape)` item preview (deviation 7).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_POST` joins `FRAMES` (15); `post(axis)` in `frame_boxes` — the narrow column per axis; `frame_wrench` shares the pillar axis-cycle arm with carrier `None`. 4 tests. |
| `src/lib.rs` | `framed_post` added to the one frame block-entity type's block list; placement glue sets `axis` from the clicked face for a placed post (same `FramedPillarBlock` class). |
| content | `framed_post` block fact (stone template, declared `axis`, default y, `occludes: false`, 3 shape values of the one column box), blockstate/model/item model + definition, loot, mineable/axe tag, creative tab, en/pt lang, both shapeless recipes (string-form ingredients, the pillar adoption fix). |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.21; description names the post and its shapeless craft. |
| `tools/e2e.sh` | Phase 33 + `SELFTEST_POST`. |

### Deviations (recorded, not silent)

1. **Structural rotation not ported** (as for the pillar): upstream's
   `rotate(state, Rotation)` swaps X/Z axis under a 90-degree Y turn
   (`FramedPillarBlock.java:58-65`); only the wrench axis cycle is
   reproduced.
2. **No waterlogging** (the stone template carries no `waterlogged`), as
   for every shape.
3. **Pillar-connection reporting not ported:** upstream's
   `getPillarConnection` (`:85-87`) tells neighbouring blocks (sockets,
   corners) that a post connects along its axis; no shipped shape here
   consumes that signal, so a post's neighbours draw as they would beside
   any block.
4. **Fractional occlusion shapes not ported** (`occludes: false`), as for
   the pillar.
5. Deviation 1's remaining list is updated by this slice: the framed
   post is no longer in it (it ships, with its placement-axis rule
   ported like the pillar's); the threeway corner pillars, the half
   pillar and the pillar sockets, the adjustable/divided double panels,
   the other double blocks and doors still are.

### TDD red to green

Red first (`post/red.log`, forwarded `BUILD_LOCAL` unset): 4 new tests
against the missing API — `FRAMED_POST` not-found errors (10 errors,
`UNIT_EXIT:101`). Green: **126 passed** (122 carried + 4), `cargo fmt
--check` clean (first forwarded lint round showed fmt diffs in the new
code only, applied from the diff), clippy `-D warnings` exit 0
(`lint.log`, `lint2.log`).

### In game (phase 33, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks/post/`)

Main leg `e2e-main-keep.log` (canonical copy `e2e-main.log`): **PASS**,
`EXIT:0`, phases 1-33 in one run (blueprint-consume 32, pillar 31,
cornerpillar 30, doublepanel 29, framedpanel 28, extendedpanel 27,
slopepanel 26, slope 25, applicator 24, camoauthz 23, blueprint 21 and
earlier legs green in the same run). Verbatim phase-33 readbacks:

```
== 33. the framed post wears its gold camo cut to its narrow column, crafted shapelessly from a framed fence ==
  framed post grid result: framedblocks:framed_post 1
  framed fence (reverse) grid result: framedblocks:framed_fence 1
  framed post state: framedblocks:framed_post[axis=y]
  read: framedblocks camo 100 200 100 = none
  south viewpoint player: [100,200,102]
  post interact: {... "inventory_change":{"minecraft:gold_block":-1} ...}
  minecraft:gold_block before the post click: 3, after: 2
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  framed post after the wrench click: framedblocks:framed_post[axis=z]
  framed post after the sneaking wrench click: framedblocks:framed_post[axis=x]
  framed post after the second wrench click: framedblocks:framed_post[axis=y]
  placed framed post state: framedblocks:framed_post[axis=x]
  post east profile: high-upper=334 low-upper=334 low-lower=0 mid-upper=0 wide=2384 top-west=0 in post-post.png
  pillarctrl east viewpoint player: [102,200,100]
  pillarctrl east profile: high-upper=1126 low-upper=1104 low-lower=0 mid-upper=0 wide=6372 top-west=0 in post-pillarctrl.png
  break: {... "drops":{"framedblocks:framed_post":1,"minecraft:gold_block":1} ...}
```

Both shapeless directions craft 1-for-1 with the ingredient consumed
parsed (forward: fence back to baseline, post +1; reverse: post 1 to 0,
fence +1). The exact-state axis=y post's block entity reads `none`; a
survival right click from the verified south viewpoint `[100,200,102]`
consumes exactly one gold (parsed 3 to 2) and the readout parses
`minecraft:gold_block (item minecraft:gold_block)`. The wrench cycles
the axis y to z to x to y with the gold readout unchanged throughout.
A post placed against a stone block's east face takes `axis=x` off the y
default. From phase 31's east viewpoint (player `[102,200,100]`), the
post's east face fills the middle of both halves in phase 31's pillar
boxes (334/334) with a wide total of 2,384, against the framed-pillar
control from the same viewpoint at 1,126/1,104 wide 6,372: the wide
differential (2384 < 6372) proves the narrow 4-texel column, not the
view. The break drops `framed_post` 1 + gold 1. Counterfactual:
`SELFTEST_POST=1` (`e2e-selftest.log`, identical counts 334/334/2384 vs
1126/1104/6372) asserts the post drew at least as wide as the pillar
control -> **FAIL**, `EXIT:1`.

Vision (kept shots in `post/screens/`, opened with `read`; independent
recount in `screens/pixel-counts.log` reproduces 334/334/2384 and
1126/1104/6372 exactly): `post-post.png` shows a narrow full-height
gold column dead centre — bright top square, thin gold front face —
with grey floor either side and the gold readout in chat;
`post-pillarctrl.png` shows the roughly twice-as-wide gold column from
the same viewpoint. Vision and parsed counts agree on both; no
discrepancy.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (forwarded, BUILD_LOCAL unset) | **126 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`lint.log` first round: fmt diffs in new code only, applied; `lint2.log` clean, LINT_EXIT:0) |
| `cargo horizon-mod build` x2 (forwarded, BUILD_LOCAL unset) | **147,684 B**, sha256 `9a3c25186da95016b8ffb27b2f670a7b0d9872faff1aa0511b7420915039c2af` both times, byte-identical (`package.log`, `package2.log`); delivered root bytes are the build output copied to the port root |
| `cargo horizon-mod check` (forwarded, HORIZON_SDK_BASE set) | `CHECK_EXIT:0` on the 0.2.21 root bytes (`check-fits.log`: `framedblocks 0.2.21 (native-mod, format native-1/11cd4438f756aa5ed1fb90802dfde0cf7a9e38be/e59da9094f0c2fdda6c627fe9eff22dec6a906f0, for 26.3)`, 147684 bytes, same sha256) |
| `cargo horizon-mod fits --build 11cd443` (forwarded first, then scoped BUILD_LOCAL=1) | forwarded failed logged at the exact step: `error: no SDK release for a build starting 11cd443`, `FITS_EXIT:2` (`check-fits.log`); scoped re-run `11cd443  made for`, `FITS_EXIT:0` (`check-fits-scoped.log`). Only scoped step. |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 (`verify.log`) |
| in game, main (`e2e-main.log`) | **PASS**, `EXIT:0` (phases 1-33) |
| in game, `SELFTEST_POST=1` (`e2e-selftest.log`) | **FAIL**, `EXIT:1` |
| `check-slice.py framedblocks --strict` / `check-e2e-logs.py framedblocks{,-e2e} --strict` | re-run fresh after this section; counts in the slice report |

Build-route record (2026-12-13 tightening): test/lint, both package
builds and the forwarded check ran **forwarded** (`BUILD_LOCAL` unset);
the forwarded fits step failed logged at the exact step (remote runner
has no SDK release for 11cd443, above), after which fits ran scoped
`BUILD_LOCAL=1` with `HORIZON_SDK_BASE` set — the only scoped step.
Slot status first: no framedblocks lease or waiter was running
(nothing to adopt, none duplicated; 5/5 running, 21 waiting). Game legs
ran `BUILD_LOCAL` unset via `launcher-game.sh` (main leg `--rebuild`
with `KEEP=1`; selftest leg reused the export).

Package sha256 changed: publishable **yes** — the publisher appends
0.2.21 to the retained PR (#1946, surgery already done); this slice
does not publish and did not edit the entry.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| post shapeless recipe (1 framed fence to 1 post) | `tested` | phase 33: grid result `framed_post 1` parsed; fence count asserted back to baseline |
| reverse shapeless (1 post to 1 fence) | `tested` | phase 33: grid result `framed_fence 1`; post count asserted 1 to 0, fence +1 |
| post block entity + exact state (axis=y) | `tested` | phase 33: `ctl block` state parsed exact; readout `none` before camo |
| apply gold by right click (survival, exactly 1 consumed) | `tested` | phase 33: count parsed 3 to 2 from the verified south viewpoint; readout `= minecraft:gold_block (item minecraft:gold_block)` |
| wrench axis cycle y to z to x to y, camo untouched | `tested` | phase 33: states parsed exact after plain, sneaking and plain clicks; gold readout unchanged |
| placement axis from clicked face (east to x) | `tested` | phase 33: placed state `axis=x` parsed exact from `[101,200,100]`; readout `none` |
| camo drawn cut to its narrow column (east face vs pillar control) | `tested` | phase 33: post halves 334/334 wide=2384 vs pillar control 1126/1104 wide=6372; screenshots read, recount exact; `SELFTEST_POST` fails |
| break drops post + camo | `tested` | phase 33: drops parsed (`framed_post` 1 + gold 1) |
| post boxes for all axes (x/z turns) | `unit-tested only` | runtime tests (per-axis exact boxes + volume); axis=y drawn in game, axis=x placed, axis=z reached by wrench |
| structural Rotation X/Z swap | `not ported` (deviation 1) | gate U7; no pin surface gated |
| pillar-connection reporting to neighbours | `not ported` (deviation 3) | gate U2; no shipped shape consumes it |
| fractional occlusion shapes | `not ported` (deviation 4) | collision box carried with `occludes: false` |
| waterlogging | `not ported` | gate; deviation 2 |
| post item camo preview (cut to shape) | `blocked(SpecialModelPart cut to frame shape)` | deviation 7; item draws its axis=Y frame model |
| framing-saw post recipe | `not ported` | gate U10; no framing-saw recipe type anywhere in the package |
| everything from the 0.2.20 tables | unchanged | phases 1-32 green in the same run (blueprint-consume 32, pillar 31, cornerpillar 30, doublepanel 29, framedpanel 28, extendedpanel 27, slopepanel 26 incl.) |

### Changelog for the resubmission

> Version 0.2.21 (supersedes 0.2.20). The framed post ships: the narrow
> central column along its axis (axis only — upstream's
> `PillarShapes.POST`, 4 texels against the pillar's 8), its camo drawn
> cut to that narrow column, its axis taken from the clicked face on
> placement and cycled by the wrench in both spins without touching the
> camo, with the same block entity, hammer removal, off-hand application
> and break returns as the other frames, crafted shapelessly from one
> framed fence (and back). `src/runtime.rs` gains the post box and
> shares the pillar's face-to-axis rule and wrench arm (4 tests, 126
> total); the package is 147,684 B, sha256
> `9a3c25186da95016b8ffb27b2f670a7b0d9872faff1aa0511b7420915039c2af`.

## Slice 0.2.21 gate — the framed half pillar is blocked on the framed slab corner (2026-12-14, audit-only)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version stays 0.2.21** —
no package byte changed (delivered `framedblocks.hmod` re-read: 147,684 B, sha256
`9a3c25186da95016b8ffb27b2f670a7b0d9872faff1aa0511b7420915039c2af`), so this is an audit-only
slice: gate first, no TDD red, no bump. Class **content**, tier **deep** (unchanged).
Licence LGPL-3.0-only (rank 1). Slot status first: 5/5 running, 23 waiting, no framedblocks
lease or waiter (nothing adopted, none duplicated); `BUILD_LOCAL` unset confirmed. Full gate:
`ports/_shared/evidence/framedblocks/halfpillar/gate.log`.

### Gate verdicts (artefact-cited; the brief's hypotheses corrected where they were wrong)

- **Registration / class:** `FBContent.java:279` `FRAMED_HALF_PILLAR`
  (`FramedHalfPillarBlock`, its own class at
  `common/block/pillar/FramedHalfPillarBlock.java:25-34`, not the pillar/post class).
- **State CONFIRMED facing-keyed, but six-direction:** `:37-40` adds only
  `BlockStateProperties.FACING`; the shape switch (`HalfPillarShapes.java:25-32`)
  covers NORTH/EAST/SOUTH/WEST/UP/DOWN. Not the corner pillar's horizontal-only facing.
- **Shape:** `BlockType.java:178` (`HalfPillarShapes::generate`);
  `HalfPillarShapes.java:17-22` — the pillar's 8x8 cross-section (4..12) extruded over
  the half toward `facing` (north `[4,4,0]-[12,12,8]`, up `[4,8,4]-[12,16,12]`, etc.),
  512 texels^3. Camo cut: `TemplateSpecs.java:69` `createFacingSpec`.
- **Placement:** `:43-48` `withTargetFacing()` — facing is the opposite of the clicked
  face (`PlacementStateBuilder.java:164-175`). Not the corner-pillar quadrant route, not
  the pillar axis rule.
- **Wrench:** `:51-53` cycles `FACING` in both modes (`RotationDirection.java:38-49`:
  clockwise next, counterclockwise previous, in DOWN,UP,NORTH,SOUTH,WEST,EAST order);
  no notify override, so `IFramedBlock.java:568-570` default FALSE — carrier **None**,
  unlike the corner pillar's carrier-rotating arm. Item-model source facing=DOWN (`:66-68`).
- **Recipe (the blocker):** jar `framed_half_pillar.json` is shapeless 1x
  **`framedblocks:framed_slab_corner`** to 1x framed half pillar (cross-checked at
  `FramedRecipeProvider.java:815-818` and in the generated resources). The framed slab
  corner is **not shipped** by this port (no such id in `FRAMES`, `src/`, `data/` or
  `assets/`), and it is its own family — `FramedSlabCornerBlock.java:33` FACING_HOR+TOP,
  quadrant placement (`:39`, `PlacementStateBuilder.java:201-221`), wrench secondary
  cycles TOP (`:51-56`) — not pillar/post glue. Shipping the half pillar without its
  only recipe would fail the brief's craft leg and the parity rule.
- **Mesh:** jar blockstate `{"" -> framed_cube}`; jar item model parented on
  `framed_cube`; no block-model file (templated geometry). Zero builtin/entity parents
  in the jar; the only new mesh would be a plain-elements down-box item model
  (`[4,0,4]-[12,8,12]`, item source facing=DOWN), parents/texture already carried.
- **Pin surfaces:** declared six-value `facing` enum, tuple shapes keyed on facing,
  shared frame BE, and the new box/wrench/placement arms are all present at `11cd443`
  (gate P1-P6). The recipe ingredient is the one absent part:
  **`blocked(framedblocks:framed_slab_corner)`**.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| framed half pillar block/box/placement/wrench | `blocked(framedblocks:framed_slab_corner)` | gate U1-U10, P1-P6 in the gate log; pin surfaces present, recipe ingredient absent from the port |
| half-pillar craft (shapeless from slab corner) | `blocked(framedblocks:framed_slab_corner)` | jar recipe cited in the gate log (U11); reverse recipe also in jar |
| everything from the 0.2.21 tables | unchanged | phases 1-33 green on the unchanged 0.2.21 bytes (post evidence); no code, content or package byte changed here |

### Next slice

The **framed slab corner** (deep tier), `FBContent.java:184`
(`FramedSlabCornerBlock`, `BlockType.FRAMED_SLAB_CORNER` between the slab edge family
and the slope slabs): gate first on its class/state (`FACING_HOR`+`TOP`), its
`SlabCornerShapes` quarter boxes and jar recipe (shaped 4 framed slab to 8 slab
corners — framed slab already ships, so it is craftable standalone), plus the mesh
inventory — then on the pin surfaces (declared facing/top, tuple shapes, shared frame
BE, the corner-pillar facing route for its quadrant placement). Why it fits the tier:
same carrier and box-cut renderer, one new quarter-box geometry, and it is the exact
ingredient the half pillar's jar recipe consumes, so it unblocks the half-pillar slice
above. The in-game assertion that would prove it: craft the framed slab corner per its
gated jar recipe (4 framed slabs consumed parsed, 8 corners out), place it by exact
state (`facing`/`top`), apply gold, read the camo back parsed exact, turn it with the
wrench parsed exact with its gated carrier behaviour, assert in a read-opened
screenshot that gold fills the quarter box against a framed slab control, plus a
`SELFTEST_SLABCORNER` inverted leg to `FAIL`/`EXIT:1`. TDD red first (pure slab-corner
box rule), patch bump 0.2.22, its own counterfactual — then re-dispatch the half
pillar unchanged.

## Slice 0.2.22 — the framed slab corner (2026-12-14)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.22**
(real behaviour change; verified unused before the bump — the port was at 0.2.21 and
no `0.2.22` occurred in the manifest, Cargo.toml, src/, data/, assets/ or e2e.sh).
Class **content**, tier **deep** (unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/slabcorner/` (`gate.log`, `red.log`, `unit.log`,
`lint.log`, `lint2.log`, `package.log`, `package2.log`, `check-fits.log`, `verify.log`
via the tool, `e2e-main-keep.log`, `e2e-main.log`, `e2e-selftest.log`,
`screens/slabcorner-corner.png`, `screens/slabcorner-slabctrl.png`,
`screens/pixel-counts.log`); report `var/migration/slice-framedblocks-slabcorner.md`.
Nothing is published by this slice — 0.2.21 stands on PR #1946; the publisher appends
0.2.22. Registry entry toml versions were not edited by this slice. Slot status first:
5/5 running, 23 waiting, no framedblocks lease or waiter (nothing adopted, none
duplicated); `BUILD_LOCAL` unset throughout.

### Gate first — verdicts with citations (`slabcorner/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f`, pack jar
10.6.3 cross-checked for recipe/loot/lang/mesh:

- **Registration VERIFIED:** `common/FBContent.java:184` `BLOCK_FRAMED_SLAB_CORNER`
  (`FramedSlabCornerBlock::new`, `BlockType.FRAMED_SLAB_CORNER`).
- **Class/state:** `FramedSlabCornerBlock.java:24` extends `FramedBlock`; `:31-34`
  adds only `FramedProperties.FACING_HOR` (`FramedProperties.java:11`) and `TOP`
  (`:16`); default `top=false` (`:27`), facing default north. Item-model source
  facing=SOUTH (`:74-76`).
- **Shape:** `BlockType.java:83` (`SlabCornerShapes::generate`);
  `SlabCornerShapes.java:19-21` — bottom `(0,0,0,8,8,8)`, top `(0,8,0,8,16,8)`,
  horizontal rotations with source NORTH. Same source/helper as the corner
  pillar (`CommonShapes.java:36-39`, `ShapeUtils.java:254-274`), so the port's
  corner-pillar turns apply verbatim to XZ; TOP selects the half. Camo cut:
  `TemplateSpecs.java:36` `createTopBottomHorFacingSpec`.
- **Placement:** `:37-43` `withHalfOrQuarterFacing()` + `withTop()`
  (`PlacementStateBuilder.java:201-221,262-287`, fractions per
  `MathUtils.java:25-33`): vertical face XZ quarter picks facing, UP/DOWN picks
  the half; horizontal face counter-clockwise half picks facing, vertical half
  picks TOP. Unlike the corner pillar slice (which left its placement rule
  unported), the SDK's `OnBlockPlacedByEvent` carries face + click, so the rule
  is ported here.
- **Wrench:** `:51-56` PRIMARY = default Y rotation, SECONDARY cycles TOP;
  `:69-71` notify = mode default (`WrenchRotationMode.java:50-55`): PRIMARY
  DEFAULT (carrier rotates), SECONDARY FALSE (carrier None). This port's
  wrench is PRIMARY-only globally (no mode component; the standing deferred
  toggle of the slope slices), so PRIMARY is proved in game and the SECONDARY
  TOP cycle is gated and unit-tested as `slab_corner_wrench_secondary`.
- **Recipe (jar, SHAPED):** `framed_slab_corner.json` FF/FF, key
  `framedblocks:framed_slab`, result 8 (cross-checked
  `FramedRecipeProvider.java:214-219`). The framed slab already ships.
- **Mesh (zero builtin/entity in the jar):** jar blockstate
  `{"" -> framedblocks:block/framed_cube}`, jar item model parented on
  `framed_cube`, no block-model file (templated geometry). Port pattern: plain
  elements block model (no parent) with the one SE-bottom element
  `[8,0,8]-[16,8,16]` for the item-model source state, item model parented on
  it, special-camo item definition — as for the corner pillar. Every
  parent/texture already carried.

Pin verdicts per part (full text in `gate.log`): declared facing+top, tuple
shapes (8 facing/top values), the shared frame block entity, the `frame_boxes`
camo cut, the PRIMARY wrench arm, the quadrant placement glue and the shaped
recipe are all present (the last three as new work on slab/corner-pillar
routes), so the subset gated GREEN. Not ported: structural rotate/mirror
(`:59-66`, deviation as for the corner pillar), waterlogging, the framing-saw
recipe, the reverse half-pillar recipe (its ingredient ships next slice), the
in-game SECONDARY wrench toggle (standing global deviation), and the standing
`blocked(SpecialModelPart cut to frame shape)` item preview (deviation 7; the
item draws its facing=south, top=false frame model).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_SLAB_CORNER` joins `FRAMES` (16); `slab_corner(facing, top)` in `frame_boxes` — the corner-pillar quarter turns at the TOP-selected half; `frame_wrench` gains the slab-corner PRIMARY facing-turn arm with carrier `Some(spin)`; `slab_corner_wrench_secondary(top)` pure SECONDARY plan (TOP cycle, carrier `None`); `slab_corner_placement(face, click)` pure quadrant+top placement rule. 5 tests. |
| `src/lib.rs` | `framed_slab_corner` added to the one frame block-entity type's block list (its `FrameItem` arrives via the FRAMES loop); `on_block_placed_by` writes facing+top from the placement rule for a placed slab corner (the face match shared with the pillar/post axis write). Docs to sixteen frames. |
| content | `framed_slab_corner` block fact (stone template, declared `facing` + boolean `top`, default north/false, `occludes: false`, 8 shape values), blockstate (`{"" -> framed_cube}`, jar verbatim), plain-elements quarter block model, item model + special item definition, loot, mineable/axe tag, creative tab, en/pt lang, shaped recipe FF/FF to 8. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.22; description names the slab corner and its four-into-eight craft. |
| `tools/e2e.sh` | Phase 34 + `SELFTEST_SLABCORNER`. |

### Deviations (recorded, not silent)

1. **SECONDARY wrench mode not reachable in game** (the standing global
   deviation): upstream's wrench carries a mode component toggled by
   sneak-use in air; this port's wrench has none, so only PRIMARY exists in
   game for every frame. The slab corner's SECONDARY rule (cycle TOP,
   carrier None) is implemented pure (`slab_corner_wrench_secondary`) and
   unit-tested; its in-game toggle remains deferred with the slope slices'.
2. **Structural rotation/mirror not ported** (as for the corner pillar):
   upstream's `rotate(BlockState, Rotation)` / `mirrorCornerBlock` (`:59-66`);
   only placement and the PRIMARY wrench turn are reproduced.
3. **No waterlogging** (the stone template carries no `waterlogged`), as for
   every shape.
4. **Fractional occlusion shapes not ported** (`occludes: false`), as for the
   corner pillar.
5. Deviation 1's remaining list is updated by this slice: the framed slab
   corner is no longer in it (it ships, with its quadrant placement rule
   ported — unlike the corner pillar's); the half pillar (unblocked by this
   slice, re-dispatch pending), the threeway corner pillars, the
   straight/threeway pillars, the adjustable/divided double panels, the other
   double blocks and doors still are. The half-pillar section above keeps its
   `blocked(framedblocks:framed_slab_corner)` rows until that re-dispatch.

### TDD red to green

Red first (`slabcorner/red.log`, forwarded `BUILD_LOCAL` unset): 5 new tests
against the missing API — 19 not-found errors (`FRAMED_SLAB_CORNER`,
`slab_corner_placement`, `slab_corner_wrench_secondary`), `UNIT_EXIT:101`.
Green: **131 passed** (126 carried + 5), `cargo fmt --check` clean (first
forwarded lint round showed one fmt diff in the new import block only, applied
from the diff), clippy `-D warnings` exit 0 (`lint.log`, `lint2.log`).

### In game (phase 34, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks/slabcorner/`)

Main leg `e2e-main-keep.log` (canonical copy `e2e-main.log`): **PASS**,
`EXIT:0`, phases 1-34 in one run (post 33, blueprint-consume 32, pillar 31,
cornerpillar 30 and earlier legs green in the same run). Verbatim phase-34
readbacks:

```
== 34. the framed slab corner wears its gold camo cut to its quarter slab, crafted four slabs into eight corners ==
  framed slab corner grid result: framedblocks:framed_slab_corner 8
  framed slab corner state: framedblocks:framed_slab_corner[facing=south,top=true]
  read: framedblocks camo 100 200 100 = none
  south viewpoint player: [100,200,102]
  slab corner interact: {... "inventory_change":{"minecraft:gold_block":-1} ...}
  minecraft:gold_block before the slab corner click: 3, after: 2
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  framed slab corner after the wrench click: framedblocks:framed_slab_corner[facing=west,top=true]
  framed slab corner after the sneaking wrench click: framedblocks:framed_slab_corner[facing=south,top=true]
  framed slab corner after the second wrench click: framedblocks:framed_slab_corner[facing=west,top=true]
  slab corner placement (up face) interact: {... "inventory_change":{"framedblocks:framed_slab_corner":-1} ...}
  placed framed slab corner state: framedblocks:framed_slab_corner[facing=south,top=false]
  slab corner placement (east face) interact: {... "inventory_change":{"framedblocks:framed_slab_corner":-1} ...}
  placed framed slab corner state: framedblocks:framed_slab_corner[facing=north,top=true]
  corner east profile: up-south=4971 up-north=0 low-south=0 wide=8065 in slabcorner-corner.png
  slabctrl east profile: up-south=5047 up-north=4948 low-south=0 wide=21877 in slabcorner-slabctrl.png
  break: {... "drops":{"framedblocks:framed_slab_corner":1,"minecraft:gold_block":1} ...}
```

The shaped recipe crafts 8 corners with the 4 framed slabs consumed parsed
(slabs back to baseline, corners +8). The exact-state south/true corner's
block entity reads `none`; a survival right click from the verified south
viewpoint `[100,200,102]` consumes exactly one gold (parsed 3 to 2) and the
readout parses `minecraft:gold_block (item minecraft:gold_block)`. The
wrench PRIMARY turns south to west (plain), west to south (sneaking:
counter-clockwise), south to west (plain), with the gold readout unchanged
throughout (the carrier rotates; a gold camo carries no facing/top).
Placement proves the quadrant rule twice in game: on the platform's up face
from a south-east viewpoint it lands `facing=south,top=false` off the
north/false default, and against a stone east face from a close north-east
viewpoint it lands `facing=north,top=true`; both consumed one corner item
(parsed) and read `none`. From phase 31's east viewpoint (player
`[102,200,100]`), the south/true corner fills only the up-south region
(4,971 gold, up-north 0, low-south 0, wide 8,065) against the framed-slab
(type=top) control from the same viewpoint (up-south 5,047, up-north 4,948,
wide 21,877): the up-north differential proves the quarter, not the view.
The break drops `framed_slab_corner` 1 + gold 1. Counterfactual:
`SELFTEST_SLABCORNER=1` (`e2e-selftest.log`, identical counts 4971/0/8065)
asserts the corner's up-north reached half its up-south -> **FAIL**,
`EXIT:1`.

Vision (kept shots in `slabcorner/screens/`, opened with `read`; independent
recount in `screens/pixel-counts.log` reproduces 4971/0/8065 and
5047/4948/21877 exactly): `slabcorner-corner.png` shows gold filling only
the south (image-left) upper quarter — gold top face over the left half,
frame texture on the north side; `slabcorner-slabctrl.png` shows the
full-depth gold top slab. Vision and parsed counts agree on both; no
discrepancy.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (forwarded, BUILD_LOCAL unset) | **131 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`lint.log` first round: one fmt diff in the new import block only, applied; `lint2.log` clean, LINT_EXIT:0) |
| `cargo horizon-mod build` x2 (forwarded, BUILD_LOCAL unset) | **152,534 B**, sha256 `39def07c116f698cecd00459ee572ef6c8b859ba564d83a5dc97500caaf4468a` both times, byte-identical (`package.log`, `package2.log`); delivered root bytes are the build output copied to the port root |
| `cargo horizon-mod check` + `fits --build 11cd443` (forwarded, HORIZON_SDK_BASE set) | **both forwarded, exit 0** (`check-fits.log`: `framedblocks 0.2.22 (native-mod, format native-1/11cd4438…/e59da909…, for 26.3)`, 152534 bytes, same sha256; `11cd443  made for`). No scoped BUILD_LOCAL=1 step was needed: unlike the post slice's forwarded fits failure (`FITS_EXIT:2` no-remote-SDK), fits passed forwarded first here |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 |
| in game, main (`e2e-main.log`) | **PASS**, `EXIT:0` (phases 1-34) |
| in game, `SELFTEST_SLABCORNER=1` (`e2e-selftest.log`) | **FAIL**, `EXIT:1` |
| `check-slice.py framedblocks --strict` / `check-e2e-logs.py framedblocks{,-e2e} --strict` / `check-skills.py --notes` | re-run fresh after this section; counts in the slice report |

Build-route record: every step ran **forwarded** (`BUILD_LOCAL` unset) —
red, unit, both lint rounds, both package builds, check and fits; no scoped
step was used. Slot status first: no framedblocks lease or waiter was
running (nothing to adopt, none duplicated; 5/5 running, 23 waiting). Game
legs ran `BUILD_LOCAL` unset via `launcher-game.sh` (main leg `--rebuild`
with `KEEP=1`, then two harness-only re-runs reusing that build; selftest
leg reused the export). Harness-only defects found and fixed along the way
(no production byte changed after the first build): the gold/wrench legs
use the top half because `ctl interact` re-aims at centre-inset points
whose ray crosses the south face above a bottom quarter; one placement
viewpoint stood off the platform edge; intermediate failed logs were
removed from the evidence dir so only the canonical pair remains.

Package sha256 changed: publishable **yes** — the publisher appends
0.2.22 to the retained PR (#1946, surgery already done); this slice does
not publish and did not edit the entry.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| slab corner shaped recipe (FF/FF, 4 framed slabs to 8 corners) | `tested` | phase 34: grid result `framed_slab_corner 8` parsed; slabs back to baseline, corners +8 |
| slab corner block entity + exact state (south/top=true) | `tested` | phase 34: `ctl block` state parsed exact; readout `none` before camo |
| apply gold by right click (survival, exactly 1 consumed) | `tested` | phase 34: count parsed 3 to 2 from the verified south viewpoint; readout `= minecraft:gold_block (item minecraft:gold_block)` |
| wrench PRIMARY facing turn with carrier (south-west-south-west) | `tested` | phase 34: states parsed exact after plain, sneaking and plain clicks; gold readout unchanged |
| placement quadrant from clicked face+point (up SE to south,false; east north-upper to north,true) | `tested` | phase 34: both placed states parsed exact, one corner item consumed each (parsed), readout `none` |
| camo drawn cut to its SE upper quarter (east face vs slab control) | `tested` | phase 34: corner up-south 4971/up-north 0 wide 8065 vs slab control 5047/4948 wide 21877; screenshots read, recount exact; `SELFTEST_SLABCORNER` fails |
| break drops corner + camo | `tested` | phase 34: drops parsed (`framed_slab_corner` 1 + gold 1) |
| SECONDARY wrench TOP cycle (carrier None) | `unit-tested only` | runtime test (`slab_corner_wrench_secondary`); in-game toggle is the standing global wrench-mode deviation 1 |
| slab corner boxes for all 8 facing/top states | `unit-tested only` | runtime tests (per-state exact boxes + volume); south/true drawn in game, south/false and north/true placed, west/true reached by wrench |
| structural Rotation/mirror | `not ported` (deviation 2) | gate U9; no pin surface gated |
| waterlogging | `not ported` | gate; deviation 3 |
| fractional occlusion shapes | `not ported` (deviation 4) | collision box carried with `occludes: false` |
| slab corner item camo preview (cut to shape) | `blocked(SpecialModelPart cut to frame shape)` | deviation 7 standing; item draws its south/false frame model |
| framing-saw slab corner recipe | `not ported` | gate U13; no framing-saw recipe type anywhere in the package |
| reverse recipe (half pillar to slab corner) | `blocked(framedblocks:framed_half_pillar)` | jar recipe exists; the half pillar ships next slice |
| framed half pillar (from the gate above) | `blocked(framedblocks:framed_slab_corner)` lifted by this slice | its own section above keeps the blocked rows until re-dispatch; next slice below |
| everything from the 0.2.21 tables | unchanged | phases 1-33 green in the same run (post 33, blueprint-consume 32, pillar 31, cornerpillar 30 incl.) |

### Changelog for the resubmission

> Version 0.2.22 (supersedes 0.2.21). The framed slab corner ships: the
> quarter slab of its facing and its lower or upper half (facing and top —
> upstream's SlabCornerShapes quarter boxes), its camo drawn cut to that
> quarter, its facing and half taken from the clicked quarter when placed
> (the corner-pillar quadrant placement route, plus the top rule), its
> facing turned by the wrench PRIMARY with the camo carrier rotating,
> with the same block entity, hammer removal, off-hand application and
> break returns as the other frames, crafted four framed slabs into
> eight corners. `src/runtime.rs` gains the slab-corner box, the
> placement rule and the SECONDARY top-cycle rule (5 tests, 131 total);
> the package is 152,534 B, sha256
> `39def07c116f698cecd00459ee572ef6c8b859ba564d83a5dc97500caaf4468a`.

### Next slice

The **framed half pillar re-dispatch** (deep tier), unchanged from the
halfpillar gate section above: `FBContent.java:279` `FRAMED_HALF_PILLAR`
(`FramedHalfPillarBlock`, six-direction `FACING` only), its
`HalfPillarShapes` boxes (the pillar 8x8 cross-section extruded over the
half toward facing), placement by opposite clicked face
(`withTargetFacing`), wrench facing cycle in both modes with carrier
**None**, and its jar recipes (shapeless 1 slab corner to 1 half pillar —
now craftable, this slice — and back). Why it fits the tier: same carrier
and box-cut renderer, one new extruded-box geometry, and its only recipe
ingredient now ships. The in-game assertion that would prove it: craft
the half pillar per its jar recipe (1 slab corner consumed parsed, 1 out),
place it by exact state (six facings), apply gold, read the camo back
parsed exact, cycle its facing with the wrench parsed exact with carrier
None, place it against a face and read the opposite facing parsed, assert
in a read-opened east-profile screenshot that gold fills the half-pillar
box against the corner-pillar control, plus a `SELFTEST_HALFPILLAR`
inverted leg to `FAIL`/`EXIT:1` (phase 35). TDD red first (pure
half-pillar box rule), bump 0.2.23.

## Slice 0.2.23 — the framed half pillar (2026-12-14)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.23**
(real behaviour change; verified unused before the bump — the port was at 0.2.22, shipped
as the slab corner on PR #1946, and no `0.2.23` occurred in the manifest, Cargo.toml,
src/, data/, assets/ or e2e.sh). Class **content**, tier **deep** (unchanged). Licence
LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/halfpillar-slice/` (`red.log`, `unit.log`,
`lint.log`, `lint2.log`, `package.log`, `package2.log`, `check-fits.log`,
`check-fits-scoped.log`, `verify.log`, `e2e-main-keep.log`, `e2e-main.log`,
`e2e-selftest.log`, `screens/halfpillar-half.png`, `screens/halfpillar-cornerctrl.png`,
`screens/pixel-counts.log`); the gate audit it re-verifies is
`ports/_shared/evidence/framedblocks/halfpillar/gate.log`; report
`var/migration/slice-framedblocks-halfpillar.md`. Nothing is published by this slice —
0.2.22 was just published (PR #1946); the publisher appends 0.2.23. Registry entry
toml versions were not edited by this slice. Slot status first: 0/5 running, 0 waiting,
no framedblocks lease, waiter or process (nothing adopted, none duplicated);
`BUILD_LOCAL` unset throughout except the one scoped fits step below.

### Gate re-verification (the audit above, spot-checked — GREEN now)

The 0.2.21 gate audit (`halfpillar/gate.log`) gated every half-pillar part GREEN except
the recipe ingredient: `blocked(framedblocks:framed_slab_corner)`. That blocker is gone:
0.2.22 shipped the slab corner (`FRAMED_SLAB_CORNER` in `FRAMES`, its shaped recipe,
block fact and assets in the tree and in the delivered package — re-read this slice).
Spot-checks against the upstream clone (`XFactHD/FramedBlocks` 26.1 @
`d048526f4d9ea96857155017c9c48a1f0476334a`) this slice, all matching the gate log:

- **Registration VERIFIED:** `common/FBContent.java:279` `BLOCK_FRAMED_HALF_PILLAR`
  (`FramedHalfPillarBlock::new`), between `FRAMED_PILLAR` :278 and `FRAMED_POST` :282.
- **State CONFIRMED six-direction FACING only:** `FramedHalfPillarBlock.java:37-40` adds
  only `BlockStateProperties.FACING`; default facing north; item-model source
  facing=DOWN (`:66-68`).
- **Shape VERIFIED:** `HalfPillarShapes.java:17-22` — north `(4,4,0,12,12,8)`, south
  `(4,4,8,12,12,16)`, east `(8,4,4,16,12,12)`, west `(0,4,4,8,12,12)`, up
  `(4,8,4,12,16,12)`, down `(4,0,4,12,8,12)`: the pillar's 8x8 cross-section over the
  half toward facing, 512 texels^3. Camo cut `TemplateSpecs.java:69` facing spec.
- **Placement VERIFIED:** `:43-48` `withTargetFacing()` — FACING is the opposite of the
  clicked face (`PlacementStateBuilder.java:169-173`).
- **Wrench/carrier VERIFIED:** `:51-53` `direction.cycle(FACING)` in both modes
  (next/previous in DOWN,UP,NORTH,SOUTH,WEST,EAST, `RotationDirection.java:38-49`); no
  notify override in the class, so `IFramedBlock.java:568-570` default `TriState.FALSE`
  applies — carrier **None**, and the camo never carrier-rotates.
- **Recipe (jar verbatim, SHAPELESS):** 1x `framedblocks:framed_slab_corner` to 1x
  framed half pillar, and the reverse 1x half pillar to 1x slab corner (gate U11).
- **Mesh:** jar blockstate `{"" -> framedblocks:block/framed_cube}`; jar item model
  parented on `framed_cube`; no block-model file (templated). Only new mesh is the
  port's plain-elements down-box item model `[4,0,4]-[12,8,12]` (item source facing=DOWN).

Pin verdicts per part (gate P1-P6, re-read): declared six-value `facing`, tuple shapes
keyed on facing, the shared frame block entity, the `frame_boxes` camo-cut arm, the
facing-cycle wrench arm with carrier None and the opposite-face placement glue are all
present (the last three as new work), and the recipe ingredient now ships. GATE GREEN.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_HALF_PILLAR` joins `FRAMES` (17); `half_pillar(facing)` in `frame_boxes` — the six-direction half boxes; `frame_wrench` gains the half-pillar arm cycling FACING through DOWN,UP,NORTH,SOUTH,WEST,EAST with carrier `None`; `half_pillar_facing_for_face(face)` pure opposite-face placement rule. 4 tests. |
| `src/lib.rs` | `framed_half_pillar` added to the one frame block-entity type's block list (its `FrameItem` arrives via the FRAMES loop); `on_block_placed_by` writes facing = opposite(clicked face) for a placed half pillar. Docs to seventeen frames. |
| content | `framed_half_pillar` block fact (stone template, declared six-value `facing`, default north, `occludes: false`, 6 shape values), blockstate (`{"" -> framed_cube}`, jar verbatim), plain-elements down-box block model, item model + special item definition, loot, mineable/axe tag, creative tab, en/pt lang, shapeless recipe 1 slab corner to 1 half pillar and the reverse. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.23; description names the half pillar and its shapeless craft. |
| `tools/e2e.sh` | Phase 35 + `SELFTEST_HALFPILLAR`. |

### Deviations (recorded, not silent)

1. **Structural rotation/mirror not ported** (as for pillar/post): upstream's
   `rotate(BlockState, Rotation)` / `mirrorFaceBlock` (`:56-63`); only placement and
   the wrench facing cycle are reproduced.
2. **Pillar-connection reporting not ported:** upstream's `getPillarConnection`
   (`:83-85`) reports PILLAR on the facing side to neighbours; no shipped shape here
   consumes that signal (gate U9), as for pillar/post.
3. **No waterlogging** (the stone template carries no `waterlogged`), as for every shape.
4. **Fractional occlusion shapes not ported** (`occludes: false`), as for pillar/post.
5. Deviation 1's remaining list is updated by this slice: the framed half pillar is no
   longer in it (it ships, with its opposite-face placement rule ported); the threeway
   corner pillars, the straight/threeway pillars and pillar sockets, the
   adjustable/divided double panels, the other double blocks and doors still are. The
   gate section above keeps its `blocked(framedblocks:framed_slab_corner)` rows as the
   audit record; this slice lifts them.

### TDD red to green

Red first (`halfpillar-slice/red.log`, forwarded `BUILD_LOCAL` unset): 4 new tests
against the missing API — 22 not-found errors (`FRAMED_HALF_PILLAR`,
`half_pillar_facing_for_face`), `UNIT_EXIT:101`. Green: **135 passed** (131 carried + 4),
`cargo fmt --check` clean (first forwarded lint round showed fmt diffs in the new
import block only, applied from the diff), clippy `-D warnings` exit 0
(`lint.log`, `lint2.log`).

### In game (phase 35, launcher build at 11cd443, evidence `ports/_shared/evidence/framedblocks/halfpillar-slice/`)

Main leg `e2e-main-keep.log` (canonical copy `e2e-main.log`): **PASS**, `EXIT:0`,
phases 1-35 in one run (slabcorner 34, post 33, blueprint-consume 32, pillar 31,
cornerpillar 30 and earlier legs green in the same run). Verbatim phase-35 readbacks:

```
== 35. the framed half pillar wears its gold camo cut to its half toward facing, crafted shapelessly from a framed slab corner ==
  framed half pillar grid result: framedblocks:framed_half_pillar 1
  framed slab corner (reverse) grid result: framedblocks:framed_slab_corner 1
  framed half pillar state: framedblocks:framed_half_pillar[facing=south]
  read: framedblocks camo 100 200 100 = none
  south viewpoint player: [100,200,102]
  half pillar interact: {... "inventory_change":{"minecraft:gold_block":-1} ...}
  minecraft:gold_block before the half pillar click: 3, after: 2
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  framed half pillar after the wrench click: framedblocks:framed_half_pillar[facing=west]
  framed half pillar after the sneaking wrench click: framedblocks:framed_half_pillar[facing=south]
  framed half pillar after the second wrench click: framedblocks:framed_half_pillar[facing=west]
  placement east viewpoint player: [101,200,100]
  half pillar placement (east face) interact: {... "inventory_change":{"framedblocks:framed_half_pillar":-1} ...}
  placed framed half pillar state: framedblocks:framed_half_pillar[facing=west]
  half pillar placement (up face) interact: {... "inventory_change":{"framedblocks:framed_half_pillar":-1} ...}
  placed framed half pillar state: framedblocks:framed_half_pillar[facing=down]
  half east profile: high-upper=3061 low-upper=2988 low-lower=0 wide=8923 top-west=0 in halfpillar-half.png
  cornerctrl east profile: high-upper=2518 low-upper=0 low-lower=0 wide=8065 top-west=90 in halfpillar-cornerctrl.png
  break: {... "drops":{"framedblocks:framed_half_pillar":1,"minecraft:gold_block":1} ...}
```

Both shapeless directions craft 1-for-1 with the ingredient consumed parsed (forward:
slab corner back to baseline, half pillar +1; reverse: half pillar 1 to 0, slab corner
+1). The exact-state south-facing half pillar's block entity reads `none`; a survival
right click from the verified south viewpoint `[100,200,102]` consumes exactly one gold
(parsed 3 to 2) and the readout parses `minecraft:gold_block (item minecraft:gold_block)`.
The wrench cycles the six-direction facing south to west (plain), west to south
(sneaking), south to west (plain), with the gold readout unchanged throughout — the
carrier never rotates (gate carrier verdict None). Placement proves the opposite-face
rule twice in game: against a stone east face it lands `facing=west`, and on the
platform's up face it lands `facing=down`, each consuming one half-pillar item (parsed
`-1`) and reading `none`, both off the north default. From phase 31's east viewpoint
(player `[102,200,100]`), the east-facing half pillar fills BOTH depth halves of its
centred middle band (high-upper 3,061, low-upper 2,988, wide 8,923) against the
south corner-pillar control from the same viewpoint (high-upper 2,518, low-upper 0,
wide 8,065): the low-upper differential proves the centred half box, not the view, and
the wide total reads above the control's because the east face stands square to the
camera while the corner quarter presents its east face foreshortened to the south half.
The break drops `framed_half_pillar` 1 + gold 1. Counterfactual:
`SELFTEST_HALFPILLAR=1` (`e2e-selftest.log`, identical counts 3061/2988/8923) asserts
the half pillar's north region stayed below a third of its south region -> **FAIL**,
`EXIT:1`.

Vision (kept shots in `halfpillar-slice/screens/`, opened with `read`; independent
recount in `screens/pixel-counts.log` reproduces 3061/2988/8923 and 2518/0/8065
exactly): `halfpillar-half.png` shows a squat centred gold box — its east face a
square in the middle band with a bright top face, floor visible above and below;
`halfpillar-cornerctrl.png` shows the tall narrow gold quarter column full height.
Vision and parsed counts agree on both; no discrepancy.

### Ladder (11cd443)

| Step | Result |
|---|---|
| `cargo test --offline` (forwarded, BUILD_LOCAL unset) | **135 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`lint.log` first round: fmt diffs in the new import block only, applied; `lint2.log` clean, FMT_EXIT:0, CLIPPY_EXIT:0) |
| `cargo horizon-mod build` x2 (forwarded, BUILD_LOCAL unset) | **156,702 B**, sha256 `2e747067f7cdd0b75cfe505ea32424c2e49e884e3670b7e4464317aaf96f3df6` both times, byte-identical (`package.log`, `package2.log`); delivered root bytes are the build output copied to the port root |
| `cargo horizon-mod check` (forwarded first, HORIZON_SDK_BASE set) | `framedblocks 0.2.23 (native-mod, format native-1/11cd4438…/e59da909…, for 26.3)`, 156702 bytes, same sha256, `CHECK_EXIT:0` (`check-fits.log`) |
| `cargo horizon-mod fits --build 11cd443` (forwarded first, then scoped BUILD_LOCAL=1) | forwarded failed logged at the exact step: GitHub releases API 403 resolving the build on the remote runner, `FITS_EXIT:2` (`check-fits.log`); scoped re-run `11cd443  made for`, `FITS_EXIT:0` (`check-fits-scoped.log`). Only scoped step. |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 (`verify.log`) |
| in game, main (`e2e-main.log`) | **PASS**, `EXIT:0` (phases 1-35) |
| in game, `SELFTEST_HALFPILLAR=1` (`e2e-selftest.log`) | **FAIL**, `EXIT:1` |
| `check-slice.py framedblocks --strict` / `check-e2e-logs.py framedblocks{,-e2e} --strict` / `check-skills.py --notes` | re-run fresh after this section; counts in the slice report |

Build-route record: every step ran **forwarded first** (`BUILD_LOCAL` unset) — red,
unit, both lint rounds, both package builds and check all succeeded forwarded. The
forwarded fits step failed logged at the exact step (`FITS_EXIT:2`: the remote runner's
GitHub releases API answered 403), after which fits ran scoped `BUILD_LOCAL=1` with
`HORIZON_SDK_BASE` set — the only scoped step. Precedents, for the record: the post
slice's forwarded fits failed `FITS_EXIT:2` (no remote SDK release for 11cd443) and
also went scoped; the slab-corner slice's fits forwarded passed with no scoped step.
This slice matches the post precedent in exit code and remedy, with a 403 in place of
the missing-release message. Slot status first: no framedblocks lease or waiter was
running (nothing to adopt, none duplicated; 0/5 running, 0 waiting). Game legs ran
`BUILD_LOCAL` unset via `launcher-game.sh` (main leg `--rebuild` with `KEEP=1`, second
main run and selftest reusing that build). Two harness-only incidents, no production
byte changed after the first build: the first main attempt was refused by the launcher
lock while another port's live native-build held it (blocked on the lock file until it
released, then re-ran `--rebuild`); and the wide-total assertion's direction was
inverted from the measured values (half 8,923 > corner 8,065, vision agreeing), fixed
in the harness with the measured explanation.

Package sha256 changed: publishable **yes** — the publisher appends 0.2.23 to the
retained PR (#1946, surgery already done); this slice does not publish and did not edit
the entry.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| half pillar shapeless recipe (1 slab corner to 1 half pillar) | `tested` | phase 35: grid result `framed_half_pillar 1` parsed; slab corner back to baseline, half pillar +1 |
| reverse shapeless (1 half pillar to 1 slab corner) | `tested` | phase 35: grid result `framed_slab_corner 1`; half pillar 1 to 0, slab corner +1 (lifts the slab-corner slice's `blocked(framedblocks:framed_half_pillar)` row) |
| half pillar block entity + exact state (south) | `tested` | phase 35: `ctl block` state parsed exact; readout `none` before camo |
| apply gold by right click (survival, exactly 1 consumed) | `tested` | phase 35: count parsed 3 to 2 from the verified south viewpoint; readout `= minecraft:gold_block (item minecraft:gold_block)` |
| wrench facing cycle (south-west-south-west), carrier never rotates | `tested` | phase 35: states parsed exact after plain, sneaking and plain clicks; gold readout unchanged throughout (carrier None per gate U5) |
| placement opposite-face (east to west; up to down) | `tested` | phase 35: placed states parsed exact, one half-pillar item consumed each (parsed `-1`), readout `none` |
| camo drawn cut to its east half (east face vs corner-pillar control) | `tested` | phase 35: half high 3061/low 2988 wide 8923 vs corner high 2518/low 0 wide 8065; screenshots read, recount exact; `SELFTEST_HALFPILLAR` fails |
| break drops half pillar + camo | `tested` | phase 35: drops parsed (`framed_half_pillar` 1 + gold 1) |
| half-pillar boxes for all six facings | `unit-tested only` | runtime tests (per-facing exact boxes + 512 volume); south drawn/clicked in game, west and down placed, east drawn in the screenshot leg |
| structural Rotation/mirror | `not ported` (deviation 1) | gate U6; no pin surface gated |
| pillar-connection reporting to neighbours | `not ported` (deviation 2) | gate U9; no shipped shape consumes it |
| waterlogging | `not ported` | gate; deviation 3 |
| fractional occlusion shapes | `not ported` (deviation 4) | collision box carried with `occludes: false` |
| half-pillar item camo preview (cut to shape) | `blocked(SpecialModelPart cut to frame shape)` | deviation 7 standing; item draws its facing=down frame model |
| framing-saw half-pillar recipe | `not ported` | gate U14; no framing-saw recipe type anywhere in the package |
| everything from the 0.2.22 tables | unchanged | phases 1-34 green in the same run (slabcorner 34, post 33, blueprint-consume 32, pillar 31, cornerpillar 30 incl.) |

### Changelog for the resubmission

> Version 0.2.23 (supersedes 0.2.22). The framed half pillar ships: the
> pillar's cross-section over the half toward its facing (facing only,
> six directions — upstream's HalfPillarShapes half boxes), its camo
> drawn cut to that half, its facing taken as the opposite of the
> clicked face on placement, its facing cycled by the wrench in both
> spins with the camo carrier never rotating, with the same block
> entity, hammer removal, off-hand application and break returns as
> the other frames, crafted shapelessly from one framed slab corner
> (and back). `src/runtime.rs` gains the half-pillar box, the
> six-direction wrench cycle and the opposite-face placement rule
> (4 tests, 135 total); the package is 156,702 B, sha256
> `2e747067f7cdd0b75cfe505ea32424c2e49e884e3670b7e4464317aaf96f3df6`.

### Next slice

The **framed threeway corner pillar** (deep tier): `FBContent.java:213`
`BLOCK_FRAMED_THREEWAY_CORNER_PILLAR` (`FramedThreewayCornerPillarBlock`), from
deviation 1's remaining list updated above (the threeway corner pillars are the
next pillar-family registrations still not shipped). Gate first on its
class/state (confirm from the artefact whether it is facing-keyed like the
corner pillar or carries more), its threeway shape generator and its jar recipe
with file:line verdicts + mesh inventory, then on the pin surfaces (declared
properties, tuple shapes, shared frame BE, the corner-pillar facing/wrench
routes per part). Why it fits the tier: same carrier and box-cut renderer as
the corner pillar and half pillar, one new three-quarter box geometry, and its
recipe ingredients (gate from the jar; the corner pillar already ships) are
expected on the shipped surface. The in-game assertion that would prove it
(phase 36): craft per its gated jar recipe (ingredients consumed parsed),
place by exact state, apply gold (1 consumed parsed, readout exact), turn it
with the wrench parsed exact with its gated carrier behaviour, place against
a face and read the gated facing parsed, east-profile screenshot read-opened
vs the corner-pillar control (vision agreeing with parsed counts or
stop-and-report both artifacts), break drops parsed,
`SELFTEST_THREEWAYPILLAR` FAIL/`EXIT:1`. TDD red first (pure box rule),
bump 0.2.24.

## Slice: framed threeway corner pillar — gated `blocked(framedblocks:framed_slab_edge)` (2026-12-14, no package change)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `11cd4438f756aa5ed1fb90802dfde0cf7a9e38be` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version stays 0.2.23** —
no package byte changed (delivered `framedblocks.hmod` still 156,702 B, sha256
`2e747067f7cdd0b75cfe505ea32424c2e49e884e3670b7e4464317aaf96f3df6`, rebuilt twice this slice
byte-identical and `cmp`-identical to the delivered bytes), so there is no 0.2.24 to publish
(0.2.24 verified unused: no hit in the manifest, Cargo.toml, src/, data/, assets/ or e2e.sh).
Class **content**, tier **deep** (unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/threewaypillar/` (`gate.log`, `unit.log`, `lint.log`,
`package.log`, `package2.log`, `check-fits.log`, `verify.log`, `e2e-main.log`); report
`var/migration/slice-framedblocks-threewaypillar.md`. Slot status first: 5/5 running (other
ports), 7 waiting, no framedblocks lease, waiter or process (nothing adopted, none duplicated).
`BUILD_LOCAL` unset forwarded first on every step; the one scoped step is the game leg below,
after its forwarded failure was logged at the exact step. Registry entry versions untouched.

### Gate first — verdicts with citations (`threewaypillar/gate.log`)

Upstream re-read at `XFactHD/FramedBlocks` branch `26.1`, commit
`d048526f4d9ea96857155017c9c48a1f0476334a` (clone left in place, unmodified), and the artefact
jar `FramedBlocks-10.6.3.jar` (artefact wins):

- **Registration:** `common/FBContent.java:213` `BLOCK_FRAMED_THREEWAY_CORNER_PILLAR`
  (`FramedThreewayCornerPillarBlock::new`, :213 between vertical-sliced-slope and the double
  threeway corner pillar); `BlockType.java:112` generator `ThreewayCornerPillarShapes::generate`.
- **Class/state:** `common/block/pillar/FramedThreewayCornerPillarBlock.java:23` extends
  `FramedBlock`; `:30-33` adds only `FramedProperties.FACING_HOR` (horizontal facing,
  `FramedProperties.java:11`) and `TOP` (`:16`, boolean `top`); default `top=false` (`:26`),
  item-model source facing west (`:68-70`). It is *not* six-direction facing like the half
  pillar and carries one more property than the corner pillar.
- **Shapes (derived):** `ThreewayCornerPillarShapes.java:17-30` rotates the vertical-stairs
  `TOP_BOTH`/`BOTTOM_BOTH` shapes for NORTH through `makeHorizontalRotationsWithFlag`.
  Raw boxes `VerticalStairsShapes.java:31-35,47-51`, registered from SOUTH (`:59,62`), so the
  NORTH shape the threeway generator fetches is the 180-degree turn: full NW quadrant
  `(0,0,0,8,16,8)` plus the NE/SW diagonal halves (bottom half when `top=false`, top half when
  `top=true`), turned by facing with the corner pillar's convention (north NW, east NE,
  south SE, west SW; `CommonShapes.java:36-39`). Volume 2048 texels^3 — three of four
  quadrants, hence "threeway". Camo cut upstream is the same top/bottom horizontal-facing
  template family as the slab corner (`TemplateSpecs.java:43` vs `:36`).
- **Placement:** `:36-42` `withHalfFacing()` + `withTop()` (`PlacementStateBuilder.java:228-245,262-287`):
  on a vertical face the clicked half against the face's counter-clockwise neighbour picks the
  facing (`:181-195`) — byte-for-byte the rule the slab corner placement already ships
  (`runtime.rs slab_corner_placement`, proven phase 34) — and the clicked vertical half picks
  `top`; on a Y face the player's horizontal direction picks the facing (the one sub-route
  this gate did not verify a pin getter for: `OnBlockPlacedByEvent` exposes placer/face/click,
  `mod_api_generated.rs:18279-18286`, but no yaw/facing getter was found by grep — resolve by
  exact grep at re-dispatch).
- **Wrench/carrier:** `:45-50` PRIMARY is the default rotation (`IFramedBlock.java:553-555`,
  `state.rotate` — the horizontal facing quarter-turn, plain clockwise / sneaking
  counter-clockwise, `RotationDirection.java:69-71`), SECONDARY cycles `TOP`; `:63-65` returns
  the mode default (`WrenchRotationMode.java:50-55`): PRIMARY `TriState.DEFAULT` (carrier
  rotates with the frame), SECONDARY `TriState.FALSE` (carrier stays). Identical to the
  shipped corner-pillar/slab-corner arms (`frame_wrench`, `slab_corner_wrench_secondary`).
- **Jar recipe (the blocker):** `data/framedblocks/recipe/framed_threeway_corner_pillar.json`
  is shaped `["P","E"]` — P `framedblocks:framed_corner_pillar` (shipped 0.2.18), E
  `framedblocks:framed_slab_edge` (**not shipped**: no `FRAMED_SLAB_EDGE` in `FRAMES`, no
  block fact, no entry in the delivered package — all re-grepped this slice). Shipping the
  block without its recipe would strand inert content and falsify the gated recipe, so per
  the brief this stops at `blocked(framedblocks:framed_slab_edge)` — the same shape as the
  0.2.21 half-pillar gate (`blocked(framedblocks:framed_slab_corner)`, closed by 0.2.22).
- **Mesh:** jar blockstate `{"" -> framedblocks:block/framed_cube}`, item model parented on
  `framed_cube`, no block-model file (templated) — zero builtin/entity parents, nothing new
  to inventory beyond the port's plain-elements model precedent (slab corner model).
- **Pin per part:** declared `facing`+`top` (slab corner fact pattern), tuple shapes keyed
  `facing,top` (8 keys × 3 boxes), the shared frame BE type (`lib.rs:74-93` list + `FRAMES`
  loop), and the corner-pillar facing/wrench routes are all expressible with shipped
  precedents; the recipe ingredient family is the one absent part. Gate verdicts G1–G6/P1–P6
  with file:line in `gate.log`. No TDD red (nothing expressible for the missing family; the
  pure box/placement/wrench rules are gated above for the re-dispatch).

### In game — 0.2.23 legs green (phases 1–35)

Fresh main leg on the 0.2.23 launcher export at 11cd443 (its unpacked sources re-hashed
byte-identical to this port's `src/`; the rebuilt package `cmp`s identical to the delivered
bytes): **PASS**, `EXIT:0`, phases 1–35 in one run — halfpillar 35, slabcorner 34, post 33,
blueprint-consume 32, pillar 31, cornerpillar 30 and every earlier leg green in the same run
(`threewaypillar/e2e-main.log`). No screenshot claim is made for this slice (audit-only; no
new shape shipped). Two harness-only incidents, no production byte changed: the forwarded
e2e failed logged at the exact step (the remote runner has no `~/.cache` export —
`missing horizon-ctl`, `EXIT:1`), after which the leg ran scoped `BUILD_LOCAL=1` — the only
scoped step; and the first scoped attempt died at phase 22's save with `os error 28`
(`/tmp` transiently full, crash report in the scratch), re-ran clean after removing this
port's stale `framedblocks-home.*` scratches. The launcher wrapper itself now refuses the
11cd443 pin (its `SDK_PIN` moved to `7ec3f5b` with the 2026-12-14 repin), which is why the
leg ran on the existing export instead of a `--rebuild`.

### Ladder (11cd443, fresh this slice, forwarded first)

| Step | Result |
|---|---|
| `cargo test --offline` (forwarded, BUILD_LOCAL unset) | **135 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`lint.log`) |
| `cargo horizon-mod build` x2 (forwarded) | **156,702 B**, sha256 `2e747067f7cdd0b75cfe505ea32424c2e49e884e3670b7e4464317aaf96f3df6` both times, `BUILD2_IDENTICAL`, `CMP_DELIVERED_IDENTICAL` (`package.log`, `package2.log`) |
| `cargo horizon-mod check` / `fits --build 11cd443` (forwarded first, HORIZON_SDK_BASE set) | `framedblocks 0.2.23 (native-mod, format native-1/11cd4438…/e59da909…, for 26.3)`, 156702 bytes, same sha256, `CHECK_EXIT:0`; `11cd443 made for`, `FITS_EXIT:0` (`check-fits.log`) — no scoped step needed |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 (`verify.log`) |
| in game, main (`e2e-main.log`, phases 1–35) | **PASS**, `EXIT:0` (scoped-local, see above) |

Publishable as a new version: **no** (nothing changed; the 0.2.23 bytes stand).

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| threeway corner pillar block/recipe/placement/wrench | `blocked(framedblocks:framed_slab_edge)` | `gate.log` U1–U12/P1–P6: class/state/shapes/placement/wrench/carrier all gated expressible (slab-corner/corner-pillar precedents), jar recipe `P` over `E` with E absent from `FRAMES`, facts and package |
| framed slab edge (the missing ingredient) | `not ported` | gate U11: upstream `FBContent.java:183`, same FACING_HOR+TOP state, jar recipe 3 slabs -> 6 edges (ingredients shipped); next slice below |
| Y-face placement arm (`getHorizontalDirection`) | `not verified` (sub-route) | gate P5: pin event exposes placer/face/click but no yaw/facing getter was found by grep; resolve at re-dispatch |
| everything from the 0.2.23 tables | unchanged | phases 1–35 green in the same run above |

## Next slice

The **framed slab edge** (deep tier): `FBContent.java:183`
`BLOCK_FRAMED_SLAB_EDGE` (`FramedSlabEdgeBlock`, `common/block/slab/FramedSlabEdgeBlock.java:26`),
from this slice's `blocked(framedblocks:framed_slab_edge)` — the one absent part of the
threeway gate. Its state is the same horizontal `facing` + `top` pair (`:30-33`, default
`top=false` `:28`), its shapes are the half-depth bands `CommonShapes.SLAB_EDGE`
(`CommonShapes.java:30-34`: `(0,0,0,16,8,8)` bottom / `(0,8,0,16,16,8)` top rotated by
facing, via `SlabEdgeShapes.java:15-25`), placement is `withHorizontalFacing()` + `withTop()`
(`:44-51`), wrench PRIMARY facing-turn with carrier / SECONDARY top-cycle without (`:53-58`,
notify `:63-65` — the slab-corner arms verbatim), and its jar recipe is 3 framed slabs -> 6
slab edges, which the port already ships the ingredient for. Why it fits the tier: same
carrier, declared-property/tuple-shape facts and box-cut renderer as the slab corner, no new
surface. The in-game assertion that would prove it (phase 36 on that slice): craft 3 slabs ->
6 edges with the slabs consumed parsed, place by exact state, apply gold (1 consumed parsed,
readout exact), wrench facing turn parsed with carrier behaviour per gate, east-profile
screenshot read-opened vs the slab-corner control (vision agreeing with parsed counts or
stop-and-report both artifacts), break drops parsed, `SELFTEST_SLABEDGE` FAIL/`EXIT:1`.
TDD red first (pure slab-edge box rule), bump. Shipping it unblocks the threeway corner
pillar re-dispatch at the next version (gate `threewaypillar/gate.log` above: its boxes,
placement and wrench/carrier verdicts are already gated; only the Y-face placer-direction
getter remains to pin down).

## Recut 0.2.23: `11cd443` -> `7ec3f5b` (2026-12-14, evidence `repin-7ec3f5b/`)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3 (campaign pin of
2026-12-14; the `11cd443` pin above is retired). Slot status first: 5/5 running (other
ports), 9 waiting, no framedblocks lease, waiter or process (nothing adopted, none
duplicated). Queue was saturated at every step below, so every compile step forwarded
(`BUILD_LOCAL` unset) — checked with `build-slot.sh status` before each lease. The one
scoped-local step is the launcher game leg (ruling: launcher build while 0.2.109 refuses
the SDK `calls` asset; forwarded attempts logged first: `launcher-build-forwarded.log`
exit 10 on the release binary, `launcher-build-forwarded2.log` `LAUNCHER_EXIT:7` on the
remote). A duplicate pin-launcher compile started in a slot was abandoned on the
orchestrator's ruling once the already-installed pin-built launcher was confirmed at
`ports/_shared/bin/launcher-pinbuilt-7ec3f5b/horizon-launcher` (94,385,232 B); every
game leg below ran with `HORIZON_LAUNCHER_OVERRIDE` pointing at it (log line present).

Manifest flip (recorded): `horizon-mod.toml` `[native] horizon` `11cd4438…` ->
`7ec3f5b46c…` (sha256 `6512abfe…` -> `9e3211e9…`), version stayed **0.2.23** for the
recut proof; stale `.horizon/sdk` (11cd443) deleted so the tool fetched the 7ec3f5b SDK.
`e2e.sh` CTL default folder updated `horizon-11cd443` -> `horizon-7ec3f5b` (harness
adaptation, behaviour untouched). `runtime.rs`/`lib.rs` untouched for the recut: the
135-test suite compiles and passes against the 7ec3f5b API with **no signature-break
adaptation** (the enumerated breaking subset touches none of this port's uses).

| Step | Result |
|---|---|
| `cargo horizon-mod build` x2 (forwarded) | **156,826 B**, sha256 `82d83336da380f9ad66ecc6c75f18d63536ec13b4d9c23ecbf357c149b6a8a59` both, byte-identical (`build.log`, `package2.log`); delivered root bytes are the build output |
| `cargo test --offline` (forwarded; first attempt failed logged — remote copy lacked the fetched SDK path dep, `unit-forwarded1.log` `UNIT_EXIT:101`; rerun with the SDK fetch in the same lease) | **135 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`lint.log`) |
| `cargo horizon-mod check` / `fits --build 7ec3f5b…` (forwarded first, `HORIZON_SDK_BASE` = `sdk/7ec3f5b/channel`) | `framedblocks 0.2.23 (native-mod, format native-1/7ec3f5b…/e59da909…, for 26.3)`, 156826 bytes, same sha256, `CHECK_EXIT:0`; `7ec3f5b made for`, `FITS_EXIT:0` (`check-fits.log`) |
| in game, main (`e2e-main.log`, phases 1–35) | **PASS**, `EXIT:0` |
| in game, `SELFTEST_RECIPE=1` (`e2e-selftest-recipe.log`) | **FAIL**, `EXIT:1` |

Seven failed main attempts precede the green one (`e2e-main-attempt1..7.log`), all one
root cause, measured and fixed in the harness only (no production byte changed; the
recut package above is byte-identical in every attempt): at `7ec3f5b` `ctl look-at block`
aims at a face of the block's outline boxes (`agent_aim.rs: aim_block_impl`), where
`11cd443` aimed at cell-centre face points — state-dependent framing that emptied or
shifted the calibrated screenshot boxes (phase 12 straight SE 651 vs 4375 at noon under
the old aim; phase 13 TOP NW inverted; phase 14 in-wall top_row identical 354=354
because the aim point moved with the shape; phase 25 slope high-upper 0). Vision on the
kept shots confirmed every shape drew correctly throughout. Repairs, all measured with
the kept PNGs read open: `stair_shot` and every `*_east_shot` now aim at the fixed
11cd443-equivalent points (top-face (100.5,200.95,100.5); east-face
(100.95,200.5,100.5)), `gate14_view` at a fixed point, and the phase-12 straight-control
floor reads the SW+SE union box. Under the restored aim the east-profile counts reproduce
the 11cd443 numbers exactly (slabcorner 4971/0/8065, halfpillar 3061/2988/8923). The
in-wall differential then reads 320 vs 278 (42px, required >=12). `verify-sdk-package`
for the recut bytes was superseded the same day by the 0.2.24 package below (tree moved
straight to the slab-edge slice); the recut package itself is proved by check/fits above
and the phases 1–35 run on it.

## Slice 0.2.24 — the framed slab edge, at `7ec3f5b` (2026-12-14)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.24**
(real behaviour change; verified unused before the bump — no `0.2.24` in the manifest,
Cargo.toml, src/, data/, assets/ or e2e.sh). Class **content**, tier **deep**
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/slabedge/` (`gate.log`, `red.log`, `unit.log`,
`lint1.log`, `lint.log`, `package.log`, `package2.log`, `check-fits.log`, `verify.log`,
`e2e-main.log`, `e2e-selftest.log`, `screens/`); report
`var/migration/slice-framedblocks-slabedge.md`. Nothing is published by this slice — the
publisher appends 0.2.24 to the retained MR (#1946). Registry entry versions were not
edited by this slice.

### Gate first — verdicts with citations (`slabedge/gate.log`)

Upstream at `XFactHD/FramedBlocks` branch `26.1` commit `d048526f`, pack jar 10.6.3
cross-checked (artefact wins; every brief claim re-verified):

- **Registration:** `common/FBContent.java:183` `BLOCK_FRAMED_SLAB_EDGE`
  (`FramedSlabEdgeBlock::new`, `BlockType.java:82` generator `SlabEdgeShapes::generate`).
- **Class/state:** `FramedSlabEdgeBlock.java:26` extends `FramedBlock`; `:33-36` adds
  only `FramedProperties.FACING_HOR` (`FramedProperties.java:11`) and `TOP` (`:16`),
  default `top=false` (`:29`), item-model source the default state (`:76-78`).
- **Shapes:** `CommonShapes.java:30-34` `SLAB_EDGE` — bottom `(0,0,0,16,8,8)`, top
  `(0,8,0,16,16,8)`, NORTH half-depth band rotated by facing
  (`SlabEdgeShapes.java:19-21`); volume 1024 texels^3. Camo cut
  `TemplateSpecs.java:35` `createTopBottomHorFacingSpec` — the slab corner's family.
- **Placement:** `:39-45` `withHorizontalFacing()` + `withTop()`
  (`PlacementStateBuilder.java:70-88,262-287`): facing is the **placer's** horizontal
  direction on every face (not the click point, unlike the slab corner); half is
  DOWN->top, UP->bottom, vertical face -> clicked vertical half.
- **Wrench/carrier:** `:53-58` PRIMARY default Y rotation, SECONDARY cycles `TOP`;
  notify `:71-73` = mode default (`WrenchRotationMode.java:50-55`): PRIMARY
  `TriState.DEFAULT` (carrier rotates), SECONDARY `TriState.FALSE` (carrier None) —
  the slab-corner arms verbatim.
- **Jar recipe:** shaped `FFF`, `framedblocks:framed_slab` -> 6 slab edges (jar
  `framed_slab_edge.json`; `FramedRecipeProvider.java:208-212`). Ingredient ships.
  Framing-saw alternate exists (material 1536), not ported anywhere (standing row).
- **Mesh:** jar blockstate `{"" -> framedblocks:block/framed_cube}`, item parent
  `framed_cube`, zero block-model files — zero builtin/entity parents. Port pattern:
  plain-elements band model (item-source north/false `[0,0,0]-[16,8,8]`), item model
  parented on it, special-camo item definition (slab-corner precedent).
- **Pin per part (P1–P6):** declared facing+top and 8-key tuple shapes (slab-corner
  fact pattern), shared frame BE, PRIMARY/SECONDARY wrench routes, and placement glue
  all expressible. The placer-direction input resolves at this pin:
  `EntityRef::direction(host)` (`mod_api_generated_host.rs:831`, backend
  `Entity.getDirection` at `host/entities.rs:383-387`) — measured this slice that
  `entity_direction` is **not** callable on `dyn ServerHost` (E0599); the handle method
  is the route. This also resolves the threeway gate's P5 sub-route for its re-dispatch.
  Gate GREEN; no absent part.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_SLAB_EDGE` joins `FRAMES` (18); `slab_edge(facing, top)` in `frame_boxes` — the half-depth band turned by facing at the TOP-selected half; `frame_wrench` gains the slab-edge PRIMARY facing-turn arm with carrier `Some(spin)`; `slab_edge_wrench_secondary(top)` pure SECONDARY plan (TOP cycle, carrier `None`); `slab_edge_placement(player_facing, face, click)` pure placer-facing + withTop placement rule. 5 tests. |
| `src/lib.rs` | `framed_slab_edge` added to the one frame block-entity type's block list (its `FrameItem` arrives via the FRAMES loop); `on_block_placed_by` writes facing+top from the placer direction (`placer.entity().direction`) and the placement rule for a placed slab edge. Docs to eighteen frames. |
| content | `framed_slab_edge` block fact (stone template, declared `facing` + boolean `top`, default north/false, `occludes: false`, 8 shape values), blockstate (`{"" -> framed_cube}`, jar verbatim), plain-elements band block model, item model + special item definition, loot, mineable/axe tag, creative tab, en/pt lang, shaped recipe FFF to 6. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.24 (pin already 7ec3f5b from the recut above); description names the slab edge and its three-into-six craft, eighteen frames. |
| `tools/e2e.sh` | Phase 36 + `SELFTEST_SLABEDGE`; east shots aim at the fixed point (see recut section). |

### Deviations (recorded, not silent)

1. **SECONDARY wrench mode not reachable in game** (the standing global deviation, as
   for the slab corner): upstream's mode component toggled by sneak-use in air; this
   port's wrench has none, so only PRIMARY exists in game. The slab edge's SECONDARY
   rule (cycle TOP, carrier None) is implemented pure (`slab_edge_wrench_secondary`)
   and unit-tested; its in-game toggle remains deferred with the slope slices'.
2. **Placement with no placer writes nothing:** a non-player placement (placer `None`
   or a direction read of `None`) keeps the north/false default instead of upstream's
   `ctx.getHorizontalDirection()` (which is player-only by construction). Player
   placements — the only kind the game produces for a held item — always take the
   placer's facing.
3. **Structural rotation/mirror not ported** (`:61-68`, as for the slab corner): only
   placement and the PRIMARY wrench turn are reproduced.
4. **No waterlogging** (the stone template carries no `waterlogged`), as for every shape.
5. **Fractional occlusion shapes not ported** (`occludes: false`), as for the slab corner.
6. Deviation 1's remaining list is updated by this slice: the framed slab edge is no
   longer in it (it ships, with its placer-facing placement rule ported); the threeway
   corner pillars (unblocked by this slice — re-dispatch next, Y-face getter now pinned
   above), the straight/threeway pillars and pillar sockets, the adjustable/divided
   double panels, the other double blocks and doors still are.

### TDD red to green

Red first (`slabedge/red.log`, forwarded `BUILD_LOCAL` unset): 5 new tests against the
missing API — 17 not-found errors (`FRAMED_SLAB_EDGE`, `slab_edge_placement`,
`slab_edge_wrench_secondary`), `UNIT_EXIT:101`. Two compile iterations on the glue:
`entity_direction` is not a `dyn ServerHost` method (E0599, logs ephemeral in
`unit.log` history — final route `EntityRef::direction`, see gate P5). Green:
**140 passed** (135 carried + 5), fmt clean (first forwarded lint round showed fmt
diffs in the new code only, applied from the diff), clippy `-D warnings` exit 0
(`lint1.log` first round, `lint.log` clean).

### In game (phase 36, launcher build at 7ec3f5b, evidence `ports/_shared/evidence/framedblocks/slabedge/`)

Main leg `e2e-main.log`: **PASS**, `EXIT:0`, phases 1–36 in one run (halfpillar 35,
slabcorner 34, post 33, blueprint-consume 32, pillar 31, cornerpillar 30 and earlier
legs green in the same run). Verbatim phase-36 readbacks:

```
== 36. the framed slab edge wears its gold camo cut to its half band, crafted three slabs into six edges ==
  framed slab edge grid result: framedblocks:framed_slab_edge 6
  framed slab edge state: framedblocks:framed_slab_edge[facing=south,top=true]
  read: framedblocks camo 100 200 100 = none
  minecraft:gold_block before the slab edge click: 3, after: 2
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  framed slab edge after the wrench click: framedblocks:framed_slab_edge[facing=west,top=true]
  framed slab edge after the sneaking wrench click: framedblocks:framed_slab_edge[facing=south,top=true]
  framed slab edge after the second wrench click: framedblocks:framed_slab_edge[facing=west,top=true]
  placed framed slab edge state: framedblocks:framed_slab_edge[facing=south,top=false]
  placed framed slab edge state: framedblocks:framed_slab_edge[facing=west,top=true]
  edge east profile: up-south=5021 up-north=0 low-south=0 wide=12004 in slabedge-edge.png
  cornerctrl east profile: up-south=4971 up-north=0 low-south=0 wide=8065 in slabedge-cornerctrl.png
  break: {... "drops":{"framedblocks:framed_slab_edge":1,"minecraft:gold_block":1} ...}
```

The shaped recipe crafts 6 edges with the 3 framed slabs consumed parsed (slabs back
to baseline, edges +6). The exact-state south/true edge's block entity reads `none`; a
survival right click from the verified south viewpoint `[100,200,102]` consumes exactly
one gold (parsed 3 to 2) and the readout parses `minecraft:gold_block (item
minecraft:gold_block)`. The wrench PRIMARY turns south to west (plain), west to south
(sneaking: counter-clockwise), south to west (plain), with the gold readout unchanged
throughout (the carrier rotates; a gold camo carries no facing/top). Placement proves
the placer-facing rule twice in game, after probe legs (`probe*.log`, `probe.sh` in the
evidence dir) measured why the naive form fails at this pin: the direction read at
placement time lags the interact aim's rotation, so each leg first looks at its target
face and waits for the facing to sync; and the east-face leg stands at x102, not the
slab corner's close x100.8, because there the default north band intersects the player
AABB and vanilla refuses the placement outright (`inventory_change:{}` measured). From
the north side looking south at the platform top it lands `facing=south,top=false`
(off the north default in facing), and against a stone east face from x102 looking west
it lands `facing=west,top=true` (both off default), each consuming one edge item
(parsed) and reading `none`. From phase 31's east viewpoint (player `[102,200,100]`),
the south/true edge fills the up-south region (5,021 gold, up-north 0, low-south 0,
wide 12,004) against the slab-corner control from the same viewpoint (4971/0/8065, the
phase-34 numbers reproduced exactly under the fixed east aim): the wide differential
proves the full-width band against the quarter. The break drops `framed_slab_edge` 1 +
gold 1. Counterfactual: `SELFTEST_SLABEDGE=1` (`e2e-selftest.log`, PASS-to-phase-36
then FAIL) asserts the edge's up-north reached half its up-south -> **FAIL**, `EXIT:1`.

Vision (kept shots in `slabedge/screens/`, opened with `read`; independent recount in
`screens/pixel-counts.log` reproduces 5021/0/12004 and 4971/0/8065 exactly):
`slabedge-edge.png` shows the gold top face spanning the full depth of the upper band;
`slabedge-cornerctrl.png` shows the smaller quarter top with grey platform behind it.
Vision and parsed counts agree on both; no discrepancy. Two harness-only incidents, no
production byte changed after the first build: the first main attempt failed leg 1's
placement on the direction lag above (`e2e-main-attempt1.log`), and the probe legs
measured the lag and the east-face collision refusal before the legs were shaped as
shipped.

### Ladder (7ec3f5b)

| Step | Result |
|---|---|
| `cargo test --offline` (forwarded, BUILD_LOCAL unset) | **140 passed**, 0 failed (`unit.log`) |
| `cargo fmt --check`, `cargo clippy --all-targets --offline -- -D warnings` (forwarded) | exit 0 (`lint1.log` first round: fmt diffs in the new code only, applied; `lint.log` clean, FMT_EXIT:0, CLIPPY_EXIT:0) |
| `cargo horizon-mod build` x2 (forwarded, BUILD_LOCAL unset) | **160,456 B**, sha256 `1e8cfcdf98df6af33ee742c3992ebcd449c468c347ea5fc745ab492bb5c164f9` both times, byte-identical (`package.log`, `package2.log`); delivered root bytes are the build output copied to the port root |
| `cargo horizon-mod check` + `fits --build 7ec3f5b…` (forwarded, HORIZON_SDK_BASE channel) | `framedblocks 0.2.24 (native-mod, format native-1/7ec3f5b…/e59da909…, for 26.3)`, 160456 bytes, same sha256, `CHECK_EXIT:0`; `7ec3f5b made for`, `FITS_EXIT:0` (`check-fits.log`) |
| `verify-sdk-package.py framedblocks` | 1/1, exit 0 (`verify.log`) |
| in game, main (`e2e-main.log`) | **PASS**, `EXIT:0` (phases 1–36) |
| in game, `SELFTEST_SLABEDGE=1` (`e2e-selftest.log`) | **FAIL**, `EXIT:1` |
| `check-slice.py framedblocks --strict` / `check-e2e-logs.py framedblocks{,-e2e} --strict` / `check-skills.py --notes` | re-run fresh after this section; counts in the slice report |

Package sha256 changed: publishable **yes** — the publisher appends 0.2.24 to the
retained MR (#1946, surgery already done); this slice does not publish and did not edit
the entry.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| slab edge shaped recipe (FFF, 3 framed slabs to 6 edges) | `tested` | phase 36: grid result `framed_slab_edge 6` parsed; slabs back to baseline, edges +6 |
| slab edge block entity + exact state (south/top=true) | `tested` | phase 36: `ctl block` state parsed exact; readout `none` before camo |
| apply gold by right click (survival, exactly 1 consumed) | `tested` | phase 36: count parsed 3 to 2 from the verified south viewpoint; readout `= minecraft:gold_block (item minecraft:gold_block)` |
| wrench PRIMARY facing turn with carrier (south-west-south-west) | `tested` | phase 36: states parsed exact after plain, sneaking and plain clicks (craft/gold/wrench legs of the first main attempt, `e2e-main-attempt1.log`); gold readout unchanged |
| placement placer-facing + clicked half (up from north -> south,false; east upper -> west,true) | `tested` | phase 36: both placed states parsed exact, one edge item consumed each (parsed), readout `none`; look-at-first sync + x102 viewpoint measured in `probe*.log` |
| camo drawn cut to its south half band (east face vs slab-corner control) | `tested` | phase 36: edge 5021/0 wide 12004 vs corner 4971/0 wide 8065; screenshots read, recount exact; `SELFTEST_SLABEDGE` fails |
| break drops edge + camo | `tested` | phase 36: drops parsed (`framed_slab_edge` 1 + gold 1) |
| SECONDARY wrench TOP cycle (carrier None) | `unit-tested only` | runtime test (`slab_edge_wrench_secondary`); in-game toggle is the standing global wrench-mode deviation 1 |
| slab-edge boxes for all 8 facing/top states | `unit-tested only` | runtime tests (per-state exact boxes + volume); south/true drawn in game, south/false and west/true placed, west/true reached by wrench |
| structural Rotation/mirror | `not ported` (deviation 3) | gate U8; no pin surface gated |
| waterlogging | `not ported` | gate; deviation 4 |
| fractional occlusion shapes | `not ported` (deviation 5) | collision box carried with `occludes: false` |
| slab-edge item camo preview (cut to shape) | `blocked(SpecialModelPart cut to frame shape)` | deviation 7 standing; item draws its north/false frame model |
| framing-saw slab edge recipe | `not ported` | gate U9; no framing-saw recipe type anywhere in the package |
| threeway corner pillar (from the gate above) | `blocked(framedblocks:framed_slab_edge)` lifted by this slice | its ingredient now ships; re-dispatch next slice below (Y-face getter pinned in gate P5) |
| everything from the 0.2.23 tables | unchanged | phases 1–35 green in the same run (phase 36 main leg) |

### Changelog for the resubmission

> Version 0.2.24 (supersedes 0.2.23, recut at Horizon 7ec3f5b). The framed slab edge
> ships: the half-depth band of its facing and its lower or upper half (facing and
> top — upstream's CommonShapes slab-edge half bands), its camo drawn cut to that
> band, its facing taken from where you look and its half from where you click when
> placed, its facing turned by the wrench PRIMARY with the camo carrier rotating,
> with the same block entity, hammer removal, off-hand application and break returns
> as the other frames, crafted three framed slabs into six edges.
> `src/runtime.rs` gains the slab-edge box, the placer-facing placement rule and the
> SECONDARY top-cycle rule (5 tests, 140 total); the package is 160,456 B, sha256
> `1e8cfcdf98df6af33ee742c3992ebcd449c468c347ea5cf745ab492bb5c164f9`.

### Next slice

The **framed threeway corner pillar re-dispatch** (deep tier), unchanged from the
threeway gate section above except its blocker is lifted: `FBContent.java:213`
`BLOCK_FRAMED_THREEWAY_CORNER_PILLAR` (horizontal `facing` + `top` only, `:30-33`),
its derived three-quadrant boxes (`ThreewayCornerPillarShapes.java:17-30` over the
vertical-stairs TOP_BOTH/BOTTOM_BOTH shapes), placement (`withHalfFacing()` +
`withTop()`, `:36-42`) and wrench (PRIMARY facing/carrier, SECONDARY top/no-carrier,
`:45-50,63-65` — the slab-corner arms), and its jar recipe (`P` framed corner pillar
over `E` framed slab edge, both shipped). The Y-face placement arm's placer-direction
getter is now pinned: `EntityRef::direction(host)` (this slice's gate P5) — but note
the measured lag: at 7ec3f5b the direction read at placement time can lag the interact
aim's rotation, so the leg must set the player's facing with an explicit look-at (and
wait) before the placing interact, as phase 36 does. Why it fits the tier: same carrier
and box-cut renderer, its gate (`threewaypillar/gate.log` U1–U12/P1–P6) is already
green per-part. The in-game assertion that would prove it (phase 37): craft P over E
with both ingredients consumed parsed, place by exact state, apply gold (1 consumed
parsed, readout exact), wrench turn parsed with carrier behaviour, Y-face and
vertical-face placements parsed exact (placer facing set by look-at first), east-profile
screenshot read-opened vs the corner-pillar control (vision agreeing with parsed counts
or stop-and-report both artifacts), break drops parsed, `SELFTEST_THREEWAYPILLAR`
FAIL/`EXIT:1`. TDD red first (pure threeway box rule), bump 0.2.25.
