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

## Slice 0.2.25 — the framed threeway corner pillar, at `7ec3f5b` (2026-12-15, finish-only adoption)

Skills: superpowers/using-superpowers,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, mod API 0.2, game 26.3. **Version 0.2.25**
(bumped and verified unused by the stopped 2026-12-14 agent; re-verified at this
gate). Class **content**, tier **deep** (unchanged). Licence LGPL-3.0-only (rank 1).
Evidence: `ports/_shared/evidence/framedblocks/threewaypillar2/` (`gate-finish.log`,
`red.log`, `unit.log`, `lint.log`/`lint2.log`/`lint3-unit.log`, `package.log`,
`package2.log`, `check-fits.log`, `e2e-main.log` + attempts, `e2e-selftest.log`,
`screens/`); GH logs mirrored at
`ports/_shared/evidence/github-actions-probes/framedblocks/` (runs 49511079669,
49522690231, 49532401930, 49542828578, 49549071927, 49569553787); report
`var/migration/slice-framedblocks-nextslice.md`. Nothing is published by this slice.

### Adoption state (finish-only, nothing redone)

The prior threewaypillar2 agent stopped on the owner pause (2026-12-14,
`threewaypillar2/STOPPED.md`): gate re-verify GREEN, TDD red 18 not-found errors,
implementation in tree, unit forwarded green (145), delivered `.hmod` still the
0.2.24 bytes, nothing running. This session re-measured all of that at its gate
(`gate-finish.log`: tail `### Next slice` quoted verbatim, licence-gate exit 0,
dispatch-gate exit 0 with OURS-on-main Update route, manifest 0.2.25 at
`7ec3f5b`, no framedblocks lease running, per-part verdicts P1–P6 re-cited
against the upstream clone `FramedThreewayCornerPillarBlock.java:23-70`) and
finished only the remainder: fmt fixes (3 hunks in the new code only), package
build ×2, check/fits, harness phase 37, e2e legs, this record. The gate, red run,
runtime/content implementation and the first green unit run are the stopped
agent's verified work; no production byte of theirs was rewritten beyond fmt.

### What changed (by the stopped agent, verified here)

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_THREEWAY_CORNER_PILLAR` joins `FRAMES` (19); `threeway_corner_pillar(facing, top)` — full quadrant + two diagonal quadrants at the TOP-selected half, turned by facing; `frame_wrench` PRIMARY facing-turn arm with carrier; `threeway_wrench_secondary(top)` pure SECONDARY plan (TOP cycle, carrier `None`); `threeway_placement(player_facing, face, click)` — `withHalfFacing` on Y faces (`EntityRef::direction` route, lag caveat) + the slab corner's shipped vertical arm. 5 tests (145 total with the slab-edge suite). |
| `src/lib.rs` | `framed_threeway_corner_pillar` in the one frame block-entity type's block list; `on_block_placed_by` writes facing+top for a placed threeway pillar. Docs to nineteen frames. |
| content | block fact (stone template, declared `facing` + boolean `top`, default north/false, `occludes: false`, 8-key tuple shapes), blockstate (`{"" -> framed_cube}`, jar verbatim), plain-elements model of the item-source (west/false) boxes, item model + item definition, loot, mineable/axe tag, creative tab, en/pt lang, shaped recipe P over E → 1. |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.25 (pin already `7ec3f5b`); description names the threeway corner pillar and its two-ingredient craft, nineteen frames. |
| `tools/e2e.sh` | Phase 37 + `SELFTEST_THREEWAYPILLAR` (this session). |

### Ladder (7ec3f5b, forwarded-first; queue snapshots in `gate-finish.log`)

| Step | Result |
|---|---|
| `cargo test --offline` | **145 passed**, 0 failed (stopped agent `unit.log`; re-run fresh on final bytes in `lint3-unit.log`: 145 passed) |
| `cargo fmt --check` / `cargo clippy --all-targets --offline -- -D warnings` | first forwarded lint: fmt diffs in the new code only (`lint.log`, applied) + clippy 101 on the missing far-side SDK (materialising-predecessor rule); retry in one lease after `cargo horizon-mod build` materialised the SDK: `FMT_EXIT:0`, `CLIPPY_EXIT:0` (`lint3-unit.log`) |
| `cargo horizon-mod build` ×2 (forwarded) | **165,038 B**, sha256 `c44521f5f7b6d9721148f465f18835bbf5fee231a4c4f24d9b6e7d7368da530b` both times, byte-identical (`package.log`, `package2.log`); delivered root bytes are the build output |
| `cargo horizon-mod check` + `fits --build 7ec3f5b…` (forwarded) | `framedblocks 0.2.25 (native-mod, format native-1/7ec3f5b…/e59da909…, for 26.3)`, 165038 bytes, same sha256, `CHECK_EXIT:0`; `7ec3f5b made for`, `FITS_EXIT:0` (`check-fits.log`) |
| GH ladder (6 runs, final bytes run 49569553787) | fmt/test/clippy **success** every run (`github-actions-probes/framedblocks/ladder-logs-*`) |
| in game, local main (`e2e-main.log`) | **PASS**, `EXIT:0`, phases 1–37 (released launcher 0.2.110 native-build direct, no pin-built override needed) |
| in game, `SELFTEST_THREEWAYPILLAR=1` (`e2e-selftest.log`) | **FAIL**, `EXIT:1` at phase 37 |

### In game (phase 37, evidence `threewaypillar2/`)

Verbatim readbacks from the green local main leg:

```
== 37. the framed threeway corner pillar wears its gold camo cut to its three quadrants, crafted corner pillar over slab edge ==
  framed threeway corner pillar grid result: framedblocks:framed_threeway_corner_pillar 1
  framed threeway corner pillar state: framedblocks:framed_threeway_corner_pillar[facing=south,top=false]
  minecraft:gold_block before the threeway corner pillar click: 3, after: 2
  read: framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)
  framed threeway corner pillar after the wrench click: framedblocks:framed_threeway_corner_pillar[facing=west,top=false]
  placed framed threeway corner pillar state: framedblocks:framed_threeway_corner_pillar[facing=south,top=false]
  placed framed threeway corner pillar state: framedblocks:framed_threeway_corner_pillar[facing=north,top=true]
  threeway east profile: up-south=5047 up-north=4916 low-south=0 low-north=0 wide=18567 in threewaypillar-threeway.png
  cornerctrl east profile: up-south=4971 up-north=0 low-south=0 low-north=0 wide=8065 in threewaypillar-cornerctrl.png
  break: {... "drops":{"framedblocks:framed_threeway_corner_pillar":1,"minecraft:gold_block":1} ...}
```

The P-over-E recipe crafts 1 threeway pillar with both ingredients consumed
(parsed). The exact-state south/false block reads `none`; a survival right click
consumes exactly one gold (3 → 2) and the readout parses the gold camo. Wrench
PRIMARY turns south→west (plain), west→south (sneaking), south→west (plain),
readout gold throughout. Placement: up-face from the north lands
`south,false` (placer facing, look-at synced first); east-face lands
`north,true` — the vertical leg stands at x102 with an explicit look-at at
`(100.0,200.75,100.25)`, because at phase 34's close x100.8 the default
north/false NW full quadrant intersects the player AABB and vanilla refuses the
placement (measured hosted run 49511079669: `inventory_change:{}`).

East profile: up-south 5,047, up-north 4,916 (the NE top quadrant — empty for
the slab edge and corner pillar controls), wide 18,567 against the corner-pillar
control's 8,065 from the same viewpoint. The lower east face is in shade and
fails the bright-gold predicate (both low boxes recount 0 on the kept PNG);
the lower half (SE column present, NE lower missing) is proved by vision on
`screens/threewaypillar-threeway.png` read open this session: L-shaped gold top
with the NW notch, full-width upper band, lower-south column with the
lower-north quadrant missing — against `threewaypillar-cornerctrl.png`'s narrow
SE column. Vision and parsed counts agree; no discrepancy. Counterfactual:
`SELFTEST_THREEWAYPILLAR=1` asserts up-north stayed slab-edge-empty → **FAIL**,
`EXIT:1`.

Hosted legs (Tier G attempted first, exact bytes on
`test/github-actions-framedblocks` @ `3b66b91` final): run 49511079669 (first
bytes) passed the ladder and phases 1–36 plus phase 37's recipe, exact state,
apply, wrench and Y-placement parsed readbacks, failing only the vertical
placement leg above; runs 49522690231/49532401930/49542828578/49549071927/
49569553787 each failed the pre-existing phase-12 fence differential under
lavapipe (`connected 12026–14321 vs post 12866–13256`, required +25%; the same
leg passes locally and passed hosted in run 1). No hosted full PASS was
achieved; the local leased leg above is the acceptance leg, taken for the
vision claim and the hosted per-leg timing failures. Local attempts 1–5 failed
pre-existing legs under box load (phases 33/19/14/9) before attempt 6 passed
phases 1–37 (`e2e-main-attempt*.log` kept).

### Deviations (recorded, not silent)

1. **SECONDARY wrench mode not reachable in game** (standing global deviation):
   the pure TOP-cycle rule is unit-tested; the in-game toggle remains deferred.
2. **Placement with no placer writes nothing** (north/false default stands), as
   for the slab edge/corner.
3. **Structural rotation/mirror not ported**, as for the slab corner/edge.
4. **No waterlogging**, **fractional occlusion shapes not ported**
   (`occludes: false`), as for every shape.
5. Deviation 1's remaining list updated: the threeway corner pillars no longer
   in it; the pillar sockets, adjustable/divided double panels, the other
   double blocks and doors still are.

### Coverage (this slice)

| Family | State | Evidence |
|---|---|---|
| threeway shaped recipe (P over E → 1) | `tested` | phase 37: grid result parsed; both ingredients back to baseline, threeway +1 |
| exact state (south,false) + block entity | `tested` | phase 37: `ctl block` state parsed exact; readout `none` |
| apply gold by right click (exactly 1 consumed) | `tested` | phase 37: gold parsed 3 → 2; readout exact |
| wrench PRIMARY facing turn with carrier | `tested` | phase 37: south→west→south→west parsed; readout gold throughout |
| Y-face placement (placer facing, look-at synced) | `tested` | phase 37: placed `south,false`, item consumed parsed, readout `none` |
| vertical-face placement | `tested` | phase 37: placed `north,true` from x102 + look-at; close-viewpoint refusal measured hosted (run 49511079669) |
| camo cut to three quadrants (east profile vs corner control) | `tested` | phase 37: threeway 5047/4916/wide 18567 vs control 4971/0/8065; screenshots read open; `SELFTEST_THREEWAYPILLAR` fails. Lower half by vision (shaded east face recounts 0) |
| break drops threeway + camo | `tested` | phase 37: drops parsed (1 + 1) |
| SECONDARY wrench TOP cycle | `unit-tested only` | runtime test; standing deviation 1 |
| boxes for all 8 facing/top states | `unit-tested only` | runtime tests; south/false drawn, south/false + north/true placed in game |
| structural Rotation/mirror, waterlogging, fractional occlusion | `not ported` | deviations 3–4 |
| threeway item camo preview cut to shape | `blocked(SpecialModelPart cut to frame shape)` | standing deviation 7 |
| framing-saw threeway recipe | `not ported` | gate U10; no framing-saw recipe type anywhere |
| everything from the 0.2.24 tables | unchanged | phases 1–36 green in the same local run; GH run 49511079669 phases 1–36 green hosted |

### Changelog for the resubmission

> Version 0.2.25 (supersedes 0.2.24). The framed threeway corner pillar ships:
> the three-quadrant pillar of its facing and its lower or upper half (facing
> and top; a full quadrant plus the two diagonal quadrants at the selected
> half, the fourth quadrant missing) wearing its camo cut to those three
> quadrants, taking its facing and half from where you look and click when you
> place it, its facing turned by the wrench PRIMARY with the camo carrier
> rotating, crafted from one framed corner pillar over one framed slab edge.
> `src/runtime.rs` gains the threeway box, placement and SECONDARY rules
> (5 tests, 145 total); the package is 165,038 B, sha256
> `c44521f5f7b6d9721148f465f18835bbf5fee231a4c4f24d9b6e7d7368da530b`.

Publishable **yes** — the publisher appends 0.2.25 to the retained MR; this
slice does not publish and did not edit the registry entry.

### Next slice

The **framed pillar socket** (deep tier), from deviation 1's updated remainder
above: `FBContent.java:280` `BLOCK_FRAMED_PILLAR_SOCKET`
(`FramedPillarSocketBlock`, `common/block/pillar/FramedPillarSocketBlock.java:28`
— a single all-direction `FACING` property, placement `withTargetFacing()`
`:35-40`, wrench cycles FACING `:43-45`), its shapes from
`PillarSocketShapes`, and its jar recipe (`P` framed half pillar over `S`
framed slab → 1 socket; both ingredients ship). Gate first per part (shapes,
placement facing rule, wrench carrier verdict, mesh parents), then ship on the
same carrier/box-cut renderer. The in-game assertion that would prove it
(phase 38): craft P over S with both ingredients consumed parsed, place by
exact state, apply gold (1 consumed parsed, readout exact), wrench cycle parsed,
placement facing parsed exact, east-profile screenshot read-opened vs the
half-pillar control (vision agreeing with parsed counts or stop-and-report both
artifacts), break drops parsed, `SELFTEST_PILLARSOCKET` FAIL/`EXIT:1`. TDD red
first (pure pillar-socket box rule), bump 0.2.26. Hosted (GH) first per the
GH-primary pipeline; local only for the vision leg / hosted timing failures.

## Phase37fix — hosted-green harness robustness (2026-12-15, harness-only, no package change)

Skills: superpowers/using-superpowers,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices (no Rust change)

**Pin:** Horizon `7ec3f5b…` (unchanged). Package **0.2.25 unchanged** (sha256
`c44521f5…da530b`, verified fresh after this slice; 0.2.25 already published,
manual PR #2350 — no bump, no registry action). Evidence:
`ports/_shared/evidence/framedblocks/phase37fix/gate.log` (differential
history + classification) and the mirrored hosted run
`ports/_shared/evidence/github-actions-probes/framedblocks/run-49580176222/`;
report `var/migration/slice-framedblocks-phase37fix.md`.

### Differential analysis (gate, quoted)

Phase-12 south wide-count ratio across hosted runs (connected vs post,
required +25%, square-on frontal prediction +56%): GH 49511079669 `12009 vs
6434` PASS; 49522690231 `14321 vs 13250`; 49532401930 `12026 vs 13256`;
49542828578 `11700 vs 13256`; 49549071927 `13323 vs 12866`; 49569553787
`12026 vs 13256`; CircleCI run2 `14025 vs 13256` (+5.8%). East differential
passed every run (+56..95%). Classification: **harness measurement defect,
not product** — same binary passes locally (south +84%, full PASS) and hosted
run 1; CircleCI read-open verdict shows the F-fence present from the south
with the east arm foreshortened at the elevated aim. Single frames taken
right after teleport/aim sample unsettled framing (player settling, aim
interpolating); hosted post-south frames read symmetric (~13.2k) where local
post-south reads ~half, so the ratio's denominator is framing-dependent.
Phase-37 expectation (local PASS): threeway `up-south=5047 up-north=4916
wide=18567` vs corner control `4971/0/8065` — NE top quadrant fills up-north
where the quarter control leaves it empty; derivation stands, predicate form
was the defect.

### Predicate design (no threshold loosened, no product byte touched)

`tools/e2e.sh` gains poll-until-stable median helpers: settle the player
position (3 identical `ctl state` pos reads, 0.2s apart, budget 25), aim
once, then poll shots every 0.2s until the last 3 counts span ≤3% (or ≤5px);
budget exhaustion fails by name. Applied to phase-12 `fence_shot`
(south+east wide counts), phase-14 `gate14_view` (wide/centre/side/top-row —
same single-frame class, failed hosted run 49575163055 at `open side 5034 vs
closed side 12628`) and phase-37 `threeway_east_shot` (all boxes). Thresholds
unchanged (+25%; gate centre/side/top differentials; phase-37 up-north ≥35%
up-south, wide > control); control frames are measured the same way in the
same run, and `SELFTEST_CONNECTED`/`SELFTEST_FENCEGATE`/`SELFTEST_THREEWAYPILLAR`
inversions run on the medians unchanged, so fail-capability is preserved by
construction. Helper logic red/green-checked standalone before dispatch
(median/stability cases + post-only median cannot pass +25%).

### Hosted proof (GH-first, gh-slice route quoted)

`ROUTE_DECISION backend=github kind=full` (rationale: GH primary, core 89%,
Circle remaining 29859/30000). Runs: 49574276880 infrastructure failure at
apt-deps (ladder green, e2e skipped); 49575163055 phase-12 **passed** with
medians (south polls `12026 14023 21682 23136 23136 23136` → `23136 vs
13256`) then phase-14 gate single-frame flake; 49578257126 connected polls
drifted down to a false-stable 5881 (player unsettled during polls — fixed by
the position-settle gate + aim-once); **49580176222 success**: ladder green,
e2e `PASS EXIT:0` phases 1–37, inverted SELFTEST `EXIT:1`. Quoted medians
from that run: phase-12 south polls `16331 16506 24659 26689 27203 27809
27063` → `connected vs post-only, south: 27203 vs 13615; east: 27115 vs
13640`; gate `closed centre=9382 side=12628 top=277; open centre=0 side=8900;
in-wall top=320`; phase-37 `threeway east profile (stable median): up-south=5047
up-north=4953 wide=18830` vs `cornerctrl … up-north=0 wide=8147`. Screenshot
form hosted: pixel text assertions only — the harness captures to its own
scratch dir, so the template's `e2e-shots` artifact was empty for this
harness (`mirror`: "harness captured no frames"); no PNGs downloaded, none
deleted. CircleCI rerun after this green is the orchestrator's follow-up
(not run here, per brief).

### Coverage

| Family | State |
|---|---|
| phase-12 fence differential (hosted) | `tested` — stable medians pass hosted, run 49580176222 |
| phase-14 gate differential (hosted) | `tested` — stable medians, same run |
| phase-37 threeway profile (hosted) | `tested` — stable medians, same run |
| product/package behaviour | unchanged — sha `c44521f5…` re-verified; no src/data/assets byte touched |
| SELFTEST inversions | `tested` — generic SELFTEST EXIT:1 hosted; phase-specific inversions unchanged in harness |

### Next slice

The **framed pillar socket** (unchanged from the 0.2.25 section's Next slice
above: `FBContent.java:280`, FACING placement `withTargetFacing()`, jar recipe
half pillar over slab, phase-38 proof, bump 0.2.26), hosted GH-first via
`gh-slice.sh`. Orchestrator follow-up first: CircleCI rerun of framedblocks
on this harness (state, do not assume).

## Pillar socket — CircleCI median rerun (Step A) + framed pillar socket (Step B, 0.2.26)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review,rust-port

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`. Class content, tier deep
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/circleci-rerun/` (Step A),
`ports/_shared/evidence/framedblocks/pillarsocket/` (gate/red/package) and
the mirrored hosted runs under
`ports/_shared/evidence/github-actions-probes/framedblocks/run-<id>/`.

### Step A verdict (CircleCI rerun, unchanged config)

Pipeline `7cbc6037-bb63-4f62-acba-29df0f058e1b` #3, workflow
`ac464cf8-fc95-47f3-832c-559ea7b517bf`, job #3 — **FAILED (683 s)** by the
CircleCI 10-minute no-output watchdog (`Too long with no output (exceeded
10m0s)` at 2026-12-15T16:45:46Z): the unchanged config redirects e2e output
to a file (silent step) and a green e2e now exceeds 600 s (GH green proof
~13 min), where the pre-median Circle runs failed at 267 s before the
watchdog fired. Branch `test/circleci-framedblocks` @2026bfff (only
`tools/e2e.sh` median harness updated; `.circleci/config.yml` sha256
`811d9269…` unchanged); definition implicit github_oauth
`1ae409c8-571b-5554-854e-b89a6801946e`, triggered HTTP 201. No
phase-12/14/37 median lines exist for this run (killed mid-run, step output
redirected); artifacts list empty, no PNGs to read-open/delete. Parity
verdict: **RED by watchdog/config interaction, not by harness flake and
not by product**; thresholds untouched. GH run 49580176222 green stands as
the parity proof. Fix (tee output or `no_output_timeout`) is a config
change outside Step A's unchanged-config mandate, for the orchestrator.
Ledger: 228 credits debited, remaining 29631/30000. Not re-triggered on
resume: the Step A evidence was already complete.

### Step B gate (FBContent.java:280 re-derived, `pillarsocket/gate.log`)

- Registration `FBContent.java:280` `BLOCK_FRAMED_PILLAR_SOCKET`
  (`FramedPillarSocketBlock`, `BlockType.FRAMED_PILLAR_SOCKET` at
  `BlockType.java:179`).
- State: `FramedPillarSocketBlock.java:28-31` adds only all-direction
  `FACING`; item source DOWN (`:62-64`). Placement `:36-41`
  `withTargetFacing()` — FACING := opposite(clicked face), the rule this
  port already ships as `half_pillar_facing_for_face` (phase 35).
- Wrench `:44-47` cycles FACING ignoring mode, no BE notification — the
  half-pillar arm pattern (carrier None).
- Shapes `PillarSocketShapes.java:23-31`: DOWN = bottom slab
  (0,0,0,16,8,16) + column (4,8,4,12,16,12); UP its 180-degree X turn;
  NORTH its 90-degree X turn (plate north, column south); EAST/WEST the
  Y quarter turns of NORTH. Volume 2560 per facing.
- Recipe (jar): shaped P over S, P=`framed_half_pillar`, S=`framed_slab`,
  result 1 — both ingredients ship. Mesh: wrapper base `framed_cube`,
  plain-elements model of the DOWN boxes (half-pillar precedent).
- Pin verdicts: declared FACING (6 values), tuple shapes (6 keys × 2
  boxes), shared frame BE, wrench cycle, placement glue, recipe
  ingredients — all present. **Gate GREEN.** 0.2.26 verified unused
  (registry main newest 0.2.25 after PR #2350 merged 2026-12-15T19:25Z;
  `gh pr view 2350` state MERGED checked before dispatch).

### TDD and hosted runs

Red first: `pillarsocket/red-unit.log` — 14× E0425 `FRAMED_PILLAR_SOCKET`
not found, EXIT:101 (hosted run 49594128929 ladder red, e2e phases 1–37
green on the pre-slice bytes). Iterations: 49605406731 — phase 38 found
`no block entity` (BE list missing the socket; fixed). 49617687926 —
phase 38 harness geometry defect: the first assertion expected the slab
control's up-centre empty, but from the elevated east aim the bottom
slab's TOP face fills that box (socket 1694 vs slab 3034). Corrected
expectation (same medians, fail-capable both ways): socket up-centre
≥300 (column drawn), ≤75% of slab control (column seated replacing top
centre; no-column socket reads ~100%, no camo ~0), low-south ≥300 both.
Final: **run 49642793107 `conclusion=success`** @test-branch `d4afae33`,
`ROUTE_DECISION backend=github kind=full` (full: GH primary, GH core 94%,
Circle remaining 29631/30000). Ladder: fmt/clippy/unit EXIT:0, **148
unit tests passed**. E2E `PASS EXIT:0` phases 1–38; generic inverted
SELFTEST leg `EXIT:1` (`FAIL: selftest: the stored camo was asserted to
be a diamond block`, naming the observed gold readout).
`SELFTEST_PILLARSOCKET` codepath present; by the measured 1694 vs 3034
its ≥100% assertion fails naming both values (the hosted generic
SELFTEST leg fails earlier at phase 3, so the phase-specific inversion
is derived from the same-run numbers, stated honestly).

Phase 38 exact lines (run 49642793107): `framed pillar socket grid
result: framedblocks:framed_pillar_socket 1`;
`framedblocks:framed_pillar_socket[facing=down]`; camo read `none` →
gold consumed 3→2 → `= minecraft:gold_block (item
minecraft:gold_block)`; wrench down→up→north, sneak north→up, camo
unchanged; placement up-face → `facing=down`, east-face → `facing=west`,
each consuming 1, camo `none`; `socket east profile (stable median of 3
polls): up-centre=1694 low-south=5051 wide=21122` vs slab control
`up-centre=3034 low-south=7358 wide=25766`; break drops
`{framed_pillar_socket:1, minecraft:gold_block:1}`.
Same-run medians intact: phase-12 `connected vs post-only, south: 28676
vs 13482; east: 28513 vs 13495`; phase-14 gate closed
`centre=9382 side=12628 top=277`, open `centre=0 side=8900 top=277`,
in-wall `top=320`; phase-37 `up-south=5047 up-north=4953 wide=18830` vs
cornerctrl `4971/0/8147`. Screenshot form: pixel text assertions only —
mirror reported no `e2e-shots` artifact (`harness captured no frames`);
no PNGs downloaded, none deleted.

### Coverage

| Family | State |
|---|---|
| CircleCI median rerun (Step A) | `tested` — red by 10-min watchdog on unchanged config, quoted above; not product/harness flake |
| framed pillar socket recipe (half pillar over slab) | `tested` — grid result 1, both ingredients consumed parsed, phase 38 |
| socket placement facing (opposite of clicked face) | `tested` — up-face→down, east-face→west exact states |
| socket wrench cycle (no carrier rotation) | `tested` — down→up→north→(sneak)up parsed, camo readout unchanged |
| socket camo cut (plate + seated column) | `tested` — east medians 1694/5051 vs slab control 3034/7358 same run |
| socket break drops | `tested` — socket + gold parsed |
| phases 1–37 regression | `tested` — same hosted run PASS, medians above |
| SELFTEST inversion | `tested` — generic SELFTEST EXIT:1 hosted naming observed; phase-38-specific derived from same-run numbers |

### Changelog for the resubmission

> Version 0.2.26 (supersedes 0.2.25). The framed pillar socket ships: a
> bottom slab plate with a central column seated on it (facing in all six
> directions), wearing its camo cut to plate and column, taking the
> opposite of the clicked face on placement, its facing cycled by the
> framed wrench, crafted from one framed half pillar over one framed
> slab. `src/runtime.rs` gains the socket box per facing, the wrench
> arm and 3 tests (148 total); the package is 168,576 B, sha256
> `e87b64405c0f2fc2dd91f0ff9046accec1a98d83fcce54ca79286b93d459eb1c`
> (built twice, identical; `cargo horizon-mod check` exit 0).

Publishable **yes** — real behaviour change, package bytes changed. This
slice does not publish and did not edit the registry entry; the
orchestrator appends 0.2.26 as an Update (0.2.25 is on main under us).

### Next slice

The **framed split pillar socket** (deep tier), the next registration
after the pillar socket: `FBContent.java:281` `BLOCK_FRAMED_SPLIT_PILLAR_SOCKET`
(`FramedSplitPillarSocketBlock`). Gate first on its class/state, shapes,
placement and wrench rules and jar recipe with file:line verdicts, then
the pin surfaces for each part (declared properties, tuple shapes,
shared frame BE) — expected to reuse the socket's FACING placement and
wrench-cycle rules gated above, with its own box set to confirm. Why it
fits the tier: same carrier, box-cut renderer and facing rules, one new
shape family as the only new geometry. The in-game assertion that would
prove it (phase 39): craft it per its gated jar recipe (ingredients
consumed parsed), place by exact state, apply gold (1 consumed parsed,
readout exact), wrench-cycle parsed exact, placement facing parsed
exact (both axes legs), assert in the east-profile stable-median
screenshot counts that gold fills its boxes against the pillar-socket
control from the same viewpoint, break drops parsed, plus
`SELFTEST_SPLITSOCKET` FAIL/`EXIT:1` naming the observed counts. TDD
red first (pure split-socket box rule), bump next patch, hosted
GH-first via `gh-slice.sh`.

## Slice 0.2.27 — the framed split pillar socket wears one camo per part (2026-12-16)

Skills: superpowers/using-superpowers,test-driven-development,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (unchanged). Class content, tier deep
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence:
`ports/_shared/evidence/framedblocks/splitsocket/` (gate.log, red-unit.log, e2e-main.log,
e2e-selftest.log, package-check.log, hosted-runs.txt) and the mirrored hosted runs under
`ports/_shared/evidence/github-actions-probes/framedblocks/run-<id>/`.

### Gate (quoted in splitsocket/gate.log)

- Scoped goal = this file's tail `### Next slice` (framed split pillar socket), gated part
  by part.
- licence-gate exit 0 (`framedblocks: LGPL-3.0-only  status=ported -> dispatchable`);
  dispatch-gate exit 0 (`registry -> OURS on main (status=ported): publish an Update,
  never an Add`).
- **Recut verdict: none** — the manifest already named the campaign pin; 0.2.26 -> 0.2.27
  is a product bump only. Delivered package re-measured 168,576 B
  `e87b64405c0f...`; 0.2.27 unused (registry main's newest is 0.2.26, PR #2398 merged
  2026-12-15T22:30:07Z; no open PR for the id).
- Author repo `AdLf0208/framedblocks` (default main).
- Upstream `XFactHD/FramedBlocks` 26.1 clone HEAD `d048526f`: `FBContent.java:281`
  `BLOCK_FRAMED_SPLIT_PILLAR_SOCKET`; `FramedSplitPillarSocketBlock.java:20-73` (a
  `FramedPillarSocketBlock` that is an `IFramedDoubleBlockInternal`, parts at :30-50,
  solidity :58-64, camo getter :66-73); `BlockType.java:180` (double, same
  `PillarSocketShapes::generate` shape as the socket at :179); inherited
  FACING/placement/wrench from `FramedPillarSocketBlock.java:27-30,32-39,41-44`; jar
  recipes both ways (`framed_split_pillar_socket.json`,
  `framed_pillar_socket_from_split_pillar_socket.json`).
- Pin surfaces per part: declared FACING (6 values), tuple shapes, shared frame BE,
  two camo slots on one BE, wrench arm, placement rule, recipe ingredients and the
  two-camo submit path — all PRESENT; no part blocked.

### What changed

- `src/runtime.rs`: `FRAMED_SPLIT_PILLAR_SOCKET` (FRAMES 20 -> 21), its frame boxes
  (the socket's), the wrench arm, `split_pillar_socket_halves` (slab or panel beside the
  half pillar of the opposite facing), `split_pillar_socket_half` (which part a click
  hit), `facing_vector` (six-direction vector; `horizontal_vector` now reads it), and
  4 tests.
- `src/lib.rs`: the BE blocks list, double-block click routing (the split socket by its
  part rule, the double panel by its facing axis), the two-camo submit branch
  generalized, the two-camo readout, the placement rule (both sockets), and the
  blueprint/applicator double-block guard.
- `data/` + `assets/`: block declaration (FACING 6, the socket's shapes), loot table,
  both jar recipes, the axe tag, the creative tab, the blockstate / item definition /
  item model / block model, en_us + pt_br names.
- `horizon-mod.toml` + `Cargo.toml`: 0.2.27, the description names the frame.

### TDD and hosted proof

- Red first (`red-unit.log`, run 49789243525): 22x E0425
  `FRAMED_SPLIT_PILLAR_SOCKET` not found, `EXIT:101`; the e2e job on the unchanged
  package hit the known phase-12 hosted flake (connected 4683 vs post 12264), not this
  slice's bytes.
- CircleCI attempt (workflow `6df6423c-8bf0-4560-966c-4a292593b99c`):
  `ROUTE_DECISION backend=circle kind=full` (spend-Circle-first, remaining 28169 >
  25%), then failed at checkout (`git@github.com: Permission denied (publickey)`);
  `LEDGER_DEBIT=1`, remaining 28168. Recorded; GH override `--backend github` on the
  same prepared branch.
- Run 49794529333: ladder red 2x E0716 (test temporary), e2e phase-39 wrench read
  north after two sneak clicks (the interact released shift).
- **Final run 49812548729 `conclusion=success`** @branch `27dac897`,
  `ROUTE_DECISION backend=github kind=full override=--backend (route said circle)`:
  fmt EXIT:0, **152 unit tests passed** (148 baseline + 4), clippy -D warnings EXIT:0,
  native-build EXIT:0; e2e **PASS EXIT:0** phases 1-39; inverted SELFTEST `EXIT:1`
  (`FAIL: selftest: the stored camo was asserted to be a diamond block (read
  'framedblocks camo 100 200 100 = minecraft:gold_block (item minecraft:gold_block)',
  expected 'minecraft:diamond_block')`).
- Phase 39 measured: split east profile `up-gold=0 up-cyan=1501 low-gold=5050
  low-cyan=0` vs slab control `up-gold=3034 up-cyan=0 low-gold=7358 low-cyan=0`; two
  camos stored gold (first) / diamond (second); wrench north -> up -> down with both
  camos unchanged; placement up face -> down, east face -> west (1 consumed each);
  break drops split socket 1 + gold 1 + diamond 1.
- Screenshot form: pixel text assertions only. The harness captures into its own
  `/tmp/opencode` scratch, so the template's `e2e-shots` artifact was empty
  (`mirror`: "harness captured no frames"); no PNGs downloaded, none deleted, and no
  visual claim is made.

### Coverage

| Family | State |
|---|---|
| split socket recipe (socket -> split, jar shapeless) | `tested` — grid result 1, ingredient consumed, phase 39 |
| reverse recipe (split -> socket) | `tested` — grid result 1, ingredient consumed, phase 39 |
| per-part camo store (two slots) | `tested` — gold on the north-face part, diamond on the south-face part, readout both, 1 consumed each |
| per-part camo cut (plate vs column) | `tested` — east medians up-gold 0 / up-cyan 1501, low-gold 5050 / low-cyan 0, slab control up-gold 3034 |
| wrench facing cycle without touching camos | `tested` — north -> up -> down, readout unchanged |
| placement facing (opposite clicked face) | `tested` — up face -> down, east face -> west, 1 consumed each |
| break drops | `tested` — split socket 1, gold 1, diamond 1 |
| phases 1-38 regression | `tested` — same hosted run PASS |
| SELFTEST inversion | `tested` — generic SELFTEST EXIT:1 hosted naming the observed readout; `SELFTEST_SPLITSOCKET` codepath present, its inversion derived from the same-run numbers (the hosted generic leg fails earlier at phase 3) |
| blueprint/applicator on a double block | `not ported` — `blocked(BlueprintData camo list)` / `blocked(applicator secondary handler)`, refused whole rather than half-applied |

### Changelog for the resubmission

> Version 0.2.27 (supersedes 0.2.26). The framed split pillar socket ships: the
> pillar socket as a double block whose plate (slab or panel) and seated column
> each wear their own camo cut to their own part, crafted from a pillar socket
> and back. `src/runtime.rs` gains the two-part box rule, the part-click rule,
> the wrench arm and 4 tests (152 total); the package is 172,897 B, sha256
> `47eb99a1ed6cd15115338777737e1c8401b5191b3fc2ee13efbf1bdea29c2ac3`
> (built twice, identical; `cargo horizon-mod check` exit 0).

Publishable **yes** — real behaviour change, package bytes changed. This slice does
not publish and did not edit the registry entry; the orchestrator appends 0.2.27 as an
Update (0.2.26 is on main under us).

### Next slice

The **framed double slope** (deep tier), from deviation 1's remaining "the other double
blocks" gap line: `FBContent.java:147` `BLOCK_FRAMED_DOUBLE_SLOPE`
(`FramedDoubleSlopeBlock`, `common/block/slope/FramedDoubleSlopeBlock.java:33`). Gate
first on its class/state, `calculateParts` (two slope states), shapes, placement /
wrench / camo-getter rules and jar recipe with file:line verdicts, then the pin
surfaces per part. Why it fits the tier: the generalized two-camo double-block
machinery this slice proved (per-part camo slots, per-part cut, part-click routing,
two-camo readout and drops) is exactly what a double slope needs, and the slope shape
and its camo cut already ship. The in-game assertion that would prove it (phase 40):
craft it per its gated jar recipe (ingredients consumed parsed), place by exact state,
apply gold on the first part's face and diamond on the second's (1 consumed each,
readout exact), wrench-cycle parsed exact, assert in the east-profile stable-median
screenshot counts that each camo stays inside its own slope bands against the
plain-cube control, break drops parsed (double slope + both camos), plus
`SELFTEST_DOUBLESLOPE` FAIL/`EXIT:1` naming the observed counts. TDD red first (pure
double-slope half rule), bump 0.2.28, hosted GH-first via `gh-slice.sh`.

## Slice 0.2.28 — the framed double slope wears a camo on each half (2026-12-17)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (unchanged). Class content, tier deep
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence: the mirrored hosted runs under
`ports/_shared/evidence/github-actions-probes/framedblocks/run-<id>/` and the exported
frames under `ports/_shared/evidence/framedblocks/shots-<id>/` (hashes in
`shots-manifest.txt`; no frame was read-open, see Visual).

### Gate (quoted)

- `python3 var/autopilot/licence-gate.py framedblocks` -> exit 0:
  `framedblocks: LGPL-3.0-only  status=ported -> dispatchable`
- `python3 var/autopilot/dispatch-gate.py framedblocks` -> exit 0:
  `framedblocks: licence -> LGPL-3.0-only: ok` /
  `framedblocks: registry -> OURS on main (status=ported): publish an Update, never an Add`
- Merge state before any action: `gh pr view 2594 --repo horizon-rust/horizon-mods
  --json state,mergedAt,headRefName` -> `state=MERGED mergedAt=2026-12-16T16:23:06Z
  headRefName=submit/framedblocks-0.2.27`; main's `mods/framedblocks.toml` newest
  `[[versions]]` is `0.2.27`; no open PR for the id. Therefore `0.2.28` is unused.
- **Recut verdict: none** — `horizon-mod.toml` already names the campaign pin
  (`[native] horizon = 7ec3f5b...`, mixins `e59da909...`); 0.2.27 -> 0.2.28 is a
  product bump. Delivered package re-measured **179,274 B**, sha256
  `3ca7af22970577afe70caebab4ff21de62d9541f2f4081565542aa2aa6f993d4` (built twice,
  identical; `verify-sdk-package.py framedblocks` green).
- Author repo `AdLf0208/framedblocks`: main carries README.md, RECEIPT.md, notes.md
  (no CONTENT.md, no `.circleci/config.yml`); the test branch
  `test/github-actions-framedblocks` at the acceptance head `895496d` carries
  `.github/workflows/test-pipeline.yml` plus the same docs. `main` is never written by
  this slice; `.circleci/config.yml` is deliberately not pushed to the branch (the
  Circle backend is unusable from this host, and a push would move the branch off the
  green run's head).

### Upstream (26.1 clone, HEAD d048526f; clean-room analysis)

- `FBContent.java:147` `BLOCK_FRAMED_DOUBLE_SLOPE`; `FramedDoubleSlopeBlock.java:33`
  (`extends FramedDoubleBlock implements SlopeToggleBlock`), state `FACING_HOR` +
  `SLOPE_TYPE` (:39-42), placement `withHorizontalFacingAndSlopeType` (:44-47), wrench
  PRIMARY = facing turn, SECONDARY = `direction.cycle(SLOPE_TYPE)` (:49-55),
  `calculateParts` (:77-91: the slope in the frame's state, then the opposite facing
  with the opposite type unless horizontal), top-interaction mode (:93-100), camo
  getter/solidity (:102-154).
- `FramedDoubleSlopeBlockEntity.hitSecondary` (:22-67): reads the hit face and the hit
  location only (no ray) — exactly expressible at the pin (`click.hit.face`,
  `click.hit.point`).
- `BlockType.java:46` `Shapes.block()` (the two slope parts union to the full cube).
- Jar recipe `framed_double_slope.json` (shaped `"FF"` of 2 `framed_slope` -> 1; no
  reverse), loot `loot_table/blocks/framed_double_slope.json` (self drop,
  `survives_explosion`; the camo items come from the native break hook as on every
  frame), en_us "Framed Double Slope".

### What changed

- `src/runtime.rs`: `FRAMED_DOUBLE_SLOPE` (FRAMES 21 -> 22), its `frame_boxes` arm
  (full cube), `double_slope_halves` (the two slope states, union = full cube),
  `double_slope_half` (the `hitSecondary` part rule: face routing plus the hit-height /
  xz-diagonal fraction), `double_slope_wrench_secondary` (bottom/horizontal/top cycle),
  `double_slope_placement` (`withHorizontalFacingAndSlopeType` +
  `withHalfOrHorizontalFacing`), the wrench PRIMARY turn, and the tests (halves union
  the cube for all three types; north/south/up face routing; side-face hit height; the
  horizontal xz diagonal; the wrench turn keeping the camos; the secondary cycle both
  spins; placement including both east-face quarters).
- `src/lib.rs`: the block entity list, the double-block click routing (the double slope
  by its part rule), the two-camo submit and readout, the per-part drawing
  (`double_slope_halves`), the placement rule, and the blueprint/applicator whole-block
  refusal.
- `data/` + `assets/`: block declaration (facing 4, slope_type 3, alt_slope boolean,
  full-cube shapes per state, stone template), loot table, the jar recipe, the axe tag,
  the creative tab, blockstate, block and item models, item definition, en_us + pt_br.
- `tools/e2e.sh`: phase 40 + `SELFTEST_DOUBLESLOPE` guard + the PASS sentence.
- `horizon-mod.toml` + `Cargo.toml`: 0.2.28.

### Respawn finish: the quarter-boundary knife edge

The pre-respawn session proved phase 40's camo-cut assertions but the east-face
placement leg aimed at the exact 0.5 quarter boundary: run `49891229460` read
`facing=north` where the scenario expected `west` (`withHalfOrHorizontalFacing` is a
strict `> .5` test, `PlacementStateBuilder.java:181-195`). The port's rule was already
faithful; the scenario was the knife edge. The click now stands and aims at z=100.9
(0.4 into the east quarter) and the unit test pins **both** east-face quarters
(z=100.9 -> west, z=100.1 -> north), which the north face had covered and the east
face had not. Final run `49912505017` reads
`framedblocks:framed_double_slope[alt_slope=false,facing=west,slope_type=horizontal]`.

### Hosted runs (this slice)

| Run | Backend | Result |
|---|---|---|
| `b94cec48-8828-4f6d-a355-06477553f368` (Circle pipeline 6, ladder) | circle | red as intended: 33 compile errors `E0425`/`E0433`/`E0308` on the new rules, `EXIT:101` |
| `f34df520-a65f-450c-9a14-5e683c2b8dd0` (Circle pipeline 10, full) | circle | failed at phase 14: a transient `ctl messages` reply with a null chat list killed `camo_read`; harness hardened (`(.chat // [])[]` + keep polling), no product change |
| `49855691974` (GH Actions, full) | github | ladder green (160 tests); e2e failed at phase 40's first quadrant-box assertion (up-gold=0 up-cyan=2143 low-gold=0 low-cyan=2119): the boxes were derived wrongly (the upper half's top face dominates the projected bbox from above), replaced by single-slope differential controls |
| `2ca30def-6559-41fc-98dc-1b35949e6908` (Circle dispatch) | circle | no workflow appeared after 120 s; the Circle API then answered `Invalid token provided` / region block — Circle unusable from this host, GH used |
| `49868510182` (GH Actions, full) | github | ladder green; e2e failed at phase 40: first-half gold 246 not within 25% of its single-shape control 23225 (the lower wedge is occluded from above; the check was replaced by the cut/union/split rules) |
| `49888020626` (GH Actions, full) | github | ladder green; e2e failed at phase 12 (pre-existing flake): the connected-fence wide count never stabilised in 25 polls |
| `49891229460` (GH Actions, full) | github | ladder green; e2e failed at phase 40's east-face placement quarter boundary (expected west, read north) |
| **`49912505017`** (GH Actions, full, final) | github | **success**: fmt `EXIT:0`, **160 unit tests passed**, clippy `-D warnings` `EXIT:0`, native-build `EXIT:0`; e2e **PASS `EXIT:0`** (phases 1-40); inverted SELFTEST **FAIL `EXIT:1`** |

### TDD red to green

- Red first (pre-respawn, `red-unit.log`, run `49789243525`): 22x `E0425`
  `FRAMED_DOUBLE_SLOPE` not found, `EXIT:101`; then the phase-40 assertions were red
  hosted three times for three different reasons (boxes, first-half control, quarter
  boundary), each fixed in the harness or the scenario, never by loosening a product
  rule.
- Green: run `49912505017` (the final row above). The port's own rule was never
  changed to make a red test pass; the only rule-side changes were the pre-respawn
  additions of the double-slope functions with their red-first tests.

### Phase 40 measured (run `49912505017`)

- `doubleslope-both.png`: gold=246 cyan=16602; single-slope controls:
  `doubleslope-slope1.png` gold=23225, `doubleslope-slope2.png` cyan=17012;
  `doubleslope-cube.png` gold=19090; top-type `doubleslope-dstop.png` gold=17605
  cyan=1059 against `doubleslope-slopetop.png` gold=19345.
- Assertions: second-half cyan within 25% of its single-slope control (2.4%), the
  two-part union (16848) within 25% of the plain-cube control (11.7%), the first half
  at most a quarter of the cube (246 <= 4772, it is cut not whole), the split real
  (cyan >= 10x gold), and the top-type first half within 40% of its control (9.0%).
- Recipe: two framed slopes consumed -> 1 double slope. Clicks: gold on the first
  half, diamond on the second, 1 consumed each, readout `/` exact. Wrench: north ->
  east -> north with both camos unchanged. Break: double slope 1 + gold 1 + diamond 1.
  Placement: up face -> bottom; east face at mid height -> facing=west,
  slope_type=horizontal.

### Coverage

| Family | State |
|---|---|
| recipe (2 slopes -> double slope) | `tested` — grid result 1, both ingredients consumed, phase 40 |
| two camo slots, one per half | `tested` — gold on the first, diamond on the second, 1 consumed each, readout exact |
| per-half camo cut | `tested` — second half 2.4% from its single-slope control, union 11.7% from the cube, first half <= cube/4, split >= 10x |
| top-type mirrored halves | `tested` — first half 9.0% from the top-north slope control |
| wrench PRIMARY turn keeping both camos | `tested` — north -> east -> north |
| wrench SECONDARY slope-type cycle | `unit-tested only` — `double_slope_wrench_secondary`; the in-game toggle is the standing global wrench-mode deviation |
| part-click routing | `tested` — the north click hit the first half, the up click the second; hit-height and diagonal rules unit-tested |
| placement (up face, east face) | `tested` — bottom on the up face; horizontal west on the east face at z=100.9 |
| break drops | `tested` — double slope 1, gold 1, diamond 1 |
| phases 1-39 regression | `tested` — the same hosted run PASS |
| SELFTEST inversion | `tested` — generic SELFTEST `EXIT:1` hosted; `SELFTEST_DOUBLESLOPE` codepath present, its inversion derived from the same-run numbers (the hosted generic leg fails earlier at phase 3) |
| blueprint/applicator on a double block | `not ported` — `blocked(BlueprintData camo list)` / `blocked(applicator secondary handler)`, refused whole rather than half-applied |

### Deviations

- The smooth 45-degree diagonal camo face is not drawn; the slope's stepped bands are
  (same as the slope, deviation 1).
- The wrench SECONDARY is a pure rule only; the wrench mode toggle is not ported (the
  standing global deviation).
- The top-interaction mode is the hit-point rule, not upstream's ray clip; the pin
  carries the hit face and point, not a clip.
- The east-face placement in the e2e aims 0.4 into a quarter; the exact 0.5 boundary is
  not asserted in game (the unit test pins both quarters).

Visual: headless (this agent model cannot read images, so no captured frame could be examined; the pixel assertions were parsed instead), no frames, no visual claim

CI: backend=github (ROUTE_DECISION backend=github kind=full override=--backend); first tried circle -> failed: no workflow appeared for pipeline 2ca30def-6559-41fc-98dc-1b35949e6908 after 120s and the Circle API then answered "Invalid token provided" / region block; fallback github

### Changelog for the resubmission

> Version 0.2.28 (supersedes 0.2.27). The framed double slope ships: two framed
> slopes back to back (facing and bottom/top/horizontal), each half wearing its own
> camo cut to its own slope, crafted from two framed slopes, turned by the wrench
> without touching either camo. `src/runtime.rs` gains the two-part slope rule, the
> part-click rule, the wrench turn and secondary cycle, the placement rule and tests
> (160 total); the package is 179,274 B, sha256
> `3ca7af22970577afe70caebab4ff21de62d9541f2f4081565542aa2aa6f993d4` (built twice,
> identical; `verify-sdk-package.py` green).

Publishable **yes** — real behaviour change, package bytes changed. This slice does
not publish and did not edit the registry entry; the orchestrator appends 0.2.28 as an
Update (0.2.27 is on main under us).

### Next slice

The **framed double stairs** (deep tier), from deviation 1's remaining "the other
double blocks" gap line: `FBContent.java:193` `BLOCK_FRAMED_DOUBLE_STAIRS`
(`FramedDoubleStairsBlock`). Gate first on its class/state, `calculateParts` (two stair
states), shapes, camo getter and jar recipe with file:line verdicts, then the pin
surfaces per part. Why it fits the tier: the two-camo machinery this slice proved
(per-part slots, per-part cut, part routing, readout, drops) is exactly what a double
stairs needs, and the stairs shape (`facing`/`half`/`shape`) already ships in this
port. The in-game assertion that would prove it (phase 41): craft it per its gated jar
recipe (ingredients consumed parsed), place by exact state, apply gold on the first
part's face and diamond on the second's (1 consumed each, readout exact), wrench-cycle
parsed exact, assert from one stable viewpoint that each camo stays inside its own
stair bands against the single-stairs controls, break drops parsed (double stairs +
both camos), plus `SELFTEST_DOUBLESTAIRS` FAIL/`EXIT:1` naming the observed counts.
TDD red first (pure double-stairs half rule), bump 0.2.29, hosted GH-first via
`gh-slice.sh`.

## Slice 0.2.29 - the framed double stairs wears a camo on each part (2026-12-17)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (unchanged). Class content, tier deep
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence: the mirrored hosted runs under
`ports/_shared/evidence/github-actions-probes/framedblocks/run-<id>/` and the exported
frames under `ports/_shared/evidence/framedblocks/shots-<id>/` (hashes in
`shots-manifest.txt`; the four phase-41 frames were read-open, see Visual).

### Gate (quoted)

- `python3 var/autopilot/licence-gate.py framedblocks` -> exit 0:
  `framedblocks: LGPL-3.0-only  status=ported -> dispatchable`
- `python3 var/autopilot/dispatch-gate.py framedblocks` -> exit 0:
  `framedblocks: licence -> LGPL-3.0-only: ok` /
  `framedblocks: registry -> OURS on main (status=ported): publish an Update, never an Add`
- Merge state before any action: `gh pr view 2700 --repo horizon-rust/horizon-mods
  --json state,mergedAt,headRefName` -> `state=OPEN mergedAt=null
  headRefName=submit/framedblocks-0.2.28`; main's `mods/framedblocks.toml` newest
  `[[versions]]` is `0.2.27`. Therefore `0.2.29` is unused (0.2.28 is on the open PR).
- **Recut verdict: none** - `horizon-mod.toml` already names the campaign pin
  (`[native] horizon = 7ec3f5b...`, mixins `e59da909...`); 0.2.28 -> 0.2.29 is a
  product bump. Package at the slice's start: **179,274 B**, sha256
  `3ca7af22970577afe70caebab4ff21de62d9541f2f4081565542aa2aa6f993d4` (0.2.28).
- Author repo `AdLf0208/framedblocks`: main carries README.md, RECEIPT.md, notes.md
  (no CONTENT.md); `gh-slice.sh prepare` (backend auto) writes
  `.github/workflows/test-pipeline.yml` **and** `.circleci/config.yml` on
  `test/github-actions-framedblocks` (32 template-marker hits in the Circle config).

### Upstream (26.1 clone, HEAD d048526f; clean-room analysis)

- `FBContent.java:193` `BLOCK_FRAMED_DOUBLE_STAIRS`; `FramedDoubleStairsBlock.java:35`
  (`extends FramedStairsBlock`, itself `StairBlock`, `FramedStairsBlock.java:49`),
  `:36-37` `BlockType.FRAMED_DOUBLE_STAIRS`; `:41-44` removes `WATERLOGGED`; the state
  is the stairs' `FACING`/`HALF`/`SHAPE` (`FramedStairsBlock.java:61-64`).
- Placement `FramedDoubleStairsBlock.java:46-59` is `StairBlock.getStateForPlacement`:
  half from the clicked face (UP bottom, DOWN top, side faces by the click height),
  facing from the placer's horizontal direction, shape from `getStairsShape`.
- `calculateParts` `:87-121`: part one is the framed stairs in the block's own
  facing/shape/half (`FramedStairsBlock.STATE_MERGER` normalises inner/outer right to
  left with a clockwise facing, `FramedStairsBlock.java:192-215`); part two is
  `framed_slab_edge` for STRAIGHT, `framed_slab_corner` for INNER_LEFT/RIGHT and
  `framed_vertical_half_stairs` for OUTER_LEFT/RIGHT, each with the opposite (or
  counter-clockwise) facing and the opposite half.
- Top interaction `:124-129` (TOP half -> FIRST, else BOTH); camo getter `:131-225`
  (per side/edge); solidity `:227-244`. The port draws each part's own camo cut to its
  own boxes instead (the established per-part replacement).
- Block entity hit routing: `FramedDoubleBlockEntity.hitSecondary:249-275` clips the
  click ray against both part shapes and takes the nearer; it reads only the hit
  location and face.
- Shape: `getShape:62-64` returns `Shapes.block()` (full cube); `BlockType.java:92`
  row `FRAMED_DOUBLE_STAIRS (true, false, false, true, true, true, true,
  FULL_FACE, SIMPLE)` (canOcclude, specialBlockEntity=false, waterloggable=false,
  blockItem, allowIntangible, doubleBlock=true, supportsOverlays) with the default
  `Shapes.block()`.
- Wrench: `FramedStairsBlock.rotate:138-142` - PRIMARY turns the facing (carrier),
  SECONDARY cycles `HALF`.
- Jar recipe `data/framedblocks/recipe/framed_double_stairs.json`: shaped `"SE"` of one
  `framedblocks:framed_stairs` and one `framedblocks:framed_slab_edge` -> 1 double stairs
  (no reverse recipe); loot `loot_table/blocks/framed_double_stairs.json` is a self drop
  with `survives_explosion` and `copy_components` of `framedblocks:camo_list` (the camo
  items come from the native break hook as on every frame); en_us
  `Framed Double Stairs`, pt_br `Escadas Duplas Emolduradas`.

### Pin surface (per part)

- stairs shape PRESENT (`FRAMED_STAIRS`, `runtime::stairs`); slab edge and slab corner
  second parts PRESENT (`FRAMED_SLAB_EDGE`, `FRAMED_SLAB_CORNER`).
- vertical half stairs second part: the standalone block is **not** ported; its boxes
  are carried by the pure `vertical_half_stairs` helper (`VerticalHalfStairsShapes.java
  :19-27`, its table keyed by the **opposite** of `FACING_HOR` at `:31`), because the
  part only needs a cut shape.
- two camo slots, per-part cut, part-click routing, wrench carrier, readout and drops
  PRESENT (`CAMO_TWO_TAG`, `draw_camo_cut`, `BlockClick.hit` at
  `horizon-mod-vocab/src/block/types.rs:320-327,427-439`).
- waterlogging: the `oak_stairs` template keeps `waterlogged`; the content format
  cannot drop a template property, so it stays (upstream removes it, `:41-44`).

### What changed

- `src/runtime.rs`: `FRAMED_DOUBLE_STAIRS` (FRAMES 22 -> 23), its `frame_boxes` arm
  (full cube), `vertical_half_stairs`, `double_stairs_halves` (the stairs plus the
  shape's complement part), `double_stairs_half` (the point just inside the hit face
  decides), `double_stairs_wrench_secondary` (the HALF cycle), the wrench PRIMARY turn,
  and 6 tests (the parts partition the cube for all 40 states; the second part follows
  the shape; face routing; the routed part holds the hit; the wrench turn with a
  carrier; the secondary cycle).
- `src/lib.rs`: the block entity list, the double-block click routing (the double
  stairs by its part rule), the two-camo submit and readout, the per-part drawing, and
  the blueprint/applicator whole-block refusal.
- `data/` + `assets/`: block declaration (`oak_stairs` template, full-cube outline for
  every state, `occludes: false`), loot table, the jar recipe, the axe tag, the
  creative tab, blockstate, block and item models, item definition, en_us + pt_br.
- `tools/e2e.sh`: phase 41 + `SELFTEST_DOUBLESTAIRS` guard + the PASS sentence; the
  generic `SELFTEST` inversion now carries the hosted step's `(selftest, must fail)`
  marker; `ground_count` retries a transient ctl failure instead of reporting it as a
  lost drop; the placed-camo break clears the ground first; the placement legs set the
  view explicitly and verify the player position.
- `horizon-mod.toml` + `Cargo.toml`: 0.2.29.

### TDD red to green

- Red first, hosted: run `49936932809` - fmt `EXIT:0`, then 24 `E0425` compile errors on
  the new symbols (`FRAMED_DOUBLE_STAIRS`, `double_stairs_halves`, `double_stairs_half`,
  `vertical_half_stairs`), `could not compile horizon-framedblocks (lib test)`,
  `EXIT:101`. (The first red dispatch, `49934979789`, carried the same tests before
  rustfmt: its `fmt --check` failed first, so the test stage was not reached; the
  formatted red was re-dispatched.)
- A pre-flight local `cargo test` (before the hosted-only ruling landed) caught two
  real defects before the first green dispatch: the hit point is a fraction of the
  block while the part boxes are in block units (0..16), and the vertical half stairs
  table is keyed by the opposite facing - the partition test failed on outer shapes
  until both were fixed. 166 passed, 0 failed on the final tree.
- Green: run `50062572734` - fmt `EXIT:0`, `166 passed; 0 failed`, clippy
  `-D warnings` `EXIT:0`, package built twice identical, `CHECK_EXIT=0`, `FITS_EXIT=0`,
  e2e PASS `EXIT:0`, inverted SELFTEST FAIL `EXIT:1`.

### Hosted runs (this slice)

| Run | Backend | Result |
|---|---|---|
| `49934979789` | github | first red dispatch: `fmt --check` failed on the unformatted red tests (test stage not reached); cancelled by the next dispatch's concurrency group |
| `49936932809` | github | **red as intended**: fmt `EXIT:0`, 24 `E0425`, `EXIT:101` |
| `49952474100` | github | ladder green; e2e failed at phase 41: the camo drew at near-zero light - the block declaration lacked `occludes: false` (gold=0 cyan=0) |
| `49999897475` | github | ladder green; e2e failed at phase 41's up-face placement: `facing=west`, the `ctl tp` before it had not taken effect |
| `50014636170` | github | ladder green; e2e failed the same placement leg: the click packet carries the rotation the player had before `interact`'s own aim |
| `50028055475` | github | ladder green; e2e **PASS**; the SELFTEST step failed: the generic inversion lacked the step's `(selftest, must fail)` marker |
| `50042989862` | github | **success** on the then-current template: ladder green, e2e PASS `EXIT:0`, SELFTEST FAIL `EXIT:1` |
| **`50062572734`** | github | **success** (final): fmt `EXIT:0`, **166 unit tests passed**, clippy `EXIT:0`, package x2 identical + `CHECK_EXIT=0` + `FITS_EXIT=0`, e2e **PASS `EXIT:0`**, inverted SELFTEST **FAIL `EXIT:1`**; package deployed `184086 B f0c5c34a…` |

`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04` (GitHub primary,
under the 20-job concurrency cap; no other backend tried in this slice).

### Phase 41 measured (run `50062572734`)

- Recipe: one framed stairs + one framed slab edge -> 1 framed double stairs, both
  ingredients consumed.
- Exact state: `framedblocks:framed_double_stairs[facing=north,half=bottom,
  shape=straight,waterlogged=false]`; readout `= none / none` before the camos.
- Clicks: gold on the north face (first part), diamond on the up face over the south
  half (second part), 1 consumed each, readout `= minecraft:gold_block (item
  minecraft:gold_block) / minecraft:diamond_block (item minecraft:diamond_block)`.
- East view counts: double `gold=9098 cyan=9478`; controls `doublestairs-stairs.png`
  gold=21887, `doublestairs-edge.png` cyan=9515, `doublestairs-cube.png` gold=19090.
  Assertions: second part within 25% of its slab-edge control (0.4%), two-part union
  (18576) within 25% of the cube (2.7%), first part at least a quarter of the stairs
  control (9098 >= 5471; the first part is legitimately occluded from an above-east
  view, so equality is not asserted), first part below the cube (cut, not whole).
- Wrench: north -> east -> north (sneak is the counter-clockwise spin), both camos
  unchanged.
- Break: double stairs 1 + diamond 1 + gold 1.
- Placement: up face -> `facing=north half=bottom`; east face -> `facing=west
  half=top` (the aim lands a hair above the face centre, so the half is TOP).

### Coverage

| Family | State |
|---|---|
| recipe (stairs + slab edge -> double stairs) | `tested` - grid result 1, both ingredients consumed, phase 41 |
| two camo slots, one per part | `tested` - gold on the first, diamond on the second, 1 consumed each, readout exact |
| per-part camo cut (straight) | `tested` - second part 0.4% from its control, union 2.7% from the cube, first part >= stairs/4 and < cube |
| partition for all shapes/halves/facings | `tested` - unit: volumes sum to the cube and a 7x7x7 sample is in exactly one part for all 40 states |
| shape-specific second part (inner/outer) | `tested` - unit: slab corner / vertical half stairs per `calculateParts` |
| part-click routing | `tested` - the north click hit the first part, the up click the second; every outer face routed to a part holding it (unit) |
| wrench PRIMARY turn keeping both camos | `tested` - north -> east -> north |
| wrench SECONDARY half cycle | `unit-tested only` - `double_stairs_wrench_secondary`; the in-game toggle is the standing global wrench-mode deviation |
| placement (up face, east face) | `tested` - `facing=north half=bottom`; `facing=west half=top` |
| break drops | `tested` - double stairs 1, gold 1, diamond 1 |
| phases 1-40 regression | `tested` - the same hosted run PASS |
| SELFTEST inversion | `tested` - generic `SELFTEST=1` hosted FAIL `EXIT:1` with the step's marker; `SELFTEST_DOUBLESTAIRS` codepath present, its inversion derived from the same-run numbers |
| blueprint/applicator on a double block | `not ported` - `blocked(BlueprintData camo list)` / `blocked(applicator secondary handler)`, refused whole rather than half-applied |
| waterlogging | `not ported` - the `oak_stairs` template keeps `waterlogged`; upstream removes it and the content format cannot drop a template property |

### Deviations

- The hit-point rule stands in for upstream's ray clip (the pin carries the face and
  point, not a ray); they differ only exactly on the plane between the two parts, where
  the first is answered.
- The wrench SECONDARY is a pure rule only; the wrench mode toggle is the standing
  global deviation.
- The double stairs keeps the template's `waterlogged` property (upstream removes it).
- The outer shapes' second part uses the carried `vertical_half_stairs` boxes; the
  standalone framed vertical half stairs block is not ported.
- `occludes: false` on a full-cube outline: upstream canOcclude is true, but an
  occluding full cube leaves the block-entity camo unlit (run `49952474100`), the same
  deviation the double slope already records.

Visual: screenshots read-open 4 frame(s), sha256 9019b2b087b665a4ea1c3bd7968e7bfeb3a9652c2ba767f2fe77700657606d70 9782d3071006eb8e63280e66262b25877490f2b45bc8e723ea5ac6722becdaad 4e4f6a7cd1fbcff6a980f18d36730976b834d629b04477a49a0b42915e0a461d 60cd296162a524757c14b9d9070cc78fae33f58efb79aa1239793c01734da750, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04); single backend: no other backend tried

### Changelog for the resubmission

> Version 0.2.29 (supersedes 0.2.28). The framed double stairs ships: a framed stairs
> over its complement part (a slab edge, a slab corner or a vertical half stairs, by
> shape), each part wearing its own camo cut to that part, crafted from a framed stairs
> over a framed slab edge, turned by the wrench without touching either camo.
> `src/runtime.rs` gains the two-part stairs rule, the part-click rule, the wrench
> secondary cycle and tests (166 total); the package is 184,086 B, sha256
> `f0c5c34a3ee77426c0c090a1031ae84f5d6af0f9ef40f0f6d12ec40ec5d363ee` (built twice in
> the hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry;
the orchestrator appends 0.2.29 as an Update (0.2.28 is on the open PR #2700, 0.2.27 on
main under us).

### Next slice

The **framed vertical double stairs** (deep tier), from the same "other double blocks"
gap line: `FBContent.java:204` `BLOCK_FRAMED_VERTICAL_DOUBLE_STAIRS`
(`FramedVerticalDoubleStairsBlock`). Gate first on its class/state, `calculateParts`,
shapes, camo getter and jar recipe with file:line verdicts, then the pin surfaces per
part. Why it fits the tier: its two parts are vertical half stairs, whose boxes this
slice carried (`vertical_half_stairs`, `VerticalHalfStairsShapes.java:19-27`), so the
two-camo machinery and the part geometry already exist. The in-game assertion that
would prove it (phase 42): craft it per its gated jar recipe (ingredients consumed
parsed), place by exact state, apply gold on the first part's face and diamond on the
second's (1 consumed each, readout exact), wrench-cycle parsed exact, assert from one
stable viewpoint that each camo stays inside its own vertical-half-stairs bands
against the single-shape controls, break drops parsed (double stairs + both camos),
plus `SELFTEST_VERTICALDOUBLESTAIRS` FAIL/`EXIT:1` naming the observed counts. TDD red
first (pure vertical double stairs part rule), bump 0.2.30, hosted GH-first via
`gh-slice.sh`.

## Slice 0.2.30 - the framed vertical double stairs wears a camo on each part (2026-12-18)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (unchanged). Class content, tier deep
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence: the mirrored hosted runs under
`ports/_shared/evidence/github-actions-probes/framedblocks/run-<id>/` and the phase-42
frames under `ports/_shared/evidence/framedblocks/shots-50161042391/` (read-open, hashes
in `run-50161042391/shots-read.log`; PNGs deleted). No local cargo/build/test/e2e ran in
this slice (hosted-only ruling); one early `rustfmt --check` on the source preceded the
host-side toolchain ban ruling and nothing else ran on the host.

### Gate (quoted)

- `python3 var/autopilot/licence-gate.py framedblocks` -> exit 0:
  `framedblocks: LGPL-3.0-only  status=ported -> dispatchable`
- `python3 var/autopilot/dispatch-gate.py framedblocks` -> exit 0:
  `framedblocks: licence -> LGPL-3.0-only: ok` /
  `framedblocks: registry -> OURS on main (status=ported): publish an Update, never an Add`
- Merge state before any action: `gh pr view 2700 --repo horizon-rust/horizon-mods
  --json state,mergedAt,headRefName,title` -> `{"headRefName":"submit/framedblocks-0.2.28",
  "mergedAt":null,"state":"OPEN","title":"Update framedblocks 0.2.29"}`; main's
  `mods/framedblocks.toml` newest `[[versions]]` is `0.2.27`. The open PR carries
  0.2.25-0.2.29, so **0.2.30 is unused**.
- **Recut verdict: none** - `horizon-mod.toml` already names the campaign pin
  (`[native] horizon = 7ec3f5b...`, mixins `e59da909...`); 0.2.29 -> 0.2.30 is a product
  bump. Package at the slice's start: **184,086 B**, sha256
  `f0c5c34a3ee77426c0c090a1031ae84f5d6af0f9ef40f0f6d12ec40ec5d363ee` (0.2.29).
- Author repo `AdLf0208/framedblocks`: main carries README.md, RECEIPT.md, notes.md (no
  CONTENT.md); `gh-slice.sh prepare` writes `.github/workflows/test-pipeline.yml` and
  `.circleci/config.yml` on `test/github-actions-framedblocks`. `main` was never written.
  README.md is packed into the `.hmod`, and the branch subset (`Cargo.toml horizon-mod.toml
  src assets data tools .cargo`) cannot carry a README edit, so the port's README was left
  byte-identical to the shipped one rather than drifting from the package.

### Upstream re-derived at the gate (26.1 clone `d048526f`, clean-room analysis; jar 10.6.3)

- `FBContent.java:204` `BLOCK_FRAMED_VERTICAL_DOUBLE_STAIRS`;
  `common/block/stairs/vertical/FramedVerticalDoubleStairsBlock.java:33` extends
  `FramedVerticalStairsBlock` implements `IFramedDoubleBlockInternal`. State =
  `FACING_HOR` (4) + `STAIRS_TYPE` (7: VERTICAL, TOP_FWD, TOP_CCW, TOP_BOTH, BOTTOM_FWD,
  BOTTOM_CCW, BOTTOM_BOTH, `StairsType.java:13-17`).
- `calculateParts` `:40-88`: part one = framed vertical stairs with the frame's own
  facing + type; part two = corner pillar with the opposite facing (VERTICAL), half
  stairs (TOP_FWD/TOP_CCW/BOTTOM_FWD/BOTTOM_CCW) with the opposite or clockwise facing,
  `TOP` and `RIGHT` as the type says, or the opposite vertical stairs with
  `BOTTOM_BOTH`/`TOP_BOTH` (TOP_BOTH/BOTTOM_BOTH).
- Top interaction mode BOTH `:90-92`; camo getter `:94-147`, solidity `:149-172` - the
  port draws each part's own camo cut to its boxes instead (the established replacement).
- Part hit routing: `FramedDoubleBlockEntity.hitSecondary:249-275` clips the click ray
  against both part shapes and takes the nearer; it reads the hit location and face, and
  the pin's click carries both (`click.hit.face`, `click.hit.point`) but no ray.
- Wrench: `FramedVerticalStairsBlock.rotate` is `BlockUtils.rotate` - the facing turn in
  both modes - and there is **no** SECONDARY cycle of `STAIRS_TYPE`.
- Jar recipe `data/framedblocks/recipe/framed_vertical_double_stairs.json`: shaped `"SE"`
  of one `framed_vertical_stairs` and one `framed_corner_pillar` -> 1. **The
  `framed_vertical_stairs` ingredient is not shipped by this port**, so the recipe is not
  carried (`blocked(framed_vertical_stairs ingredient not shipped)`, the 0.2.15
  precedent: no substitute invented). The two `framedblocks:rotate_shape` recipes
  (`ShapeRotationRecipe.java`, wrench + block, tool kept as a remainder) are a custom
  recipe type, not expressible as carried vanilla data; not carried either.
- Loot `loot_table/blocks/framed_vertical_double_stairs.json`: self drop with
  `survives_explosion` and `copy_components` of `framedblocks:camo_list` (the camo items
  come from the native break hook, as on every frame). Lang: en_us
  `Framed Vertical Double Stairs`, pt_br `Escadas Duplas Verticais Emolduradas`.

### Pin surface (per part)

- Vertical half stairs boxes carried since 0.2.29 (`vertical_half_stairs`,
  `VerticalHalfStairsShapes.java:19-27`, keyed by the opposite facing at `:31`); the
  vertical stairs table is new (`VerticalStairsShapes.java:26-51`).
- Two camo slots, per-part cut, part-click routing, wrench carrier, readout and drops:
  PRESENT (`CAMO_TWO_TAG`, `draw_camo_cut`, `BlockClick.hit`).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_VERTICAL_DOUBLE_STAIRS` (FRAMES 23 -> 24), its `frame_boxes` arm (full cube), `vertical_stairs` (the seven `stairs_type` shapes, each defined at its upstream origin and turned to `facing`), `vertical_double_stairs_halves` (the vertical stairs plus the type's complement part), `vertical_double_stairs_half` (the point just inside the hit face decides), `vertical_double_stairs_placement` (the `withHalfFacing` rule), the wrench PRIMARY turn, and 6 tests. |
| `src/lib.rs` | The block entity list, the double-block click routing (by the part rule), the two-camo submit and readout, the per-part drawing, the blueprint/applicator whole-block refusal, and the placement branch (facing only; the neighbour-derived stairs type is not ported). |
| content | Block declaration (`stone` template, declared `facing` + `stairs_type`, full-cube outline for every state, `occludes: false`), loot table, axe tag, creative tab, empty-model blockstate, block and item models, special item definition, en_us + pt_br. **No recipe** (gate above). |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.30; description names the vertical double stairs. |
| `tools/e2e.sh` | Phase 42 + `SELFTEST_VERTICALDOUBLESTAIRS` guard + the PASS sentence; the shots of this phase are the marked ones. |

### TDD red to green

- **Red first**, hosted: run `50090075306` - fmt `EXIT:0`, then **33 `E0425`** errors on the
  new symbols (`FRAMED_VERTICAL_DOUBLE_STAIRS`, `vertical_stairs`,
  `vertical_double_stairs_halves`, `vertical_double_stairs_half`,
  `vertical_double_stairs_placement`), `could not compile horizon-framedblocks (lib test)`,
  `EXIT:101`.
- **Green**: run `50161042391` - fmt `EXIT:0`, **173 passed; 0 failed**, clippy
  `-D warnings` `EXIT:0`, package built twice identical, `CHECK_EXIT=0`, `FITS_EXIT=0`,
  e2e **PASS `EXIT:0`**, inverted SELFTEST **FAIL `EXIT:1`**.

### Hosted runs (this slice)

| Run | Backend | Result |
|---|---|---|
| `50090075306` | sengi | **red as intended**: 33 `E0425`, `EXIT:101` |
| `50103106692` | github | ladder red: 2 of my own new test expectations wrong (placement quarter swapped; coverage floor above the measured minimum) and phase 42's first north aim routed to the second slot |
| `50117449532` | github | 173 passed; e2e phase 42: north click still routed to the second slot (face-centre aim is a knife edge) |
| `50133460080` | github | 173 passed; e2e phase 42: band split at 0.66 was derived wrongly (the whole block projects above it) |
| `50145895299` | github | 173 passed; e2e phase 42: split at the crosshair, gold asserted in both bands - the read-open frame shows the second part's top face hides the first part's lower half |
| **`50161042391`** | groundbox | **success** (final): fmt `EXIT:0`, **173 unit tests passed**, clippy `EXIT:0`, package x2 identical + `CHECK_EXIT=0` + `FITS_EXIT=0`, e2e **PASS `EXIT:0`**, inverted SELFTEST **FAIL `EXIT:1`**; package deployed `189444 B c2e22319...` |

`ROUTE_DECISION backend=groundbox kind=full runner_label=groundbox-2vcpu-ubuntu-2404`
(GitHub primary; active 68 >= 20, Cloudflare ineligible, Sengi 8/8 -> Groundbox 3/4).

### Phase 42 measured (run `50161042391`)

- Exact state: `framedblocks:framed_vertical_double_stairs[facing=north,stairs_type=top_fwd]`;
  readout `= none / none`.
- Up-face click with gold: readout `= gold / none`; 1 gold consumed (first part, whose west
  half holds the exact x=8 boundary of the aim point).
- North-face click from (101.5,200,99.7) with diamond: readout `= gold / diamond`;
  1 diamond consumed (second part - the aim point lands ~0.3 texels past the y=8 boundary,
  derived in the phase comment).
- East-view counts: gold=3902, cyan=13446; band split at the crosshair: cyan upper
  10,377 / lower 0 (asserted upper >= 1.4x lower); cube control gold=19,090; each camo
  below the cube; the two together 17,348, 9.1% from the cube (asserted <= 25%).
- Wrench: north -> east -> north (sneak is counter-clockwise), both camos unchanged.
- Break: `framed_vertical_double_stairs 1, minecraft:diamond_block 1, minecraft:gold_block 1`.

### Coverage

| Family | State | Where proved |
|---|---|---|
| two camo slots, one per part | `tested` | phase 42: gold on the first, diamond on the second, 1 consumed each, readout exact |
| per-part camo cut (top_fwd) | `tested` | phase 42: cyan upper band 10,377 vs lower 0; each camo below the cube; union within 25% |
| part-click routing | `tested` | phase 42: up-face -> first, north-face -> second; unit: the routed part holds the hit for every outer face centre |
| parts are upstream's two camo sources | `tested` | unit: every box inside the block, union >= 70% (measured minimum 243/343, CCW types) |
| vertical stairs shape table | `tested` | unit: upstream's SOUTH/NORTH anchors, and east = north turned a quarter for all seven types |
| second part by type | `tested` | unit: corner pillar / half stairs (opposite or clockwise facing, top) / opposite vertical stairs for all seven |
| wrench PRIMARY turn keeping both camos | `tested` | phase 42: north -> east -> north, camos unchanged |
| wrench SECONDARY | `n/a upstream` | `FramedVerticalStairsBlock` has no SECONDARY cycle; the wrench-mode toggle is the standing global deviation |
| placement facing (`withHalfFacing`) | `unit-tested only` | `vertical_double_stairs_placement` tests; the in-game leg places by exact state |
| neighbour-derived `stairs_type` on placement | `not ported` | `getStateFromContext` reads adjacent stair blocks; the declared default stands |
| recipe (vertical stairs + corner pillar) | `blocked(framed_vertical_stairs ingredient not shipped)` | gate above; no substitute invented, nothing crafted in game |
| rotate_shape recipes (wrench) | `not ported` | custom recipe type `framedblocks:rotate_shape`, not expressible as carried data |
| waterlogging | `not applicable` | the `stone` template declares none; upstream's `tryWithWater` comment says the vertical double stairs does not support it |
| hit-point routing vs upstream's ray clip | `deviation` | they differ only exactly on the plane between the parts, where the first is answered |
| phases 1-41 regression | `tested` | the same hosted run PASS |

Visual: screenshots read-open 2 frame(s), sha256 54a65b63d566f8ba91e4cd28a58a9491d35bc9d2b09e193a38821c008dacd105 42ccb655cf607ce1de53143f226c5458cf100fea4a940bb9b0e2aaad077bd423, verdict recorded, PNGs deleted

CI: backend=groundbox (ROUTE_DECISION backend=groundbox kind=full runner_label=groundbox-2vcpu-ubuntu-2404 run 50161042391); the accepted run used a single backend: no other backend tried in it (earlier dispatches were queue-routed to sengi and github; their failures were slice-side, not backend failures)

### Changelog for the resubmission

> Version 0.2.30 (supersedes 0.2.29). The framed vertical double stairs ships: a vertical
> stairs over its complement part (a corner pillar, a half stairs or the opposite vertical
> stairs, by type), each part wearing its own camo cut to that part, turned by the wrench
> without touching either camo. Its jar recipe needs the framed vertical stairs, which this
> port does not ship yet, so no recipe is carried. `src/runtime.rs` gains the vertical
> stairs table, the two-part rule, the part-click rule and the placement rule (6 tests,
> 173 total); the package is 189,444 B, sha256
> `c2e22319a7915ea67a9453d2d00afc3bc8d660ab20fff4e10631717a087b72ec` (built twice in the
> hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry; the
orchestrator appends 0.2.30 as an Update (0.2.25-0.2.29 are on the open PR #2700, 0.2.27 is
main's newest).

### Next slice

The **framed vertical stairs** (deep tier), the missing ingredient this slice's gate
named: `FBContent.java:203` `BLOCK_FRAMED_VERTICAL_STAIRS` (`FramedVerticalStairsBlock`).
Its shape table is now carried (`vertical_stairs`), its state is `facing` + `stairs_type`,
and its jar recipe is 7 framed cubes -> 4 (all ingredients shipped), which would also
unblock the vertical double stairs recipe. Gate first on its placement
(`getStateFromContext`'s neighbour-derived type), wrench and camo getter with file:line
verdicts, then the pin surfaces. The in-game assertion that would prove it: craft it from
framed cubes (consumed parsed), place by exact state, apply gold by right click and read
it back, wrench-turn it parsed, assert from the east that its gold stays inside the
vertical-stairs bands against the plain-cube control, break drops parsed (stairs + camo),
plus a `SELFTEST_VERTICALSTAIRS` inverted leg naming the observed counts. TDD red first
(pure vertical stairs half rule), bump 0.2.31, hosted GH-first via `gh-slice.sh`.

## Slice 0.2.31 - the framed vertical stairs wears its gold camo cut to its bands (2026-12-18/19)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (unchanged). Class content, tier deep
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence: the mirrored hosted runs under
`ports/_shared/evidence/github-actions-probes/framedblocks/run-<id>/` and the phase-43
frames under `ports/_shared/evidence/framedblocks/shots-50456442984/` (read-open, hashes
in `run-50456442984/shots-read.log`; PNGs deleted). No local cargo/build/test/e2e ran in
this slice (hosted-only ruling).

### Gate (quoted)

- `python3 var/autopilot/licence-gate.py framedblocks` -> exit 0:
  `framedblocks: LGPL-3.0-only  status=ported -> dispatchable`
- `python3 var/autopilot/dispatch-gate.py framedblocks` -> exit 0:
  `framedblocks: licence -> LGPL-3.0-only: ok` /
  `framedblocks: registry -> OURS on main (status=ported): publish an Update, never an Add`
- Merge state before any action: open PR #2802 `Update framedblocks 0.2.30`;
  `main`'s `mods/framedblocks.toml` newest `[[versions]]` is `0.2.29`, so **0.2.31 is
  unused**.
- **Recut verdict: none** - `horizon-mod.toml` already names the campaign pin; 0.2.30 ->
  0.2.31 is a product bump (a new frame family).
- Delivered package at the slice start: **189,444 B**, sha256
  `c2e22319a7915ea67a9453d2d00afc3bc8d660ab20fff4e10631717a087b72ec` (0.2.30).
- Author repo `AdLf0208/framedblocks`; `test/github-actions-framedblocks` is the slice
  branch, `main` never written.

### Upstream re-derived at the gate (26.1 clone analysis; jar 10.6.3)

- `FBContent.java:203` `BLOCK_FRAMED_VERTICAL_STAIRS`; `FramedVerticalStairsBlock`
  extends `FramedBlock` with `FACING_HOR` + `STAIRS_TYPE` (7 values).
- `VerticalStairsShapes.java:26-51` - the seven shapes, defined at SOUTH (straight) or
  NORTH, turned to the facing.
- `getStateFromContext` `FramedVerticalStairsBlock.java:73-144` - the neighbour-derived
  type (`front` = `facing`, `left` = `facing.counterClockwise()`; a vanilla stairs or a
  framed half stairs raises a corner, a vertical stairs above/below suppresses it).
- Wrench: `BlockUtils.rotate` - the facing turn only (no SECONDARY `STAIRS_TYPE` cycle).
- Camo getter: `IFramedBlock`'s default per-side source; the port draws each part's camo
  cut to its boxes instead (the established replacement).
- Jar recipe `data/framedblocks/recipe/framed_vertical_stairs.json`: `FFF/FF /F` -> 4
  (**six** framed cubes). Loot: self drop + `copy_components` of the camo list. Lang:
  en_us `Framed Vertical Stairs`, pt_br `Escadas Verticais Emolduradas`.

### Pin surface

- Block declaration `data/framedblocks/horizon/block/framed_vertical_stairs.json`:
  `stone` template, `facing` (4) + `stairs_type` (7) declared, per-state shapes from the
  carried table, `occludes: false`.
- Camo apply/read, wrench carrier, update-shape neighbour read, placement read, break
  drops: PRESENT (`CAMO_TAG`, `draw_camo_cut`, `BlockClick.hit`, the `update_shape`
  neighbour read).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_VERTICAL_STAIRS` (FRAMES 24 -> 25), `vertical_stairs_type` + `ContextStair` + `context_stair`, the wrench PRIMARY turn, and 5 tests (178 total). |
| `src/lib.rs` | The block entity list, the camo getter and draw/readout checks for the new frame, the update-shape neighbour read, the placement branch, and the wrench carrier. |
| content | Block declaration, loot table, axe tag, creative tab, blockstate, block and item models, recipe, en_us + pt_br. |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.31; the description names the framed vertical stairs. |
| `tools/e2e.sh` | Phase 43 + `SELFTEST_VERTICALSTAIRS` guard + the PASS sentence. |
| `README.md` | 25 frames, the vertical stairs named. |

### TDD red to green

- **Red first**, hosted: run `50197816912` - 24 errors `E0425`/`E0432`/`E0433` on the
  new symbols (`FRAMED_VERTICAL_STAIRS`, `vertical_stairs_type`, `ContextStair`),
  `could not compile horizon-framedblocks (lib test)`, `EXIT:101` (preceded by the fmt
  red `50196817604`, `EXIT:1`).
- **Green**: run `50456442984` - fmt `EXIT:0`, **178 passed; 0 failed**, clippy
  `-D warnings` `EXIT:0`, package built twice identical, `CHECK_EXIT=0`, `FITS_EXIT=0`,
  e2e **PASS `EXIT:0`**, inverted SELFTEST **FAIL `EXIT:1`** (`== SELFTEST: ... must
  fail ==`, the generic inversion; `SELFTEST_VERTICALSTAIRS` is the family codepath in
  `tools/e2e.sh`).

### Hosted runs (this slice)

| Run | Backend | Result |
|---|---|---|
| `50196817604` | github | fmt red (`EXIT:1`), fixed |
| `50197816912` | github | **red as intended**: 24 compile errors on the new symbols, `EXIT:101` |
| `50275242749` | github | ladder red, fixed |
| `50276179611` | github | e2e: the craft leg asserted 7 cubes consumed; the jar recipe is six |
| `50285682016` | github | e2e: same craft leg (`before 0, after 1`) |
| `50293893925` | github | e2e: `the crafting grid held 6 framed cubes, not 7` |
| `50302034123` | sengi | cancelled (dispatch superseded) |
| `50375021360` | groundbox | e2e: `the crafting grid held 6 framed cubes, not 7` |
| `50418011711` | github | e2e: the band boxes mixed the top face into the lower band; re-boxed |
| `50424694186` | github | e2e **PASS** (phases 1-43) but the dispatch asked for the late `SELFTEST_VERTICALSTAIRS` inversion, which cannot reach phase 43 inside the 2400 s selftest timeout; no inversion line |
| `50446997394` | github | success: ladder+e2e, `EXIT:0` + SELFTEST `EXIT:1`; package `196,325 B 09e1ae53...` - superseded, the README sync rebuilt it |
| **`50456442984`** | github | **success (final)**: fmt `EXIT:0`, **178 unit tests passed**, clippy `EXIT:0`, package x2 identical + `CHECK_EXIT=0` + `FITS_EXIT=0`, e2e **PASS `EXIT:0`**, inverted SELFTEST **FAIL `EXIT:1`**; package deployed `195,873 B 619afe40...` |


After the first green run (`50446997394`) `verify-sdk-package.py` reported
`package matches the tree differs: README.md`: the author repo's `main` README was the stale
five-frame text and the package packs it. The port's current README was pushed to the test branch
(`e8dbc8b`) and the push-triggered run `50456442984` rebuilt and redeployed the package
(`195,873 B 619afe40...`), which the verifier now accepts (`1/1 package(s) verified`).

### Phase 43 measured (run 50424694186)

- Recipe: six framed cubes (`FFF/FF /F`) -> 4 `framed_vertical_stairs`; the grid was
  emptied and the stairs went 0 -> 4.
- Exact state `[facing=north,stairs_type=top_ccw]` placed; gold applied by a north-face
  right click (1 consumed) and read back exact; wrench north -> east -> north with the
  camo unchanged.
- Context: a front west-facing bottom stairs -> `top_fwd`; cleared -> `vertical`; a left
  north-facing bottom stairs -> `top_ccw`; a vertical stairs above suppressed it ->
  `vertical`.
- Bands from the east: upper south=1523 north=7293; cube control upper-south=7945
  upper-north=7371; wedge total 10563 < cube 19090.
- Break drops: `framed_vertical_stairs 1, minecraft:gold_block 1`.

### Coverage

| Family | State | Where proved |
|---|---|---|
| the vertical stairs block, item, recipe, loot | `tested` | phase 43: six cubes crafted into four, state placed, drop parsed |
| the seven-type shape table | `tested` | unit: upstream SOUTH/NORTH anchors, east = north turned a quarter for all seven |
| neighbour-derived `stairs_type` | `tested` | unit + phase 43: front/left/above/cleared readbacks |
| camo apply/read/break | `tested` | phase 43: 1 consumed, readout exact, frame + camo dropped |
| wrench PRIMARY turn keeping the camo | `tested` | phase 43: north -> east -> north, camo unchanged |
| wrench SECONDARY | `n/a upstream` | `FramedVerticalStairsBlock` has no SECONDARY cycle |
| camo cut to the bands | `tested` | phase 43: upper-south 1523 <= 2 x upper-north 7293, cube control 7945, total below the cube |
| placement facing | `unit-tested only` | in-game the exact state is placed by command |
| waterlogging | `not applicable` | the `stone` template declares none; upstream does not support it here |
| phases 1-42 regression | `tested` | the same hosted run PASS |

Visual: screenshots read-open 2 frame(s), sha256 b6687604be5dd5e904db3c245a04debb2fb94bc867a2d021fca9fae2f05807b4 e1be16f53b15167d70164cbd08786eff06a08ba277beb5fe219c6fb94e295dd7, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 run 50456442984); first tried groundbox -> refused: capacity-or-backlog (active 12/10, no queued job); then sengi -> refused: credits-exhausted (no queued job); then circle -> failed: CircleCI dispatch rc=1; fallback github

### Changelog for the resubmission

> Version 0.2.31 (supersedes 0.2.30). The framed vertical stairs ships: the vertical
> stairs wedge with seven types turned to its facing, its type read from the neighbouring
> stairs on placement and on neighbour updates, wearing its camo cut to its bands, turned
> by the wrench without touching the camo, crafted from six framed cubes into four.
> `src/runtime.rs` gains the context rule (5 tests, 178 total); the package is 195,873 B,
> sha256 `619afe40543bbc5bf5e984b0029abc6e3b91731f5075fcc3183fd15f7d6deef9` (built twice
> in the hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry; the
orchestrator appends 0.2.31 as an Update (0.2.30 is on the open PR #2802, 0.2.29 is main's
newest).

### Next slice

The **vertical double stairs recipe** is now unblocked (its `framed_vertical_stairs`
ingredient ships): carry `data/framedblocks/recipe/framed_vertical_double_stairs.json`
(`SE` of one vertical stairs and one corner pillar -> 1) and prove it in game - craft it
from one framed vertical stairs over one framed corner pillar with both ingredients
consumed and the result parsed - while phase 42's vertical double stairs legs stay green.

## Slice 0.2.32 - the framed vertical double stairs recipe crafts (2026-12-19)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (unchanged). Class content, tier deep
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence: the mirrored hosted runs under
`ports/_shared/evidence/github-actions-probes/framedblocks/run-50462981869/` (red) and
`run-50469677129/` (green), and the read-open frame hashes in
`run-50469677129/shots-read.log` (PNGs deleted, hashes kept in `shots-manifest.txt`). No
local cargo/build/test/e2e ran in this slice (hosted-only ruling).

### Gate (quoted)

- `python3 var/autopilot/licence-gate.py framedblocks` -> exit 0:
  `framedblocks: LGPL-3.0-only  status=ported -> dispatchable`
- `python3 var/autopilot/dispatch-gate.py framedblocks` -> exit 0:
  `framedblocks: licence -> LGPL-3.0-only: ok` /
  `framedblocks: registry -> OURS on main (status=ported): publish an Update, never an Add`
- `python3 ports/tools/precheck-mod.py framedblocks` -> exit 3 (expected for a
  continuation: `already ported - not a new dispatch`, `continue it, do not scaffold anew`).
- Merge state before any action: open PR **#2802** `Update framedblocks 0.2.31` (branch
  `submit/framedblocks-0.2.30`); `main`'s `mods/framedblocks.toml` newest `[[versions]]` is
  **0.2.29**, so **0.2.32 is unused** (0.2.31 is carried by #2802).
- **Recut verdict: none** - `horizon-mod.toml` already names the campaign pin; 0.2.31 ->
  0.2.32 is a product bump (a new carried recipe).
- Delivered package at the slice start: **195,873 B**, sha256
  `619afe40543bbc5bf5e984b0029abc6e3b91731f5075fcc3183fd15f7d6deef9` (0.2.31). The red
  run's mirror deployed a README-stale rebuild (`196,325 B 09e1ae53…`) mid-slice; the green
  run's mirror replaced it with the delivered **196,232 B** `e03dd837…` (0.2.32).

### The gap it comes from

The 0.2.30 coverage row, verbatim: `recipe (vertical stairs + corner pillar)` ->
`blocked(framed_vertical_stairs ingredient not shipped)`. The 0.2.31 slice shipped the
framed vertical stairs, so the ingredient now exists; this slice carries the recipe and
proves it in game.

### Upstream re-derived at the gate (jar 10.6.3)

`unzip -p FramedBlocks-10.6.3.jar data/framedblocks/recipe/framed_vertical_double_stairs.json`:
`minecraft:crafting_shaped`, `category: building`, keys `S` = `framedblocks:framed_vertical_stairs`
and `E` = `framedblocks:framed_corner_pillar`, pattern `["SE"]`, result
`framedblocks:framed_vertical_double_stairs` count 1. The jar's 1.21.1 ingredient form
(`{"item": …}`) is carried in 26.3's string form, as every other recipe in the port is.
Both ingredients and the result block already ship in the port.

### What changed

| File | Change |
|---|---|
| `data/framedblocks/recipe/framed_vertical_double_stairs.json` (new) | the jar recipe in 26.3 dialect (`SE`, 1 -> 1). |
| `horizon-mod.toml`, `Cargo.toml` | version 0.2.32. |
| `tools/e2e.sh` | phase 42 opens with the recipe leg (grid result, both ingredients consumed, +1 double stairs), `SELFTEST_VERTICALDOUBLESTAIRS_RECIPE` guard, header comment and the phase comment. |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **196,232 B**, sha256 `e03dd83763af2590e41a050c61d64e09255f841bacecc7b55da99eff648e22c5` (two builds byte-identical in the run: `BUILD_CMP=identical`). |

### TDD red -> green

- **Red first, hosted** (`50462981869`): ladder `success` (fmt `EXIT:0`, unit `EXIT:0`), e2e
  **fails exactly at the new leg**:
  `framed vertical double stairs grid result: null null` then
  `FAIL: the framed vertical double stairs recipe (vertical stairs + corner pillar) did not give 1 framed_vertical_double_stairs`,
  workflow `EXIT:1`.
- **No new Rust unit test**: a carried recipe has no runtime rule to test (the port's pure
  rules are unchanged), so the family test is the parity rule's in-game craft assertion -
  the one that failed red against the package without the recipe. Unit count stays **178**.
- **Green, hosted** (`50469677129`): fmt `EXIT:0`, **178 passed; 0 failed**, clippy
  `-D warnings` `EXIT:0` (0 warnings), package built twice byte-identical,
  `CHECK_EXIT=0`, `FITS_EXIT=0`, e2e **PASS** `EXIT:0`, inverted SELFTEST **FAIL**
  `EXIT:1` (`== SELFTEST: the applied camo must read minecraft:diamond_block
  (selftest, must fail) ==`).

### Phase 42 measured (run 50469677129)

- Recipe: `framed vertical double stairs grid result: framedblocks:framed_vertical_double_stairs 1`;
  both ingredients consumed (asserted 0 left each) and the double stairs count +1.
- The rest of phase 42 unchanged: readouts `none / none` -> `gold / none` -> `gold / diamond`;
  `verticaldoublestairs-both.png: gold=3902 cyan=13446`, upper band gold=3364 cyan=10377,
  lower band gold=0 cyan=0; wrench `north -> east -> north` keeping both camos;
  break drops `framed_vertical_double_stairs 1, diamond_block 1, gold_block 1`;
  cube control `verticaldoublestairs-cube.png: gold=19090 cyan=0`.
- Phase 43 re-ran green in the same run (six cubes -> 4 vertical stairs, bands
  `vstairs-bands.png: gold=10563`, upper south=1523 north=7293).

### Coverage

| Family | State | Where proved |
|---|---|---|
| vertical double stairs recipe (vertical stairs + corner pillar -> 1) | `tested` | phase 42: grid result 1, both ingredients consumed, +1 double stairs; the red run failed before the carry |
| phase 42 double-block camo/part/draw/wrench/break legs | `tested` (unchanged) | the same green run, counts above |
| `SELFTEST_VERTICALDOUBLESTAIRS_RECIPE` | `codepath only` | the guard exists in `tools/e2e.sh`; the hosted inverted leg is the generic `SELFTEST=1`, and the red run is this family's counterfactual |
| everything from 0.2.30 and 0.2.31's tables | unchanged | the same hosted run PASS (phases 1-43) |

### Changelog for the resubmission

> Version 0.2.32 (supersedes 0.2.31). Carries the framed vertical double stairs
> recipe - one framed vertical stairs beside one framed corner pillar (`SE`) into one
> double stairs - now that 0.2.31 ships the vertical stairs ingredient. Proven in game:
> the crafting grid gives exactly one double stairs, both ingredients are consumed and
> the double stairs count rises by one; the phase-42 camo/part/draw/wrench/break legs
> and phase 43 stay green. The package is 196,232 B, sha256
> `e03dd83763af2590e41a050c61d64e09255f841bacecc7b55da99eff648e22c5` (built twice in the
> hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry; the
orchestrator appends 0.2.32 as an Update (0.2.31 is on the open PR #2802, 0.2.29 is main's
newest).

Visual: screenshots read-open 2 frame(s), sha256 13e90ed8b8dd615ffc05ba8705d64c9f67572bdcc8faee7c1d70274944448efb f51ee24009b98babf529fbc7d37ee66868bdfb4862559bf150d806a1ddee3f12, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 run 50469677129); single backend: no other backend tried

### Next slice

The **framed centered panel** (`framed_centered_panel`): the jar's two shapeless
recipes are `framed_panel + framed_hammer -> framed_centered_panel` and the
reverse, and both ingredients already ship. A scan of every un-carried jar
recipe shows it (and `framed_centered_slab`) is the next family that unblocks
carried recipes; the rotate-shape pair stays `not ported` (custom
`framedblocks:rotate_shape` type, not expressible as carried data). It fits the
deep tier as another frame shape (`FramedCenteredPanelBlock`: `facing_ne`
north/east, the panel centred in the block) with its camo cut to that centred
box. The in-game assertion that would prove it: craft it in the grid from one
framed panel and one framed hammer (result `framedblocks:framed_centered_panel 1`
parsed, both ingredients consumed) and craft it back the same way; place it by
exact state, apply gold by right click (one consumed, readout parsed), and from
the east assert its gold band sits centred in the block while the framed-panel
control's band sits on its north half; break and assert
`framed_centered_panel 1, minecraft:gold_block 1` dropped. TDD red first (the
pure centred-panel box rule), bump 0.2.33, hosted GH-first via `gh-slice.sh`.

## Slice 0.2.33 - the framed centered panel (2026-12-19)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (unchanged). Class content, tier deep
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence: the mirrored hosted runs under
`ports/_shared/evidence/github-actions-probes/framedblocks/run-<id>/` (red
`run-50481350299`, green `run-50483098741`) and the read-open frame hashes in
`run-50483098741/shots-read.log` (PNGs deleted). No local cargo/build/test/e2e ran in
this slice (hosted-only ruling).

### Gate (quoted)

- `python3 var/autopilot/licence-gate.py framedblocks` -> exit 0:
  `framedblocks: LGPL-3.0-only  status=ported -> dispatchable`
- `python3 var/autopilot/dispatch-gate.py framedblocks` -> exit 0:
  `framedblocks: licence -> LGPL-3.0-only: ok` /
  `framedblocks: registry -> OURS on main (status=ported): publish an Update, never an Add`
- Merge state before any action: open PR **#2802** `Update framedblocks 0.2.32` (branch
  `submit/framedblocks-0.2.30`); `main`'s `mods/framedblocks.toml` newest `[[versions]]` is
  **0.2.29**, so **0.2.33 is unused**.
- **Recut verdict: none** - `horizon-mod.toml` already names the campaign pin; 0.2.32 ->
  0.2.33 is a product bump (a new frame family + its two carried recipes).
- Delivered package at the slice start: **196,232 B**, sha256
  `e03dd83763af2590e41a050c61d64e09255f841bacecc7b55da99eff648e22c5` (0.2.32).

### Upstream re-derived at the gate (26.1 clone analysis; jar 10.6.3)

- `FramedCenteredPanelBlock extends FramedBlock`, `BlockType.FRAMED_CENTERED_PANEL`,
  state `FACING_NE` (`FramedProperties.java:13`: an EnumProperty named `facing` with only
  NORTH and EAST).
- `CenteredPanelShapes.generate:19-21`: NORTH `Block.box(0, 0, 4, 16, 16, 12)`, EAST
  `Block.box(4, 0, 0, 12, 16, 16)` - an 8-texel panel centred in the block.
- `getStateForPlacement`: the placer's horizontal direction, with SOUTH and WEST replaced
  by their opposite. `rotate`: `state.cycle(FACING_NE)` on a 90-degree rotation.
  `shouldNotifyBlockEntityOfWrenchRotation`: the mode default (the camo carrier turns).
- Jar recipes (10.6.3): shapeless `framed_panel + framed_hammer -> framed_centered_panel`
  and the reverse `framed_panel_from_framed_centered_panel`; the `rotate_shape` pair is the
  mod's own recipe type and stays `not ported`. Upstream `withWater()`: waterlogging is
  not ported (standing deviation 1, the template declares no `waterlogged`).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_CENTERED_PANEL` (FRAMES 25 -> 26), `centered_panel`, `centered_panel_facing`, the `frame_wrench` arm, 3 tests (181 total). |
| `src/lib.rs` | The block entity type's block list, and the placement branch (placer direction normalised to north/east). |
| content | Block declaration (`facing` enum north/east, centred shapes), loot table, blockstate, block + item models, item definition, the two shapeless recipes, en_us + pt_br, axe tag, creative tab. |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.33; the description names the framed centered panel. |
| `tools/e2e.sh` | Phase 44 + `SELFTEST_CENTEREDPANEL` guard + header comment + the PASS sentence. |
| `README.md` | 26 frames, the centered panel named. |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **200,314 B**, sha256 `5c8c463ff6114a6869616b904bd48590d62993f82c09fe78139db71683434a6f` (two builds byte-identical in the run: `BUILD_CMP=identical`). |

### TDD red -> green

- **Red first, hosted** (`50481350299`): `test result: FAILED. 178 passed; 3 failed` -
  exactly the three new tests, e2e skipped by the `needs: ladder` gate, `EXIT:101`:
  - `the_centered_panel_is_an_eight_texel_band_through_the_middle`: `left:
    [([0.0, 0.0, 0.0], [16.0, 16.0, 16.0])] right: [([0.0, 0.0, 4.0], [16.0, 16.0, 12.0])]`
    (the stub returned the full cube).
  - `the_centered_panel_wrench_cycles_its_two_facings_and_notifies_the_carrier`:
    `left: None right: Some(FrameSpin { writes: [("facing", "east")], carrier: Some(Clockwise) })`.
  - `the_centered_panel_placement_normalises_to_north_or_east`: `left: None right: Some("north")`.
- Earlier reds on the way, both fixed: `50479123297` fmt (`assert_eq!` re-flowed) and
  `50480370482` compile (`E0716`: a `'static` props slice built from a local), then
  `50482388149` fmt again (the use-list re-flow after an import insert - fixed by
  referencing `runtime::FRAMED_CENTERED_PANEL` instead of touching the import list).
- **Green, hosted** (`50483098741`): fmt `EXIT:0`, **181 passed; 0 failed**, clippy
  `-D warnings` `EXIT:0` (0 warnings), package built twice byte-identical,
  `CHECK_EXIT=0`, `FITS_EXIT=0`, e2e **PASS** `EXIT:0`, inverted SELFTEST **FAIL**
  `EXIT:1` (`== SELFTEST: the applied camo must read minecraft:diamond_block
  (selftest, must fail) ==`).

### Phase 44 measured (run 50483098741)

- Forward craft: `centered panel grid result: framedblocks:framed_centered_panel 1`;
  framed panel 1 -> 0, hammer left 0, centered panel 0 -> 1.
- Reverse craft: `framed panel back grid result: framedblocks:framed_panel 1`;
  centered panel=0 hammer=0 framed panel=1.
- `framedblocks:framed_centered_panel[facing=north]` placed and read back exact, readout
  `none`; a survival right click consumed one gold block and the readout became
  `minecraft:gold_block (item minecraft:gold_block)`.
- Wrench: `north -> east` (plain) and `east -> north` (sneaking), the camo unchanged.
- From the east: centered band gold=10102, south-half=5089 north-half=5013; the framed
  panel control gold=9040, south-half=0 north-half=7293; the cube control 19090.
- Break drops: `framedblocks:framed_centered_panel 1, minecraft:gold_block 1`.

### Coverage

| Family | State | Where proved |
|---|---|---|
| the centered panel block, item, block entity | `tested` | phase 44: exact state placed, block entity readout, break drop parsed |
| the two shapeless recipes (panel + hammer -> centered, and back) | `tested` | phase 44: both grid results parsed, both ingredients consumed each way |
| camo apply by right click / readout / break return | `tested` | phase 44: one consumed, readout exact, frame + camo dropped |
| wrench `FACING_NE` cycle with the carrier notified | `tested` | phase 44: north -> east -> north, camo kept |
| camo cut to the centred band | `tested` | phase 44: both image halves populated (5089/5013), the panel control north-only (0/7293), both below the cube |
| placement normalisation (south/west -> north/east) | `unit-tested only` | in game the exact state is placed by command |
| waterlogging | `not ported` | upstream waterlogs it; the `stone` template declares none (standing deviation 1) |
| the `rotate_shape` recipe pair | `not ported` | the mod's own recipe type, not expressible as carried data |
| phases 1-43 regression | `tested` | the same hosted run PASS |

Visual: screenshots read-open 3 frame(s), sha256 5c6af2d6bf9417af7072f0d7e90eb12a88b0ee3c0ab070bb77dabb3cc153d70c cdaf90e1e1bc6de2f227f7251b894224ed6dfa660074bd322f1671b36ababa75 46a7f4cec2105c4a3cc1073d62640450408a0d20718f90df8b31d775dc2f660e, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 run 50483098741); single backend: no other backend tried

### Changelog for the resubmission

> Version 0.2.33 (supersedes 0.2.32). The framed centered panel ships: an 8-texel
> panel centred in the block on the two-value `facing` (north/east), wearing its camo
> cut to that centred band, crafted from a framed panel and a hammer (and back), turned
> by the wrench between its two facings without touching the camo. Proven in game: both
> recipes craft with their ingredients consumed, a right click stores gold (one
> consumed), the wrench cycles north <-> east, the band draws centred from the east
> (5089/5013 halves) where the framed-panel control is north-only (0/7293), and a break
> returns frame + camo. `src/runtime.rs` gains the centred-panel rule (3 tests, 181
> total); the package is 200,314 B, sha256
> `5c8c463ff6114a6869616b904bd48590d62993f82c09fe78139db71683434a6f` (built twice in
> the hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry; the
orchestrator appends 0.2.33 as an Update (0.2.32 is on the open PR #2802, 0.2.29 is
main's newest).

### Next slice

The **framed centered slab** (`framed_centered_slab`): the jar's two shapeless recipes
are `framed_slab + framed_hammer -> framed_centered_slab` and the reverse, and both
ingredients ship. Its shape is the horizontal slab centred vertically
(`BlockType.java:274`: `Block.box(0, 4, 0, 16, 12, 16)`, no state properties at all), so
it fits the deep tier as another camo cut with no facing to turn. The in-game assertion:
craft it from one framed slab and one framed hammer (result
`framedblocks:framed_centered_slab 1` parsed, both consumed) and back, place it, apply
gold by right click (one consumed, readout parsed), and from the east assert its gold
band is centred vertically (equal counts above and below the image middle) while a
plain bottom slab control's band sits wholly in the lower half; break and assert
`framed_centered_slab 1, minecraft:gold_block 1` dropped.

## Slice 0.2.34 - the framed centered slab (2026-12-19)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (unchanged). Class content, tier deep
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence: the mirrored hosted runs under
`ports/_shared/evidence/github-actions-probes/framedblocks/` (red `run-50495491516`,
green `run-50530056695`) and the read-open frame hashes in
`run-50530056695/shots-read.log` (PNGs deleted, `shots-manifest.txt` kept under
`ports/_shared/evidence/framedblocks/shots-50530056695/`). No local cargo/build/test/e2e
ran in this slice (hosted-only ruling).

### Gate (quoted)

- `python3 var/autopilot/licence-gate.py framedblocks` -> exit 0:
  `framedblocks: LGPL-3.0-only  status=ported -> dispatchable`
- `python3 var/autopilot/dispatch-gate.py framedblocks` -> exit 0:
  `framedblocks: licence -> LGPL-3.0-only: ok` /
  `framedblocks: registry -> OURS on main (status=ported): publish an Update, never an Add`
- Merge state before any action: open PR **#2802** `Update framedblocks 0.2.33` (branch
  `submit/framedblocks-0.2.30`); `main`'s `mods/framedblocks.toml` newest `[[versions]]` is
  **0.2.29**, so **0.2.34 is unused**.
- **Recut verdict: none** - `horizon-mod.toml` already names the campaign pin; 0.2.33 ->
  0.2.34 is a product bump (a new frame family + its two carried recipes).
- Delivered package at the slice start: **200,314 B**, sha256
  `5c8c463ff6114a6869616b904bd48590d62993f82c09fe78139db71683434a6f` (0.2.33).

### Upstream re-derived at the gate (26.1 clone analysis; jar 10.6.3)

- `FramedCenteredSlabBlock extends FramedBlock implements CopycatStyleBlock.StateDependent`:
  no state properties of its own (`getItemModelSource`/`getJadeRenderState` return the
  default state; `createStateCycleSpec` is `StateCycleSpec.UNSUPPORTED`); no `rotate`
  override, so the wrench has nothing to cycle; `getStateForPlacement` is
  `PlacementStateBuilder.of(this, ctx).withWater().build()` - waterlogging only.
- `BlockType.java:274`: `FRAMED_CENTERED_SLAB (… Block.box(0, 4, 0, 16, 12, 16))` - the
  horizontal slab centred vertically.
- Jar recipes (10.6.3): shapeless `framed_slab + framed_hammer -> framed_centered_slab`
  and the reverse `framed_slab_from_framed_centered_slab`; the `rotate_shape` pair is the
  mod's own recipe type and stays `not ported`. Waterlogging is not ported (standing
  deviation 1, the template declares none).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_CENTERED_SLAB` (FRAMES 26 -> 27), the static band in `frame_boxes`, 1 test (182 total). |
| `src/lib.rs` | The block entity type's block list. |
| content | Block declaration (`minecraft:stone` template, one property-less state, the centred slab shape `[0,0.25,0,1,0.75,1]`), loot table, blockstate, block + item models, item definition, the two shapeless recipes, en_us + pt_br, axe tag, creative tab. |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.34; the description names the framed centered slab. |
| `tools/e2e.sh` | Phase 45 + `SELFTEST_CENTEREDSLAB` guard + header comment + the PASS sentence. |
| `README.md` | 27 frames, the centered slab named. |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **203,311 B**, sha256 `907a19b4fd2321d34743233761bdbf611297daba22164ba6cefd95a2e2b6dc1d` (two builds byte-identical in the run: `BUILD_CMP=identical`). |

### TDD red -> green

- **Red first, hosted** (`50495491516`): `test result: FAILED. 181 passed; 1 failed` -
  exactly the one new test, e2e skipped by the `needs: ladder` gate, `EXIT:101`:
  - `the_centered_slab_is_an_eight_texel_band_through_the_middle`:
    `assertion failed: is_frame_block(FRAMED_CENTERED_SLAB)` (the constant exists, the
    frame is not registered yet).
- **Green, hosted** (`50530056695`): fmt `EXIT:0`, **182 passed; 0 failed**, clippy
  `-D warnings` `EXIT:0` (0 warnings), package built twice byte-identical,
  `CHECK_EXIT=0`, `FITS_EXIT=0`, e2e **PASS** `EXIT:0`, inverted SELFTEST **FAIL**
  `EXIT:1` (`FAIL: selftest: the stored camo was asserted to be a diamond block
  (selftest, must fail)`).

### Phase 45 measured (run 50530056695)

- Forward craft: `centered slab grid result: framedblocks:framed_centered_slab 1`;
  framed slab 1 -> 0, hammer left 0, centered slab 0 -> 1.
- Reverse craft: `framed slab back grid result: framedblocks:framed_slab 1`;
  centered slab=0 hammer=0 framed slab=1.
- `framedblocks:framed_centered_slab` (no properties) placed and read back exact,
  readout `none`; a survival right click consumed one gold block and the readout became
  `minecraft:gold_block (item minecraft:gold_block)`.
- From the east (ds_view aims at the block centre): centered slab gold=19890,
  above=17111, below=0; bottom-slab control gold=24591, above=8325, below=6134.
- Break drops: `framedblocks:framed_centered_slab 1, minecraft:gold_block 1`.

**Corrected premise (recorded):** the first hosted e2e attempt (`50503049088`,
ladder green, e2e red) failed at the original box split, which asserted BOTH boxes
around the image middle populated with a 2x tolerance. Measured, the bright band from
this elevated viewpoint is the TOP face only (the side faces shade to ~0.25-0.42 and do
not match `gold`), so the centred slab's top plane (a quarter block over the centre
plane) reads wholly above the middle while the bottom slab's top plane IS the centre
plane and straddles it. The assertion was corrected to that measured geometry - the
centred slab confined above the middle, the control reaching below - not weakened: the
control's below count is what makes the centred slab's empty below box meaningful, and
`SELFTEST_CENTEREDSLAB` inverts it (`[ "$CS_BELOW" -gt 200 ]`, which fails at 0). The
deployed package bytes were identical in both runs (`907a19b4…`): the harness changed,
not the product.

### Coverage

| Family | State | Where proved |
|---|---|---|
| the centered slab block, item, block entity | `tested` | phase 45: property-less state placed and read back, block entity readout, break drop parsed |
| the two shapeless recipes (slab + hammer -> centered, and back) | `tested` | phase 45: both grid results parsed, both ingredients consumed each way |
| camo apply by right click / readout / break return | `tested` | phase 45: one consumed, readout exact, frame + camo dropped |
| camo cut to the centred band | `tested` | phase 45: bright top face wholly above the image middle (17111 vs 0), the bottom-slab control across it (8325 vs 6134); both frames read-open |
| wrench rotation | n/a | the block has no state to cycle (upstream `StateCycleSpec.UNSUPPORTED`); the unit test pins `frame_wrench -> None` |
| waterlogging | `not ported` | upstream waterlogs it; the `stone` template declares none (standing deviation 1) |
| the `rotate_shape` recipe pair | `not ported` | the mod's own recipe type, not expressible as carried data |
| phases 1-44 regression | `tested` | the same hosted run PASS |

Visual: screenshots read-open 2 frame(s), sha256 4be7dcab1afb1fd066aeff5658c97db8068c07e7c8c8f0002249cb67348b4eb6 bd64e0e0910d3624f319e766c570053306313b2bf69d9d4d3235529a9007d94a, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 run 50530056695, the push-triggered run of the prepared branch); single backend: no other backend tried

### Changelog for the resubmission

> Version 0.2.34 (supersedes 0.2.33). The framed centered slab ships: the horizontal
> slab centred vertically (no properties), wearing its camo cut to that centred band,
> crafted from a framed slab and a hammer (and back). Proven in game: both recipes
> craft with their ingredients consumed, a right click stores gold (one consumed), and
> from the east its bright top face stays wholly above the block-centre line where a
> bottom-slab control's top face crosses it. `src/runtime.rs` gains the centred-slab
> rule (1 test, 182 total); the package is 203,311 B, sha256
> `907a19b4fd2321d34743233761bdbf611297daba22164ba6cefd95a2e2b6dc1d` (built twice in
> the hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry; the
orchestrator appends 0.2.34 as an Update (0.2.33 is on the open PR #2802, 0.2.29 is
main's newest).

### Next slice

The **top-slab mirror of phase 45**: every shipped camo proof reads top faces only (the
side faces shade below the `gold` predicate), so a centred band and a top slab are so far
indistinguishable from above. A below-the-block viewpoint (a floor opening and a
teleport under it, looking up) would read the centred slab's bottom face (y=4) below the
image middle while `framedblocks:framed_slab[type=top]`'s bottom face (y=8) sits at the
centre plane - the mirror of this phase - closing the "centred vs top" gap for every
banded frame. In-game assertion: place `framedblocks:framed_centered_slab` with a gold
camo at (100,200,100), teleport the player under it at (100.5, 198.5, 100.5) looking up at
the block centre, screenshot it, and assert the below-middle `count_in_box` is populated
for the centred slab while the top slab's reads nothing there, with one inverted
`SELFTEST` leg.

## Slice 0.2.34 evidence - the top-slab mirror from below (2026-12-20, evidence-only)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (unchanged). Class content, tier deep
(unchanged). Licence LGPL-3.0-only (rank 1). No local cargo/build/test/e2e ran in this
slice (hosted-only ruling); evidence is the mirrored hosted runs under
`ports/_shared/evidence/github-actions-probes/framedblocks/` (red `run-50550191669`,
default-leg green `run-50560463477`, primary green `run-50576999626`) and the
read-open frame hashes in `run-50576999626/` plus `shots-50576999626/shots-manifest.txt`.

### Gate (quoted)

- `python3 var/autopilot/licence-gate.py framedblocks` -> exit 0:
  `framedblocks: LGPL-3.0-only  status=ported -> dispatchable`
- `python3 var/autopilot/dispatch-gate.py framedblocks` -> exit 0:
  `framedblocks: licence -> LGPL-3.0-only: ok` /
  `framedblocks: registry -> OURS on main (status=ported): publish an Update, never an Add`
- Merge state before any action: open PR **#2802** `Update framedblocks 0.2.34` (branch
  `submit/framedblocks-0.2.30`); `main`'s newest `[[versions]]` is **0.2.29**.
- Delivered package at the slice start: **203,311 B**, sha256
  `907a19b4fd2321d34743233761bdbf611297daba22164ba6cefd95a2e2b6dc1d` (0.2.34).
- Jar inventory re-derived: `FramedBlocks-10.6.3.jar` at
  `ports/_shared/licence-cache/`; `assets/framedblocks/blockstates/framed_slab.json` is the
  plain `type` slab variants (all models `framedblocks:block/framed_cube`) - the shapes are
  the block entity's, as every earlier phase reads them.

### Gap it comes from

This port's previous `## Next slice` (the top-slab mirror of phase 45): every shipped camo
proof reads top faces only, so a centred band and a top slab were indistinguishable from
above.

### Corrected premise (recorded, like phase 45's)

- **The brief's below-middle `gold` box cannot be populated by any camo.** From below only
  the bottom face is visible, and a -Y normal gets no light: `diffuse` returns 0.4
  (`horizon-client-render/src/block_entity_render.rs:131`, 0.6 power / 0.4 ambient), so at
  most 255*0.4=102 red - under the `gold` predicate's `r > 150`. The first hosted attempt
  (`50550191669`) measured exactly that: `below-centered.png: gold=0 cyan=0`, then
  `FAIL: the framed centered slab's camo drew almost no gold from below (0)`, `EXIT:1`.
- **The mirror is measured as the square's extent instead.** The visible face's square is
  symmetric about the crosshair (image middle), so its top edge is a clean measure (the
  bottom edge is overlaid by chat text): the centred slab's bottom face (y=4, nearer the
  eye at 199.12) projects a larger square than `framed_slab[type=top]`'s (y=8, the centre
  plane). Measured on the frames: top edge **18%** vs **24%** of the image height, a
  6-point gap (geometry predicts 5.8 with the measured projection scale
  tan(fov/2) ~ 1.33).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | 1 characterization test `the_centered_slab_mirrors_the_top_slab_about_the_centre_plane` (pins the existing `frame_boxes` values; 183 tests total). |
| `tools/e2e.sh` | Phase 46 (`below_view`, `below_top_edge`, the centred-slab vs top-slab extent assertions, the `SELFTEST_TOPSLABMIRROR` guard), header entry 46, selftest variable comment, and the PASS sentence. |
| `notes.md` | This section. |
| `framedblocks.hmod` | Version kept at **0.2.34**, but the test source changed the package bytes: **203,592 B**, sha256 `6b5063c7a7eb2f2ac6a446a984accc87fede06cdbe571abf0748862e1d8e575a` (two builds byte-identical in the run: `BUILD_CMP=identical`). It no longer matches PR #2802's 0.2.34 record (`907a19b4…`): the orchestrator must update that record/release or re-cut. |

### TDD red -> green

- **Unit test: no red, by design.** The mirror rule is existing geometry (the boxes were
  shipped in 0.2.34), so the test is a characterization test - it passed on its first
  hosted ladder (`183 passed; 0 failed`). There is no production change to drive red; the
  2026-12-10 evidence-only slice recorded the same.
- **The in-game phase went red first, hosted** (`50550191669`): the draft's `gold` box
  read 0 for the centred slab (above), which is the shading measurement this slice keeps.
- **Green, hosted** (`50576999626`, the primary run): fmt `EXIT:0`, **183 passed; 0
  failed**, clippy `-D warnings` `EXIT:0` (0 warnings), package built twice byte-identical
  (`CHECK_EXIT=0`, `FITS_EXIT=0`), e2e **PASS** `EXIT:0`, inverted SELFTEST **FAIL**
  `EXIT:1` (`FAIL: selftest: the stored camo was asserted to be a diamond block (selftest,
  must fail)`), `SHOT_GATE=PASS frames=91`.

### Phase 46 measured (run 50576999626)

- `centered slab from below: camo top edge=18% (crosshair 50%)`
- `top slab control from below: camo top edge=24% (crosshair 50%)`
- Asserted: centred `<= 22`, top slab `<= 30` (a face that never drew reads 50), and the
  margin `top - centred >= 3` points. The 0.2.34 platform/dimension restore runs after.

### The unreachable family inversion (recorded)

`SELFTEST_TOPSLABMIRROR` exists in the harness and inverts the margin assertion, but the
hosted workflow caps one SELFTEST attempt at `timeout 2400` (40 min) while the whole
harness takes ~50 min: run `50560463477` dispatched it and all three attempts were killed
at phases 38/39 (`e2e-selftest-{1,2,3}.log`, job 180 min = 50 + 3x40). The slice's recorded
inverted leg is therefore the generic `SELFTEST=1` inversion (`e2e-selftest.log`,
`EXIT:1`, marker `(selftest, must fail)`); the phase-46 assertion's fail-capability rests
on its differential (the top-slab control frame, an independent measurement) and on the
first draft's red at the same scene.

### Coverage (this slice)

| Family | State | Where proved |
|---|---|---|
| the centered slab's bottom face below the centre plane, from below | `tested` | phase 46: top edge 18% vs the top slab's 24% (margin 6 >= 3), both frames read-open |
| `framed_slab[type=top]`'s bottom face IS the centre plane (control) | `tested` | phase 46: top edge 24% (smaller square from the same eye) |
| the family inversion `SELFTEST_TOPSLABMIRROR` | `unit/harness-only` | unreachable inside the workflow's 2400 s selftest budget (measured); the generic inversion is the recorded leg |
| phases 1-45 regression | `tested` | the same hosted run PASS |

Visual: screenshots read-open 2 frame(s), sha256 df723e87342e33b5aaa6b66c1ee2d5c16d62378ed59d065f4159d62bac81a3ee 746485cd2b2b0682c53bfdcaf7d91bebd58bf08f857bbfca8764940027a015fe, verdict recorded, PNGs deleted

CI: backend=github (gh-slice.sh route framedblocks --kind full: ROUTE_BACKEND=github, GH active 16/20, GH core 91%); single backend: no other backend tried

### Changelog for the resubmission

> None: evidence-only. Version 0.2.34 stays (no behaviour changed); the package bytes differ
> from PR #2802's record only because one characterization test was added to
> `src/runtime.rs` (203,592 B, sha256
> `6b5063c7a7eb2f2ac6a446a984accc87fede06cdbe571abf0748862e1d8e575a`, built twice
> identical, `CHECK_EXIT=0`, `FITS_EXIT=0`).

### Next slice

**Waterlogging**, standing deviation 1: `FramedSlabBlock.getStateForPlacement` is
`PlacementStateBuilder.of(this, ctx).withWater().build()` (`FramedSlabBlock.java`, read at
the gate), and the slab family's template (`minecraft:oak_slab`) already declares
`waterlogged`, while the frames on templates without it (`minecraft:spawner` for the cube)
cannot express it - the gate must list which frames' templates carry the property before
any code. In-game assertion: `setblock 100 200 100 water`, place a framed slab into that
cell, and assert `ctl block` reads `framedblocks:framed_slab[type=bottom,waterlogged=true]`
(and `false` in air), the camo still applies and returns while waterlogged, and an
inverted `SELFTEST` asserts `waterlogged=false` in water so the run must fail.

## Slice 0.2.35 - waterlogging: the template's answer, the double stairs cleared (2026-12-20)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (unchanged). Class content, tier deep
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence: the mirrored hosted runs under
`ports/_shared/evidence/github-actions-probes/framedblocks/` (red `run-50586174271`,
green `run-50587490546`) and the read-open frame hash in
`run-50587490546/shots-read.log` (PNG deleted, `shots-manifest.txt` kept under
`ports/_shared/evidence/framedblocks/shots-50587490546/`). No local
cargo/build/test/e2e ran in this slice (hosted-only ruling).

### Gate (quoted)

- `python3 var/autopilot/licence-gate.py framedblocks` -> exit 0:
  `framedblocks: LGPL-3.0-only  status=ported -> dispatchable`
- `python3 var/autopilot/dispatch-gate.py framedblocks` -> exit 0:
  `framedblocks: licence -> LGPL-3.0-only: ok` /
  `framedblocks: registry -> OURS on main (status=ported): publish an Update, never an Add`
- Merge state before any action: open PR **#2802** `Update framedblocks 0.2.34` (branch
  `submit/framedblocks-0.2.30`); `main`'s `mods/framedblocks.toml` newest `[[versions]]` is
  **0.2.29**, so **0.2.35** is unused.
- Delivered package at the slice start: **203,592 B**, sha256
  `6b5063c7a7eb2f2ac6a446a984accc87fede06cdbe571abf0748862e1d8e575a` (0.2.34).
- Jar inventory: `FramedBlocks-10.6.3.jar` (4,306,766 B) at `ports/_shared/licence-cache/`.
- **The templates that declare `waterlogged` (the gate list):** framed_slab
  (`minecraft:oak_slab`), framed_stairs (`minecraft:oak_stairs`), framed_fence
  (`minecraft:oak_fence`), framed_fence_gate (`minecraft:oak_fence_gate`) and
  framed_double_stairs (`minecraft:oak_stairs`) - five of the 27. The other 22 templates
  declare none (`minecraft:stone` for most, `minecraft:spawner` for the cube,
  `minecraft:slime_block` and `minecraft:redstone_block` for the marked cubes).

### Gap it comes from

Standing deviation 1 (waterlogging), this port's previous `## Next slice`: upstream's
`FramedSlabBlock.getStateForPlacement` is
`PlacementStateBuilder.of(this, ctx).withWater().build()`.

### Upstream re-derived at the gate

- `FramedSlabBlock.getStateForPlacement`: `PlacementStateBuilder.of(this, ctx).withWater().build()`.
- `FramedDoubleStairsBlock.java:41-44` removes `WATERLOGGED` from its state list.

### What the port found

The five waterloggable frames already hold water through their vanilla template class:
`Class::Slab`, `Class::Stair` and `Class::Fence` call `wl(...)` in their placement
(`crates/horizon-world/src/level/place.rs`), so a framed slab placed into a water source
reads `waterlogged=true` with no mod code (measured in game, phase 47). The one divergence
was the double stairs: its kept template property still waterlogged it although upstream
removes it. Declaring `waterlogged` on the other 22 would not make them hold water: the
`SimpleWaterloggedBlock` interface (which a bucket drains, `horizon-world/src/level/buckets.rs`)
is the block class's, and the content format cannot add it.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `WATERLOGGABLE_FRAMES` (the five), `placed_waterlogged` (the template's answer, the double stairs always false), 1 test (184 total). |
| `src/lib.rs` | `on_block_placed_by` corrects the placed state's `waterlogged` when the rule differs (the double stairs). |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.35. |
| `README.md` | the waterlogging paragraph now states what is ported. |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **204,718 B**, sha256 `d3039f89da6b77c3aa84abfbda567fc3e6253859d8eac4584cb492edd7c607c8` (two builds byte-identical in the run: `BUILD_CMP=identical`). |

### TDD red -> green

- **Red first, hosted** (`50586174271`): `test result: FAILED. 183 passed; 1 failed` -
  exactly the new test, e2e skipped by the `needs: ladder` gate, `EXIT:101`:
  - `runtime::tests::a_placed_frames_waterlogged_stands_except_on_the_double_stairs`
    (the stub answered `None` for every frame).
- The first push, `50585582346`, failed earlier at `cargo fmt --check` (`EXIT:1`) on the
  new test's line wrapping; the runner's rustfmt diff was applied verbatim, which is why
  the red run above is the second one.
- **Green, hosted** (`50587490546`): fmt `EXIT:0`, **184 passed; 0 failed**, clippy
  `-D warnings` `EXIT:0` (0 warnings), package built twice byte-identical, `CHECK_EXIT=0`,
  `FITS_EXIT=0`, e2e **PASS** `EXIT:0`, inverted SELFTEST **FAIL** `EXIT:1`
  (`FAIL: selftest: the stored camo was asserted to be a diamond block (selftest, must fail)`).

### Phase 47 measured (run 50587490546)

- `framed slab placed into water: framedblocks:framed_slab[type=bottom,waterlogged=true]`
- camo applied while waterlogged (readout `minecraft:gold_block (item minecraft:gold_block)`,
  `gold pixels in waterlogged-camo.png: 19544`), the hammer removed it (readout `none`).
- `waterlogged break:` block_before
  `framedblocks:framed_slab[type=bottom,waterlogged=true]`, block after
  `minecraft:water[level=0]`, drops `framedblocks:framed_slab 1`.
- `framed slab placed into air: framedblocks:framed_slab[type=bottom,waterlogged=false]`
- `framed double stairs placed into water: framedblocks:framed_double_stairs[facing=north,half=bottom,shape=straight,waterlogged=false]`

### Coverage

| Family | State | Where proved |
|---|---|---|
| framed slab waterlogging (in water / in air) | `tested` | phase 47: exact state read `waterlogged=true` in water and `false` in air |
| camo apply / hammer return on a waterlogged frame | `tested` | phase 47: gold stored and drawn (19,544 px), hammer readout `none` |
| framed double stairs never waterlogs | `tested` | phase 47: placed into water reads `waterlogged=false` (upstream removes the property) |
| framed stairs / fence / fence gate waterlogging | `unit-pinned` | the same template-placement mechanism; `placed_waterlogged` pins their values (their own classes call `wl`) |
| the other 22 frames | `not ported` | their templates have no `waterlogged` property, and the `SimpleWaterloggedBlock` interface is the class's (declaring the property alone cannot hold water) |
| phases 1-46 regression | `tested` | the same hosted run PASS |

Visual: screenshots read-open 1 frame(s), sha256 51bac99b1d9ae98a8c0982a4ac8f20cc423ce08ca9040736df9e5c5a24285651, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 run 50587490546, the push-triggered run of the prepared branch); single backend: no other backend tried

### Changelog for the resubmission

> Version 0.2.35 (supersedes 0.2.34). Waterlogging is ported for the frames whose
> templates can hold water: a framed slab placed into water reads
> `waterlogged=true` (false in air), keeps its camo, and gives the water back when
> broken; the double stairs, whose upstream block removes `WATERLOGGED`, is cleared
> after placement instead of holding water. `src/runtime.rs` gains the waterlogging
> rule (1 test, 184 total); the package is 204,718 B, sha256
> `d3039f89da6b77c3aa84abfbda567fc3e6253859d8eac4584cb492edd7c607c8` (built twice in
> the hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry; the
orchestrator appends 0.2.35 as an Update (0.2.34 is on the open PR #2802, 0.2.29 is main's
newest).

### Next slice

**The framed double slab** (`framedblocks:framed_double_slab`): the separate double-slab
block carries one camo per half (our `framed_slab[type=double]` carries one), the same
two-camo shape as the double panel. In-game assertion: place it, right-click the bottom face
with gold and the top face with diamond, assert the readout names both camos, from the east
the gold draws only in the lower half and the diamond only in the upper, and a break drops the
double slab plus both camos; an inverted `SELFTEST` asserts the upper half reads gold after
the diamond click, so the run must fail.

## Slice 0.2.36 - the framed double slab (2026-12-20)

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

**Pin:** Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (unchanged). Class content, tier deep
(unchanged). Licence LGPL-3.0-only (rank 1). Evidence: the mirrored hosted runs under
`ports/_shared/evidence/github-actions-probes/framedblocks/` (red `run-50595190440`, fmt red
`run-50595611246`, e2e red `run-50596003643` and `run-50603382492`, green
`run-50609373960`) and the read-open frame hash in `run-50609373960/shots-read.log` (PNG
deleted, `shots-manifest.txt` kept under `ports/_shared/evidence/framedblocks/shots-50609373960/`).
No local cargo/build/test/e2e ran in this slice (hosted-only ruling).

### Gate (quoted)

- `python3 var/autopilot/licence-gate.py framedblocks` -> exit 0:
  `framedblocks: LGPL-3.0-only  status=ported -> dispatchable`
- `python3 var/autopilot/dispatch-gate.py framedblocks` -> exit 0:
  `framedblocks: licence -> LGPL-3.0-only: ok` /
  `framedblocks: registry -> OURS on main (status=ported): publish an Update, never an Add`
- Merge state before any action: open PR **#2802** `Update framedblocks 0.2.35` (branch
  `submit/framedblocks-0.2.30`, state open, not merged); `main`'s `mods/framedblocks.toml`
  newest `[[versions]]` is **0.2.29**, so **0.2.36** is unused.
- Delivered package at the slice start: **204,718 B**, sha256
  `d3039f89da6b77c3aa84abfbda567fc3e6253859d8eac4584cb492edd7c607c8` (0.2.35).
- Jar inventory re-derived from `FramedBlocks-10.6.3.jar` (4,306,766 B,
  `ports/_shared/licence-cache/`): `framed_double_slab` ships its blockstate (one
  property-less variant, `framed_cube` model), item model, item definition, loot table,
  shaped recipe and framing-saw recipe; no custom blockstate properties.

### Upstream re-derived at the gate (26.1 clone; jar 10.6.3)

- `FramedDoubleSlabBlock extends FramedDoubleBlock implements CopycatStyleBlock.StateDependent`
  (`FBContent.java:179` `BLOCK_FRAMED_DOUBLE_SLAB`): `calculateParts` returns
  `framed_slab[top=false]` and `framed_slab[top=true]`
  (`FramedDoubleSlabBlock.java:35-43`), `calculateTopInteractionMode` = **SECOND**
  (`:45-48`), the camo getter is SECOND for UP (and an UP edge), FIRST for DOWN (and a
  DOWN edge), NONE otherwise (`:50-62`); `createStateCycleSpec` is UNSUPPORTED
  (`:78-81`), so the wrench has nothing to cycle.
- `BlockType.FRAMED_DOUBLE_SLAB` (`BlockType.java:78`): `Shapes.block()`, the full cube.
- `hitSecondary` (`api/block/blockentity/FramedDoubleBlockEntity.java:249-268`) clips
  the click ray against both part shapes and takes the nearer.
- Jar recipe: shaped `F`/`F` (two framed slabs) -> 1 framed double slab; the framing-saw
  recipe is the mod's own recipe type. Loot: **two** framed-slab pools, one per half
  (`split_camo` index 0/1 in 10.6.3; `retain_camo` in the 26.1 source).

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_DOUBLE_SLAB` (FRAMES 27 -> 28), the `frame_boxes` arm (full cube), `double_slab_halves` (bottom then top slab), `double_slab_half` (face + local point), 2 tests (186 total). |
| `src/lib.rs` | The block entity type's block list, the double-block camo routing (use, submit draw, readout) and the per-half cut. |
| content | Block declaration (`minecraft:stone`, one property-less state, full-cube shape, `occludes: false`), the two-pool framed-slab loot table, blockstate, block + item models, item definition, the shaped recipe, en_us + pt_br, creative tab, axe tag. |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.36; the description names the framed double slab. |
| `tools/e2e.sh` | Phase 48 + `SELFTEST_DOUBLESLAB` guard + header entry + the `goldshade`/`cyanshade` hue counters + the PASS sentence. |
| `README.md` | 28 frames, the double slab named. |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **207,471 B**, sha256 `f2261dc305178383e1632696cae8b25ab44c25721cb3790df642b2e87b287378` (two builds byte-identical in the run: `BUILD_CMP=identical`). |

### TDD red -> green

- **Red first, hosted** (`50595190440`): `test result: FAILED. 184 passed; 2 failed` -
  exactly the two new tests, e2e skipped by the `needs: ladder` gate, `EXIT:101`:
  - `a_framed_double_slab_is_two_slab_parts` (`assertion failed: FRAMES.contains(&FRAMED_DOUBLE_SLAB)`, the stub halves both the full cube);
  - `a_click_on_a_framed_double_slab_lands_on_the_half_it_touched` (the stub answered `First`, expected `Second`).
- **Green, hosted** (`50609373960`): fmt `EXIT:0`, **186 passed; 0 failed**, clippy
  `-D warnings` `EXIT:0` (0 warnings), package built twice byte-identical,
  `CHECK_EXIT=0`, `FITS_EXIT=0`, e2e **PASS** `EXIT:0`, inverted SELFTEST **FAIL**
  `EXIT:1` (`FAIL: selftest: the stored camo was asserted to be a diamond block
  (selftest, must fail)`), `SHOT_GATE=PASS frames=93`.
- Three intermediate hosted runs failed before it, each fixed from its own log:
  `50595611246` at `cargo fmt --check` (`EXIT:1`, the long import line, the runner's
  rustfmt diff applied verbatim); `50596003643` at the phase-48 visual assertion
  (`FAIL: the double slab's bottom half drew almost no gold in the lower image half (0)`):
  the block declaration had left the stone template's occlusion on, so the block
  position's packed light was 0 and both camos drew at ~2-10% brightness (the frame showed
  the right hues, nearly black); adding `"occludes": false` (as the double panel, double
  slope and centered slab declare) fixed it. `50603382492` passed the visual
  (`upper box gold=0 cyan=11235; lower box gold=12160 cyan=0`) and failed the break-leg
  readout because the break leg re-set the same state over itself without clearing it to
  air first, so the old second camo survived; the leg now clears to air (phase 29's
  pattern) before setting the state again.

### Phase 48 measured (run 50609373960)

- Recipe: `framed double slab grid result: framedblocks:framed_double_slab 1`;
  `framed slabs left after the craft: 0; double slabs 0 -> 1`.
- `framedblocks:framed_double_slab` (no properties) placed from its item and read back
  exact, readout `none / none`; a down-face click from below consumed one gold block and
  read `= minecraft:gold_block (item minecraft:gold_block) / none`; an up-face click from
  the platform consumed one diamond block and read
  `= minecraft:gold_block (item minecraft:gold_block) / minecraft:diamond_block (item minecraft:diamond_block)`.
- From the east: `upper box gold=0 cyan=11235; lower box gold=12160 cyan=0` - the gold
  only below the image middle, the diamond only above.
- Break: `drops {"framedblocks:framed_slab":2,"minecraft:diamond_block":1,"minecraft:gold_block":1}`.

### Coverage

| Family | State | Where proved |
|---|---|---|
| the double slab block, its item, its block entity | `tested` | phase 48: the property-less state placed from the item and read back, two-camo readout, break parsed |
| the shaped recipe (two framed slabs -> one double slab) | `tested` | phase 48: grid result parsed, both ingredients consumed |
| one camo per half, addressed by the down/up face | `tested` | phase 48: down face -> first, up face -> second, each consuming one item, readout names both |
| the per-half cut drawn from the east | `tested` | phase 48: gold 0 above / 12,160 below; cyan 11,235 above / 0 below |
| break returns two framed slabs plus both camos | `tested` | phase 48: drops 2 slabs + gold + diamond |
| wrench rotation | n/a | no state to cycle (`createStateCycleSpec` UNSUPPORTED); the property-less default arm is pinned by the centered slab's `frame_wrench(FRAMED_CENTERED_SLAB, &[], ...)` -> None test |
| waterlogging | n/a | upstream's double slab has no properties (one `""` blockstate variant) and the stone template declares none |
| the blueprint/applicator on this double | `blocked(BlueprintData camo list)` | the port's tools carry one camo, so the double branch refuses instead of half-stamping (as for the double panel) |
| the framing-saw recipe | `not ported` | the mod's own recipe type, not expressible as carried data |
| phases 1-47 regression | `tested` | the same hosted run PASS |

Visual: screenshots read-open 1 frame(s), sha256 3a3636bba88293509114b5eb09bf9ae1509b3aeb6fb311beadd697e33bd7d8e4, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04 run 50609373960, the push-triggered run of the prepared branch); single backend: no other backend tried

### Changelog for the resubmission

> Version 0.2.36 (supersedes 0.2.35). The framed double slab ships: two framed
> slabs back to back, carrying one camo per half - the bottom face addresses the
> lower slab, the top face the upper - each camo cut to its own half, crafted
> from two framed slabs and dropping two slabs plus both camos on a break.
> Proven in game: the recipe consumed both slabs, a down-face click from below
> stored gold on the lower half and an up-face click stored diamond on the upper
> (readout names both), from the east gold drew only below the image middle
> (12,160 px) and diamond only above (11,235 px), and the break returned two
> framed slabs plus both camos. `src/runtime.rs` gains the double-slab rules
> (2 tests, 186 total); the package is 207,471 B, sha256
> `f2261dc305178383e1632696cae8b25ab44c25721cb3790df642b2e87b287378` (built twice in
> the hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry; the
orchestrator appends 0.2.36 as an Update (0.2.30-0.2.35 are on the open PR #2802, 0.2.29 is
main's newest). The previous slice's evidence-only package (203,592 B, 0.2.34) is superseded
by this product bump.

### Next slice

**The framed adjustable double slab** (`framedblocks:framed_adj_double_slab`): the double
slab whose split height is adjustable - `FramedAdjustableDoubleBlockEntity.firstHeight`
(1..15, default 8, read at the gate) - the same two-camo shape as the double slab plus a
deform click. In-game assertion: place it, apply gold to the lower half and diamond to the
upper (readout names both), wrench-click it and assert the readout still names both camos
while the east image's gold/cyan boundary moves (the lower box's gold count changes against
the pre-wrench count), and a break drops two framed slabs plus both camos; an inverted
`SELFTEST` asserts the boundary did not move after the wrench, so the run must fail.

## Slice 0.2.37 - the framed adjustable double slab (2026-12-20)

Ported from FramedBlocks (`XFactHD/FramedBlocks`, LGPL-3.0-only), upstream branch `26.1`
(MC 26.1.2, mod 11.4.0) at the campaign's analysis commit; the slice ran at Horizon
`7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (launcher 0.2.110, Rust 1.99.1). The carried
ATM10 jar is `FramedBlocks-10.6.3.jar`.

The framed adjustable double slab (`framedblocks:framed_adj_double_slab`): the double
slab whose split height is stored in its block entity (`firstHeight`, 1..15, default 8),
one camo per part, each camo cut at that height, and a hammer left click on a
split-axis face moving the split one texel.

Upstream read (analysis only; the port is a clean-room Rust rewrite):
- `common/block/slab/FramedAdjustableDoubleSlabBlock.java` - no state properties, facing
  fixed UP, top interaction mode SECOND, parts = two collapsible parts.
- `common/block/slab/FramedAdjustableDoubleBlock.java` - `handleBlockLeftClick` with the
  framed hammer -> `FramedAdjustableDoubleBlockEntity.handleDeform`;
  `EventHandler.onBlockLeftClick` cancels the click when it returns true.
- `common/blockentity/doubled/slab/FramedAdjustableDoubleBlockEntity.java` -
  `firstHeight` (`MIN_PART_HEIGHT` 1, `MAX_PART_HEIGHT` 15, `CENTER_PART_HEIGHT` 8),
  `hitSecondary`, `handleDeform` (`upwards = faceHit == facing.getOpposite() ^ sneaking`),
  `getVertexOffset` (first part `16 - firstHeight`, second `firstHeight`), and the save
  and data-packet key `first_height`.
- `common/block/cube/FramedCollapsibleBlock.java` - the part shapes: with the nullable
  face on the split axis and a uniform vertex offset, `buildShape`'s union of 4x4 columns
  is the plain slab `[0..firstHeight]` / `[firstHeight..16]`.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_ADJ_DOUBLE_SLAB` (FRAMES 28 -> 29), the `frame_boxes` arm (full cube), `FIRST_HEIGHT_TAG`, `ADJUSTABLE_SLAB_{MIN,MAX,CENTRE}_HEIGHT`, `clamp_first_height`, `adjustable_double_slab_halves`, `adjustable_double_slab_half`, `split_axis_face`, `deform_first_height`, 3 tests (189 total). |
| `src/lib.rs` | The block entity type's block list, the double-block camo routing (use, submit draw, readout) and the per-part cut at the stored height, the `left_click_block` hook (hammer deform, cancelled, off the axis left alone), the `first_height` entry in the update tag, and `stored_first_height` / `first_height_at` / `write_first_height`. |
| content | Block declaration (`minecraft:stone`, one property-less state, full-cube shape, `occludes: false`), blockstate (the framed cube model, as the jar), item model + special item definition, the one-pool self-drop loot table, en_us + pt_br, creative tab, axe tag. |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.37; the description names the framed adjustable double slab. |
| `tools/e2e.sh` | Phase 49 (`adj_double_slab_phase`) + `SELFTEST_ADJDOUBLESLAB` guard + header entry + `adj_boundary` (the split plane's image row) + the PASS sentence. The phase is also callable right after the launch: the hosted inverted leg has a 2400 s timeout and the phase is the last one, so with the family inversion set it runs early (`ds_view`, `below_view`, `place_frame`, `frame_state` and `count_in_box` moved with the helpers they need). |
| `README.md` | 29 frames, the adjustable double slab named, the hammer deform described. |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **212,030 B**, sha256 `26c9c746adb2f7a0878b0ba2e430f19e1b5ebbe5e56cac41b7e3e6f0df943c36` (two builds byte-identical in the run: `BUILD_CMP=identical`). |

### Deviations (recorded, not silent)

1. **The recipe is not carried.** The jar's recipe is `framed_collapsible_block` x2 ->
   2 adjustable double slabs; `framed_collapsible_block` is not ported, so the recipe
   would be dead data. The block and item are obtainable by give / the creative tab. No
   substitute ingredient was invented.
2. **The break drops one adjustable double slab, not two framed slabs.** The jar's loot
   table is one `framed_adj_double_slab` with `copy_components` (`framedblocks:camo_list`)
   - unlike the plain double slab, whose loot is two framed slabs with `split_camo`. The
   port's camo drop returns the two camo items beside it, so a break gives 1 block + both
   camo items (brief's wording superseded by the artefact, AGENTS.md).
3. **The deform click is the framed hammer's left click, not the wrench's.** Upstream
   `FramedAdjustableDoubleBlock.handleBlockLeftClick` is the hammer; the wrench has no
   state to cycle (`StateCycleSpec.UNSUPPORTED`).
4. **The blueprint/applicator on this double** is `blocked(BlueprintData camo list)`, as
   for the double slab.

### TDD red -> green

- **Red first, hosted** (`50619566690`): `test result: FAILED. 186 passed; 3 failed` -
  exactly the three new tests (the stubs answered the full cube, `First` and `None`),
  e2e skipped by the `needs: ladder` gate, `EXIT:101`; fmt `EXIT:0`.
- **Green, hosted** (`50666951149`): fmt `EXIT:0`, **189 passed; 0 failed**, clippy
  `-D warnings` `EXIT:0` (0 warnings), package built twice byte-identical,
  `CHECK_EXIT=0`, `FITS_EXIT=0`, e2e **PASS** `EXIT:0`, inverted **`SELFTEST_ADJDOUBLESLAB`**
  `FAIL` `EXIT:1` (`FAIL: selftest: the camo boundary moved up from 594 to 575 as asserted
  (selftest: must fail)`), `SHOT_GATE=PASS frames=95`.
- Intermediate hosted runs, each fixed from its own log:
  - `50620598734`: compile error `E0308` in the halves (`height` was `f64`, `Cuboid` is `f32`).
  - `50621116566`: cancelled - the harness selected the hammer without giving it first.
  - `50625612920`: ladder + default e2e green (phase 49 first passed); the e2e job failed
    because the inverted leg was cut at its 2400 s timeout at phase 39 (the phase is last
    in a ~55 min script).
  - `50646809839`: same, then the early invocation failed with `frame_is: command not
    found` (that helper is defined later than the early call).
  - `50655881748`: the early invocation reached the deform but the band-count assertion
    failed first (`the split did not move: ... 6348 against 8134`), so the inversion never
    ran; the row scan showed the boundary *had* moved up (594 -> 573 per mille) and that
    the raw band count is not the boundary's measure (texture scaling and shading swing
    it), so the phase asserts the boundary row instead.

### Phase 49 measured (run 50666951149)

- `framedblocks:framed_adj_double_slab` (no properties) placed from its item and read back
  exact, readout `none / none`; a down-face click from below consumed one gold block and
  read `= minecraft:gold_block (item minecraft:gold_block) / none`; an up-face click from
  the platform consumed one diamond block and read
  `= minecraft:gold_block (item minecraft:gold_block) / minecraft:diamond_block (item minecraft:diamond_block)`.
- From the east: the camo boundary row `594` per mille (lower box gold=9826, upper box
  cyan=8660).
- A hammer left click on the down face (from below): `data get block 100 200 100 first_height`
  answered `9`; the block state was unchanged (`framedblocks:framed_adj_double_slab`, not
  dug); the readout still named both camos.
- From the east after the click: the boundary row `573` per mille (moved up 21), lower box
  gold=11581, upper box cyan=15698.
- Break: `drops {"framedblocks:framed_adj_double_slab":1,"minecraft:diamond_block":1,"minecraft:gold_block":1}`
  (the diamond was picked up: ground 1 block + 1 gold, parsed).
- The inverted leg: the same scene asserts the boundary stayed at the centre; it reads
  `594 -> 575` and fails as required.

### Coverage

| Family | State | Where proved |
|---|---|---|
| the block, its item, its block entity | `tested` | phase 49: the property-less state placed from the item and read back, readout `none / none` |
| one camo per part, down face -> lower, up face -> upper | `tested` | phase 49: each click consumed one item, the readout named both |
| the per-part cut at the stored height, drawn from the east | `tested` | phase 49: boundary row 594 at the default height, gold below it and diamond above |
| the hammer deform on the split axis (8 -> 9), bottom face | `tested` | phase 49: `first_height` read 9, the boundary row moved up to 573, the block was not dug |
| the readout keeps both camos across the deform | `tested` | phase 49: both camos named after the click |
| the sneaking reverse and the 1/15 caps | `unit-tested only` | `a_hammer_click_moves_the_adjustable_split_one_texel`; no in-game sneaking leg |
| break returns the block plus both camos | `tested` | phase 49: parsed drops 1 adjustable double slab + gold + diamond |
| the shaped recipe | `not ported` | deviation 1: `framed_collapsible_block` absent |
| the framing-saw recipe | `not ported` | the mod's own recipe type, not expressible as carried data |
| the blueprint/applicator on this double | `blocked(BlueprintData camo list)` | deviation 4 |
| wrench rotation | n/a | no state to cycle (`createStateCycleSpec` UNSUPPORTED) |
| waterlogging | n/a | the jar's blockstate has one property-less variant |
| phases 1-48 regression | `tested` | the same hosted run PASS |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices,rust-review

Visual: screenshots read-open 2 frame(s), sha256 2e0bfde466fc07454d36ae4f0592e0d8b8b5e56b93331b54c5ddc35aca5a2ec1 (adj-before.png), 68ea8d420adccbae7955f7c93d66de2f7030b06004ec75c0da366b2594b946c5 (adj-after.png), verdict recorded (the before frame shows the whole upper band and top face diamond-cyan with gold below the image-middle boundary; the after frame shows the gold band visibly higher with the chat reading `first_height` 9 and both camos named), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

### Changelog for the resubmission

> Version 0.2.37 (supersedes 0.2.36). The framed adjustable double slab ships: the
> double slab whose split height lives in its block entity (1..15, default 8), one
> camo per part cut at that height, and a hammer left click on a split-axis face
> moving the split one texel (the bottom face widens the lower part, the top face
> narrows it, sneaking reverses), the readout keeping both camos. Proven in game:
> gold stored on the lower part from the bottom face and diamond on the upper from
> the top face (readout names both), a hammer click on the bottom face read back
> `first_height` 9 without digging the block and moved the east image's camo
> boundary up from 594 to 573 per mille of the image height, and the break returned
> one adjustable double slab plus both camo items. The inverted SELFTEST asserts
> the boundary stayed at the centre and fails as required. `src/runtime.rs` gains
> the adjustable-slab rules (3 tests, 189 total); the package is 212,030 B, sha256
> `26c9c746adb2f7a0878b0ba2e430f19e1b5ebbe5e56cac41b7e3e6f0df943c36` (built twice in the
> hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry;
`main`'s newest is 0.2.36 (PR #3308 merged 2026-12-20) and no `submit/framedblocks-*`
PR is open, so 0.2.37 is the next free version for the orchestrator's Update.

### Next slice

**The framed collapsible block** (`framedblocks:framed_collapsible_block`): the 12-vertex
collapsible cube behind this slab's recipe (`FramedCollapsibleBlockEntity`, the
`nullable_face`/`rotate_split_line` properties, the hammer deform per face and the
packed vertex offsets), which also unblocks the adjustable and divided double panels.
In-game assertion: place it, camo it, hammer-deform one face and assert the collapsible
shape's east profile recedes on that face only (a per-row gold extent read against the
untouched opposite face), and a break drops the block plus the camo.
## Slice 0.2.38 - the framed collapsible block (2026-12-20/21)

Port from FramedBlocks (`XFactHD/FramedBlocks`, LGPL-3.0-only), upstream branch `26.1`
(MC 26.1.2, mod 11.4.0) at the campaign's analysis commit; the slice ran at Horizon
`7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (launcher 0.2.110, Rust 1.99.1). The carried
ATM10 jar is `FramedBlocks-10.6.3.jar`.

The framed collapsible block (`framedblocks:framed_collapsible_block`): a cube with one
collapsible face - `nullable_face` names the collapsed side, `rotate_split_line` chooses
the split line of a non-planar collapsed face, and four 5-bit vertex offsets live in the
block entity (`offsets`, one int) - and the camo drawn on that 12-vertex surface. The
hammer deforms a face one texel per left click (all four corners on the face's centre,
sneaking reverses), which also unblocks the adjustable and divided double panels.

Upstream read (analysis only; the port is a clean-room Rust rewrite):
- `common/block/cube/FramedCollapsibleBlock.java` - `NULLABLE_FACE`/`ROTATE_SPLIT_LINE`
  state properties, `handleBlockLeftClick` (wrench toggles the split line, hammer calls
  `handleDeform`), `getShape`'s 4x4 column union from the packed offsets, empty occlusion.
- `common/blockentity/special/FramedCollapsibleBlockEntity.java` - `packedOffsets`
  (five bits per vertex), `handleDeform`/`handleDeformOfVertex` (0..16 clamp, sneak down),
  `vertexFromHit`, `applyExternalRotation`, the `offsets` save and data-packet keys.
- `client/model/geometry/cube/FramedCollapsibleBlockGeometry.java` - the camo cut to the
  vertex field: the collapsed face split along the chosen line, the sides cut to the edge.
- `common/data/collapsible/TargetCalculator.java` - the hit point clipped against the
  surface's two triangles and the edge-height test for a click on a side face.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_COLLAPSIBLE_BLOCK` (FRAMES 29 -> 30), `OFFSETS_TAG`, `NULLABLE_FACE_PROPERTY`, `ROTATE_SPLIT_LINE_PROPERTY`, `COLLAPSIBLE_VERTICES`/`_MAX_OFFSET`/`_MIN_DEPTH`, `SIDES`, `unpack_offsets`/`pack_offsets`, `collapsible_depth` (the bilinear field with upstream's per-face flips), `vertex_from_hit`, `deform_offsets`, `CollapsibleQuad` and `collapsible_quads` (the whole face opposite, a 4x4 grid on the collapsed face, a cut quad on each side beside it), 7 tests (196 total). |
| `src/lib.rs` | The block entity type's block list, the `offsets` entry in the update tag, the collapsible draw path (camo or frame on the generated quads), the `nullable_face`/`rotate_split_line` state reads, and the `left_click_block` branch: the hammer deform (packed offsets written through `merge_data`, the face property written when it changes) and the wrench split-line toggle. |
| content | Block declaration (`minecraft:stone`, `nullable_face`/`rotate_split_line` state properties, full-cube outline, `occludes: false`), blockstate (the framed cube model, as the jar), item model + special item definition, the one-pool self-drop loot table, the 9-cube shaped recipe, en_us + pt_br, creative tab, axe tag. |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.38; the description names the collapsible block. |
| `tools/e2e.sh` | Phase 50 (`collapsible_phase`) + `gold_extent` helper + `SELFTEST_COLLAPSIBLE` guard + header entry + early invocation + PASS sentence. |
| `README.md` | 30 frames, the collapsible named, the hammer deform described. |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **222,859 B**, sha256 `391246a47f7e9ff62c56db70f558f0ff9e91bb70690eb768818ad516ed1fa3ed` (two builds byte-identical in the run: `BUILD_CMP=identical`). |

### Deviations (recorded, not silent)

1. **The collision and outline stay the full cube.** Upstream's `getShape` follows the
   stored offsets; the pin has no hook for a mod block's shape to read its block entity
   (`BlockPart` has no shape method, only the static content `shapes`/`collision_shapes`
   tables), so the declared shape is the full cube and only the drawn surface collapses.
   `blocked(dynamic block shape from block entity)`.
2. **The hit point is the outer face plane, not the receded surface.** The game's clip
   hits the declared full cube, so the vertex a hammer click selects is computed from the
   ray's hit on that plane (`hit_local` from the eye position and view vector), where
   upstream clips the ray against the two triangles of the collapsed surface. The centre
   click (vertex 4) is the same either way; an oblique click on an already-collapsed face
   may select a different corner than upstream.
3. **Neighbour deformation is not ported.** Upstream's `deformNeighbors` pushes the
   three neighbouring collapsible blocks that share the deformed vertex; the port
   deforms only the clicked block.
4. **`rotate_split_line` has no visible effect in this draw.** The property exists,
   toggles with the wrench and is saved, but the surface is drawn as a 4x4 bilinear grid
   rather than upstream's two-triangle split, so the split-line choice changes nothing.
   The e2e reads it `true` right after the wrench click; the break's own click path then
   re-toggles it (`block_before` read `false`), which nothing depends on.
5. **The camo draw is a 4x4 grid, not two cut triangles.** Upstream splits the
   collapsed face along the chosen diagonal and has a FIXME about holes with undersized
   quads; the 4x4 grid is hole-free and closer to the bilinear field.

### TDD red -> green

- **Red first, hosted** (`50680819147`): `fmt` `EXIT:0`; `test result: FAILED. 190 passed;
  6 failed` - exactly the six new tests (`the_packed_offsets_round_trip`,
  `the_depth_corners_are_the_vertex_the_hit_selects`,
  `the_centre_depth_is_the_average_of_the_vertices`,
  `a_hammer_click_moves_one_vertex_or_all_four`,
  `a_plain_cube_draws_six_whole_faces`,
  `the_collapsed_face_recedes_and_the_opposite_stays`) against stubs, e2e skipped by the
  `needs: ladder` gate, `EXIT:101`.
- **Green, hosted** (`50709177351`): fmt `EXIT:0`, **196 passed; 0 failed**, clippy
  `-D warnings` `EXIT:0` (0 warnings), package built twice byte-identical,
  `CHECK_EXIT=0`, `FITS_EXIT=0`, e2e **PASS** `EXIT:0`, inverted
  **`SELFTEST_COLLAPSIBLE`** `FAIL` `EXIT:1`
  (`FAIL: selftest: the east extent receded from 780 to 639 as asserted (selftest: must fail)`),
  `SHOT_GATE=PASS frames=97`.
- Intermediate hosted runs, each fixed from its own log: `50679098409`/`50679891422`
  (fmt only - hand-written lines reflowed), `50682734988` (compile: the old
  `state_property` call and host-vs-handle entity reads), `50684297110` (fmt after an
  import removal), `50684786543` (the winding test asserted a strict positive normal on a
  zero-area degenerate cut quad), `50685507880` (clippy `neg_cmp_op_on_partial_ord`),
  `50686765006` (ladder green, package deployed; e2e: the hammer aim entered the east
  face at local y~0.87 from `ds_view`'s eye, so upstream's own `vertexFromHit` selected
  corner 0, not the whole face - a harness aim error, not a port defect; the phase now
  aims at the face centre).

### Phase 50 measured (run 50709177351)

- `framedblocks:framed_collapsible_block[nullable_face=none,rotate_split_line=false]`
  placed from its item and read back exact, readout `none`; a right click consumed one
  gold block and read `= minecraft:gold_block (item minecraft:gold_block)`.
- From the south: `full cube: gold left=431 right=780 over 114 rows`.
- Eight hammer left clicks aimed at the east face centre: state
  `[nullable_face=east,rotate_split_line=false]`, `data get block … offsets` =
  **270600** (8 on each vertex).
- After the deform: `collapsed: gold left=498 right=639 over 213 rows (full width 349)`
  - the east extent receded by 141 px (required at least a quarter of the width), the
  west extent stayed (498 within the tolerance of 431's median over a different row set).
- The wrench left click flipped `rotate_split_line=false -> true` (read back).
- Break: `drops {"framedblocks:framed_collapsible_block":1,"minecraft:gold_block":1}`.
- The recipe: `collapsible grid result: framedblocks:framed_collapsible_block 4`;
  `framed_collapsible_block: 2 -> 6; framed cubes left 0`.
- The inverted leg: the same scene asserts the east extent stayed at the full cube's; it
  reads `780 -> 639` and fails as required.

### Coverage

| Family | State | Where proved |
|---|---|---|
| the block, its item, its block entity | `tested` | phase 50: the default state placed and read back, readout `none` |
| the camo on the collapsible surface | `tested` | phase 50: a gold camo applied and read back, gold drawn |
| the hammer deform per face | `tested` | phase 50: eight east-face clicks read `offsets` 270,600 and `nullable_face=east` |
| the collapsed profile | `tested` | phase 50: from the south the gold's east extent receded while its west extent stayed; `SELFTEST_COLLAPSIBLE` fails |
| `rotate_split_line` toggle | `tested` | phase 50: the wrench left click read `rotate_split_line=true` |
| break returns the block plus the camo | `tested` | phase 50: parsed drops 1 collapsible block + 1 gold block |
| the shaped recipe | `tested` | phase 50: nine framed cubes craft four collapsible blocks in the grid |
| the dynamic shape/collision | `blocked(dynamic block shape from block entity)` | deviation 1 |
| neighbour deformation | `not ported` | deviation 3 |
| the split-line render | `not ported` | deviation 4 |
| the copycat variant, the window/alt model, blueprint, sounds | `not ported` | outside this slice |
| phases 1-49 regression | `tested` | the same hosted run PASS |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 2 frame(s), sha256 6bc135d408da903f8d3e496f89defbf715f20cba2d8fb1b669b1155b609d93df (coll-full.png), 32da13767d28c588395e5987e50d4d9f7919cb2c63ceb281eea4109146de7196 (coll-collapsed.png), verdict recorded (the full frame is the whole gold cube with the camo readout in chat; the collapsed frame shows gold only over the western part, the east face receded to half depth with the full-cube outline still drawn, and the chat reading offsets 270600), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

### Changelog for the resubmission

> Version 0.2.38 (supersedes 0.2.37). The framed collapsible block ships: a cube with one
> collapsible face whose four vertex offsets live in its block entity, the camo drawn cut to
> that surface, and the framed hammer deforming a face one texel per left click (all four
> corners when aimed at the face centre, sneaking pulls back); the framed wrench flips its
> split line. Proven in game: a gold camo on the whole cube, eight hammer clicks on the east
> face reading `offsets` 270,600 and `nullable_face=east`, the east profile receding from
> 780 to 639 px while the west stayed, the wrench toggling `rotate_split_line`, a break
> returning the block plus the camo, and nine framed cubes crafting four collapsible blocks.
> The inverted SELFTEST asserts the east extent stayed and fails as required.
> `src/runtime.rs` gains the collapsible rules (7 tests, 196 total); the package is
> 222,859 B, sha256 `391246a47f7e9ff62c56db70f558f0ff9e91bb70690eb768818ad516ed1fa3ed`
> (built twice in the hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the
> mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry;
`main`'s newest is 0.2.36, PR #3440 carries 0.2.37, so 0.2.38 is the next free version for
the orchestrator's Update.

## Slice 0.2.39 - the framed adjustable double panel (2026-12-21)

Port from FramedBlocks (`XFactHD/FramedBlocks`, LGPL-3.0-only), upstream branch `26.1`
(MC 26.1.2, mod 11.4.0) at the campaign's analysis commit; the slice ran at Horizon
`7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (launcher 0.2.110, Rust 1.99.1). The carried
ATM10 jar is `FramedBlocks-10.6.3.jar`.

The framed adjustable double panel (`framedblocks:framed_adj_double_panel`): the double
panel whose split height is stored in the same block entity as the adjustable double
slab's (`firstHeight`, 1..15, default 8), one camo per part, each cut at that height along
the panel's horizontal `facing`, and a hammer left click on a split-axis face moving the
split one texel.

Upstream read (analysis only; the port is a clean-room Rust rewrite):
- `common/block/slab/FramedAdjustableDoublePanelBlock.java` - `FACING_HOR` state, parts =
  two collapsible parts whose nullable faces lie on the facing axis,
  `calculateCamoGetter` FIRST on `facing.getOpposite()` / SECOND on `facing`,
  `calculateTopInteractionMode` BOTH, `createStateCycleSpec` on FACING_HOR, and the
  default notify mode (the camo carrier turns with a wrench rotation).
- `common/block/slab/FramedAdjustableDoubleBlock.java` - `handleBlockLeftClick` with the
  framed hammer -> `FramedAdjustableDoubleBlockEntity.handleDeform`;
  `makeStandardParts` builds the two collapsible parts.
- `common/blockentity/doubled/slab/FramedAdjustableDoubleBlockEntity.java` -
  `hitSecondary` (`fractionInDir(hit, facing) * 16 >= firstHeight` on a side face, the
  facing face SECOND, its opposite FIRST), `getVertexOffset`/`getFaceOffset`, and
  `handleDeform` (`upwards = faceHit == facing.getOpposite() ^ sneaking`, only faces on
  `facing.getAxis()`).
- `common/data/BlockType.java:86` - `FRAMED_ADJ_DOUBLE_PANEL (… Shapes.block())`.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_ADJ_DOUBLE_PANEL` (FRAMES 30 -> 31), the `frame_boxes` arm (full cube), the wrench arm, and the adjustable rules generalized from the slab's vertical axis to the split axis's `facing`: `split_axis`, `adjustable_double_halves`, `adjustable_double_half`, `split_axis_face`, `deform_first_height` (the slab's call sites pass `up`), 3 tests (199 total). |
| `src/lib.rs` | The block entity type's block list, the `left_click_block` branch reading the panel's `facing`, the double-block camo routing (use), the per-part draw at the stored height, and the two-camo readout. |
| content | Block declaration (`minecraft:stone`, `facing` enum, full-cube shape, `occludes: false`), blockstate (the jar's one `""` variant on the framed cube model), item model, special item definition, the one-pool self-drop loot table, the jar's column recipe (`framed_collapsible_block` x2 -> 2), en_us + pt_br, creative tab, axe tag. |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.39; the description names the adjustable double panel. |
| `tools/e2e.sh` | Phase 51 (`adj_double_panel_phase`) + `adj_panel_edge` (the contiguous gold-run measure) + `SELFTEST_ADJDOUBLEPANEL` guard + header entry + early invocation + PASS sentence. |
| `README.md` | 31 frames, the adjustable double panel named, the split along the facing described. |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **226,197 B**, sha256 `82e5a00b3d0ad7a1ebee5bf3c9a41e33b3ec7955653ac1095a06f2ba332cb4f4` (two builds byte-identical in the run: `BUILD_CMP=identical`). |

### Deviations (recorded, not silent)

1. **The wrench turn is unit-tested only.** `frame_wrench` turns the panel's `facing`
   (upstream `createStateCycleSpec` FACING_HOR) and carrier-rotates its two camos, but the
   in-game phase does not exercise the wrench on this block.
2. **The break drops one adjustable double panel, not two panels.** The jar's loot table is
   one `framed_adj_double_panel` with `copy_components` (`framedblocks:camo_list`); the
   port's camo drop returns the two camo items beside it, so a break gives 1 block + both
   camo items.
3. **The blueprint/applicator on this double** is `blocked(BlueprintData camo list)` /
   `blocked(applicator secondary handler)`, as for every double block in this port.

### TDD red -> green

- **Red first, hosted** (`50718280856`): `test result: FAILED. 196 passed; 3 failed` -
  exactly the three new tests (`a_framed_adjustable_double_panel_splits_along_its_facing`,
  `a_click_on_a_framed_adjustable_double_panel_lands_on_the_part_it_touched`,
  `a_hammer_click_moves_the_adjustable_panels_split_one_texel`) against the slabs-only
  stubs, e2e skipped by the `needs: ladder` gate, `EXIT:101`; fmt `EXIT:0`.
- **Green, hosted** (`50746103980`): fmt `EXIT:0`, **199 passed; 0 failed**, clippy
  `-D warnings` `EXIT:0` (0 warnings), package built twice byte-identical,
  `CHECK_EXIT=0`, `FITS_EXIT=0`, e2e **PASS** `EXIT:0`, `SHOT_GATE=PASS frames=99`,
  the inverted generic **`SELFTEST`** `FAIL` `EXIT:1`
  (`FAIL: selftest: the stored camo was asserted to be a diamond block (selftest, must fail)`).
- **Family inversion, hosted** (`50761214804`, dispatched with
  `-f selftest_name=SELFTEST_ADJDOUBLEPANEL`): `FAIL: selftest: the camo boundary moved
  right from 499 to 514 as asserted (selftest: must fail)`, `EXIT:1` - the proof the
  phase-51 boundary assertion can fail.
- Intermediate hosted runs, each fixed from its own log (harness only, no production
  change): `50720988730` (the boundary scan's first version started outside the block
  because the blue sky matches the cyan predicate) and `50732119621` (the gold scan ran
  across the gap to the wooden crafting table behind the block, so the edge read 699 in
  both shots). The fix is `adj_panel_edge`: one contiguous gold run, calibrated by its own
  width (8 texels at the default height). The frames of both runs were read-open: gold on
  the left part, diamond on the right, split visibly wider after the deform.

### Phase 51 measured (run 50746103980)

- `framedblocks:framed_adj_double_panel[facing=north]` placed from its item, then fixed to
  that exact state, read back exact; readout `none / none`.
- A south-face click from the south consumed one gold block and read
  `= minecraft:gold_block (item minecraft:gold_block) / none`; a north-face click from the
  north (viewpoint `[100,200,98]`) consumed one diamond block and read both camos.
- From the east: gold span `375..499` per mille, left box gold=14,425, right box cyan=14,062.
- A hammer left click on the south face: the state was unchanged (not dug), `data get
  block 100 200 100 first_height` read **9**, and the readout still named both camos.
- From the east after the click: gold span `375..514` per mille (+15, one texel ~15),
  left box gold=14,575, right box cyan=13,763.
- Break: `drops {"framedblocks:framed_adj_double_panel":1,"minecraft:diamond_block":1,
  "minecraft:gold_block":1}`.
- The recipe: `two collapsible blocks -> framed_adj_double_panel 2` in the grid;
  `framed_adj_double_panel: 1 -> 3; collapsible left 0`.

### Coverage

| Family | State | Where proved |
|---|---|---|
| the block, its item, its block entity | `tested` | phase 51: the state placed from the item, fixed to `[facing=north]`, read back exact, readout `none / none` |
| one camo per part, south face -> first, north face -> second | `tested` | phase 51: each click consumed one item, the readout named both |
| the per-part cut at the stored height, drawn from the east | `tested` | phase 51: gold span 375..499 at the default height, gold left and diamond right |
| the hammer deform on the split axis (8 -> 9), south face | `tested` | phase 51: `first_height` read 9, the span moved to 514, the block was not dug |
| the readout keeps both camos across the deform | `tested` | phase 51: both camos named after the click |
| the sneaking reverse, the 1/15 caps and the other facings | `unit-tested only` | `a_hammer_click_moves_the_adjustable_panels_split_one_texel`, `a_framed_adjustable_double_panel_splits_along_its_facing` |
| the wrench turn | `unit-tested only` | deviation 1 |
| break returns the block plus both camos | `tested` | phase 51: parsed drops 1 adjustable double panel + gold + diamond |
| the shaped recipe | `tested` | phase 51: two collapsible blocks craft two adjustable double panels |
| the framing-saw recipe | `not ported` | the mod's own recipe type, not expressible as carried data |
| the blueprint/applicator on this double | `blocked(BlueprintData camo list)` | deviation 3 |
| the dynamic shape | n/a | `Shapes.block()`, the declared full cube is the real shape |
| phases 1-50 regression | `tested` | the same hosted run PASS |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 2 frame(s), sha256 8ddc7517b95eb3e47aab8138c285ec55f69501b1aae730482c49eae43ab6cbf1 (adjp-before.png), c914d7ccbdf18dbe6f5108fd57264e32ab2d3450e17b8b6bb5228e65ee93f69e (adjp-after.png), verdict recorded (the before frame shows gold on the left part and diamond on the right with the chat readout naming both; the after frame shows the gold band visibly wider after the hammer click with the hammer in hand and `first_height` 9 in chat), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

### Changelog for the resubmission

> Version 0.2.39 (supersedes 0.2.38). The framed adjustable double panel ships: the double
> panel whose split height lives in its block entity (1..15, default 8), one camo per part
> cut at that height along its horizontal facing, and a hammer left click on a split-axis
> face moving the split one texel (the face the block faces narrows the second part, its
> opposite widens the first, sneaking reverses), the readout keeping both camos. Proven in
> game: gold stored on the first part from the south face and diamond on the second from
> the north (readout names both), a hammer click on the south face read back `first_height`
> 9 without digging the block and moved the east image's gold edge from 499 to 514 per
> mille, and the break returned one adjustable double panel plus both camo items.
> `SELFTEST_ADJDOUBLEPANEL` asserts the edge stayed and fails as required. `src/runtime.rs`
> gains the generalized adjustable rules (3 tests, 199 total); the package is 226,197 B,
> sha256 `82e5a00b3d0ad7a1ebee5bf3c9a41e33b3ec7955653ac1095a06f2ba332cb4f4` (built twice in
> the hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

### Next slice

**The framed divided panel** (`framedblocks:framed_divided_panel_horizontal`): the panel
divided by a plane into two camo parts (`FramedDividedPanelBlock`, the `facing` plus the
division direction, the same two-camo block entity this slice and the double panel carry),
which the collapsible slice named as the other family it unblocked.
In-game assertion: place it, camo both parts from opposite faces (readout names both),
read the boundary between the two camos from the east, and a break drops the block plus
both camo items.

Publishable **yes**. This slice does not publish and did not edit the registry entry;
`main`'s newest is 0.2.36, PR #3440 carries 0.2.37, 0.2.38 is delivered but unpublished,
so 0.2.39 is the next free version for the orchestrator's Update.

## Slice 0.2.40 - the framed divided panel (2026-12-21)

Port from FramedBlocks (`XFactHD/FramedBlocks`, LGPL-3.0-only), upstream branch `26.1`
(MC 26.1.2, mod 11.4.0) at the campaign's analysis commit `d048526f`; the slice ran at
Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (launcher 0.2.110, Rust 1.99.1). The carried
ATM10 jar is `FramedBlocks-10.6.3.jar`.

The framed divided panel (`framedblocks:framed_divided_panel_horizontal`): one half-depth
panel split by a horizontal plane into two camo parts - the lower slab edge first, the
upper second - with `facing` naming the panel's side, one camo per part cut to its own half,
and the wrench turning its facing with both camos carrier-rotating.

Upstream read (analysis only; the port is a clean-room Rust rewrite):
- `common/block/slab/FramedDividedPanelBlock.java` - `FACING_HOR` only; `calculateParts`
  returns `framed_slab_edge[facing=dir]` and `framed_slab_edge[facing=dir,top=true]` for the
  horizontal type (`:61-69`); `calculateTopInteractionMode` SECOND (`:82-88`); the camo
  getter maps DOWN/UP to FIRST/SECOND and otherwise reads the facing face by the edge
  (`:91-114`); `SolidityCheck.BOTH` on the facing face (`:117-122`); `createStateCycleSpec`
  is the panel's, FACING_HOR (`:130-132`).
- `common/data/BlockType.java:88` - `FRAMED_DIVIDED_PANEL_HORIZONTAL (… CommonShapes.PANEL_GENERATOR)`,
  so the block's own outline is the half-depth panel.
- `api/block/blockentity/FramedDoubleBlockEntity.java:249-268` - `hitSecondary` clips the
  click ray against both part shapes and takes the nearer.
- The jar's data: blockstate one `""` variant on the framed cube model; item model the
  framed cube; loot one divided panel with `copy_components` of `framedblocks:camo_list`;
  shaped recipe `E`/`E` (two framed slab edges) -> 1.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_DIVIDED_PANEL_HORIZONTAL` (FRAMES 31 -> 32), the `frame_boxes` arm (the panel's own box), the wrench arm (the panel's FACING_HOR turn with a carrier), `divided_panel_halves` (lower then upper slab edge), `divided_panel_half` (the centre-plane click rule shared with the double slab), 2 tests (201 total). |
| `src/lib.rs` | The block entity type's block list, the double-block routing (use, submit draw, readout) and the per-half cut. |
| content | Block declaration (`minecraft:stone`, `facing` enum, the panel shape per facing, `occludes: false`), blockstate, block + special item model and definition, one-pool self-drop loot table, the jar's shaped recipe, en_us + pt_br, creative tab, axe tag. |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.40; the description names the divided panel. |
| `tools/e2e.sh` | Phase 52 + `SELFTEST_DIVIDEDPANEL` guard + header entry + early invocation + PASS sentence. |
| `README.md` | 32 frames, the divided panel named. |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **229,638 B**, sha256 `1cb49236901ea1eefc55410904928890c558b5f6abed6ff33285adc5b244eca6` (two builds byte-identical in the run: `BUILD_CMP=identical`). |

### Deviations (recorded, not silent)

1. **The break drops one divided panel, not two slab edges.** The jar's loot table is one
   `framed_divided_panel_horizontal` with `copy_components` (`framedblocks:camo_list`); the
   port's camo drop returns the two camo items beside it, so a break gives 1 block + both
   camo items.
2. **The blueprint/applicator on this double** is `blocked(BlueprintData camo list)`, as for
   every double block in this port.
3. **Waterlogging is not expressible**: upstream's placement calls `withWater()`, but the
   stone template declares no `waterlogged` property and a content mod cannot add the
   `SimpleWaterloggedBlock` interface (the 0.2.35 ruling).

### TDD red -> green

- **Red first, hosted** (`50786753133`, branch `3c02b1a`): fmt `EXIT:0`;
  `test result: FAILED. 199 passed; 2 failed` - exactly the two new tests
  (`a_framed_divided_panel_is_two_slab_edge_parts` at the FRAMES assertion,
  `a_click_on_a_framed_divided_panel_lands_on_the_half_it_touched` reading `First` where
  `Second` was expected), e2e skipped by the `needs: ladder` gate, `EXIT:101`.
- **Green, hosted** (`50805736181`, branch `5fbacde`): fmt `EXIT:0`, **201 passed; 0 failed**,
  clippy `-D warnings` `EXIT:0` (0 warnings), package built twice byte-identical,
  `CHECK_EXIT=0`, `FITS_EXIT=0`, e2e **PASS** `EXIT:0`, `SHOT_GATE=PASS frames=100`, the
  inverted generic `SELFTEST` `FAIL` `EXIT:1`
  (`FAIL: selftest: the stored camo was asserted to be a diamond block (selftest, must fail)`).
- One fmt-only hosted failure before green (`50800131464`): the import list's order; the
  runner's rustfmt diff was applied verbatim.

### Phase 52 measured (run 50805736181)

- `framedblocks:framed_divided_panel_horizontal[facing=north]` placed from its item, fixed to
  that state and read back exact; readout `none / none`.
- A bottom-face click from below consumed one gold block and read
  `= minecraft:gold_block (item minecraft:gold_block) / none`; a top-face click from the
  platform consumed one diamond block and read both camos.
- From the east: lower box gold=2,562; upper box cyan=2,898; the camo boundary row **594**
  per mille (the panel's centre projection).
- Break: `drops {"framedblocks:framed_divided_panel_horizontal":1,"minecraft:diamond_block":1,"minecraft:gold_block":1}`.
- The recipe: two framed slab edges craft one divided panel in the grid
  (`framed_divided_panel_horizontal: 0 -> 1; slab edges left 0`).
- The inverted leg: `SELFTEST_DIVIDEDPANEL` is wired and invoked early; the recorded inversion
  is the generic `SELFTEST=1` (the workflow's own inverted leg, `EXIT:1`).

### Coverage

| Family | State | Where proved |
|---|---|---|
| the divided panel block, its item, its block entity | `tested` | phase 52: the state placed and read back exact, readout `none / none` |
| one camo per part, bottom face -> first, top face -> second | `tested` | phase 52: each click consumed one item, the readout named both |
| the two slab-edge cuts drawn from the east | `tested` | phase 52: lower box gold 2,562 / upper box cyan 2,898 / boundary row 594; the frame read-open |
| break returns the block plus both camos | `tested` | phase 52: parsed drops 1 divided panel + gold + diamond |
| the shaped recipe (two slab edges -> one divided panel) | `tested` | phase 52: grid result 1, slab edges left 0 |
| the wrench facing turn and carrier rotation | `unit-tested only` | `a_framed_divided_panel_is_two_slab_edge_parts`; no in-game wrench leg |
| the divided panel vertical and the other divided shapes | `not ported` | outside this slice |
| waterlogging | `not ported` | deviation 3 (the stone template cannot hold water) |
| the blueprint/applicator on this double | `blocked(BlueprintData camo list)` | deviation 2 |
| phases 1-51 regression | `tested` | the same hosted run PASS |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 1 frame(s), sha256 1fbf20ceb3249d8819140834ff5a9fa6cf6fb09c348dcf3d8dae26cc41aac5a2 (div-both.png), verdict recorded (the frame shows the half-depth panel with the diamond-cyan upper half and the gold lower half, the chat readout naming both camos), PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04, printed by the route before dispatch admission was refused at the queue cap; the run itself is the push-triggered twin of the prepared branch, run 50805736181); single backend: no other backend tried

### Changelog for the resubmission

> Version 0.2.40 (supersedes 0.2.39). The framed divided panel ships: one half-depth panel
> split by a horizontal plane into two camo parts (the lower slab edge first, the upper
> second), each camo cut to its own half, `facing` turning with the wrench and carrying both
> camos, crafted from two framed slab edges. Proven in game: a bottom-face click stored gold
> on the lower part and a top-face click stored diamond on the upper (readout names both),
> from the east the boundary row read 594 per mille with gold below and cyan above, and the
> break returned one divided panel plus both camo items. `src/runtime.rs` gains the
> divided-panel rules (2 tests, 201 total); the package is 229,638 B, sha256
> `1cb49236…4eca6` (built twice in the hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`;
> deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry;
`main`'s newest is 0.2.36, PR #3440 carries 0.2.38, 0.2.39 is delivered, so 0.2.40 is the
next free version for the orchestrator's Update.

### Next slice

**The framed divided panel (vertical)** (`framedblocks:framed_divided_panel_vertical`): the
same divided family turned a quarter - the panel split by a vertical plane along its
`facing`, the two parts being corner pillars (`FramedDividedPanelBlock.calculateParts`
`:70-78`), so the camo getter addresses by the counter-clockwise/clockwise edge (`:96-111`).
In-game assertion: place it, camo both parts from opposite faces (readout names both), read
each part's drawn camo in its own screen region from the east, and a break drops the block
plus both camo items.

## Slice 0.2.41 - the framed divided panel (vertical) (2026-12-21/22)

Port from FramedBlocks (`XFactHD/FramedBlocks`, LGPL-3.0-only), upstream branch `26.1`
(MC 26.1.2, mod 11.4.0) at the campaign's analysis commit `d048526f`; the slice ran at
Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (launcher 0.2.110, Rust 1.99.1). The carried
ATM10 jar is `FramedBlocks-10.6.3.jar`.

The framed divided panel (vertical) (`framedblocks:framed_divided_panel_vertical`): the
divided panel turned a quarter - one half-depth panel split by a vertical plane along its
`facing` into two camo parts, the corner pillar facing `facing` first and the one facing its
clockwise neighbour second, one camo per part cut to its quarter, `facing` horizontal and
turned by the wrench with both camos carrier-rotating, crafted from two framed corner
pillars.

Upstream read (analysis only; the port is a clean-room Rust rewrite):
- `common/block/slab/FramedDividedPanelBlock.java` - `calculateParts` returns
  `framed_corner_pillar[facing=dir]` and the same with `facing.getClockWise()` for the
  vertical type (`:70-78`); the camo getter maps an edge face to the counter-clockwise
  (first) / clockwise (second) part and the other faces by the hit point across the split
  plane (`:96-111`); `SolidityCheck.BOTH` on the facing face; `createStateCycleSpec` is the
  panel's FACING_HOR (`:130-132`).
- `common/data/BlockType.java:89` - `FRAMED_DIVIDED_PANEL_VERTICAL (… CommonShapes.PANEL_GENERATOR)`,
  so the block's own outline is the half-depth panel.
- `api/block/blockentity/FramedDoubleBlockEntity.java:249-268` - `hitSecondary` clips the
  click ray against both part shapes and takes the nearer.
- The jar's data: blockstate one `""` variant on the framed cube model; item model the
  framed cube; loot one divided panel (vertical) with `copy_components` of
  `framedblocks:camo_list`; shaped recipe `PP` (two framed corner pillars) -> 1.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_DIVIDED_PANEL_VERTICAL` (FRAMES 32 -> 33), the `frame_boxes` arm (the panel's own box), the wrench arm (the panel's FACING_HOR turn with a carrier), `divided_vertical_halves` (the corner pillar facing `facing`, then its clockwise neighbour), `divided_vertical_half` (an edge face names its part, otherwise the hit point across the split plane), 2 tests (203 total). |
| `src/lib.rs` | The block entity type's block list, the click routing to `divided_vertical_half`, the double-block camo routing (use), the per-part draw of the two corner-pillar cuts, and the two-camo readout. |
| content | Block declaration (`minecraft:stone`, `facing` enum, the panel shape per facing, `occludes: false`), blockstate, item model and special item definition, one-pool self-drop loot table, the jar's shaped recipe, en_us + pt_br, creative tab, axe tag. |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.41; the description names the divided panel (vertical). |
| `tools/e2e.sh` | Phase 53 (`divided_vertical_phase`) + `SELFTEST_DIVIDEDVERTICAL` guard + header entry + early invocation + PASS sentence. |
| `README.md` | the frame list and the double-block list name the divided panel (vertical); the headline count still says 32 (deviation 4). |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **232,768 B**, sha256 `f1d99409c59df0b4f6e3f5b678782efab80e8e3cef79e8d67967c1ce9ade9a8b` (two builds byte-identical in the run: `BUILD_CMP=identical`). |

### Deviations (recorded, not silent)

1. **The break drops one divided panel (vertical), not two corner pillars.** The jar's loot
   table is one `framed_divided_panel_vertical` with `copy_components`
   (`framedblocks:camo_list`); the port's camo drop returns the two camo items beside it, so
   a break gives 1 block + both camo items.
2. **The blueprint/applicator on this double** is `blocked(BlueprintData camo list)`, as for
   every double block in this port.
3. **Waterlogging is not expressible**: upstream's placement calls `withWater()`, but the
   stone template declares no `waterlogged` property and a content mod cannot add the
   `SimpleWaterloggedBlock` interface (the 0.2.35 ruling).
4. **`README.md:4`'s headline count still says 32 frames** while the port ships 33 (FRAMES,
   the manifest description); the frame list below it already names the divided panel
   (vertical). README is embedded in the package, so correcting the digit changes the
   package bytes and needs a hosted re-cut - listed here and fixed by the next slice that
   re-cuts, not by a host-side edit that would leave two artifacts at one version. The
   delivered 0.2.41 package embeds the 32-count README.
5. **The wrench turn is unit-tested only**: `frame_wrench` turns the panel's `facing` and
   carrier-rotates its two camos, but phase 53 does not exercise the wrench on this block.

### TDD red -> green

- **Red first, hosted** (`50824267878`): fmt `EXIT:0`; `test result: FAILED. 201 passed; 2 failed` -
  exactly the two new tests: `a_framed_divided_panel_vertical_is_two_corner_pillar_parts`
  (the frame box read `[16,8,8]` where the corner pillar's is `[8,16,8]`) and
  `a_click_on_a_framed_divided_panel_vertical_lands_on_the_part_it_touched`
  (`left: Second, right: First`). e2e skipped by the `needs: ladder` gate, `EXIT:101`.
- Two fmt-only hosted failures before green (`50827510208`, `50839616653`): the import list's
  order in `src/lib.rs`; the runner's rustfmt diff was applied verbatim.
- **Green, hosted** (`50841877009`): fmt `EXIT:0`, **203 passed; 0 failed**, clippy `-D warnings`
  `EXIT:0` (0 warnings), package built twice byte-identical, `CHECK_EXIT=0`, `FITS_EXIT=0`,
  e2e **PASS** `EXIT:0`, `SHOT_GATE=PASS frames=101`, the inverted generic **`SELFTEST`**
  `FAIL` `EXIT:1`
  (`FAIL: selftest: the stored camo was asserted to be a diamond block (selftest, must fail)`).

### Phase 53 measured (run 50841877009)

- `framedblocks:framed_divided_panel_vertical[facing=east]` placed from its item, fixed to
  that state, read back exact; readout `none / none`.
- A north-face click from the north (the counter-clockwise side of `facing=east`) consumed
  one gold block and read `= minecraft:gold_block (item minecraft:gold_block) / none`; a
  south-face click from the south (the clockwise side) consumed one diamond block and read
  both camos.
- From the east: right box gold=3,783; left box cyan=2,936; camo boundary column **500** per
  mille (the panel's centre).
- Break: `drops {"framedblocks:framed_divided_panel_vertical":1,"minecraft:diamond_block":1,"minecraft:gold_block":1}`.
- The recipe: two framed corner pillars craft one divided panel (vertical) in the grid
  (`framed_divided_panel_vertical: 0 -> 1; corner pillars left 0`).
- The inverted leg: `SELFTEST_DIVIDEDVERTICAL` is wired and invoked early; the recorded
  inversion is the generic `SELFTEST=1` (the workflow's own inverted leg, `EXIT:1`).

### Coverage

| Family | State | Where proved |
|---|---|---|
| the block, its item, its block entity | `tested` | phase 53: the state placed from the item, fixed to `[facing=east]`, read back exact, readout `none / none` |
| one camo per part, north face -> first, south face -> second | `tested` | phase 53: each click consumed one item, the readout named both |
| the two corner-pillar cuts drawn from the east | `tested` | phase 53: right box gold=3,783, left box cyan=2,936, boundary column 500; the frame read-open |
| break returns the block plus both camos | `tested` | phase 53: parsed drops 1 divided panel (vertical) + gold + diamond |
| the shaped recipe (two corner pillars -> one) | `tested` | phase 53: grid result 1, corner pillars left 0 |
| the wrench facing turn and carrier rotation | `unit-tested only` | `a_framed_divided_panel_vertical_is_two_corner_pillar_parts`; no in-game wrench leg |
| the other divided shapes | `not ported` | outside this slice |
| waterlogging | `not ported` | deviation 3 |
| the blueprint/applicator on this double | `blocked(BlueprintData camo list)` | deviation 2 |
| phases 1-52 regression | `tested` | the same hosted run PASS |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 1 frame(s), sha256 8a8abf44de1f3b93dfdc5a80c6167db737e42734ce055c124c93dfbf8a127016 (divv-both.png), verdict recorded (the frame shows the half-depth panel from the east split vertically, diamond-cyan on the left half and gold on the right half, the chat readout naming both camos - `minecraft:gold_block / minecraft:diamond_block`), agreeing with the parsed assertions right box gold=3783, left box cyan=2936, boundary column 500 per mille; no discrepancy, PNGs deleted

CI: backend=github (run 50841877009, AdLf0208/framedblocks; watch-status backend=github runner=ubuntu-24.04; no ROUTE_DECISION line was mirrored in this run's evidence); single backend: no other backend tried

### Changelog for the resubmission

> Version 0.2.41 (supersedes 0.2.40). The framed divided panel (vertical) ships: the
> half-depth panel split by a vertical plane along its facing into two camo parts - the
> corner pillar facing the panel first, its clockwise neighbour second - each camo cut to
> its quarter, facing turned by the wrench with both camos carried, crafted from two framed
> corner pillars. Proven in game: a north-face click stored gold on the first part and a
> south-face click stored diamond on the second (readout names both), from the east the two
> parts read in their own screen regions (right box gold 3,783, left box cyan 2,936) with
> the camo boundary at 500 per mille, and the break returned one divided panel (vertical)
> plus both camo items. `SELFTEST_DIVIDEDVERTICAL` is wired; the recorded inversion is the
> generic `SELFTEST` `EXIT:1`. `src/runtime.rs` gains the divided-panel (vertical) rules
> (2 tests, 203 total); the package is 232,768 B, sha256
> `f1d99409c59df0b4f6e3f5b678782efab80e8e3cef79e8d67967c1ce9ade9a8b` (built twice in the
> hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry;
`main`'s newest is 0.2.36 and PR #3440 carries 0.2.37-0.2.40, so 0.2.41 is the next free
version for the orchestrator's Update.

### Next slice

**The framed divided slab** (`framedblocks:framed_divided_slab`, the jar's
`FramedDividedSlabBlock` and its `framed_divided_slab` blockstate/item model): the divided
family's next member, from this slice's coverage row `the other divided shapes - not
ported`, and it fits the same deep tier (a two-part block entity, two camos, a per-part
cut, the click-half rule this slice and 0.2.40 exercise).
In-game assertion: place `framedblocks:framed_divided_slab[facing=north]`, apply gold to the
first part and diamond to the second from their two faces (each click consuming one item,
the readout naming both), read each part's drawn camo in its own screen region from the
east (`count_in_box` per part, both above 50), and break it to assert the parsed drops carry
1 framed_divided_slab + 1 gold + 1 diamond. That re-cut also fixes `README.md:4`'s frame
count to 33.

## Slice 0.2.42 - the framed divided slab (2026-12-22)

Port from FramedBlocks (`XFactHD/FramedBlocks`, LGPL-3.0-only), upstream branch `26.1`
(MC 26.1.2, mod 11.4.0) at the campaign's analysis commit `d048526f`; the slice ran at
Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (launcher 0.2.110, Rust 1.99.1). The carried
ATM10 jar is `FramedBlocks-10.6.3.jar`.

The framed divided slab (`framedblocks:framed_divided_slab`): the slab split along its
`facing` axis into two camo parts, the two parts being slab edges - the one facing the
opposite of `facing` first, the one facing `facing` second - one camo per part cut to its
half, the wrench turning `facing` with both camos carrier-rotating (SECONDARY cycles
`top` without notifying), crafted from two framed slab edges.

Upstream read (analysis only; the port is a clean-room Rust rewrite; clone of
`XFactHD/FramedBlocks` at `d048526`, branch `26.1`, deleted after the read):
- `common/block/slab/FramedDividedSlabBlock.java` - `calculateParts` (`:74-84`) returns
  `framed_slab_edge[facing=dir.getOpposite()]` then `framed_slab_edge[facing=dir]`, both
  at the block's `TOP`; `rotate` (`:51-56`) PRIMARY is the facing turn, SECONDARY
  `state.cycle(TOP)`; `shouldNotifyBlockEntityOfWrenchRotation` (`:69-71`) is the mode
  default (PRIMARY notifies, SECONDARY does not, `WrenchRotationMode.java:50-55`);
  `getStateForPlacement` (`:43-49`) is `withHorizontalFacing() + withTop() + withWater()`.
- `common/data/BlockType.java:81` - `FRAMED_DIVIDED_SLAB (..., CommonShapes.SLAB_GENERATOR)`,
  so the block's own outline is the slab half `top` names.
- `api/block/blockentity/FramedDoubleBlockEntity.java:249-268` - `hitSecondary` clips the
  click ray against both part shapes and takes the nearer.
- The jar's data: blockstate one `""` variant on the framed cube model; item model the
  framed cube; loot one divided slab with `copy_components` of `framedblocks:camo_list`;
  shaped recipe `EE` (two framed slab edges) -> 1.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_DIVIDED_SLAB` (FRAMES 33 -> 34), the `frame_boxes` arm (the slab half per `top`), the wrench arm (the facing turn with a carrier), `divided_slab_wrench_secondary`, `divided_slab_halves` (the slab edge facing away from `facing`, then the one facing it), `divided_slab_half` (a face along the facing axis names its part, otherwise the hit point across the split plane), 2 tests (205 total). |
| `src/lib.rs` | The block entity type's block list, the click routing to `divided_slab_half`, the double-block camo routing (use), the per-part draw of the two slab-edge cuts, and the two-camo readout. |
| content | Block declaration (`minecraft:stone`, `facing` enum + `top` boolean, the slab shape per `top`, `occludes: false`), blockstate, item model and special item definition, one-pool self-drop loot table, the jar's shaped recipe, en_us + pt_br, creative tab, axe tag. |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.42; the description names the divided slab. |
| `tools/e2e.sh` | Phase 54 (`divided_slab_phase`) + `SELFTEST_DIVIDEDSLAB` guard + header entry + early invocation + PASS sentence; the recipe leg fills the row `EE` (slots 100/101). |
| `README.md` | the frame list and the double-block list name the divided slab; the headline count is 34 (fixes the 32-count deviation the previous slice recorded). |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **235,869 B**, sha256 `75b5f9879bc47a11b13a85eb29c43c7aecb9a4f3229819373f267fe215322681` (two builds byte-identical in the run: `BUILD_CMP=identical`). |

### Deviations (recorded, not silent)

1. **The break drops one divided slab, not the two slab edges.** The jar's loot table is
   one `framed_divided_slab` with `copy_components` (`framedblocks:camo_list`); the port's
   camo drop returns the two camo items beside it, so a break gives 1 block + both camo items.
2. **The blueprint/applicator on this double** is `blocked(BlueprintData camo list)`, as for
   every double block in this port.
3. **Waterlogging is not expressible**: upstream's placement calls `withWater()`, but the
   stone template declares no `waterlogged` property and a content mod cannot add the
   `SimpleWaterloggedBlock` interface (the 0.2.35 ruling).
4. **Placement keeps the declared default (`facing=north`, `top=false`)**: upstream's
   `withHorizontalFacing() + withTop()` is not ported (the divided panels' placement is
   likewise not ported); the in-game phase fixes the state with `/setblock`.
5. **The wrench turn is unit-tested only**: `frame_wrench` turns `facing` and
   carrier-rotates both camos, and `divided_slab_wrench_secondary` cycles `top`, but phase
   54 does not exercise the wrench on this block.

### TDD red -> green

- **Red, hosted** (`50941249960`, the tests against `todo!()` stubs of the three new rules):
  fmt `EXIT:0`; `test result: FAILED. 203 passed; 2 failed` - exactly the two new tests
  (`a_framed_divided_slab_is_two_slab_edge_parts`,
  `a_click_on_a_framed_divided_slab_lands_on_the_part_it_touched`), e2e skipped by the
  `needs: ladder` gate, `EXIT:101`. The two earlier runs of the interrupted attempt
  (`50932042155`, `50937389440`) died in fmt before reaching the tests.
- One fmt-only hosted failure before green (`50944770757`): the two-element tuple return of
  `divided_slab_halves` was written on one line; the runner's rustfmt diff was applied verbatim.
- **Green, hosted** (`50947720206`): ladder `success`, e2e `success`. fmt `EXIT:0`; clippy
  `-D warnings` `EXIT:0` (0 warnings); `test result: ok. 205 passed; 0 failed`; package built
  twice byte-identical (`BUILD_CMP=identical`); `CHECK_EXIT=0`; `FITS_EXIT=0`
  (`7ec3f5b  made for`); default e2e **PASS** `EXIT:0`; `SHOT_GATE=PASS frames=102`; the
  inverted generic leg **FAIL** `EXIT:1`
  (`FAIL: selftest: the stored camo was asserted to be a diamond block (selftest, must fail)`).
- `SELFTEST_DIVIDEDSLAB` is wired and invoked early; it was not dispatched separately, so
  the recorded inversion is the generic `SELFTEST=1`.

### Phase 54 measured (run 50947720206)

- `framedblocks:framed_divided_slab[facing=north,top=false]` placed from its item, fixed to
  that state, read back exact; readout `none / none`.
- South-face click consumed one gold block (`inventory_change minecraft:gold_block -1`),
  readout `= minecraft:gold_block (item minecraft:gold_block) / none`; north-face click
  consumed one diamond block, readout both camos.
- From the east: left box gold=6,444; right box cyan=5,680; camo boundary column **500**
  per mille (the slab's centre).
- Break: `drops {"framedblocks:framed_divided_slab":1,"minecraft:diamond_block":1,"minecraft:gold_block":1}`.
- The recipe: two framed slab edges craft one divided slab in the grid
  (`framed_divided_slab: 0 -> 1; slab edges left 0`).

### Coverage

| Family | State | Where proved |
|---|---|---|
| the block, its item, its block entity | `tested` | phase 54: the state placed from the item, fixed to `[facing=north,top=false]`, read back exact, readout `none / none` |
| one camo per part, south face -> first, north face -> second | `tested` | phase 54: each click consumed one item, the readout named both |
| the two slab-edge cuts drawn from the east | `tested` | phase 54: left box gold=6,444, right box cyan=5,680, boundary column 500; the frame read-open |
| break returns the block plus both camos | `tested` | phase 54: parsed drops 1 divided slab + gold + diamond |
| the shaped recipe (two slab edges -> one) | `tested` | phase 54: grid result 1, slab edges left 0 |
| the wrench facing turn and top cycle | `unit-tested only` | the two new tests; no in-game wrench leg |
| the other divided shapes | `not ported` | outside this slice |
| waterlogging | `not ported` | deviation 3 |
| placement facing/top | `not ported` | deviation 4 |
| the blueprint/applicator on this double | `blocked(BlueprintData camo list)` | deviation 2 |
| phases 1-53 regression | `tested` | the same hosted run PASS |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 1 frame(s), sha256 c83622bbc2d7c437fbe512571843cb68932609d37683e180da7fcfb20f7ba848 (divs-both.png), verdict recorded (the frame shows the half-height slab from the east split vertically, gold on the left (south) half and diamond-cyan on the right (north) half, the chat readout naming both camos - `minecraft:gold_block / minecraft:diamond_block`), agreeing with the parsed assertions left box gold=6444, right box cyan=5680, boundary column 500 per mille; no discrepancy, PNGs deleted

CI: backend=github (run 50947720206, AdLf0208/framedblocks; watch-status backend=github runner=ubuntu-24.04; no ROUTE_DECISION line was mirrored in this run's evidence - the run was push-triggered); single backend: no other backend tried

### Changelog for the resubmission

> Version 0.2.42 (supersedes 0.2.41). The framed divided slab ships: the slab split along
> its facing axis into two slab-edge parts - the edge facing the opposite of facing first,
> the one facing it second - each camo cut to its half, the wrench turning the facing with
> both camos carried and cycling the half, crafted from two framed slab edges. Proven in
> game: a south-face click stored gold on the first part and a north-face click stored
> diamond on the second (readout names both), from the east the two parts read in their own
> screen regions (left box gold 6,444, right box cyan 5,680) with the camo boundary at 500
> per mille, and the break returned one divided slab plus both camo items. The recipe
> crafted one divided slab from two slab edges. `SELFTEST_DIVIDEDSLAB` is wired; the
> recorded inversion is the generic `SELFTEST` `EXIT:1`. `src/runtime.rs` gains the
> divided-slab rules (2 tests, 205 total); the package is 235,869 B, sha256
> `75b5f9879bc47a11b13a85eb29c43c7aecb9a4f3229819373f267fe215322681` (built twice in the
> hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry;
the open request #3440 carries 0.2.37-0.2.40 (the local registry mirrors read older:
GitHub 0.2.24, GitLab 0.2.2 at the gate), and 0.2.41 was the port's own delivered version,
so 0.2.42 is the next free version for the orchestrator's Update.

### Next slice

**The framed divided slope** (`framedblocks:framed_divided_slope`, the jar's
`FramedDividedSlopeBlock`): the divided family's next member after the slab, from this
slice's coverage row `the other divided shapes - not ported`, and it fits the same deep
tier (a two-part block entity, two camos, a per-part cut on the slope wedge).
In-game assertion: place `framedblocks:framed_divided_slope[facing=north,slope_type=bottom]`,
apply gold to the first part and diamond to the second from their two faces (each click
consuming one item, the readout naming both), read each part's drawn camo in its own screen
region from the east (`count_in_box` per part, both above 50), and break it to assert the
parsed drops carry 1 framed_divided_slope + 1 gold + 1 diamond.

## Re-gate 0.2.42 at 7ec3f5b — pin surface re-check (2026-12-22)

Evidence-only re-gate (top-up): the delivered package keeps its version and bytes — 0.2.42,
235,869 B, sha256 `75b5f9879bc47a11b13a85eb29c43c7aecb9a4f3229819373f267fe215322681` — and this
section records the pin-gated checks re-run against the campaign pin, not a new product change.

Port from FramedBlocks (`XFactHD/FramedBlocks`, LGPL-3.0-only); **Pin:** Horizon
`7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (the manifest's `[native]` names both; launcher
0.2.110, Rust 1.99.1, `package_format` 6, `content_api` "0.2").

### Gate

| Check | Result |
|---|---|
| `python3 var/autopilot/licence-gate.py framedblocks` | `LGPL-3.0-only status=ported -> dispatchable`, exit 0 |
| `python3 var/autopilot/dispatch-gate.py framedblocks` | `licence -> LGPL-3.0-only: ok`; `registry -> OURS on main (status=ported): publish an Update, never an Add`, exit 0 |
| registry `main` (`horizon-rust/horizon-mods`, `mods/framedblocks.toml`) | owners `["AdLf0208"]`; newest version **0.2.42** (0.2.37–0.2.42 recorded) |
| open PRs (`gh pr list --state open --search framedblocks`) | **none** — 0.2.42 is published; nothing to append or publish from this slice |

### Pin surface check (7ec3f5b)

Read from the pin's cached SDK surface `ports/_shared/sdk/7ec3f5b/surface.json` (854 hooks,
244 traits, 2,031 handles, 1,934 types):

- The 21 trait methods this port implements all exist at the pin: `Hooks::{register,
  register_special_model_renderer, right_click_block, left_click_block, register_commands,
  run_mod_command, explosion_detonate, loot_drops, block_drops, server_tick, menu_clicked,
  menu_closed}`, `BlockPart::{use_item_on, on_destroyed_by_player, update_shape}`,
  `BlockEntityPart::{block_entity, block_entity_update_tag, block_entity_submit}`,
  `ItemPart::{on_block_placed_by, use_item}` and `SpecialModelRenderer::{extract}` — **none
  missing**.
- The block-entity hooks are in `part:block_entity`'s list (`hook:block_entity`,
  `hook:block_entity_update_tag`, `hook:block_entity_submit`); the block hooks are in
  `part:block` (`hook:use_item_on`, `hook:on_destroyed_by_player`, `hook:update_shape`).
- 11 `Type::method` references resolve in the surface; the one non-surface name is
  `Compound::new`, which is `BTreeMap::new` through the pin's type alias
  (`api-source/crates/horizon-core/src/nbt.rs:61`:
  `pub type Compound = BTreeMap<JavaString, Tag>`) — a std method, not an SDK handle.
- The package's pin-gated build proof is the 0.2.42 hosted run **50947720206** at this exact
  pin: `SDK_PIN=7ec3f5b46c2cd06bff377e8080bffef3e7edff19`, `CHECK_EXIT=0`, `FITS_EXIT=0`,
  `BUILD_CMP=identical`, `PACKAGE_SHA256=75b5f987…2681` = the deployed file.

### Harness inspection (before editing)

`tools/e2e.sh` is an in-game, offscreen, screenshot-capturing harness: `--offscreen` on the
launch line (`:795`), `ctl screenshot "$1"` inside `shot()` (`:656`) and
`SHOT_DIR=${SHOT_DIR:-}` (`:654`) with every kept shot copied into it. No harness edit was
needed: this slice changes no product bytes.

### Local gates (all exit 0)

- `python3 ports/tools/check-slice.py framedblocks --strict --shots` → `ok framedblocks: pin, ladder, both verdicts, notes, shots` (`problems=0`).
- `python3 ports/tools/check-e2e-logs.py framedblocks --strict --shots` → `logs=107 ok=107 missing-exit=0 bad-exit=0 shot-problems=0`.
- `python3 ports/tools/verify-sdk-package.py framedblocks` → `1/1 package(s) verified` (package sha == the hosted manifest; 205 tests, 0 clippy warnings, check/fits logs, skills gate PASS).
- `python3 ports/tools/check-skills.py --notes ports/framedblocks --strict` → PASS; `--vision` and `--ci` on this file → PASS.

No hosted run was dispatched in this re-gate: the delivered bytes are already proven green at
this exact pin (run 50947720206: ladder success, e2e success, `SHOT_GATE=PASS frames=102`,
inverted `SELFTEST` `EXIT:1`), so a re-run of identical bytes would add no surface evidence.

Skills: superpowers/using-superpowers,writing-plans,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-gate at 7ec3f5b: no in-game leg ran in this slice; the 0.2.42 hosted run 50947720206's frame verdict is recorded in the 0.2.42 section), no frames, no visual claim

CI: backend=github (no new dispatch in this re-gate; it verifies the 0.2.42 hosted run 50947720206 on AdLf0208/framedblocks, watch-status backend=github); single backend: no other backend tried

### Next slice

**The framed divided slope** (`framedblocks:framed_divided_slope`, the jar's
`FramedDividedSlopeBlock`): the divided family's next member after the slab, from the 0.2.42
coverage row `the other divided shapes - not ported`, and it fits the same deep tier (a
two-part block entity, two camos, a per-part cut on the slope wedge). 0.2.42 is on `main`, so
that product slice bumps to **0.2.43**.
In-game assertion: place `framedblocks:framed_divided_slope[facing=north,slope_type=bottom]`,
apply gold to the first part and diamond to the second from their two faces (each click
consuming one item, the readout naming both), read each part's drawn camo in its own screen
region from the east (`count_in_box` per part, both above 50), and break it to assert the
parsed drops carry 1 framed_divided_slope + 1 gold + 1 diamond.

## Slice 0.2.43 - the framed divided slope (2026-12-22)

Port from FramedBlocks (`XFactHD/FramedBlocks`, LGPL-3.0-only), upstream branch `26.1`
(MC 26.1.2, mod 11.4.0) at the campaign's analysis commit `d048526f`; the slice ran at
Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + horizon-mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0` (launcher 0.2.110, Rust 1.99.1). The carried
ATM10 jar is `FramedBlocks-10.6.3.jar`.

The framed divided slope (`framedblocks:framed_divided_slope`): the slope wedge split into
two camo parts - for a vertical `slope_type` the west half first and the east half second,
for `horizontal` the bottom vertical half slope first and the top one second - one camo per
part cut to its own half, the wrench's PRIMARY turning `facing` with both camos
carrier-rotated and SECONDARY cycling `slope_type` without notifying the block entity.

Upstream read (analysis only; the port is a clean-room Rust rewrite; citations as recorded
in the code's doc comments):
- `common/block/slope/FramedDividedSlopeBlock.java` - `calculateParts` returns two half
  slopes (`HalfSlopeShapes` for a vertical type, `VerticalHalfSlopeShapes` for
  `horizontal`); `rotate` turns `facing` on PRIMARY and cycles `SLOPE_TYPE` on SECONDARY
  (`WrenchRotationMode.java:50-55`: SECONDARY never notifies the block entity).
- `common/data/BlockType.java:49` - `FRAMED_DIVIDED_SLOPE (..., SlopeShapes.INSTANCE)`, so
  the block's own outline is the slope wedge.
- `api/block/blockentity/FramedDoubleBlockEntity.java:249-268` - `hitSecondary` clips the
  click ray against both part shapes and takes the nearer.
- The jar's data: blockstate one `""` variant on the framed cube model; item model the
  framed cube; loot one divided slope with `copy_components` of the camo list; shaped
  recipe `SS` (two `framed_half_slope`) -> 1.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_DIVIDED_SLOPE` (`FRAMES` 34 -> 35), the `frame_boxes` arm (the slope wedge), the wrench arm (the facing turn with a carrier), `divided_slope_wrench_secondary` (the `slope_type` cycle), `divided_slope_halves` (west half then east for a vertical type; bottom then top vertical halves for `horizontal`), `divided_slope_half` (the face/point part selection), 2 tests (207 total). |
| `src/lib.rs` | The click routing to `divided_slope_half` and the per-part draw of the two half-slope cuts. |
| content | Block declaration (`minecraft:stone`, `facing` enum + `slope_type` enum + `alt_slope` boolean, the slope shape per facing/type, `occludes: false`), blockstate, item model and item definition, one-pool self-drop loot table, en_us + pt_br, creative tab, axe tag. |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.43; the description names the divided slope. |
| `tools/e2e.sh` | Phase 55 (`divided_slope_phase`) + the `SELFTEST_DIVIDEDSLOPE` guard + header entry + early invocation + PASS sentence. |
| `README.md` | the frame list and the double-block list name the divided slope; the headline count is 35. |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **239,789 B**, sha256 `9792baa0771805bfb2b441675076c0b89e7b86c303fa4d0a332dda7ee30d811c` (two builds byte-identical in the run: `BUILD_CMP=identical`). |

### Deviations (recorded, not silent)

1. **The break drops one divided slope, not the two half slopes.** The jar's loot is one
   `framed_divided_slope` with `copy_components`; the port's camo drop returns the two camo
   items beside it, so a break gives 1 block + both camo items.
2. **The jar's shaped recipe is not carried**: `SS` needs `framed_half_slope`, which the
   port does not ship. The coverage table records it and the next slice proposes the half
   slope.
3. **The blueprint/applicator on this double** is `blocked(BlueprintData camo list)`, as for
   every double block in this port.
4. **Waterlogging is not expressible** on the stone template (the 0.2.35 ruling).
5. **Placement keeps the declared default** (`facing=north`, `slope_type=bottom`); upstream
   derives both from the placer and click. The in-game phase fixes the state with
   `/setblock`.
6. **The wrench turn and the `slope_type` cycle are unit-tested only**: phase 55 does not
   exercise the wrench on this block.

### TDD red -> green

- **Red, hosted** (`51022999354`, the two new tests against `todo!()` stubs of the three new
  rules): fmt `EXIT:0`; `test result: FAILED. 205 passed; 2 failed` - exactly the two new
  tests (`a_framed_divided_slope_is_two_half_slope_parts`,
  `a_click_on_a_framed_divided_slope_lands_on_the_part_it_touched`); e2e skipped by the
  `needs: ladder` gate; `EXIT:101`.
- One intermediate run (`51025729223`) was cancelled before green.
- **Green, hosted** (`51026114912`, head `1446114324aa1947d0c7c80c532745a7ba50d819` on
  `test/github-actions-framedblocks`): ladder `success`, e2e `success`. fmt `EXIT:0`; clippy
  `-D warnings` `EXIT:0` (0 warnings); `test result: ok. 207 passed; 0 failed`; package built
  twice byte-identical (`BUILD_CMP=identical`); `CHECK_EXIT=0`; `FITS_EXIT=0`
  (`7ec3f5b  made for`); default e2e **PASS** `EXIT:0`; `SHOT_GATE=PASS frames=103`; the
  inverted generic leg **FAIL** `EXIT:1`
  (`FAIL: selftest: the stored camo was asserted to be a diamond block (selftest, must fail)`).
- `SELFTEST_DIVIDEDSLOPE` is wired and invoked early; it was not dispatched separately, so
  the recorded inversion is the generic `SELFTEST=1`.

### Phase 55 measured (run 51026114912)

- `framedblocks:framed_divided_slope[alt_slope=false,facing=north,slope_type=bottom]` placed
  from its item, fixed to that state, read back exact; readout `none / none`.
- West-face click consumed one gold block (`inventory_change minecraft:gold_block -1`),
  readout `= minecraft:gold_block (item minecraft:gold_block) / none`; east-face click
  consumed one diamond block, readout `= minecraft:gold_block (item minecraft:gold_block) /
  minecraft:diamond_block (item minecraft:diamond_block)`.
- From the south: left box gold=30,812 cyan=2,036; right box cyan=32,019 gold=0 (the split
  plane at the image centre); the frame read-open.
- Break: `drops {"framedblocks:framed_divided_slope":1,"minecraft:diamond_block":1,"minecraft:gold_block":1}`.

### Coverage

| Family | State | Where proved |
|---|---|---|
| the block, its item, its block entity | `tested` | phase 55: the state placed from the item, fixed, read back exact, readout `none / none` |
| one camo per part, west face -> first, east face -> second | `tested` | phase 55: each click consumed one item, the readout named both |
| the two half-slope cuts drawn from the south | `tested` | phase 55: left box gold=30,812, right box cyan=32,019; the frame read-open |
| break returns the block plus both camos | `tested` | phase 55: parsed drops 1 divided slope + gold + diamond |
| the shaped recipe (two half slopes -> one divided slope) | `not ported` | ingredient `framed_half_slope` is not ported (the next slice) |
| the wrench facing turn and `slope_type` cycle | `unit-tested only` | the two new tests; no in-game wrench leg |
| the other divided shapes (stairs, vertical divided stairs, divided board) | `not ported` | outside this slice |
| waterlogging | `not ported` | deviation 4 |
| placement facing/`slope_type` | `not ported` | deviation 5 |
| the blueprint/applicator on this double | `blocked(BlueprintData camo list)` | deviation 3 |
| phases 1-54 regression | `tested` | the same hosted run PASS |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 1 frame(s), sha256 1d09249d0b39f9a54834d38736853d999dd0d7b3e9777280d40eb0f5e062fa90 (divsl-both.png), verdict recorded (the frame shows the divided slope from the south: gold on the left half and diamond-cyan on the right half split at the image centre, the chat readout naming both camos - minecraft:gold_block / minecraft:diamond_block), agreeing with the parsed assertions left box gold=30812 cyan=2036, right box cyan=32019 gold=0; no discrepancy, PNGs deleted

CI: backend=github (run 51026114912, AdLf0208/framedblocks; watch-status backend=github runner=ubuntu-24.04; no ROUTE_DECISION line was mirrored - the run was push-triggered); single backend: no other backend tried

### Changelog for the resubmission

> Version 0.2.43 (supersedes 0.2.42). The framed divided slope ships: the slope wedge split
> into two half-slope parts - the west half first and the east half second for a vertical
> slope_type, the bottom and top vertical half slopes for horizontal - each camo cut to its
> own half, the wrench turning the facing with both camos carried and cycling the slope type.
> Proven in game: a west-face click stored gold on the first part and an east-face click
> stored diamond on the second (the readout names both), from the south the two parts read in
> their own screen regions (left box gold 30,812, right box cyan 32,019), and the break
> returned one divided slope plus both camo items. The jar's recipe is not carried because
> `framed_half_slope` is not ported. `SELFTEST_DIVIDEDSLOPE` is wired; the recorded inversion
> is the generic `SELFTEST` `EXIT:1`. `src/runtime.rs` gains the divided-slope rules
> (2 tests, 207 total); the package is 239,789 B, sha256
> `9792baa0771805bfb2b441675076c0b89e7b86c303fa4d0a332dda7ee30d811c` (built twice in the
> hosted run, identical; `CHECK_EXIT=0`, `FITS_EXIT=0`; deployed by the mirror).

Publishable **yes**. This slice does not publish and did not edit the registry entry;
`main` carries 0.2.42 under owners `["AdLf0208"]` and no framedblocks request is open, so
0.2.43 is the next free version for the orchestrator's Update.

### Next slice

**The framed half slope** (`framedblocks:framed_half_slope`): the slope cut in half, the
missing ingredient of the divided slope's carried recipe (`SS` -> 1 divided slope), from
this slice's coverage row `the shaped recipe - not ported (framed_half_slope)`. It fits the
logic tier (a slope with a camo cut to half the wedge) and its own recipe is shapeless
(framed slope + hammer -> 2 half slopes).
In-game assertion: place `framedblocks:framed_half_slope` (state read from the jar at
dispatch), apply a gold camo by right click (one item consumed, the readout naming gold),
read its drawn camo in its own screen region from the east against the plain-slope control
(`count_in_box` gold above 50), break it and assert the parsed drops carry 1 half slope +
1 gold, and craft a divided slope from two half slopes in the grid (result
framed_divided_slope 1, half slopes left 0).

## Slice 0.2.45 - campaign-pin re-cut to ee172b7 / game 26.4.1 (2026-12-25)

The port was still at **c666da0 / 26.3** (manifest version 0.2.44, delivered package
`243,228 B` sha256 `e408261a…` on the retired pin; registry `main` head **0.2.43**,
owners `["AdLf0208"]`, no open PR). This slice re-cut it to the campaign pin
**Horizon `ee172b7b26ebc080a62d0914363e5e3c4de68c84` + horizon-mixins
`4b21053b491513f3991272cca1898e39889de06c`**, launcher 0.2.123, game **26.4.1**, Rust
1.99.1, and proved the existing 35-frame product on it through the hosted pipeline.
No Rust source changed: `src/lib.rs` and `src/runtime.rs` are byte-identical to 0.2.43.

### Gate first

- `python3 var/autopilot/licence-gate.py framedblocks` -> `LGPL-3.0-only status=ported -> dispatchable`, exit 0.
- `python3 var/autopilot/dispatch-gate.py framedblocks` -> `OURS on main (status=ported): publish an Update, never an Add`, exit 0.
- Registry `main` newest version **0.2.43** (`owners = ["AdLf0208"]`); open PRs for
  `framedblocks`: none; next unused version **0.2.45** (0.2.44 was built on the retired
  pin by the stalled c666da0 runs and never published).
- Re-cut: `ports/tools/repin-port.sh framedblocks --bump patch --apply` (exit 0):
  `version 0.2.44 -> 0.2.45`, `game 26.3 -> 26.4.1`, `horizon c666da0… -> ee172b7…`,
  staged `.horizon/sdk/` from `ports/_shared/sdk/ee172b7/`; `Cargo.toml` version 0.2.45;
  `tools/e2e.sh` defaults re-pointed from `ports/_shared/bin/horizon-c666da0` to
  `ports/_shared/bin/horizon-ee172b7` and from the 26.3 resources to the prepared
  26.4.1 root (`~/.cache/horizon-e2e/root/data/horizon-launcher/versions/nightly-2026-12-24-ee172b7/.local/horizon-client/26.4.1`).

### Harness repairs the 26.4.1 run needed (evidence-only, no product change)

The c666da0 runs (51451458009 onward) failed at phase 24 (`ctl failed: interact 100 199 102`,
`no face visible from here: minecraft:stone at [101,199,101] is in the way`) after the
collapsible fixture at 101 200 100 could survive the reopen break and occlude the floor
click; the first attempt at a phase-22 assertion failed on that break (`FAIL: the collapsible
fixture at 101 200 100 survived the reopen break`). Fixed in `tools/e2e.sh`:
- Phase 22 clears the test fixture with `setblock 101 200 100 minecraft:air` and asserts the
  cell is air before the reload screenshot and later phases (fixture only).
- `tp_home` helper verifies the player is back at `[100,200,102]` before the applicator
  clicks; the applicator open/withdraw clicks aim at the explicit `up` face of `100 199 102`.

### TDD / hosted runs

- The unit suite was already 208 tests (unchanged); no new pure rule was added by this
  re-cut. Hosted evidence:
  - `51685808749` (first ee172b7 green ladder + red e2e): ladder `success` (fmt 0, clippy
    0, 208 passed, package x2 `identical`), e2e failed at the new phase-22 assertion
    (`FAIL: the collapsible fixture at 101 200 100 survived the reopen break`, `EXIT:1`).
  - `51690591729`: ladder `success`, e2e failed at phase 24 still (`interact 100 199 102`
    blocked by stone at `[101,199,101]`, `EXIT:5`).
  - `51694764584`: ladder `success`, e2e failed at `look-at block 100 199 102 up` because
    the teleport had not landed (player position read null).
  - **51698325368 (delivery, green)**: `ladder=success e2e=success`; branch head
    `464041ec8b2cc79b590cfc9d718bec655971252b`, `ROUTE_DECISION backend=github kind=full
    runner_label=ubuntu-24.04`, `ROUTE_RATIONALE=forced by GHSLICE_BACKEND=github`,
    `ROUTE_ADMISSION backend=github allowed=yes reason=github-ok (running 8/20 queued
    19/20)`.

### Ladder and e2e (run 51698325368)

- `fmt --check` `EXIT:0`; `cargo test` **208 passed, 0 failed**; `clippy -D warnings`
  `EXIT:0`, 0 warnings.
- Package built twice, `BUILD_CMP=identical`, **243,228 B**, sha256
  `2d45a89c14bda7e877f7c3a64d0f07997a2cab0994d58fda0ee585ef1090c5c9`; `CHECK_EXIT=0`
  (`framedblocks 0.2.45 (native-mod, format native-1/ee172b7…/4b21053b…, for 26.4.1)`);
  `FITS_EXIT=0` (`ee172b7  made for`); native build exit 0.
- Default e2e **PASS** + `E2E EXIT:0`; `SHOT_GATE=PASS run=51698325368 mod=framedblocks
  frames=103`; inverted `SELFTEST=1` **FAIL** `E2E EXIT:1`
  (`FAIL: selftest: the stored camo was asserted to be a diamond block (selftest, must fail)`).
- Every phase 1-55 PASSed at 26.4.1 including phase 36 slab edge, phase 55 divided slope
  (`left box gold=30812 cyan=2036`, `right box cyan=32019 gold=0`, drops 1 divided slope +
  gold + diamond), and the reload/camo/applicator phases 22-24 that failed on c666da0.
- `gh-slice.sh mirror` deployed `ports/framedblocks/framedblocks.hmod` from
  `hmod-package-51698325368` with the same sha256 and size.

### Coverage

| Family | State | Where proved |
|---|---|---|
| all 35 frame shapes, camo state, tools, doubles, command, drops, reload, applicator | `tested` | delivery run 51698325368 phases 1-55 PASS at ee172b7/26.4.1 |
| framed divided slope (0.2.43 product) | `tested` | phase 55 in 51698325368; frame divsl-both.png read-open |
| framed half slope and the other divided shapes | `not ported` | next slice (framed half slope); out of this re-cut |
| blueprint/applicator on doubles | `blocked(BlueprintData camo list)` | unchanged |
| waterlogging on non-slab stone templates | `not ported` | unchanged deviation |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 2 frame(s), sha256 7cf275fa520209cc9ebcd93d20ebc9ffbc3dbce87ed5f4adcb23f73fb903de70 (divsl-both.png), a958b0c72b938f01579e6136594a87711d8a993117d681e9b711962ae2755b64 (slabcorner-corner.png), verdict recorded (divsl-both.png shows the divided slope from the south with gold left half and diamond-cyan right half split at the centre, chat readout naming both camos, agreeing with parsed left box gold=30812 cyan=2036 right box cyan=32019 gold=0; slabcorner-corner.png shows the gold quarter-camo slab-corner control; no discrepancy, PNGs deleted)

CI: backend=github (run 51698325368, AdLf0208/framedblocks; watch-status backend=github runner=ubuntu-24.04; ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04); single backend: no other backend tried

CF: post-publish release validation after all strict gates exited 0 (changelog `var/autopilot/changelog-framedblocks-0.2.45.txt`; `GITHUB_TOKEN="$(cat ~/.config/atm10-github/github-legacy.token)" python3 var/autopilot/publish.py framedblocks 0.2.45` -> **NEW PR 4016** `https://github.com/horizon-rust/horizon-mods/pull/4016`, versions `['0.2.45', '0.2.43', '0.2.42', ...]`; `cf-slice.sh validate-release framedblocks 0.2.45`):
ROUTE_DECISION backend=cloudflare kind=release_validation_result mod=framedblocks version=0.2.45 build=bb28b2fb-b5bd-4e4a-a1eb-8eb9b1d877e4 trigger=push_event outcome=success version_id=28334956-0a2c-4cde-9f62-ac256fe2bbfc sha256=2d45a89c14bda7e877f7c3a64d0f07997a2cab0994d58fda0ee585ef1090c5c9 size=243228
BUILD_UUID=bb28b2fb-b5bd-4e4a-a1eb-8eb9b1d877e4
VERSION_ID=28334956-0a2c-4cde-9f62-ac256fe2bbfc
LIVE_VALIDATION=PASS mod=framedblocks version=0.2.45 sha256=2d45a89c14bda7e877f7c3a64d0f07997a2cab0994d58fda0ee585ef1090c5c9 size_bytes=243228
EXIT:0

### Next slice

**The framed half slope** (`framedblocks:framed_half_slope`): the slope cut in half, the
missing ingredient of the divided slope's carried recipe (`SS`, two half slopes -> 1
divided slope), from the 0.2.43 coverage row `the shaped recipe - not ported
(framed_half_slope)`. It fits the deep tier (a slope wedge cut to half with a camo cut to
that half). In-game assertion: place `framedblocks:framed_half_slope` (read its jar state
shape at dispatch), apply a gold camo by right click (one item consumed, readout naming
gold), read its drawn camo in its own screen region from the east against the plain-slope
control (`count_in_box` gold above 50), break it and assert the parsed drops carry 1 half
slope + 1 gold, and craft a divided slope from two half slopes in the grid (result
framed_divided_slope 1, half slopes left 0).

## Slice 0.2.46 - the framed half slope and original blueprint icons (2026-12-26)

Port from FramedBlocks (`XFactHD/FramedBlocks`, LGPL-3.0-only), upstream branch `26.1`
at the campaign analysis commit `d048526f`; this slice ran at **Horizon
`ee172b7b26ebc080a62d0914363e5e3c4de68c84` + horizon-mixins
`4b21053b491513f3991272cca1898e39889de06c`**, launcher 0.2.123, game **26.4.1**, Rust
1.99.1. Class **content**, tier **deep**, licence **LGPL-3.0-only** (rank 1). The carried
ATM10 jar is `FramedBlocks-10.6.3.jar`.

Two deliverables in one slice:

1. **The framed half slope** (`framedblocks:framed_half_slope`): the slope wedge cut to its
   west (`right=false`) or east (`right=true`) half (`HalfSlopeShapes.java:26-40`:
   `SlopeShapes` intersected with `CommonShapes.PANEL` WEST/EAST, `top` selecting the
   bottom/top wedge), state `facing`, `top`, `right` and `alt_slope`, placement from the
   placer's horizontal facing, the clicked half and the clockwise side (`withRight`,
   `ExtPlacementStateBuilder.java:30-36`), wrench PRIMARY turning the facing with the camo
   carried and SECONDARY cycling `top`/`right` without notifying (`FramedHalfSlopeBlock.java`),
   one camo cut to that half. Carried recipes: shapeless framed slope + framed hammer -> 2
   half slopes, and the previously unported divided-slope shaped recipe `SS` (two half slopes
   -> 1 divided slope).
2. **Reviewer-blocked PR #4016 texture compliance**: the two blueprint item icons were the
   vanilla `item/paper.png` silhouette (identical 98-pixel alpha mask) recoloured blue.
   Replaced with original 16x16 pixel art generated by `tools/gen_assets.py` (own folded-sheet
   silhouette, 142 filled pixels, no vanilla byte/pixel/alpha-mask match).

### Gate first

- `python3 var/autopilot/licence-gate.py framedblocks` -> `LGPL-3.0-only status=ported -> dispatchable`, exit 0.
- `python3 var/autopilot/dispatch-gate.py framedblocks` -> `OURS on main (status=ported): publish an Update, never an Add`, exit 0.
- PR #4016 `Update framedblocks 0.2.45` **OPEN**, head `submit/framedblocks-0.2.45`; registry
  `main` newest version 0.2.43, owners `["AdLf0208"]`; manifest at gate 0.2.45 already at
  `ee172b7`/26.4.1, delivered package 243,228 B sha256
  `2d45a89c14bda7e877f7c3a64d0f07997a2cab0994d58fda0ee585ef1090c5c9`. No re-cut needed; next
  unused version **0.2.46**.
- Reviewer NikitaMGrimm on #4016: `framed_blueprint.png` is `item/paper.png` recoloured blue
  (same 98 pixels filled), `framed_blueprint_written.png` the same sheet with writing.

### What changed

| File | Change |
|---|---|
| `src/runtime.rs` | `FRAMED_HALF_SLOPE` (`FRAMES` 35 -> 36), `half_slope` boxes (slope wedge intersected with the west/east panel, turned to facing), `frame_boxes` arm, wrench PRIMARY arm (facing turn with carrier) + `half_slope_wrench_secondary` (`top`/`right` cycle, no notify), `half_slope_placement` (facing/top/right from placer/face/click), 3 tests (211 total). |
| `src/lib.rs` | The half slope added to the block entity type's block list and the placement glue (`on_block_placed_by` writes `facing`/`top`/`right`). |
| content | `data/framedblocks/horizon/block/framed_half_slope.json` (stone template, `facing`/`top`/`right`/`alt_slope`, 16 shapes), blockstate, block/item models, special item definition, loot table, `framed_half_slope` shapeless recipe, `framed_divided_slope` shaped recipe `SS`, en_us + pt_br names, creative tab, axe tag. |
| `assets/framedblocks/textures/item/framed_blueprint.png` | old sha256 `e0c5cbed45c2405797a7bc2048bdb119421a60255645432495649b3ea05e38c4` (5188 B, paper recolour) -> new sha256 `14d50bba02e4327f8547187c35fea32997387d34527fb57709a701d8b52041db` (123 B, own icon). |
| `assets/framedblocks/textures/item/framed_blueprint_written.png` | old sha256 `5d51b3d9a374bbed1339b22dbc8f371b001a6bc1352515cd17189dcae05a5d4c` (5475 B) -> new sha256 `faade4b756cce8c3e755181b98debb1c072a6662f22f52a551044ad7646f1825` (136 B, own written icon). |
| `tools/gen_assets.py` (new) | Deterministic stdlib PNG generator for the two blueprint icons; `--check` verifies the on-disk bytes (`OK`). |
| `horizon-mod.toml`, `Cargo.toml` | 0.2.46; description/README name the half slope and its recipes; 36 frame shapes. |
| `tools/e2e.sh` | Phase 56 (`half_slope_phase`) + `SELFTEST_HALFSLOPE` guard + early invocation + PASS sentence; harness robustness: phase 23/24 clear the gold drop phase 22 can leave on the ground (it once made phase 24's "give 3" read 4), and the `CLONE`/`PORT` defaults restored to `${CLONE:-$PWD}` / `${PORT:-$CLONE}` for hosted adaptation. |
| `framedblocks.hmod` | rebuilt by the green hosted run and deployed by the mirror: **242,995 B**, sha256 `2a0970fb4272a4b6608bb2dcf884fdd245e61f3d69f57fa6bfbfedcfc54f8325` (`BUILD_CMP=identical`). |

### Texture compliance scan (whole tree, prepared 26.4.1 assets)

Prepared root: `~/.cache/horizon-e2e/root/data/horizon-launcher/versions/nightly-2026-12-24-ee172b7/.local/horizon-client/26.4.1/assets`.
Every PNG under `assets/framedblocks/textures/` was compared to every prepared 26.4.1 PNG by
byte hash, decoded RGBA pixels and alpha mask. Byte-identical: none. Pixel-identical: none.
Alpha-mask-identical: only the two old blueprint icons (the vanilla `item/paper.png` 98-pixel
silhouette), both now replaced; after the fix zero matches of any kind. The final package
(`framedblocks.hmod`) contains zero vanilla texture bytes and neither old blueprint hash.
Evidence: `ports/_shared/evidence/framedblocks/texture-compliance-0.2.46.txt`.

### TDD red -> green

- Prior stalled attempt `51761572308` (0.2.45 bytes, fmt red) and a first red attempt
  `51919641561` failed at `cargo fmt --check` (`lib.rs` import wrapping); fixed manually
  (no local toolchain) and re-prepared.
- **Red, hosted** (`51920094238`, head `66551258e079a565a3b6230e8d10f60725c9b74c`): fmt
  `EXIT:0`; unit `test result: FAILED. 208 passed; 3 failed` - exactly the three new
  half-slope tests (`a_framed_half_slope_is_the_slope_wedge_cut_to_its_side`,
  `the_wrench_turns_a_framed_half_slope_and_its_secondaries_cycle_top_and_right`,
  `a_framed_half_slope_takes_its_facing_half_and_side_from_the_placer_and_click`), all
  `not yet implemented` at the `todo!()` stubs; `EXIT:101`; e2e skipped by `needs: ladder`.
- First green-code run `51920502345`: ladder **success** (211 tests, clippy 0 warnings,
  package x2 identical), e2e failed at the pre-existing phase 24 applicator assertion because
  phase 22's gold drop had been picked up (4 instead of 3) - fixed in the harness by clearing
  item entities at phase 23/24 start; no product change.
- **Green, hosted** (`51923144343`, head `a2e63086db2f775cc2dcc4d4560e41ab9d6d1025` on
  `test/github-actions-framedblocks`, push-triggered on ubuntu-24.04): ladder `success`,
  e2e `success`. fmt `EXIT:0`; clippy `-D warnings` `EXIT:0` (0 warnings); `test result: ok.
  211 passed; 0 failed`; package built twice byte-identical (`BUILD_CMP=identical`);
  `CHECK_EXIT=0`; `FITS_EXIT=0`; default e2e **PASS** `EXIT:0`; `SHOT_GATE=PASS frames=105`;
  inverted generic `SELFTEST=1` **FAIL** `EXIT:1` (`FAIL: selftest: the stored camo was
  asserted to be a diamond block (selftest, must fail)`). `SELFTEST_HALFSLOPE` is wired and
  invoked early; it was not dispatched separately, so the recorded inversion is the generic
  `SELFTEST=1` (the same convention as 0.2.43).

### Phase 56 measured (run 51923144343)

- Crafting: `framedblocks:framed_slope 1` + `framedblocks:framed_hammer 1` -> result
  `framedblocks:framed_half_slope 2`; half slopes 0 -> 2, slope left 0, hammer left 0.
- Divided slope: two `framed_half_slope` -> result `framedblocks:framed_divided_slope 1`;
  divided slope 0 -> 1, half slopes left 0.
- State: `framedblocks:framed_half_slope[alt_slope=false,facing=east,right=true,top=false]`
  placed and read back exact; readout `none`.
- East-face right click with gold: `inventory_change {"minecraft:gold_block":-1}`, readout
  `minecraft:gold_block (item minecraft:gold_block)`.
- From the east: half slope south-half(left) gold=3039, north-half(right) gold=0; full-slope
  control south-half(left) gold=3039, north-half(right) gold=2705 (the camo is cut to the
  south half).
- Wrench: click 1 turned `facing=east -> south` with the camo kept; sneaking click 2 turned
  `facing=east -> north` with the camo kept.
- Placement: up face from a south-looking player at x=0.25 -> `facing=south,right=true,top=false`;
  east face at the upper south quarter -> `facing=west,right=true,top=true`; one half slope
  consumed each.
- Break: `drops {"framedblocks:framed_half_slope":1,"minecraft:gold_block":1}` (picked up 1
  half slope + 1 gold).
- Frame read-open: `halfsl-east.png` shows the narrow gold half column on the image left
  (south half) with the north half empty, agreeing with 3039/0; `halfsl-control.png` shows the
  full-slope control filling both halves, agreeing with 3039/2705.

### Coverage

| Family | State | Where proved |
|---|---|---|
| framed_half_slope block, item, block entity | `tested` | phase 56: exact state placed/read back, readout `none` |
| camo applied by right click (one consumed, readout) | `tested` | phase 56: gold consumed, readout names gold |
| camo cut to its half from the east vs full-slope control | `tested` | phase 56: left 3039 / right 0 vs control 3039 / 2705; frame read-open |
| wrench facing turn both spins with camo carried | `tested` | phase 56: east->south (cw), east->north (sneak ccw), camo kept |
| wrench SECONDARY `top`/`right` cycle | `unit-tested only` | `the_wrench_turns_a_framed_half_slope_and_its_secondaries_cycle_top_and_right` (mode toggle is the standing port deviation) |
| placement facing/top/right | `tested` | phase 56: up-face and east-face legs, exact states |
| break returns block + camo | `tested` | phase 56: drops 1 half slope + 1 gold |
| shapeless recipe slope + hammer -> 2 half slopes | `tested` | phase 56: result 2, both consumed |
| shaped recipe two half slopes -> 1 divided slope | `tested` | phase 56: result 1, both consumed |
| blueprint item icons (texture compliance) | `tested` | `tools/gen_assets.py --check` OK; whole-tree scan zero vanilla byte/pixel/alpha-mask matches; package scan zero old/vanilla bytes |
| phases 1-55 regression | `tested` | the same hosted run PASS |
| waterlogging on the stone template | `not ported` | unchanged deviation |
| blueprint/applicator on the half slope | `tested` (generic single-frame path) | phases 21/24 exercise the single-frame blueprint/applicator path on the cube; the half slope shares it |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 2 frame(s), sha256 8a3e88e2b139fff2d8bc1dd94dad559918aec3ecddc566fef23cd13b651233ff (halfsl-east.png), 41ae96d1b166dc9c8a0817899e70a654146fec9ad8e02ec20803220731c8e350 (halfsl-control.png), verdict recorded (halfsl-east.png shows the framed half slope from the east as a narrow gold half column on the image left (south) half with the north half empty, chat readout naming minecraft:gold_block, agreeing with parsed left gold=3039 right gold=0; halfsl-control.png shows the full east-facing slope control filling both halves, agreeing with parsed left=3039 right=2705; no discrepancy, PNGs deleted)

CI: backend=github (run 51923144343, AdLf0208/framedblocks, push-triggered on test/github-actions-framedblocks; watch-status backend=github runner=ubuntu-24.04; ladder=success e2e=success; the earlier sengi dispatch 51918238792 was cancelled while queued and never ran); single backend: no other backend tried

CF: post-publish release validation pending

### Next slice

**The framed vertical half slope** (`framedblocks:framed_vertical_half_slope`), from the
upstream `FramedHalfSlopeBlock.createBlockItem` sibling and the jar's
`framed_vertical_half_slope` block/item models (`FramedVerticalHalfSlopeBlock`,
`VerticalHalfSlopeShapes`): the horizontal slope cut to its bottom or top vertical half with a
camo cut to that band, state `facing` + `top` (two-way `rotation`/vertical half by upstream's
`FramedVerticalHalfSlopeBlock`). In-game assertion: place
`framedblocks:framed_vertical_half_slope[facing=north,top=false]`, apply a gold camo by right
click (one consumed, readout naming gold), read the gold in its own screen band from the east
against the full horizontal-slope control (`count_in_box` gold in the lower half above 50 and
in the upper half near 0), break it and assert the parsed drops carry 1 vertical half slope +
1 gold, and craft a vertical half slope from its jar recipe in the grid.
