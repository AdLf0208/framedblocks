# FramedBlocks for Horizon

A native Horizon port of [FramedBlocks](https://github.com/XFactHD/FramedBlocks)
(LGPL-3.0-only): **26 frame shapes** whose camo is a real block **state**. Each
frame's block entity stores another block's state, the client draws that state
cut to the frame's own shape, and the interaction, removal and drop rules follow
the frame.

Upstream was read for behaviour only; this is a clean-room Rust rewrite. The
port is LGPL-3.0-only like the original: the full licence text and the complete
corresponding source travel with it, and it is published to
`horizon-rust/horizon-mods` under that licence.

## What it does

- Frames: cube, slab, stairs, fence, fence gate, bouncy cube, redstone block,
  slope, slope panel, extended slope panel, panel, centered panel, double panel,
  corner pillar, pillar, post, slab corner, half pillar, slab edge, threeway
  corner pillar, pillar socket, split pillar socket, double slope, double stairs,
  vertical double stairs and vertical stairs.
- Right click with any block item → that block's default state becomes the camo
  (one item in survival, none in creative); a camo whose block has no model of
  its own (a chest, a bed, a sign) draws the frame instead of vanishing.
- Right click with `framedblocks:framed_hammer` → the camo comes off and its item
  goes back to the player (kept when there is no room).
- Place a frame with a block item in the off hand → it becomes the camo.
- Break the frame → the frame and the camo item drop (by hand, blast, mob, or a
  level-side break).
- The camo is in the block entity's saved compound, so it survives save and
  reopen.
- `/framedblocks camo <x> <y> <z>` reads the stored state and item back from the
  server; `/framedblocks camo <x> <y> <z> <state>` stores a state
  (`minecraft:grass_block[snowy=true]`, `/setblock`'s syntax) for operators. A
  property the block does not have is refused and the stored camo stays.
- Double blocks (double panel, split pillar socket, double slope, double stairs,
  vertical double stairs) carry one camo per part, each cut to its own part.
- Tools: the framed wrench turns a frame (sneak turns it back), the framed
  screwdriver cycles a camo's facing or axis, the framed blueprint copies and
  stamps a camo, and the camo applicator stores camo stacks in its menu and
  stamps them on empty frames. A camo'd framed item previews its camo in the
  inventory and hand, and the bouncy/redstone cubes wear their corner-mark
  overlay over a camo.

## Not in this slice

The remaining upstream shapes (doors, the other double blocks, …), the frame
flags (`alt`, `reinforced`, `solid_bg`), glowstone/intangible/emissive modifiers,
apply/remove sounds and particles, a camo block with its own animated block
entity model, and the wrench mode toggle. Waterlogging stays the template's
where upstream removes it. The full gap list, with the reason for each, is in
[notes.md](notes.md#deviations-and-gaps); the pin probe is in
[FINDINGS.md](FINDINGS.md).

## Build, check and test (hosted)

The slice pipeline runs in the author repository's GitHub Actions workflow on
`test/github-actions-<mod>`:

```sh
ports/tools/gh-slice.sh prepare framedblocks    # branch + adapted workflow
ports/tools/gh-slice.sh dispatch framedblocks   # ROUTE_DECISION + RUN_ID
ports/tools/gh-slice.sh watch-bg framedblocks <run-id>
ports/tools/gh-slice.sh await framedblocks <run-id>
ports/tools/gh-slice.sh mirror framedblocks <run-id>   # logs + shots + delivered .hmod
```

The workflow runs `cargo fmt --check`, the unit tests, `cargo clippy -D warnings`,
the package build twice (byte-identical) with `cargo horizon-mod check` and
`fits`, then `tools/e2e.sh` in a launcher-built offscreen game plus the inverted
`SELFTEST` leg. No local cargo is run on the development host. The `.hmod` is
`framedblocks.hmod` in the port root, deployed by the mirror.
