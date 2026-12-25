# Content carried by framedblocks

The package is one flat `.hmod` (mod API 0.2): a native `src/` half and a
carried `assets/` + `data/` half for the ATM10 jar's FramedBlocks 10.6.3
(upstream `XFactHD/FramedBlocks`, LGPL-3.0-only).

## Native (`src/`)

| File | What it holds |
|---|---|
| `src/lib.rs` | the one `impl Hooks`, the frame's `BlockEntityPart`/`BlockPart`/`ItemPart`, the camo read/write, the per-part double-block routing and drawing, the wrench/screwdriver/blueprint/applicator clicks |
| `src/runtime.rs` | the pure rules: frame box tables, camo decisions, double-block part rules, wrench rules, placement rules, and their unit tests |
| `src/camo_state.rs` | the pure parser of a stored camo state string and its tests |

## Assets (`assets/framedblocks/`)

| Tree | Entries |
|---|---|
| `blockstates/` | one blockstate per shipped frame (the frame's own model is empty; the block entity renderer draws) |
| `models/block/` | the frame models: the framed cube, the wedge/panel/column/socket shapes and the double blocks' full-cube models |
| `models/item/` | one item model per frame (the block model as its base) |
| `items/` | the item definitions: the frame items' special `framedblocks:camo` model and the tools' plain models |
| `lang/` | `en_us.json` and `pt_br.json` |
| `textures/` | `block/framed_block.png`, `block/slime_frame.png`, `block/redstone_frame.png`, `item/*` (the carried upstream art, LGPL) |

## Data (`data/`)

| Tree | Entries |
|---|---|
| `framedblocks/horizon/block/` | one declaration per frame: template, state properties, shapes, hardness/sounds |
| `framedblocks/horizon/item/` | item declarations where the template's own item is not enough |
| `framedblocks/horizon/creative_tab/` | the FramedBlocks tab and its item order |
| `framedblocks/loot_table/blocks/` | one self-drop table per frame |
| `framedblocks/recipe/` | the carried crafting recipes (frames, tools, double blocks, panel conversions) |
| `minecraft/tags/block/mineable/axe.json` | every frame in the axe tag |

The two licence files (`LICENSE`, `LICENSE-NOTICE.md`) travel inside the
package with this content; the ATM10 jar is the evidence it was carried from.
