#!/usr/bin/env bash
# In-game check for FramedBlocks' camo: a framed cube whose block entity stores
# another block and whose client renderer draws that block in the frame's place.
#
# STATUS (2026-11-21): this scenario needs a game built by the launcher with this
# flat SDK package (`ports/tools/gh-slice.sh (hosted) framedblocks` does the build and
# the run), because a native mod is compiled into `horizon-client`. The prepared 26.3
# resources and `jq` are needed too. The flat package carries `assets/` and `data/`
# inside itself; `CONTROL_GAME` (the same Nightly without the package) is the control
# leg, because nothing of this mod then exists in the game.
#
# Scene: creative launch (safe teleport), a 5x5 stone platform at y=199 high in
# the Overworld, the frame at (100,200,100), the player at (100,200,102), then
# survival for the item accounting. `--offscreen` so screenshots work.
#
# Checks:
#   1. The placed frame draws its own texture; the central crop has no camo
#      colour. Its blockstate model is empty, so only the block entity renderer
#      can put pixels there.
#   2. `/framedblocks camo 100 200 100` reads `none` from the block entity.
#   3. A right click with a gold block applies the camo, consumes one gold
#      block, the readout names `minecraft:gold_block`, and the client draws
#      the gold block's model instead of the frame.
#   4. Breaking the frame drops the frame and the gold block.
#   5. The framed hammer removes a second camo, the gold block comes back, the
#      readout says `none`, and breaking then drops no gold.
#   6. A frame with no camo drops no camo item (control).
#   7. `/framedblocks camo <x> <y> <z> <state>` stores a **state**: a grass block camo
#      reads `minecraft:grass_block[snowy=false]` and draws no snow, the same block
#      with `snowy=true` reads that state and draws snow, a property the block does not
#      have is refused without touching the stored camo, and a break drops the state's
#      item. The snow is the proof the renderer uses the stored properties: the two
#      screenshots are the same scene and differ only in the state's `snowy`.
#   8. The carried recipes craft: planks + sticks in the frame pattern give 4 frames
#      (and consume them), then frames + sticks in the hammer pattern give a hammer.
#   9. The four new shapes (slab, stairs, fence, fence gate): each frame's block entity
#      exists on its vanilla-shape template, stores a gold camo, and the client draws the
#      camo cut to the frame's own boxes — gold pixels well above zero yet well below the
#      full cube's, so a full-cube draw fails. Breaking drops frame + camo, and a double
#      slab drops two framed slabs.
#  10. A camo whose block model draws nothing (a chest: its block entity draws it) falls
#      back to the frame's own texture instead of vanishing.
#  11. The four new carried recipes craft with their declared patterns and counts.
#  12. Connected fence bars and the corner stair step draw where the state names:
#      a fence with north+east connections (two bars each, from `frame_boxes`)
#      beats the post-only wide-crop gold count from the south AND from the east
#      (so each bar direction is proven, not just their sum), and an outer_left
#      east stair's step lands in the north-east part of the block while its
#      mirror (outer_right) lands south-east and a straight stair fills both.
#  13. The remaining drawn shapes draw where their states name: an inner_left
#      east bottom stair's added north-west quarter raises the NW quadrant over
#      outer_left's base-top-only NW, a top-half straight east stair's full-width
#      top slab raises the NW quadrant over the bottom-half straight's (its east
#      top/front geometry is identical in both halves, so NE/SE are printed
#      against the bottom-half control at the same viewpoint), and the fence's
#      south and west bars beat post-only wide gold from the perpendicular
#      viewpoints that see them sideways (the opposite viewpoints, where a
#      2-texel bar sits centred behind the 4-texel post, are printed too).
#  14. The last unit-tested-only shapes draw where their states name: an
#      inner_right east bottom stair's added south-west quarter raises the
#      far box over outer_right's from the north (the same 1.4x step-quarter
#      derivation as phases 12-13, mirrored -- from the south the near
#      quarter is gold-on-gold and carries no count differential), a
#      fence gate facing south with open=true shows its leaves at the side
#      posts instead of the closed gate's centre bars (centre-band region
#      differential from the south), and in_wall=true sinks the gate's top
#      edge by 3 texels against the closed non-wall control (measured
#      topmost-gold pixel-row differential at the same verified viewpoint).
#  15. An explosion break returns the camo beside the frame: a camo'd framed
#      cube detonated by primed TNT drops the frame and the camo item (parsed
#      from the ground item entities), an uncamo'd frame drops only the frame,
#      and the player-break return proven above is unchanged.
#  16. A level-side break (/setblock destroy) returns the camo beside the frame.
#  17. A mob break returns the camo beside the frame: a hurt summoned wither
#      breaks the camo'd framed cube through its block-break (not a skull or
#      charge blast -- a summoned wither never charges, and an explosion would
#      already return the camo on 0.2.5) inside a bedrock enclosure, and the
#      ground drops are the frame and the camo item; an uncamo'd frame drops
#      only the frame.
#  18. The marked special cubes (framed bouncy cube, framed redstone block): each
#      carries a block entity, stores a gold camo, and draws the camo with its aux
#      frame model over it — slime-green (bouncy) or redstone-red corner ticks at
#      the face edges in the wide crop while the centre stays gold, and no ticks
#      on the uncamo'd cube. The plain framed_cube and the slab gold controls from
#      the same aim show no such ticks. Both new recipes craft in the grid.
#  19. A camo'd framed item previews its camo in the hotbar: a framed cube
#      carrying a gold camo in its `minecraft:custom_data` component renders
#      gold in its hotbar cell (not the frame lattice), an uncamo'd framed
#      cube draws the frame, a camo'd bouncy cube wears its slime ticks over
#      the gold, and placing the camo'd item puts the camo on the frame
#      (breaking it then returns frame + camo item once).
#  21. The framed blueprint copies a frame's block + camo and stamps it on
#      another frame: its recipe crafts (4 framed cubes + paper consumed), a
#      blank blueprint click leaves a camo'd frame untouched, a sneaking click
#      on a gold-camo'd framed_stairs copies it (the held item draws the
#      written model), a plain click on an empty framed_cube stamps the gold
#      camo (readout + drawn gold), a sneak-use in air clears the copy (a
#      later click stamps nothing), and copying an uncamo'd frame then
#      applying clears a gold camo.
#  24. The camo applicator: its recipe crafts (iron x6, hammer, redstone block
#      and a chest consumed), a blank applicator click leaves an empty frame
#      untouched, loading 3 camo blocks through its sneak-opened menu moves
#      them into the applicator (parsed held components, inventory emptied),
#      applying to the empty frame stamps the camo and takes exactly 1 from
#      inside (held components 3 -> 2, applicator itself kept), and clicking
#      the menu slot withdraws the exact remainder to the inventory.
#  25. The framed slope: its recipe crafts (3 framed cubes -> 3 slopes), a
#      south-facing bottom slope stores a gold camo by right click (one item
#      consumed, readout parsed) and draws it cut to the wedge — from the
#      east the high (south) side's upper region is gold while the low
#      (north) side's upper region is not, against a plain gold cube from
#      the same viewpoint filling both — and a break drops slope + camo.
#  26. The framed slope panel: its recipe crafts (3 framed slopes -> 6
#      panels), a south-facing up/back panel stores a gold camo by right
#      click (one item consumed, readout parsed) and draws it cut to half
#      the slope's depth — from the east the tall south quarter is gold
#      while both north regions (upper and lower) are empty, against the
#      full framed slope from the same viewpoint whose bottom band spans
#      the whole depth so its lower-north region is gold too — and a break
#      drops panel + camo.
#  27. The framed extended slope panel: a south-facing up extended panel
#      stores a gold camo by right click (one item consumed, readout
#      parsed) and draws it cut to its three bands — from the east its
#      bottom band spans the whole depth so the lower-north region is
#      gold too, against the plain slope panel from the same viewpoint
#      whose north half is empty — and a break drops panel + camo. (Its
#      jar recipe leg is phase 28, now that framed_panel ships.)
#  28. The framed panel: its recipe crafts (3 framed cubes -> 6 panels,
#      ingredients consumed), a south-facing panel stores a gold camo by
#      right click (one item consumed, readout parsed) and draws it cut
#      to its half depth — from the east its south half is gold in both
#      regions while both north regions (upper and lower) are empty,
#      against the plain gold cube from the same viewpoint filling all —
#      and a break drops panel + camo. The panel then crafts the framed
#      extended slope panel (PS -> 1, gate P7 unblocked in game).
#  29. The framed double panel: its recipe crafts (FF -> 1, ingredients
#      consumed), a south-facing double panel stores a gold camo on EACH
#      half by right clicks on its south face (first) and its north face
#      (second), one item consumed each (readout parsed both), and draws
#      both cut to their halves - from the east the upper pair fills like
#      a full cube, against the single framed panel from the same
#      viewpoint whose north half is empty - a break drops two framed
#      panels plus both camos, and placing a panel into a panel's inner
#      face replaces it with the double panel (one panel consumed, the
#      first camo kept, the second empty).
#  32. The blueprint stamp consumes its camo item (PR #1946 item 5): in
#      survival a stamp takes exactly one matching camo item from the
#      inventory (parsed before/after), a survival stamp with none held is
#      refused (readout stays none, frame unchanged), and a creative stamp
#      consumes nothing.
#  34. The framed slab corner: its shaped recipe crafts (FF/FF, 4 framed
#      slabs -> 8 corners, ingredients consumed parsed), a south-facing
#      upper slab corner stores gold by right click (one consumed,
#      readout parsed) and draws it cut to the SE upper quarter from
#      the east (up-north empty against the framed slab control whose
#      north half is gold), a player placement takes its facing and
#      half from the clicked quarter (up face SE -> south,false; east
#      face north-half upper -> north,true), the wrench PRIMARY turns
#      its facing with the carrier notified, and a break drops corner
#      plus camo.
#  35. The framed half pillar: its shapeless recipe crafts (1 framed
#      slab corner -> 1 half pillar, and back, ingredients consumed
#      parsed), a south-facing half pillar stores gold by right click
#      (one consumed, readout parsed) and draws it cut to its half
#      toward facing from the east (both depth halves partly gold
#      against the south corner-pillar control whose north half is
#      empty), a player placement takes the opposite of the clicked
#      face as its facing (east face -> west; up face -> down), the
#      wrench cycles its six-direction facing with the camo carrier
#      never rotating, and a break drops half pillar plus camo.
#  36. The framed slab edge: its shaped recipe crafts (FFF, 3 framed
#      slabs -> 6 edges, ingredients consumed parsed), a south-facing
#      upper slab edge stores gold by right click (one consumed,
#      readout parsed) and draws it cut to its south half band from
#      the east (up-north empty against the slab-corner control whose
#      quarter is narrower), a player placement takes the placer's
#      horizontal facing and the clicked half (up face from the north
#      -> south,false; east face upper -> west,true), the wrench
#      PRIMARY turns its facing with the carrier notified, and a
#      break drops edge plus camo.
#  22. Save, quit, reopen: the block entity still reads the camo and draws it.
#  23. The camo write command is operator-only (PR #1946 review item 5): the
#      readout stays level 0, the write form needs permission 2, and a camo
#      patch onto a foreign block entity (a chest) is refused by kind. The
#      low-permission caller is a LAN guest at level 0 (`lan open 0`): the
#      integrated world's owner keeps level 4 whatever `/deop` says (measured
#      in other ports), so no deop probe is used. The same guest runs the
#      readout first, so its write refusal proves the gate, not a dead guest.
#  44. The framed centered panel: panel + hammer craft it (and back, both
#      ingredients consumed, result parsed), the placed north state stores
#      gold by right click (one consumed, readout parsed) and cycles
#      north <-> east with the wrench in both spins without touching its
#      camo, and from the east its gold band fills both image halves while
#      the framed-panel control's fills only the north half (both below the
#      cube's un-cut count), and a break drops centered panel + camo.
#  45. The framed centered slab: slab + hammer craft it (and back, both
#      ingredients consumed, result parsed), the placed (property-less)
#      state stores gold by right click (one consumed, readout parsed) and
#      from the east its bright top face (the only face the gold predicate
#      sees from above) lies wholly above the image middle - the band's top
#      plane is a quarter block over the centre plane - while a bottom-slab
#      control's top face IS the centre plane and reaches below it, and a
#      break drops centered slab + camo.
#  46. From below (the mirror of 45): with a floor opening and a below-the-block
#      viewpoint looking up at the block centre, the centered slab's bottom
#      face (y=4, nearer the eye) projects a larger square than
#      framed_slab[type=top]'s (y=8, the centre plane itself), measured as the
#      camo's highest row: ~18% of the image against the top slab's ~23%. The
#      bottom face is shaded below the `gold` predicate, so the extent, not a
#      colour count, is the discriminator (recorded in the phase's comment).
#  47. A frame placed into a water source holds it (`waterlogged=true`, read
#      back from the block state) and one placed in air does not; its camo
#      still applies and the hammer still returns it while waterlogged; the
#      double stairs, whose upstream block removes WATERLOGGED, reads false
#      even when placed into water (the port clears the kept template value).
#  48. The framed double slab: crafts from two framed slabs in a column (both
#      consumed), carries one camo per half (gold on the bottom face, diamond
#      on the top face, both read back), and from the east draws gold only
#      below the image middle and diamond only above (hue counts: the east
#      face is lit at ~0.5), dropping two framed slabs plus both camos on a
#      break.
#  49. The framed adjustable double slab: carries one camo per part (gold on
#      the bottom face, diamond on the top face, both read back), its split
#      height (default 8, read from the block entity) is moved one texel up by
#      a hammer left click on the bottom face - the readout keeps both camos,
#      the stored height reads 9, and from the east the gold/cyan boundary
#      moves up (gold grows in the band above the centre) - and a break drops
#      the block plus both camos. Its recipe is not carried: the ingredient
#      framed_collapsible_block is not ported.
#  50. The framed collapsible block: a gold camo on a whole cube, then eight
#      hammer left clicks on its east face push all four vertex offsets in by
#      eight texels (the packed offsets read 270,600, the state names
#      nullable_face=east), and from the south the gold's east extent recedes
#      by over a quarter of the block while its west extent stays. The wrench
#      flips rotate_split_line, a break drops the block plus the camo, and
#      nine framed cubes craft four collapsible blocks.
#  51. The framed adjustable double panel: carries one camo per part (gold on
#      the first from the south face, diamond on the second from the north),
#      and from the east the split plane's image column sits mid-block. A
#      hammer left click on the south face moves the stored first_height 8 -> 9
#      without digging the block, the boundary column moves toward the facing
#      side, a break drops the block plus both camos, and two collapsible
#      blocks craft two adjustable double panels.
#  52. The framed divided panel (horizontal): one panel split into two camo
#      parts (gold on the lower from the bottom face, diamond on the upper from
#      the top face), read from the east as a gold-dominant lower half and a
#      cyan-dominant upper half with the boundary at the panel's centre, a
#      break drops the block plus both camos, and two framed slab edges craft
#      one divided panel.
#  53. The framed divided panel (vertical): one panel split by a vertical plane
#      into two camo parts (gold on the first from the north face, diamond on
#      the second from the south face, with facing=east), read from the east as
#      a gold-dominant right half and a cyan-dominant left half with the
#      boundary at the panel's centre, a break drops the block plus both
#      camos, and two framed corner pillars craft one divided panel (vertical).
#  54. The framed divided slab: one slab split along its facing into two camo
#      parts (gold on the first from its exposed south face, diamond on the
#      second from the north face), read from the east as a gold-dominant left
#      half and a cyan-dominant right half with the boundary at the slab's
#      centre, a break drops the block plus both camos, and two framed slab
#      edges craft one divided slab.
#  56. The framed half slope: its shapeless recipe crafts (1 framed slope + 1
#      framed hammer -> 2 half slopes, both consumed parsed), two half slopes
#      craft the divided slope (SS -> 1), an east-facing right/bottom half
#      slope stores gold by right click (one consumed, readout parsed) and
#      draws it cut to its south half from the east (left half gold, right
#      half empty against the full east-facing slope control filling both),
#      the wrench turns its facing in both spins without touching the camo,
#      placement takes the placer's facing and the clicked half/side (up face
#      -> south,right=true,top=false; east face upper -> west,right=true,
#      top=true), and a break drops half slope + camo.
#
# COUNTERFACTUAL=1 repeats the identical scenario with a diamond block and
# requires diamond, not gold: a renderer that ignored the stored camo, or one
# hard-coded to gold, fails one of the two runs.
#
# SELFTEST=1 flips the camo assertion to "minecraft:diamond_block" after a gold
# click, so the run must FAIL: the proof the assertion can fail.
# SELFTEST_STATE=1 asserts the stored state is `snowy=false` right after it was set to
# `snowy=true`, so the run must FAIL: the proof the state assertion can fail.
# SELFTEST_RECIPE=1 asserts the frame grid's result is a framed hammer, so the run must
# FAIL: the proof the recipe assertions read the grid's real result.
# SELFTEST_SHAPE=1 asserts the slab grid's result is framed stairs, so the run must FAIL.
# SELFTEST_VANISH=1 asserts a chest camo drew no frame texture, so the run must FAIL:
# the proof the vanish-fallback assertion can fail (the frame is drawn, not invisible).
# SELFTEST_CONNECTED=1 asserts the north+east fence stayed at the post-only count
# from the south, so the run must FAIL: the proof the phase-12 bar and corner
# region assertions can fail.
# SELFTEST_SHAPE2=1 asserts the inner_left stair's NW quadrant stayed below
# 1.4x outer_left's NW, so the run must FAIL: the proof the phase-13
# quadrant assertions can fail.
# SELFTEST_FENCEGATE=1 asserts the open gate's centre band kept at least
# 1.4x the closed gate's centre-band gold, so the run must FAIL: the proof
# the phase-14 gate-open region assertion can fail.
# SELFTEST_CAMOEXPLOSION=1 asserts the explosion dropped no camo item, so
# the run must FAIL: the proof the phase-15 explosion-drop assertion can fail.
# SELFTEST_LEVELBREAK=1 asserts the /setblock destroy dropped no camo item,
# so the run must FAIL: the proof the phase-16 level-break assertion can fail.
# SELFTEST_MOBBREAK=1 asserts the wither's block break dropped no camo item,
# so the run must FAIL: the proof the phase-17 mob-break assertion can fail.
# SELFTEST_MARKED=1 asserts the bouncy cube's gold camo wore no slime corner
# ticks, so the run must FAIL: the proof the phase-18 marked-overlay assertion
# can fail.
#
# The screenshot check is fail-capable: a block entity renderer that never runs
# leaves the frame invisible (no brown), and one that draws nothing for a camo
# leaves no gold/cyan. The readout is the server's block entity, so a camo that
# only lived in the renderer would still fail.
set -euo pipefail
# With `set -e`, a command whose reply is redirected exits silently: keep the
# last command and its line so cleanup can name it in the transcript.
E2E_LAST=
E2E_LAST_LINE=
trap 'E2E_LAST=$BASH_COMMAND; E2E_LAST_LINE=${BASH_LINENO[0]}' DEBUG

CLONE=${CLONE:-$PWD}
PORT=${PORT:-$CLONE}
# The pixel counters need Pillow. A hosted image can put an interpreter
# without Pillow first on PATH (measured on CircleCI: python3 is 3.15.2)
# while the distro python that `python3-pil` installs into has it, so pick
# the first interpreter that can import PIL.
PIL_PYTHON=python3
if ! "$PIL_PYTHON" -c 'import PIL' >/dev/null 2>&1; then
    for _py in /usr/bin/python3 /usr/local/bin/python3; do
        if [ -x "$_py" ] && "$_py" -c 'import PIL' >/dev/null 2>&1; then
            PIL_PYTHON=$_py
            break
        fi
    done
fi
# A launcher-built game carries the mod; the control binary is the campaign's
# shared one, published at `ports/_shared/bin/horizon-ee172b7/` for this pin
# (`ports/tools/shared-bin.sh env`); point CTL elsewhere only at a `horizon-ctl`
# built from the same build as GAME.
CTL=${CTL:-$CLONE/ports/_shared/bin/horizon-ee172b7/horizon-ctl}
GAME=${GAME:-$PORT/target/horizon-cargo/fast/horizon-client}
RES=${RES:-${HORIZON_RES:-/home/adlf/.cache/horizon-e2e/root/data/horizon-launcher/versions/nightly-2026-12-24-ee172b7/.local/horizon-client/26.4.1}}
SOCK=${SOCK:-/tmp/opencode/framedblocks-e2e.sock}
GSOCK=${GSOCK:-/tmp/opencode/framedblocks-e2e-guest.sock}
COUNTERFACTUAL=${COUNTERFACTUAL:-0}
SKIP_RELOAD=${SKIP_RELOAD:-0}
# SELFTEST=1 asserts the applied camo is a diamond block while gold was clicked,
# so the run must FAIL: the proof the camo assertion can fail.
SELFTEST=${SELFTEST:-0}
# SELFTEST_STATE=1 asserts the frame's state is the *default* one right after the command
# stored `snowy=true`, so the run must FAIL: the proof the state assertion can fail.
SELFTEST_STATE=${SELFTEST_STATE:-0}
# SELFTEST_RECIPE=1 asserts the frame pattern's result is a framed hammer, so the run must
# FAIL: the proof the recipe assertions read the grid's real result.
SELFTEST_RECIPE=${SELFTEST_RECIPE:-0}
# SELFTEST_SHAPE=1 asserts the slab recipe gives framed stairs, so the run must FAIL.
SELFTEST_SHAPE=${SELFTEST_SHAPE:-0}
# SELFTEST_VANISH=1 asserts a chest camo drew no frame texture, so the run must FAIL.
SELFTEST_VANISH=${SELFTEST_VANISH:-0}
# SELFTEST_CONNECTED=1 asserts the connected fence stayed at the post-only count
# from the south, so the run must FAIL: the proof the connected-bar assertion
# (and the corner-region one above it) can fail.
SELFTEST_CONNECTED=${SELFTEST_CONNECTED:-0}
# SELFTEST_SHAPE2=1 asserts the inner_left NW quadrant stayed under 1.4x
# outer_left's NW, so the run must FAIL: the proof the phase-13 quadrant
# assertions can fail.
SELFTEST_SHAPE2=${SELFTEST_SHAPE2:-0}
# SELFTEST_FENCEGATE=1 asserts the open gate's centre band stayed at or
# above 1.4x the closed gate's, so the run must FAIL: the proof the
# phase-14 gate-open region assertion can fail.
SELFTEST_FENCEGATE=${SELFTEST_FENCEGATE:-0}
# SELFTEST_CAMOEXPLOSION=1 asserts the explosion dropped no camo item, so the
# run must FAIL: the proof the phase-15 explosion-drop assertion can fail.
SELFTEST_CAMOEXPLOSION=${SELFTEST_CAMOEXPLOSION:-0}
# SELFTEST_LEVELBREAK=1 asserts the setblock-destroy dropped no camo item, so
# the run must FAIL: the proof the phase-16 level-break assertion can fail.
SELFTEST_LEVELBREAK=${SELFTEST_LEVELBREAK:-0}
# SELFTEST_MOBBREAK=1 asserts the wither's block break dropped no camo item, so
# the run must FAIL: the proof the phase-17 mob-break assertion can fail.
SELFTEST_MOBBREAK=${SELFTEST_MOBBREAK:-0}
# SELFTEST_MARKED=1 asserts the bouncy cube's camo wore no slime corner ticks,
# so the run must FAIL: the proof the phase-18 marked-overlay assertion can fail.
SELFTEST_MARKED=${SELFTEST_MARKED:-0}
# SELFTEST_ITEMCAMO=1 asserts the camo'd framed cube item drew no camo colour
# in its hotbar cell, so the run must FAIL: the proof the phase-19 item-preview
# assertion can fail.
SELFTEST_ITEMCAMO=${SELFTEST_ITEMCAMO:-0}
# SELFTEST_CAMOAUTHZ=1 asserts a level-0 guest's camo write stored an emerald
# camo, so the run must FAIL: the proof the phase-23 gate assertion can fail.
# SELFTEST_WRENCH=1 asserts the wrench left a stairs frame facing east, so
# the run must FAIL: the proof the phase-20 wrench assertions can fail.
# SELFTEST_BLUEPRINT=1 asserts the blueprint-stamped cube kept no camo, so
# the run must FAIL: the proof the phase-21 blueprint assertions can fail.
SELFTEST_WRENCH=${SELFTEST_WRENCH:-0}
# SELFTEST_BLUEPRINT=1 asserts the stamped cube kept no camo, so the run
# must FAIL: the proof the phase-21 blueprint assertions can fail.
SELFTEST_BLUEPRINT=${SELFTEST_BLUEPRINT:-0}
# SELFTEST_CAMOAUTHZ=1 asserts a level-0 guest's camo write stored a camo, so
# the run must FAIL: the proof the phase-23 operator gate can fail.
SELFTEST_CAMOAUTHZ=${SELFTEST_CAMOAUTHZ:-0}
# SELFTEST_APPLICATOR=1 asserts the applicator-stamped cube kept no camo, so
# the run must FAIL: the proof the phase-24 applicator assertions can fail.
# SELFTEST_SLOPE=1 asserts the slope's low-side upper region kept at least
# half the high-side's gold (a full cube), so the run must FAIL: the proof
# the phase-25 wedge-region assertion can fail.
SELFTEST_APPLICATOR=${SELFTEST_APPLICATOR:-0}
# SELFTEST_SLOPE=1 asserts the slope's low-side upper region reads like a
# full cube's, so the run must FAIL: the proof the phase-25 wedge assertion
# can fail.
SELFTEST_SLOPE=${SELFTEST_SLOPE:-0}
# SELFTEST_PANEL=1 asserts the panel's lower-north region reached half its
# upper-south region's gold (a full slope), so the run must FAIL: the proof
# the phase-26 half-depth assertion can fail.
SELFTEST_PANEL=${SELFTEST_PANEL:-0}
# SELFTEST_EXTPANEL=1 asserts the extended panel's lower-north region
# stayed empty like a plain panel's, so the run must FAIL: the proof the
# phase-27 extended-band assertion can fail.
SELFTEST_EXTPANEL=${SELFTEST_EXTPANEL:-0}
# SELFTEST_FRAMEDPANEL=1 asserts the panel's lower-north region reached
# half its upper-south region's gold (a full cube), so the run must FAIL:
# the proof the phase-28 half-depth assertion can fail.
SELFTEST_FRAMEDPANEL=${SELFTEST_FRAMEDPANEL:-0}
# SELFTEST_DOUBLEPANEL=1 asserts the double panel's upper-north region
# stayed empty like a single panel's (it does not: both halves wear the
# camo), so the run must FAIL: the proof the phase-29 both-halves
# assertion can fail.
SELFTEST_DOUBLEPANEL=${SELFTEST_DOUBLEPANEL:-0}
# SELFTEST_CORNERPILLAR=1 asserts the corner pillar's upper-north region
# reached half its upper-south region's gold (a full cube or panel pair),
# so the run must FAIL: the proof the phase-30 quarter assertion can fail.
SELFTEST_CORNERPILLAR=${SELFTEST_CORNERPILLAR:-0}
# SELFTEST_PILLAR=1 asserts the pillar's upper-north region stayed empty
# like a corner pillar's (it does not: its column top spans the north
# half), so the run must FAIL: the proof the phase-31 column assertion
# can fail.
SELFTEST_PILLAR=${SELFTEST_PILLAR:-0}
# SELFTEST_BLUEPRINT_CONSUME=1 asserts the survival blueprint stamp left the
# camo count unchanged (it does not: exactly one is consumed), so the run
# must FAIL: the proof the phase-32 consumption assertion can fail.
SELFTEST_BLUEPRINT_CONSUME=${SELFTEST_BLUEPRINT_CONSUME:-0}
# SELFTEST_POST=1 asserts the post drew at least as much gold from the east
# as the framed pillar control (it does not: its column is half the
# pillar's thickness), so the run must FAIL: the proof the phase-33
# narrow-column assertion can fail.
SELFTEST_POST=${SELFTEST_POST:-0}
# SELFTEST_SLABCORNER=1 asserts the slab corner's up-north region reached
# half its up-south region's (it does not: the SE upper quarter leaves
# the north half empty), so the run must FAIL: the proof the phase-34
# quarter assertion can fail.
SELFTEST_SLABCORNER=${SELFTEST_SLABCORNER:-0}
# SELFTEST_HALFPILLAR=1 asserts the half pillar's north (low) region
# stayed below a third of its south (high) region from the east (it does
# not: the east half box spans the centre of both depth halves), so the
# run must FAIL: the proof the phase-35 half-box assertion can fail.
SELFTEST_HALFPILLAR=${SELFTEST_HALFPILLAR:-0}
# SELFTEST_SLABEDGE=1 asserts the slab edge's up-north region reached
# half its up-south region's (it does not: the south-facing band
# leaves the north half empty), so the run must FAIL: the proof the
# phase-36 half-band assertion can fail.
SELFTEST_SLABEDGE=${SELFTEST_SLABEDGE:-0}
# SELFTEST_THREEWAYPILLAR=1 asserts the threeway corner pillar's up-north
# region stayed empty like a slab edge's (it does not: the NE top
# quadrant fills it), so the run must FAIL: the proof the phase-37
# three-quadrant assertion can fail.
SELFTEST_THREEWAYPILLAR=${SELFTEST_THREEWAYPILLAR:-0}
# SELFTEST_PILLARSOCKET=1 asserts the pillar socket's up-centre gold
# reached the plain bottom slab control's (it does not: the seated
# column replaces the centre of the slab's top face there), so the run
# must FAIL: the proof the phase-38 column assertion can fail.
SELFTEST_PILLARSOCKET=${SELFTEST_PILLARSOCKET:-0}
# SELFTEST_SPLITSOCKET=1 asserts the split pillar socket's up-centre
# cyan (its diamond-camo'd column) is absent (it is not: the column draws
# there), so the run must FAIL: the proof the phase-39 per-part cut
# assertion can fail.
SELFTEST_SPLITSOCKET=${SELFTEST_SPLITSOCKET:-0}
# SELFTEST_DOUBLESLOPE=1 asserts the double slope's upper-left region drew no
# cyan (it does: the second half's camo cuts there), so the run must FAIL:
# the proof the phase-40 per-half cut assertion can fail.
SELFTEST_DOUBLESLOPE=${SELFTEST_DOUBLESLOPE:-0}
# SELFTEST_DOUBLESTAIRS=1 asserts the double stairs' second part stayed below
# the first part's gold (it does not: the slab edge's band is the smaller
# visible area), so the run must FAIL: the proof the phase-41 per-part cut
# assertion can fail.
SELFTEST_DOUBLESTAIRS=${SELFTEST_DOUBLESTAIRS:-0}
# SELFTEST_VERTICALDOUBLESTAIRS=1 asserts the vertical double stairs' second
# part's camo sat in the lower band instead of the upper half its shape names
# (it does not), so the run must FAIL: the proof the phase-42 band assertion
# can fail. The workflow's selftest_name input can carry the name too.
SELFTEST_VERTICALDOUBLESTAIRS=${SELFTEST_VERTICALDOUBLESTAIRS:-0}
# SELFTEST_VERTICALSTAIRS=1 asserts the vertical stairs' upper-south band
# reached half its upper-north band's gold (it does not: the top_ccw wedge
# leaves the upper-south band empty), so the run must FAIL: the proof the
# phase-43 band assertion can fail.
SELFTEST_VERTICALSTAIRS=${SELFTEST_VERTICALSTAIRS:-0}
# SELFTEST_VERTICALDOUBLESTAIRS_RECIPE=1 asserts the vertical double stairs
# grid gave a framed vertical stairs (it gives the double stairs), so the run
# must FAIL: the proof the phase-42 recipe assertion can fail.
SELFTEST_VERTICALDOUBLESTAIRS_RECIPE=${SELFTEST_VERTICALDOUBLESTAIRS_RECIPE:-0}
# SELFTEST_CENTEREDPANEL=1 asserts the centered panel's south image half fell
# below half its north half (it does not: the band is centred), so the run must
# FAIL: the proof the phase-44 centred-band assertion can fail.
SELFTEST_CENTEREDPANEL=${SELFTEST_CENTEREDPANEL:-0}
# SELFTEST_CENTEREDSLAB=1 asserts the centered slab's below image-middle count
# reached 200 (it is 0: the band stays above the centre plane), so the run must
# FAIL: the proof the phase-45 band assertion can fail.
SELFTEST_CENTEREDSLAB=${SELFTEST_CENTEREDSLAB:-0}
# SELFTEST_TOPSLABMIRROR=1 asserts the centered slab's below view fell short of
# the top slab's (it is taller by ~5 points: the centred face is nearer), so the
# run must FAIL: the proof the phase-46 mirror assertion can fail.
SELFTEST_TOPSLABMIRROR=${SELFTEST_TOPSLABMIRROR:-0}
# SELFTEST_WATERLOG=1 asserts a framed slab placed into water read
# waterlogged=false (it reads true: the template's slab placement holds the
# water), so the run must FAIL: the proof the phase-47 waterlogging assertion
# can fail.
SELFTEST_WATERLOG=${SELFTEST_WATERLOG:-0}
# SELFTEST_DOUBLESLAB=1 asserts the double slab's upper image half read gold
# after the diamond click (it reads diamond: the second camo is cut to the top
# slab), so the run must FAIL: the proof the phase-48 per-half cut assertion
# can fail.
SELFTEST_DOUBLESLAB=${SELFTEST_DOUBLESLAB:-0}
# SELFTEST_ADJDOUBLESLAB=1 asserts the adjustable double slab's split stayed at
# the centre after the hammer click (it moved up one texel: the lower part grew),
# so the run must FAIL: the proof the phase-49 deform assertion can fail.
SELFTEST_ADJDOUBLESLAB=${SELFTEST_ADJDOUBLESLAB:-0}
# SELFTEST_COLLAPSIBLE=1 asserts the collapsible's east extent stayed at the
# full cube's after the hammer deform (it receded), so the run must FAIL: the
# proof the phase-50 profile assertion can fail.
SELFTEST_COLLAPSIBLE=${SELFTEST_COLLAPSIBLE:-0}
# SELFTEST_BESHAPE=1 (or SELFTEST=shape) asserts the collapsible's east face
# still collides after the hammer deform (its published shape receded), so the
# run must FAIL: the proof the phase-50 dynamic-shape assertion can fail.
SELFTEST_BESHAPE=${SELFTEST_BESHAPE:-0}
# SELFTEST_ADJDOUBLEPANEL=1 asserts the adjustable double panel's split stayed
# at the centre after the hammer click (it moved toward the facing side), so
# the run must FAIL: the proof the phase-51 deform assertion can fail.
SELFTEST_ADJDOUBLEPANEL=${SELFTEST_ADJDOUBLEPANEL:-0}
# SELFTEST_DIVIDEDPANEL=1 asserts the divided panel's camo boundary sits inside
# the gold half (it sits at the panel's centre), so the run must FAIL: the
# proof the phase-52 boundary assertion can fail.
SELFTEST_DIVIDEDPANEL=${SELFTEST_DIVIDEDPANEL:-0}
# SELFTEST_DIVIDEDVERTICAL=1 asserts the divided panel (vertical)'s camo
# boundary sits inside the gold half (it sits at the panel's centre), so the
# run must FAIL: the proof the phase-53 boundary assertion can fail.
SELFTEST_DIVIDEDVERTICAL=${SELFTEST_DIVIDEDVERTICAL:-0}
# SELFTEST_DIVIDEDSLAB=1 asserts the divided slab's camo boundary sits inside
# the gold half (it sits at the slab's centre), so the run must FAIL: the
# proof the phase-54 boundary assertion can fail.
SELFTEST_DIVIDEDSLAB=${SELFTEST_DIVIDEDSLAB:-0}
# SELFTEST_DIVIDEDSLOPE=1 asserts the divided slope's left screen region reads
# cyan after the diamond click (it reads gold: the first camo is cut to the
# west half), so the run must FAIL: the proof the phase-55 per-part region
# assertion can fail.
SELFTEST_DIVIDEDSLOPE=${SELFTEST_DIVIDEDSLOPE:-0}
# SELFTEST_HALFSLOPE=1 asserts the half slope's north image half filled like
# the full slope's from the east (it is empty: the camo is cut to the south
# half), so the run must FAIL: the proof the phase-56 per-half cut assertion
# can fail.
SELFTEST_HALFSLOPE=${SELFTEST_HALFSLOPE:-0}
# KEEP=1 keeps the scratch folder (screenshots and the world) after the run, for a leg
# that has to be looked at rather than read.
KEEP=${KEEP:-0}
# The launcher-built game carries the mod, so no --dev-mod is passed. A game
# built from source without it has neither the block nor the code: point
# DEV_MOD=1 at a content folder only if you are testing the content alone.
DEV_MOD=()
if [ "${DEV_MOD_CONTENT:-0}" = 1 ]; then DEV_MOD=(--dev-mod "$PORT/framedblocks.hmod"); fi

if [ "$COUNTERFACTUAL" = 1 ]; then
    CAMO=minecraft:diamond_block
    PRESENT=cyan
else
    CAMO=minecraft:gold_block
    PRESENT=gold
fi

FX=100; FY=200; FZ=100
PX=100; PY=200; PZ=102

[ -x "$CTL" ] || { echo "missing horizon-ctl: $CTL" >&2; exit 1; }
[ -x "$GAME" ] || { echo "missing horizon-client (a launcher build with this mod): $GAME" >&2; exit 1; }
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }

SCRATCH=$(mktemp -d /tmp/opencode/framedblocks-home.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")"
rm -f "$SOCK"
cd "$SCRATCH"

# A failing ctl command often has its reply redirected: name it and its exit
# status on stderr so the transcript says which one died, then keep the status.
ctl() {
    "$CTL" --socket "$SOCK" "$@" || {
        local status=$?
        echo "  ctl failed (EXIT:$status): $*" >&2
        return "$status"
    }
}
fail() { echo "FAIL: $*" >&2; exit 1; }
count_item() { ctl inventory | jq -r --arg i "$1" '[.counts[$i] // 0] | add'; }

# `give` is a server command; the client's inventory copy arrives a tick or two
# later. Wait for it before selecting or counting.
wait_item() { # item minimum
    local i=0 n
    n=$(count_item "$1")
    while [ "${n:-0}" -lt "$2" ] && [ "$i" -lt 40 ]; do
        ctl wait 5 >/dev/null
        n=$(count_item "$1")
        i=$((i + 1))
    done
    echo "${n:-0}"
}
select_item() { # item
    local i=0
    while ! ctl select "$1" >/dev/null 2>&1; do
        i=$((i + 1))
        [ "$i" -lt 40 ] || fail "the hotbar never held $1"
        ctl wait 5 >/dev/null
    done
}

# The central 40% x 40% of the frame: the block, without the hand or the HUD.
count_colour() {
    "$PIL_PYTHON" - "$1" "$2" <<'PY'
import sys
from PIL import Image
path, kind = sys.argv[1], sys.argv[2]
image = Image.open(path).convert("RGB")
w, h = image.size
# The `*wide` kinds count over most of the frame (the HUD strip excluded): the central
# crop cuts a full cube's top off, so a shape measured there can rival the cube's count
# while fitting inside it — the wide count is the one a cut-to-shape ratio compares.
wide = kind.endswith("wide")
if wide:
    crop = image.crop((w * 5 // 100, h * 10 // 100, w * 95 // 100, h * 75 // 100))
    kind = kind[: -len("wide")]
else:
    crop = image.crop((w * 3 // 10, h * 3 // 10, w * 7 // 10, h * 7 // 10))
data = crop.tobytes()

def gold(r, g, b):
    return r > 150 and g > 110 and b < 110 and r - b > 80 and g - b > 50

def cyan(r, g, b):
    return r < 140 and g > 120 and b > 120 and g >= b - 10 and b - r > 40 and g - r > 40

def brown(r, g, b):
    return 25 <= r <= 150 and 15 <= g <= 120 and b <= 90 and r >= g >= b and r - b >= 18

# Snow over dirt: the pale, slightly cool band `grass_block_snow` draws, which the
# plain grass side has none of. `white` would count the survival HUD's hearts and the
# chat text too, and those are in both shots.
def snow(r, g, b):
    return b >= r and g >= r + 5 and g > 165 and b > 165

# The marked cubes' aux frame textures: slime_frame is (115,194,98)/(123,206,106),
# redstone_frame is (230,32,8), each shaded by face. Gold (r>g>b) matches neither:
# on the plain gold control both predicates read 0.
def slime(r, g, b):
    return g > 90 and g > r + 25 and g > b + 25 and b < 170 and r < 210

def red(r, g, b):
    # Tight g/b bounds: the wide crop's bottom edge holds red chat text
    # (255,85,85) on failure lines (the first marked run read 1,341 "red
    # pixels" that were words at the crop edge); shaded redstone ticks are
    # (230,32,8) scaled down, so g<=32, b<=8.
    return r > 90 and r - g > 70 and g < 80 and b < 60

# The camos' hue at any brightness: a face's shade scales every channel alike
# (`minecraft_mix_light`), so a gold face stays red-dominant and a diamond
# face blue-dominant however dark its side is. The east face is lit at ~0.5
# (the pin's light directions), under the bright `gold`/`cyan` predicates.
def goldshade(r, g, b):
    return r >= 50 and r > b + 20 and g > b

def cyanshade(r, g, b):
    return b >= 50 and b > r + 20 and g > r

match = {"gold": gold, "cyan": cyan, "brown": brown, "snow": snow, "slime": slime, "red": red, "goldshade": goldshade, "cyanshade": cyanshade}[kind]
count = 0
for i in range(0, len(data), 3):
    if match(data[i], data[i + 1], data[i + 2]):
        count += 1
print(count)
PY
}

# Take a screenshot. The hosted export protocol uploads `e2e-shots/**` as the
# 1-day `e2e-shots-<runid>` artifact (the agent read-opens them locally and then
# deletes them), so every kept shot is also copied into SHOT_DIR when it is set;
# the repeated stability polls stay out of it.
SHOT_DIR=${SHOT_DIR:-}
shot() {
    ctl screenshot "$1" >/dev/null
    if [ -n "$SHOT_DIR" ]; then
        case $(basename "$1") in
            *.poll.png) ;;
            *)
                mkdir -p "$SHOT_DIR"
                cp "$1" "$SHOT_DIR/$(basename "$1")" 2>/dev/null || true
                ;;
        esac
    fi
}
expect_colour() { # file colour minimum message
    local n
    n=$(count_colour "$1" "$2")
    echo "  $2 pixels in $(basename "$1"): $n"
    [ "$n" -ge "$3" ] || fail "$4 (expected at least $3 $2 pixels, saw $n)"
}
expect_no_colour() { # file colour maximum message
    local n
    n=$(count_colour "$1" "$2")
    echo "  $2 pixels in $(basename "$1"): $n"
    [ "$n" -le "$3" ] || fail "$4 (expected at most $3 $2 pixels, saw $n)"
}
expect_colour_at_most() { # file colour maximum message (the cut-to-shape upper bound)
    expect_no_colour "$1" "$2" "$3" "$4"
}

# The same scene with and without a state's property: the difference in `colour`
# pixels is what that property draws. A constant background (sky, platform, hand)
# cancels out, so this is the differential a renderer ignoring the stored state fails.
expect_more_colour() { # more less colour delta message
    local more less
    more=$(count_colour "$1" "$3")
    less=$(count_colour "$2" "$3")
    echo "  $3 pixels: $more with the state, $less without"
    [ $((more - less)) -ge "$4" ] || fail "$5 (expected $4 more $3 pixels, saw $((more - less)))"
}

# The server's block entity readout for a frame: `/framedblocks camo x y z`.
# `messages` lists newest first, and the reply arrives a tick or two after the
# chat line, so wait for the newest matching line to change.
camo_read() {
    local prev line i=0
    prev=$(ctl messages 40 | jq -r '(.chat // [])[]' | grep -F "framedblocks camo $1 $2 $3 =" | head -1 || true)
    ctl chat "/framedblocks camo $1 $2 $3" >/dev/null
    while [ "$i" -lt 40 ]; do
        ctl wait 2 >/dev/null
        line=$(ctl messages 40 | jq -r '(.chat // [])[]' | grep -F "framedblocks camo $1 $2 $3 =" | head -1 || true)
        # An empty reply is a transient ctl read (a null chat list or a
        # truncated socket answer), not the server's readout: keep polling.
        if [ -n "$line" ] && [ "$line" != "$prev" ]; then
            echo "$line"
            return
        fi
        i=$((i + 1))
    done
    echo "$line"
}

expect_camo() { # pos-x pos-y pos-z expected-substring message
    local line
    line=$(camo_read "$1" "$2" "$3")
    echo "  read: $line"
    case "$line" in
        *"$4"*) ;;
        *) fail "$5 (read '"$line"', expected '$4')" ;;
    esac
}

# The server's shape readout for a block: `/framedblocks shape x y z`, with the
# same poll-the-newest-line rule as camo_read.
shape_read() { # pos-x pos-y pos-z
    local prev line i=0
    prev=$(ctl messages 40 | jq -r '(.chat // [])[]' | grep -F "framedblocks shape $1 $2 $3 " | head -1 || true)
    ctl chat "/framedblocks shape $1 $2 $3" >/dev/null
    while [ "$i" -lt 40 ]; do
        ctl wait 2 >/dev/null
        line=$(ctl messages 40 | jq -r '(.chat // [])[]' | grep -F "framedblocks shape $1 $2 $3 " | head -1 || true)
        if [ -n "$line" ] && [ "$line" != "$prev" ]; then
            echo "$line"
            return
        fi
        i=$((i + 1))
    done
    echo "$line"
}

# One named field of a shape readout: outline, collision or solid.
shape_field() { # line name
    printf '%s\n' "$1" | sed -n "s/.* $2=\([^ ]*\).*/\1/p"
}

# The largest coordinate of a box list on axis k (0 x, 1 y, 2 z): the max
# coordinate of a box is its k + 3 slot.
shape_max() { # boxes k
    printf '%s\n' "$1" | tr -d '[]' | tr ',' '\n' | \
        awk -v k="$2" 'NR % 6 == (k + 4) % 6 { if ($1 > m) m = $1 } END { printf "%g", m }'
}

# Whether the thin probe just inside a face still collides, from a readout.
shape_solid() { # line face
    printf '%s\n' "$1" | sed -n 's/.* solid=//p' | tr ',' '\n' | sed -n "s/^$2://p"
}

expect_shape() { # line name expected message
    local got
    got=$(shape_field "$1" "$2")
    [ "$got" = "$3" ] || fail "$4 (read $2='$got', expected '$3')"
}

expect_solid() { # line face expected message
    local got
    got=$(shape_solid "$1" "$2")
    [ "$got" = "$3" ] || fail "$4 (read $2:$got, expected $2:$3)"
}

# The open inventory/crafting menu: the slot holding `item`, or -1.
menu_slot() {
    ctl screen | jq -r --arg i "$1" '[.slots[] | select(.item == $i) | .slot] | first // -1'
}

# The crafting result slot's stack, as `item count`.
result_stack() {
    ctl screen | jq -r '.slots[] | select(.slot == 200) | "\(.item) \(.count)"'
}

# A free inventory slot of the open menu (9 to 35: the menu's player inventory).
free_menu_slot() {
    ctl screen | jq -r '[.slots[] | select(.item == null and .slot >= 9 and .slot <= 35) | .slot] | first // -1'
}

# One crafting-table grid: pick the stack `item` up and right-click one into each
# grid slot given (100 to 108, row-major, 200 the result). The stack given must be
# exactly the number of slots, so nothing is left on the cursor.
fill_grid() { # item slot...
    local item=$1 slot
    shift
    local from
    from=$(menu_slot "$item")
    [ "$from" -ge 0 ] || fail "$item never reached the crafting menu"
    ctl click-slot "$from" >/dev/null
    # Under campaign load the menu settles slower than a click burst; give each click
    # a few ticks to land or a six-slot fill silently places nothing.
    ctl wait 3 >/dev/null
    for slot in "$@"; do
        ctl click-slot "$slot" right >/dev/null
        ctl wait 3 >/dev/null
    done
}

# The server processes the use packet after the ctl reply, so apply and then
# poll the block entity readout (a retry is a no-op once the camo is set).
apply_camo() { # camo-item
    local attempt line
    for attempt in $(seq 1 10); do
        select_item "$1"
        ctl wait 5 >/dev/null
        local reply
        reply=$(ctl interact "$FX" "$FY" "$FZ")
        echo "  interact: $reply"
        ctl wait 10 >/dev/null
        line=$(camo_read "$FX" "$FY" "$FZ")
        case "$line" in
            *"$1"*) echo "  applied: $line"; return 0 ;;
        esac
    done
    fail "the camo was never stored (last read '$line')"
}

# The hammer removal is server-side too: poll until the readout says none.
expect_removed() { # message
    local attempt line
    for attempt in $(seq 1 10); do
        line=$(camo_read "$FX" "$FY" "$FZ")
        case "$line" in
            *"= none"*) echo "  removed: $line"; return 0 ;;
        esac
        ctl wait 10 >/dev/null
    done
    fail "$1 (last read '$line')"
}

launch() { # launch [WORLD]
    local world=${1:-FramedBlocksE2E}
    rm -f "$SOCK"
    ctl launch \
        --game "$GAME" --world "$world" --seed 20261105 --creative --offscreen --wait \
        --game-dir "$SCRATCH/game" --resources "$RES" "${DEV_MOD[@]}" >/dev/null
    ctl wait-ready 180 >/dev/null
    ctl command "time set 6000" >/dev/null
    ctl tp "$PX" "$PY" "$PZ" >/dev/null
    ctl wait 40 >/dev/null
    ctl fill 98 199 98 102 199 102 stone >/dev/null
    ctl wait 10 >/dev/null
    ctl tp "$PX" "$PY" "$PZ" >/dev/null
    ctl wait 20 >/dev/null
    ctl command "gamemode survival @s" >/dev/null
    ctl wait 5 >/dev/null
}

aim() { ctl look-at block "$FX" "$FY" "$FZ" >/dev/null; ctl wait 5 >/dev/null; }

tp_home() { # verified return to the floor viewpoint for the lower-block clicks
    local attempt pos want="[$PX,$PY,$PZ]"
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s $PX $PY $PZ" >/dev/null
        ctl wait 30 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "$want" ] && return 0
    done
    fail "the home viewpoint teleport never verified (pos $pos, want $want)"
}

count_in_box() { # file colour x0 y0 x1 y1
    "$PIL_PYTHON" - "$1" "$2" "$3" "$4" "$5" "$6" <<'PY'
import sys
from PIL import Image
path, kind = sys.argv[1], sys.argv[2]
x0, y0, x1, y1 = (float(a) for a in sys.argv[3:7])
image = Image.open(path).convert("RGB")
w, h = image.size
crop = image.crop((int(w * x0), int(h * y0), int(w * x1), int(h * y1)))
data = crop.tobytes()

def gold(r, g, b):
    return r > 150 and g > 110 and b < 110 and r - b > 80 and g - b > 50

def cyan(r, g, b):
    return r < 140 and g > 120 and b > 120 and g >= b - 10 and b - r > 40 and g - r > 40

def brown(r, g, b):
    return 25 <= r <= 150 and 15 <= g <= 120 and b <= 90 and r >= g >= b and r - b >= 18

def snow(r, g, b):
    return b >= r and g >= r + 5 and g > 165 and b > 165

# The marked cubes' aux frame textures: slime_frame is (115,194,98)/(123,206,106),
# redstone_frame is (230,32,8), each shaded by face. Gold (r>g>b) matches neither:
# on the plain gold control both predicates read 0.
def slime(r, g, b):
    return g > 90 and g > r + 25 and g > b + 25 and b < 170 and r < 210

def red(r, g, b):
    # Tight g/b bounds: the wide crop's bottom edge holds red chat text
    # (255,85,85) on failure lines (the first marked run read 1,341 "red
    # pixels" that were words at the crop edge); shaded redstone ticks are
    # (230,32,8) scaled down, so g<=32, b<=8.
    return r > 90 and r - g > 70 and g < 80 and b < 60

# The camos' hue at any brightness: a face's shade scales every channel alike
# (`minecraft_mix_light`), so a gold face stays red-dominant and a diamond
# face blue-dominant however dark its side is. The east face is lit at ~0.5
# (the pin's light directions), under the bright `gold`/`cyan` predicates.
def goldshade(r, g, b):
    return r >= 50 and r > b + 20 and g > b

def cyanshade(r, g, b):
    return b >= 50 and b > r + 20 and g > r

match = {"gold": gold, "cyan": cyan, "brown": brown, "snow": snow, "slime": slime, "red": red, "goldshade": goldshade, "cyanshade": cyanshade}[kind]
count = 0
for i in range(0, len(data), 3):
    if match(data[i], data[i + 1], data[i + 2]):
        count += 1
print(count)
PY
}

ds_view() { # the verified east viewpoint every ds shot uses
    local attempt pos
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.5 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.5 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && return 0
    done
    fail "the ds east viewpoint teleport never verified (pos $pos)"
}

below_view() { # the verified from-below viewpoint (under the frame, looking up)
    local attempt pos
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 100.5 197.5 100.5" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.5 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.5 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[100,197,100]" ] && return 0
    done
    fail "the below viewpoint teleport never verified (pos $pos)"
}

place_frame() { # item -> place it into the frame cell from the floor below
    ctl give "$1" 2 >/dev/null
    wait_item "$1" 1 >/dev/null
    ctl place "$FX" "$FY" "$FZ" --item "$1" >/dev/null || fail "placing $1 into the frame cell failed"
    ctl wait 10 >/dev/null
}

frame_state() { ctl block "$FX" "$FY" "$FZ" | jq -r .state; }

# The camo boundary's image row, per mille of the image height: the first row
# of the block's east face where gold pixels outnumber diamond ones. It is the
# split plane's projection, so it moves up when the stored height grows,
# whatever the texture scaling or shading does to the raw counts.
adj_boundary() { # file
    "$PIL_PYTHON" - "$1" <<'PY'
import sys
from PIL import Image

def gold(r, g, b):
    return r >= 50 and r > b + 20 and g > b

def cyan(r, g, b):
    return b >= 50 and b > r + 20 and g > r

image = Image.open(sys.argv[1]).convert("RGB")
w, h = image.size
xs = range(int(w * 0.42), int(w * 0.58))
edge = 1000
for y in range(int(h * 0.40), int(h * 0.75)):
    g = sum(1 for x in xs if gold(*image.getpixel((x, y))))
    c = sum(1 for x in xs if cyan(*image.getpixel((x, y))))
    if g > c:
        edge = y * 1000 // h
        break
print(edge)
PY
}

# The divided panel (vertical)'s camo boundary column, per mille of the image
# width: the first column of the block's east face where gold pixels outnumber
# diamond ones. It is the vertical split plane's projection (the north part is
# gold on the image's right, the south part diamond on its left at ds_view).
div_vertical_boundary() { # file
    "$PIL_PYTHON" - "$1" <<'PY'
import sys
from PIL import Image

def gold(r, g, b):
    return r >= 50 and r > b + 20 and g > b

def cyan(r, g, b):
    return b >= 50 and b > r + 20 and g > r

image = Image.open(sys.argv[1]).convert("RGB")
w, h = image.size
ys = range(int(h * 0.45), int(h * 0.60))
edge = 1000
for x in range(int(w * 0.45), int(w * 0.55)):
    g = sum(1 for y in ys if gold(*image.getpixel((x, y))))
    c = sum(1 for y in ys if cyan(*image.getpixel((x, y))))
    if g > c:
        edge = x * 1000 // w
        break
print(edge)
PY
}

# The divided slab's camo boundary column, per mille of the image width: the
# first column where diamond cyan outnumbers gold, scanning right from the
# left. The slab sits in the lower band of the block's projection at ds_view
# (phase 29's cube bbox y 0.41-0.65 holds a full cube; a bottom slab is its
# lower half), so the scan rows are y 0.52-0.65. The south half (first part,
# gold) is on the image's left and the north half (second, diamond) on its
# right at ds_view, so the first cyan-dominant column is the split plane's
# projection.
div_slab_boundary() { # file
    "$PIL_PYTHON" - "$1" <<'PY'
import sys
from PIL import Image

def gold(r, g, b):
    return r >= 50 and r > b + 20 and g > b

def cyan(r, g, b):
    return b >= 50 and b > r + 20 and g > r

image = Image.open(sys.argv[1]).convert("RGB")
w, h = image.size
ys = range(int(h * 0.52), int(h * 0.65))
edge = 1000
for x in range(int(w * 0.45), int(w * 0.55)):
    g = sum(1 for y in ys if gold(*image.getpixel((x, y))))
    c = sum(1 for y in ys if cyan(*image.getpixel((x, y))))
    if c > g:
        edge = x * 1000 // w
        break
print(edge)
PY
}
# image width, as "edge left": `left` is the first column drawing gold and
# `edge` the last column of that same contiguous run (the scan stops at the
# first gap, so the wooden crafting table behind the block is not read as
# gold). The east view puts the first part (south, gold) on the image's left,
# so `edge` is the split plane's projection: it moves right when the stored
# height grows. Gold is read alone (the sky is cyan-ish, so a cyan-dominant
# scan would start outside the block); at the default height the gold spans
# eight texels, so `edge - left` calibrates one texel.
adj_panel_edge() { # file -> "edge left"
    "$PIL_PYTHON" - "$1" <<'PY'
import sys
from PIL import Image

def gold(r, g, b):
    return r >= 50 and r > b + 20 and g > b

image = Image.open(sys.argv[1]).convert("RGB")
w, h = image.size
ys = range(int(h * 0.32), int(h * 0.56))
edge = left = -1
for x in range(int(w * 0.30), int(w * 0.70)):
    g = sum(1 for y in ys if gold(*image.getpixel((x, y))))
    if g >= 3:
        if left < 0:
            left = x
        edge = x
    elif left >= 0:
        break
print(edge * 1000 // w, left * 1000 // w)
PY
}

# The gold camo's horizontal extent per row, as the median leftmost and
# rightmost gold pixel over the rows of the block's band: a receded face moves
# one edge while the untouched opposite face keeps the other.
gold_extent() { # file -> "left right rows"
    "$PIL_PYTHON" - "$1" <<'PYEOF'
import sys
from PIL import Image

def gold(r, g, b):
    return r > 150 and g > 110 and b < 110 and r - b > 80 and g - b > 50

def median(values):
    return values[len(values) // 2] if values else -1

image = Image.open(sys.argv[1]).convert("RGB")
w, h = image.size
lefts, rights = [], []
for y in range(int(h * 0.30), int(h * 0.60)):
    xs = [x for x in range(w) if gold(*image.getpixel((x, y)))]
    if xs:
        lefts.append(min(xs))
        rights.append(max(xs))
lefts.sort()
rights.sort()
print(median(lefts), median(rights), len(lefts))
PYEOF
}

# Phase 49, callable early: the hosted inverted SELFTEST leg has a shorter
# timeout than this ~55 min scenario and the phase is the last one, so with
# the family inversion set it runs right after the launch (see below). A
# normal leg runs it at this numbered position.
adj_double_slab_phase() {
echo "== 49. the framed adjustable double slab splits at a stored height: two camos, a hammer click moves the split, and a break returns the block plus both camos =="
# `FramedAdjustableDoubleSlabBlock` (FBContent): the adjustable double slab,
# `BlockType.FRAMED_ADJ_DOUBLE_SLAB` = Shapes.block() (`BlockType.java:79`), no
# state properties, one camo per part (`FramedAdjustableDoubleBlockEntity`),
# the split height `firstHeight` (1..15, default 8) stored in the block entity
# and moved one texel by a hammer left click on a split-axis face
# (`handleDeform`), the camo cut at that height. Its recipe's ingredient
# (`framed_collapsible_block`) is not ported, so it is placed from its item.
ADJ_STATE_STR='framedblocks:framed_adj_double_slab'
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
place_frame framedblocks:framed_adj_double_slab
ADJ_STATE=$(frame_state)
echo "  framed adjustable double slab state: $ADJ_STATE"
[ "$ADJ_STATE" = "$ADJ_STATE_STR" ] || fail "the placed framed adjustable double slab is not the property-less state (state: $ADJ_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the framed adjustable double slab has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl give minecraft:diamond_block 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
wait_item minecraft:diamond_block 1 >/dev/null
# The down face from below stores the first camo (the lower part), the up
# face from the platform the second (the upper part), as on the double slab.
ctl command "setblock $FX 199 $FZ air" >/dev/null
ctl command "setblock $FX 197 $FZ minecraft:smooth_stone_slab[type=bottom]" >/dev/null
below_view
select_item "$CAMO"
ctl wait 5 >/dev/null
adj_gold_before=$(count_item "$CAMO")
adj_below=$(ctl interact "$FX" "$FY" "$FZ" down)
echo "  bottom-face interact from below: $adj_below"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((adj_gold_before - 1)) ] || fail "applying the camo to the adjustable double slab's lower part did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / none" "the down-face click did not store the gold camo on the first part"
ctl command "teleport @s $PX $PY $PZ" >/dev/null
ctl wait 20 >/dev/null
ctl command "setblock $FX 199 $FZ stone" >/dev/null
ctl command "setblock $FX 197 $FZ air" >/dev/null
aim
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
adj_diamond_before=$(count_item minecraft:diamond_block)
adj_up=$(ctl interact "$FX" "$FY" "$FZ" up)
echo "  top-face interact: $adj_up"
ctl wait 10 >/dev/null
[ "$(count_item minecraft:diamond_block)" -eq $((adj_diamond_before - 1)) ] || fail "applying the camo to the adjustable double slab's upper part did not consume one diamond block"
expect_camo "$FX" "$FY" "$FZ" "/ minecraft:diamond_block (item minecraft:diamond_block)" "the up-face click did not store the diamond camo on the second part"
# From the east (ds_view aims at the block centre): at the default height 8 the
# split is the double slab's middle cut, so gold fills the face below the
# boundary and diamond above it. The boundary's image row is the measure (see
# adj_boundary): it is the projection of the split plane, so it moves up
# exactly when the stored height grows. Shaded hue predicates, as phase 48
# (the east face is lit at ~0.5).
ctl command "time set 6000" >/dev/null
ds_view
adj_before_shot=$SCRATCH/adj-before.png
shot "$adj_before_shot"
ADJ_LO_GOLD_BEFORE=$(count_in_box "$adj_before_shot" goldshade 0.42 0.62 0.58 0.72)
ADJ_UP_CYAN_BEFORE=$(count_in_box "$adj_before_shot" cyanshade 0.42 0.44 0.58 0.56)
ADJ_EDGE_BEFORE=$(adj_boundary "$adj_before_shot")
echo "  adjustable double slab before the deform: lower box gold=$ADJ_LO_GOLD_BEFORE; upper box cyan=$ADJ_UP_CYAN_BEFORE; camo boundary row=$ADJ_EDGE_BEFORE (per mille)"
[ "$ADJ_LO_GOLD_BEFORE" -ge 300 ] || fail "the adjustable double slab's lower part drew almost no gold before the deform ($ADJ_LO_GOLD_BEFORE)"
[ "$ADJ_UP_CYAN_BEFORE" -ge 300 ] || fail "the adjustable double slab's upper part drew almost no diamond cyan before the deform ($ADJ_UP_CYAN_BEFORE)"
[ "$ADJ_EDGE_BEFORE" -ge 400 ] && [ "$ADJ_EDGE_BEFORE" -le 750 ] || fail "the camo boundary row $ADJ_EDGE_BEFORE (per mille) is not inside the block before the deform"
# The hammer's left click on the down face widens the lower part by one texel
# (`handleDeform`: on the slab's UP facing axis the bottom face is upwards,
# 8 -> 9), and the click is cancelled so the frame is not dug.
ctl give framedblocks:framed_hammer 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_hammer 1 >/dev/null
select_item framedblocks:framed_hammer
ctl wait 5 >/dev/null
ctl command "setblock $FX 199 $FZ air" >/dev/null
ctl command "setblock $FX 197 $FZ minecraft:smooth_stone_slab[type=bottom]" >/dev/null
below_view
adj_attack=$(ctl attack)
echo "  hammer left click on the down face: $adj_attack"
ctl wait 10 >/dev/null
adj_after_state=$(frame_state)
echo "  state after the deform: $adj_after_state"
[ "$adj_after_state" = "$ADJ_STATE_STR" ] || fail "the hammer click broke the adjustable double slab instead of deforming it (state: $adj_after_state)"
adj_probe=$(ctl command "data get block $FX $FY $FZ first_height")
echo "  split height readout: $adj_probe"
adj_line=$(echo "$adj_probe" | jq -r '(.chat // [])[]' | grep -F "block data" | head -1)
adj_height=$(printf '%s' "$adj_line" | grep -oE '[0-9]+$')
[ "$adj_height" = 9 ] || fail "the hammer click on the bottom face did not widen the lower part to 9 (read '$adj_line')"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / minecraft:diamond_block (item minecraft:diamond_block)" "the deform click lost one of the two camos"
ctl command "teleport @s $PX $PY $PZ" >/dev/null
ctl wait 20 >/dev/null
ctl command "setblock $FX 199 $FZ stone" >/dev/null
ctl command "setblock $FX 197 $FZ air" >/dev/null
ds_view
adj_after_shot=$SCRATCH/adj-after.png
shot "$adj_after_shot"
ADJ_LO_GOLD_AFTER=$(count_in_box "$adj_after_shot" goldshade 0.42 0.62 0.58 0.72)
ADJ_UP_CYAN_AFTER=$(count_in_box "$adj_after_shot" cyanshade 0.42 0.44 0.58 0.56)
ADJ_EDGE_AFTER=$(adj_boundary "$adj_after_shot")
echo "  adjustable double slab after the deform: lower box gold=$ADJ_LO_GOLD_AFTER; upper box cyan=$ADJ_UP_CYAN_AFTER; camo boundary row=$ADJ_EDGE_AFTER (per mille)"
[ "$ADJ_LO_GOLD_AFTER" -ge 300 ] || fail "the adjustable double slab's lower part drew almost no gold after the deform ($ADJ_LO_GOLD_AFTER)"
[ "$ADJ_UP_CYAN_AFTER" -ge 300 ] || fail "the adjustable double slab's upper part drew almost no diamond cyan after the deform ($ADJ_UP_CYAN_AFTER)"
[ "$ADJ_EDGE_AFTER" -lt "$ADJ_EDGE_BEFORE" ] || fail "the split did not move up: the camo boundary row is $ADJ_EDGE_AFTER against $ADJ_EDGE_BEFORE before the deform (per mille)"
[ $((ADJ_EDGE_BEFORE - ADJ_EDGE_AFTER)) -ge 8 ] || fail "the split moved less than 8 per mille of the image height ($ADJ_EDGE_BEFORE -> $ADJ_EDGE_AFTER)"
if [ "${SELFTEST_ADJDOUBLESLAB:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_ADJDOUBLESLAB ]; then
    echo "== SELFTEST_ADJDOUBLESLAB: the split was asserted to stay at the centre after the hammer click (it moved up) =="
    [ "$ADJ_EDGE_AFTER" -ge "$ADJ_EDGE_BEFORE" ] || fail "selftest: the camo boundary moved up from $ADJ_EDGE_BEFORE to $ADJ_EDGE_AFTER as asserted (selftest: must fail)"
fi
# Break: upstream's loot is one adjustable double slab (the port returns the
# camos as items instead of attaching them to it).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
adj_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $adj_break"
adj_frame_drop=$(echo "$adj_break" | jq -r '[.on_ground[] | select(.item == "framedblocks:framed_adj_double_slab") | .count] | add // 0')
adj_frame_picked=$(echo "$adj_break" | jq -r '.picked_up["framedblocks:framed_adj_double_slab"] // 0')
adj_gold_drop=$(echo "$adj_break" | jq -r --arg i "$CAMO" '[.on_ground[] | select(.item == $i) | .count] | add // 0')
adj_gold_picked=$(echo "$adj_break" | jq -r --arg i "$CAMO" '.picked_up[$i] // 0')
adj_diamond_drop=$(echo "$adj_break" | jq -r '[.on_ground[] | select(.item == "minecraft:diamond_block") | .count] | add // 0')
adj_diamond_picked=$(echo "$adj_break" | jq -r '.picked_up["minecraft:diamond_block"] // 0')
[ $((adj_frame_drop + adj_frame_picked)) -eq 1 ] || fail "breaking the camo'd framed adjustable double slab did not drop exactly 1 framed_adj_double_slab (ground $adj_frame_drop, picked up $adj_frame_picked)"
[ $((adj_gold_drop + adj_gold_picked)) -eq 1 ] || fail "breaking the framed adjustable double slab did not drop exactly 1 $CAMO (ground $adj_gold_drop, picked up $adj_gold_picked)"
[ $((adj_diamond_drop + adj_diamond_picked)) -eq 1 ] || fail "breaking the framed adjustable double slab did not drop exactly 1 minecraft:diamond_block (ground $adj_diamond_drop, picked up $adj_diamond_picked)"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
}

# Phase 50, callable early for the same reason as phase 49: the hosted
# inverted leg's timeout is shorter than this scenario.
collapsible_phase() {
echo "== 50. the framed collapsible block: a hammer-deformed face recedes its camo while the opposite face stays, and a break returns the block plus the camo =="
# `FramedCollapsibleBlock`/`FramedCollapsibleBlockEntity`: a cube with
# `nullable_face` and `rotate_split_line` state properties and four 5-bit
# vertex offsets in the block entity, the hammer deforming a face one texel
# per click and the wrench flipping the split line.
COLL_ID=framedblocks:framed_collapsible_block
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
place_frame "$COLL_ID"
coll_state=$(frame_state)
echo "  framed collapsible block state: $coll_state"
[ "$coll_state" = "framedblocks:framed_collapsible_block[nullable_face=none,rotate_split_line=false]" ] || \
    fail "the placed framed collapsible block is not its default state (state: $coll_state)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed collapsible block has no block entity on its template"
# The declared shape stands until the block entity publishes one: the
# uncollapsed cube is solid on every face.
coll_shape=$(shape_read "$FX" "$FY" "$FZ")
echo "  shape at the default state: $coll_shape"
expect_shape "$coll_shape" outline "[[0,0,0,1,1,1]]" "the collapsible's declared outline is not the full cube"
expect_shape "$coll_shape" collision "[[0,0,0,1,1,1]]" "the collapsible's declared collision is not the full cube"
for coll_face in down up north south west east; do
    expect_solid "$coll_shape" "$coll_face" true "the uncollapsed $coll_face face is not solid"
done
ctl give "$CAMO" 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
apply_camo "$CAMO"
ctl give framedblocks:framed_hammer 1 >/dev/null
wait_item framedblocks:framed_hammer 1 >/dev/null
select_item framedblocks:framed_hammer
# The whole cube first: the ruler the receded extent is read against.
ctl command "time set 6000" >/dev/null
aim
coll_full_shot=$SCRATCH/coll-full.png
shot "$coll_full_shot"
read -r COLL_FULL_LEFT COLL_FULL_RIGHT COLL_FULL_ROWS <<< "$(gold_extent "$coll_full_shot")"
echo "  full cube: gold left=$COLL_FULL_LEFT right=$COLL_FULL_RIGHT over $COLL_FULL_ROWS rows"
[ "$COLL_FULL_LEFT" -ge 0 ] || fail "the camo'd collapsible drew no gold"
[ "$COLL_FULL_ROWS" -ge 20 ] || fail "the camo'd collapsible covered too few rows ($COLL_FULL_ROWS)"
# Eight hammer left clicks on the east face centre: vertex 4 is all four
# corners, so each click adds one texel to each (`handleDeformOfVertex`).
# Aim at the face's centre (101, 200.5, 100.5), not the block's: ds_view's eye
# is above the block centre, so a centre aim enters the face at y~0.87 and
# selects one corner instead.
ds_view
ctl look-at 101 200.5 100.5 >/dev/null
ctl wait 5 >/dev/null
for _ in 1 2 3 4 5 6 7 8; do
    ctl attack >/dev/null
    ctl wait 5 >/dev/null
done
coll_state_after=$(frame_state)
echo "  state after the deform: $coll_state_after"
case "$coll_state_after" in
    *nullable_face=east*) ;;
    *) fail "the hammer click did not collapse the east face (state: $coll_state_after)" ;;
esac
coll_probe=$(ctl command "data get block $FX $FY $FZ offsets")
echo "  offsets readout: $coll_probe"
coll_line=$(echo "$coll_probe" | jq -r '(.chat // [])[]' | grep -F "block data" | head -1)
coll_packed=$(printf '%s' "$coll_line" | grep -oE '[0-9]+$')
[ "$coll_packed" = 270600 ] || fail "the eight hammer clicks did not store eight on every vertex (read '$coll_line')"
# The block entity published the cube's real shape: the east face receded to
# the half, so its collision probe is empty while the other faces stay solid.
coll_shape_after=$(shape_read "$FX" "$FY" "$FZ")
echo "  shape after the deform: $coll_shape_after"
coll_east_max=$(shape_max "$(shape_field "$coll_shape_after" collision)" 0)
echo "  collision east extent: $coll_east_max (the full cube is 1)"
[ "$coll_east_max" = 0.5 ] || fail "the published collision did not follow the stored offsets (east extent $coll_east_max, expected 0.5)"
for coll_face in down up north south west; do
    expect_solid "$coll_shape_after" "$coll_face" true "the $coll_face face stopped colliding after an east collapse"
done
expect_solid "$coll_shape_after" east false "the receded east face still collides"
# The control: a plain framed cube in the same area keeps the full cube.
ctl command "setblock 102 200 100 framedblocks:framed_cube" >/dev/null
ctl wait 10 >/dev/null
coll_cube_shape=$(shape_read 102 200 100)
echo "  framed cube control: $coll_cube_shape"
expect_shape "$coll_cube_shape" collision "[[0,0,0,1,1,1]]" "the framed cube control's collision is not the full cube"
expect_solid "$coll_cube_shape" east true "the framed cube control's east face is not solid"
ctl command "setblock 102 200 100 air" >/dev/null
ctl wait 5 >/dev/null
if [ "${SELFTEST_BESHAPE:-0}" = 1 ] || [ "${SELFTEST:-0}" = shape ]; then
    echo "== SELFTEST_BESHAPE: the east face was asserted to stay solid at the full cube's (it receded) =="
    expect_solid "$coll_shape_after" east true "selftest: the east probe stopped colliding as asserted (selftest: must fail)"
fi
ctl command "teleport @s $PX $PY $PZ" >/dev/null
ctl wait 20 >/dev/null
aim
coll_cut_shot=$SCRATCH/coll-collapsed.png
shot "$coll_cut_shot"
read -r COLL_CUT_LEFT COLL_CUT_RIGHT COLL_CUT_ROWS <<< "$(gold_extent "$coll_cut_shot")"
echo "  collapsed: gold left=$COLL_CUT_LEFT right=$COLL_CUT_RIGHT over $COLL_CUT_ROWS rows (full width $((COLL_FULL_RIGHT - COLL_FULL_LEFT)))"
coll_full_width=$((COLL_FULL_RIGHT - COLL_FULL_LEFT))
coll_cut_width=$((COLL_CUT_RIGHT - COLL_CUT_LEFT))
echo "  collapsed width: $coll_cut_width against the full cube's $coll_full_width"
# The published shape is what `aim` centres on now, so the camera follows the
# collapse: the drawn width, not the right edge against a fixed aim, is the
# aim-independent measure of the recede.
[ "$coll_cut_width" -le $((coll_full_width * 3 / 4)) ] || \
    fail "the collapsed east face did not recede (width $coll_cut_width against $coll_full_width)"
if [ "${SELFTEST_COLLAPSIBLE:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_COLLAPSIBLE ]; then
    echo "== SELFTEST_COLLAPSIBLE: the drawn width was asserted to stay at the full cube's (it receded) =="
    [ "$coll_cut_width" -ge "$coll_full_width" ] || \
        fail "selftest: the drawn width receded from $coll_full_width to $coll_cut_width as asserted (selftest: must fail)"
fi
# The wrench flips the split line (`handleBlockLeftClick`).
ctl give framedblocks:framed_wrench 1 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
aim
coll_wrench=$(ctl attack)
echo "  wrench left click: $coll_wrench"
ctl wait 10 >/dev/null
coll_state_rotate=$(frame_state)
echo "  state after the wrench: $coll_state_rotate"
case "$coll_state_rotate" in
    *rotate_split_line=true*) ;;
    *) fail "the wrench did not flip the split line (state: $coll_state_rotate)" ;;
esac
# The wrench's block change must not drop the published surface.
coll_shape_wrench=$(shape_read "$FX" "$FY" "$FZ")
echo "  shape after the wrench: $coll_shape_wrench"
[ "$(shape_max "$(shape_field "$coll_shape_wrench" collision)" 0)" = 0.5 ] || \
    fail "the wrench click dropped the published shape (east extent $(shape_max "$(shape_field "$coll_shape_wrench" collision)" 0))"
# Break: the loot table drops the block and the camo drop returns the item.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl wait 10 >/dev/null
coll_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $coll_break"
coll_frame_drop=$(echo "$coll_break" | jq -r --arg i "$COLL_ID" '[.on_ground[] | select(.item == $i) | .count] | add // 0')
coll_frame_picked=$(echo "$coll_break" | jq -r --arg i "$COLL_ID" '.picked_up[$i] // 0')
coll_camo_drop=$(echo "$coll_break" | jq -r --arg i "$CAMO" '[.on_ground[] | select(.item == $i) | .count] | add // 0')
coll_camo_picked=$(echo "$coll_break" | jq -r --arg i "$CAMO" '.picked_up[$i] // 0')
[ $((coll_frame_drop + coll_frame_picked)) -eq 1 ] || fail "breaking the camo'd collapsible did not drop exactly 1 framed_collapsible_block (ground $coll_frame_drop, picked up $coll_frame_picked)"
[ $((coll_camo_drop + coll_camo_picked)) -eq 1 ] || fail "breaking the framed collapsible block did not drop exactly 1 $CAMO (ground $coll_camo_drop, picked up $coll_camo_picked)"
# A fresh block starts from the declared cube again: the published shape went
# with the block entity.
place_frame "$COLL_ID"
coll_shape_fresh=$(shape_read "$FX" "$FY" "$FZ")
echo "  shape of a fresh collapsible: $coll_shape_fresh"
expect_shape "$coll_shape_fresh" collision "[[0,0,0,1,1,1]]" "a re-placed collapsible did not start from its declared cube"
expect_solid "$coll_shape_fresh" east true "a re-placed collapsible's east face is not solid"
ctl break "$FX" "$FY" "$FZ" --timeout 30 >/dev/null
ctl wait 10 >/dev/null
# The carried recipe crafts: nine framed cubes into four collapsible blocks.
ctl interact 101 200 102 >/dev/null 2>&1 || true
ctl wait 10 >/dev/null
if [ "$(ctl screen | jq -r '.craft_size // 0')" != 3 ]; then
    ctl give minecraft:crafting_table 1 >/dev/null
    wait_item minecraft:crafting_table 1 >/dev/null
    select_item minecraft:crafting_table
    ctl place 101 200 102 >/dev/null
    ctl wait 10 >/dev/null
    ctl interact 101 200 102 >/dev/null
    ctl wait 10 >/dev/null
fi
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not open its 3x3 grid"
ctl command "clear @s framedblocks:framed_cube" >/dev/null
ctl give framedblocks:framed_cube 9 >/dev/null
ctl wait 10 >/dev/null
coll_before=$(count_item "$COLL_ID")
fill_grid framedblocks:framed_cube 100 101 102 103 104 105 106 107 108
echo "  collapsible grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_collapsible_block 4" ] || fail "the collapsible recipe did not give 4 framed_collapsible_block"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
coll_after=$(count_item "$COLL_ID")
echo "  framed_collapsible_block: $coll_before -> $coll_after; framed cubes left $(count_item framedblocks:framed_cube)"
[ "$coll_after" -eq $((coll_before + 4)) ] || fail "crafting the collapsible recipe did not add 4 framed_collapsible_block"
[ "$(count_item framedblocks:framed_cube)" -eq 0 ] || fail "the collapsible recipe did not consume its nine framed cubes"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
}

# Phase 51, callable early for the same reason as phases 49 and 50: the hosted
# inverted leg's timeout is shorter than this scenario.
adj_double_panel_phase() {
echo "== 51. the framed adjustable double panel splits at a stored height along its facing: two camos, a hammer click moves the split, and a break returns the block plus both camos =="
# `FramedAdjustableDoublePanelBlock` (FBContent): the adjustable double panel,
# `BlockType.FRAMED_ADJ_DOUBLE_PANEL` = Shapes.block(), `facing` horizontal,
# one camo per part (`FramedAdjustableDoubleBlockEntity`), the split height
# `firstHeight` (1..15, default 8) stored in the block entity and moved one
# texel by a hammer left click on a split-axis face (`handleDeform`), the camo
# cut at that height along the facing axis.
ADJP_STATE_STR='framedblocks:framed_adj_double_panel[facing=north]'
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
place_frame framedblocks:framed_adj_double_panel
# The facing is fixed for the measured scenario (the placement rule picks it).
ctl command "setblock $FX $FY $FZ $ADJP_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ADJP_STATE=$(frame_state)
echo "  framed adjustable double panel state: $ADJP_STATE"
[ "$ADJP_STATE" = "$ADJP_STATE_STR" ] || fail "the placed framed adjustable double panel is not the north-facing state (state: $ADJP_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the framed adjustable double panel has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl give minecraft:diamond_block 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
wait_item minecraft:diamond_block 1 >/dev/null
# The south face from the south stores the first camo (the part away from
# facing), the north face from the north the second (`hitSecondary`).
select_item "$CAMO"
ctl wait 5 >/dev/null
adjp_gold_before=$(count_item "$CAMO")
adjp_south=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  south-face interact: $adjp_south"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((adjp_gold_before - 1)) ] || fail "applying the camo to the adjustable double panel's first part did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / none" "the south-face click did not store the gold camo on the first part"
ctl command "teleport @s 100 200 98" >/dev/null
ctl wait 20 >/dev/null
NORTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  north viewpoint player: $NORTH_POS"
[ "$NORTH_POS" = "[100,200,98]" ] || fail "the north viewpoint teleport never verified (pos $NORTH_POS)"
aim
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
adjp_diamond_before=$(count_item minecraft:diamond_block)
adjp_north=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  north-face interact: $adjp_north"
ctl wait 10 >/dev/null
[ "$(count_item minecraft:diamond_block)" -eq $((adjp_diamond_before - 1)) ] || fail "applying the camo to the adjustable double panel's second part did not consume one diamond block"
expect_camo "$FX" "$FY" "$FZ" "/ minecraft:diamond_block (item minecraft:diamond_block)" "the north-face click did not store the diamond camo on the second part"
# From the east (ds_view aims at the block centre): at the default height 8
# the split is the panel's middle cut, so gold fills the face's left (south)
# part and diamond its right (north) part. The boundary column is the measure
# (see adj_boundary_x): it is the split plane's projection, so it moves right
# exactly when the stored height grows.
ctl command "time set 6000" >/dev/null
ds_view
adjp_before_shot=$SCRATCH/adjp-before.png
shot "$adjp_before_shot"
ADJP_LEFT_BEFORE=$(count_in_box "$adjp_before_shot" goldshade 0.40 0.32 0.47 0.55)
ADJP_RIGHT_BEFORE=$(count_in_box "$adjp_before_shot" cyanshade 0.51 0.32 0.58 0.55)
read -r ADJP_X_BEFORE ADJP_L_BEFORE <<< "$(adj_panel_edge "$adjp_before_shot")"
echo "  adjustable double panel before the deform: left box gold=$ADJP_LEFT_BEFORE; right box cyan=$ADJP_RIGHT_BEFORE; gold span $ADJP_L_BEFORE..$ADJP_X_BEFORE (per mille)"
[ "$ADJP_LEFT_BEFORE" -ge 300 ] || fail "the adjustable double panel's first part drew almost no gold before the deform ($ADJP_LEFT_BEFORE)"
[ "$ADJP_RIGHT_BEFORE" -ge 300 ] || fail "the adjustable double panel's second part drew almost no diamond cyan before the deform ($ADJP_RIGHT_BEFORE)"
ADJP_WIDTH=$(( ADJP_X_BEFORE - ADJP_L_BEFORE ))
[ "$ADJP_WIDTH" -ge 24 ] || fail "the adjustable double panel's gold span is too narrow to measure ($ADJP_WIDTH per mille)"
# At the default height 8 the gold covers eight texels of the face.
ADJP_TEXEL=$(( ADJP_WIDTH / 8 ))
[ "$ADJP_TEXEL" -ge 1 ] || ADJP_TEXEL=1
# The hammer's left click on the south face widens the first part by one
# texel (`handleDeform`: on the panel's north-facing axis the south face is
# upwards, 8 -> 9), and the click is cancelled so the frame is not dug.
ctl give framedblocks:framed_hammer 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_hammer 1 >/dev/null
ctl command "teleport @s $PX $PY $PZ" >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_hammer
ctl wait 5 >/dev/null
aim
adjp_attack=$(ctl attack)
echo "  hammer left click on the south face: $adjp_attack"
ctl wait 10 >/dev/null
adjp_after_state=$(frame_state)
echo "  state after the deform: $adjp_after_state"
[ "$adjp_after_state" = "$ADJP_STATE_STR" ] || fail "the hammer click broke or turned the adjustable double panel instead of deforming it (state: $adjp_after_state)"
adjp_probe=$(ctl command "data get block $FX $FY $FZ first_height")
echo "  split height readout: $adjp_probe"
adjp_line=$(echo "$adjp_probe" | jq -r '(.chat // [])[]' | grep -F "block data" | head -1)
adjp_height=$(printf '%s' "$adjp_line" | grep -oE '[0-9]+$')
[ "$adjp_height" = 9 ] || fail "the hammer click on the south face did not widen the first part to 9 (read '$adjp_line')"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / minecraft:diamond_block (item minecraft:diamond_block)" "the deform click lost one of the two camos"
ds_view
adjp_after_shot=$SCRATCH/adjp-after.png
shot "$adjp_after_shot"
ADJP_LEFT_AFTER=$(count_in_box "$adjp_after_shot" goldshade 0.40 0.32 0.47 0.55)
ADJP_RIGHT_AFTER=$(count_in_box "$adjp_after_shot" cyanshade 0.51 0.32 0.58 0.55)
read -r ADJP_X_AFTER ADJP_L_AFTER <<< "$(adj_panel_edge "$adjp_after_shot")"
echo "  adjustable double panel after the deform: left box gold=$ADJP_LEFT_AFTER; right box cyan=$ADJP_RIGHT_AFTER; gold span $ADJP_L_AFTER..$ADJP_X_AFTER (per mille)"
[ "$ADJP_LEFT_AFTER" -ge 300 ] || fail "the adjustable double panel's first part drew almost no gold after the deform ($ADJP_LEFT_AFTER)"
[ "$ADJP_RIGHT_AFTER" -ge 300 ] || fail "the adjustable double panel's second part drew almost no diamond cyan after the deform ($ADJP_RIGHT_AFTER)"
[ "$ADJP_X_AFTER" -gt "$ADJP_X_BEFORE" ] || fail "the split did not move toward the facing side: the gold edge is $ADJP_X_AFTER against $ADJP_X_BEFORE before the deform (per mille)"
[ $((ADJP_X_AFTER - ADJP_X_BEFORE)) -ge $((ADJP_TEXEL / 2)) ] || fail "the split moved less than half a texel: $ADJP_X_BEFORE -> $ADJP_X_AFTER per mille, the gold span is $ADJP_WIDTH wide (one texel ~ $ADJP_TEXEL)"
if [ "${SELFTEST_ADJDOUBLEPANEL:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_ADJDOUBLEPANEL ]; then
    echo "== SELFTEST_ADJDOUBLEPANEL: the split was asserted to stay at the centre after the hammer click (it moved) =="
    [ "$ADJP_X_AFTER" -le "$ADJP_X_BEFORE" ] || fail "selftest: the camo boundary moved right from $ADJP_X_BEFORE to $ADJP_X_AFTER as asserted (selftest: must fail)"
fi
# Break: upstream's loot is one adjustable double panel (the port returns the
# camos as items instead of attaching them to it).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
adjp_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $adjp_break"
adjp_frame_drop=$(echo "$adjp_break" | jq -r '[.on_ground[] | select(.item == "framedblocks:framed_adj_double_panel") | .count] | add // 0')
adjp_frame_picked=$(echo "$adjp_break" | jq -r '.picked_up["framedblocks:framed_adj_double_panel"] // 0')
adjp_gold_drop=$(echo "$adjp_break" | jq -r --arg i "$CAMO" '[.on_ground[] | select(.item == $i) | .count] | add // 0')
adjp_gold_picked=$(echo "$adjp_break" | jq -r --arg i "$CAMO" '.picked_up[$i] // 0')
adjp_diamond_drop=$(echo "$adjp_break" | jq -r '[.on_ground[] | select(.item == "minecraft:diamond_block") | .count] | add // 0')
adjp_diamond_picked=$(echo "$adjp_break" | jq -r '.picked_up["minecraft:diamond_block"] // 0')
[ $((adjp_frame_drop + adjp_frame_picked)) -eq 1 ] || fail "breaking the camo'd framed adjustable double panel did not drop exactly 1 framed_adj_double_panel (ground $adjp_frame_drop, picked up $adjp_frame_picked)"
[ $((adjp_gold_drop + adjp_gold_picked)) -eq 1 ] || fail "breaking the framed adjustable double panel did not drop exactly 1 $CAMO (ground $adjp_gold_drop, picked up $adjp_gold_picked)"
[ $((adjp_diamond_drop + adjp_diamond_picked)) -eq 1 ] || fail "breaking the framed adjustable double panel did not drop exactly 1 minecraft:diamond_block (ground $adjp_diamond_drop, picked up $adjp_diamond_picked)"
# The carried recipe crafts: two collapsible blocks into two adjustable double
# panels (the jar's shaped column, now that the collapsible is ported).
ctl interact 101 200 102 >/dev/null 2>&1 || true
ctl wait 10 >/dev/null
if [ "$(ctl screen | jq -r '.craft_size // 0')" != 3 ]; then
    ctl give minecraft:crafting_table 1 >/dev/null
    wait_item minecraft:crafting_table 1 >/dev/null
    select_item minecraft:crafting_table
    ctl place 101 200 102 >/dev/null
    ctl wait 10 >/dev/null
    ctl interact 101 200 102 >/dev/null
    ctl wait 10 >/dev/null
fi
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not open its 3x3 grid"
ctl command "clear @s framedblocks:framed_collapsible_block" >/dev/null
ctl give framedblocks:framed_collapsible_block 2 >/dev/null
ctl wait 10 >/dev/null
adjp_before=$(count_item framedblocks:framed_adj_double_panel)
fill_grid framedblocks:framed_collapsible_block 100 103
echo "  adjustable double panel grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_adj_double_panel 2" ] || fail "the adjustable double panel recipe did not give 2 framed_adj_double_panel"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
adjp_after=$(count_item framedblocks:framed_adj_double_panel)
echo "  framed_adj_double_panel: $adjp_before -> $adjp_after; collapsible left $(count_item framedblocks:framed_collapsible_block)"
[ "$adjp_after" -eq $((adjp_before + 2)) ] || fail "crafting the adjustable double panel recipe did not add 2 framed_adj_double_panel"
[ "$(count_item framedblocks:framed_collapsible_block)" -eq 0 ] || fail "the adjustable double panel recipe did not consume its two collapsible blocks"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
}

# Phase 52, callable early for the same reason as phases 49-51: the hosted
# inverted leg's timeout is shorter than this scenario.
divided_panel_phase() {
echo "== 52. the framed divided panel: two camos in one half-depth panel, the boundary between them read from the east, and a break returning the block plus both camos =="
# `FramedDividedPanelBlock`/`FramedDoubleBlockEntity`: the half-depth panel
# (CommonShapes.PANEL_GENERATOR) split by a horizontal plane into two camo
# parts (the lower slab edge first, the upper second), `facing` horizontal,
# one camo per part, the camo cut to its own half. Its loot is one divided
# panel (`copy_components` of the camo list): the port returns the camos as
# items instead of attaching them to it.
DIVIDED_STATE_STR='framedblocks:framed_divided_panel_horizontal[facing=north]'
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
place_frame framedblocks:framed_divided_panel_horizontal
# The facing is fixed for the measured scenario (the placement rule picks it).
ctl command "setblock $FX $FY $FZ $DIVIDED_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
DIVIDED_STATE=$(frame_state)
echo "  framed divided panel state: $DIVIDED_STATE"
[ "$DIVIDED_STATE" = "$DIVIDED_STATE_STR" ] || fail "the placed framed divided panel is not the north-facing state (state: $DIVIDED_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the framed divided panel has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl give minecraft:diamond_block 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
wait_item minecraft:diamond_block 1 >/dev/null
# The down face from below stores the first camo (the lower part), the up
# face from the platform the second (the upper part), as on the double slab.
ctl command "setblock $FX 199 $FZ air" >/dev/null
ctl command "setblock $FX 197 $FZ minecraft:smooth_stone_slab[type=bottom]" >/dev/null
below_view
select_item "$CAMO"
ctl wait 5 >/dev/null
div_gold_before=$(count_item "$CAMO")
div_below=$(ctl interact "$FX" "$FY" "$FZ" down)
echo "  bottom-face interact from below: $div_below"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((div_gold_before - 1)) ] || fail "applying the camo to the divided panel's lower part did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / none" "the down-face click did not store the gold camo on the first part"
ctl command "teleport @s $PX $PY $PZ" >/dev/null
ctl wait 20 >/dev/null
ctl command "setblock $FX 199 $FZ stone" >/dev/null
ctl command "setblock $FX 197 $FZ air" >/dev/null
aim
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
div_diamond_before=$(count_item minecraft:diamond_block)
div_up=$(ctl interact "$FX" "$FY" "$FZ" up)
echo "  top-face interact: $div_up"
ctl wait 10 >/dev/null
[ "$(count_item minecraft:diamond_block)" -eq $((div_diamond_before - 1)) ] || fail "applying the camo to the divided panel's upper part did not consume one diamond block"
expect_camo "$FX" "$FY" "$FZ" "/ minecraft:diamond_block (item minecraft:diamond_block)" "the up-face click did not store the diamond camo on the second part"
# From the east (ds_view aims at the block centre): the split is the panel's
# middle cut, so gold fills the face below the boundary and diamond above it.
# The boundary row is the measure (adj_boundary): it is the split plane's
# projection. The panel's east face is the half-depth band on the image's
# right of the aim (facing north seen from the east: north is screen-right),
# so the colour boxes stay inside x 0.51..0.55; phase 48/49's y boxes are the
# same east-face geometry.
ctl command "time set 6000" >/dev/null
# The crafting table behind the block would read as gold in a wide scan.
ctl command "setblock 101 200 102 air" >/dev/null
ctl wait 5 >/dev/null
ds_view
div_shot=$SCRATCH/div-both.png
shot "$div_shot"
DIV_LO_GOLD=$(count_in_box "$div_shot" goldshade 0.51 0.62 0.55 0.72)
DIV_UP_CYAN=$(count_in_box "$div_shot" cyanshade 0.51 0.44 0.55 0.56)
DIV_EDGE=$(adj_boundary "$div_shot")
echo "  divided panel from the east: lower box gold=$DIV_LO_GOLD; upper box cyan=$DIV_UP_CYAN; camo boundary row=$DIV_EDGE (per mille)"
[ "$DIV_LO_GOLD" -ge 50 ] || fail "the divided panel's lower part drew almost no gold ($DIV_LO_GOLD)"
[ "$DIV_UP_CYAN" -ge 50 ] || fail "the divided panel's upper part drew almost no diamond cyan ($DIV_UP_CYAN)"
[ "$DIV_EDGE" -ge 420 ] && [ "$DIV_EDGE" -le 700 ] || fail "the camo boundary row $DIV_EDGE (per mille) is not at the panel's centre"
if [ "${SELFTEST_DIVIDEDPANEL:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_DIVIDEDPANEL ]; then
    echo "== SELFTEST_DIVIDEDPANEL: the boundary was asserted to sit inside the gold half (it sits at the centre) =="
    [ "$DIV_EDGE" -le 400 ] || fail "selftest: the camo boundary at $DIV_EDGE per mille is at the centre as asserted (selftest: must fail)"
fi
# Break: upstream's loot is one divided panel (the port returns the camos as
# items instead of attaching them to it).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
div_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $div_break"
div_frame_drop=$(echo "$div_break" | jq -r '[.on_ground[] | select(.item == "framedblocks:framed_divided_panel_horizontal") | .count] | add // 0')
div_frame_picked=$(echo "$div_break" | jq -r '.picked_up["framedblocks:framed_divided_panel_horizontal"] // 0')
div_gold_drop=$(echo "$div_break" | jq -r --arg i "$CAMO" '[.on_ground[] | select(.item == $i) | .count] | add // 0')
div_gold_picked=$(echo "$div_break" | jq -r --arg i "$CAMO" '.picked_up[$i] // 0')
div_diamond_drop=$(echo "$div_break" | jq -r '[.on_ground[] | select(.item == "minecraft:diamond_block") | .count] | add // 0')
div_diamond_picked=$(echo "$div_break" | jq -r '.picked_up["minecraft:diamond_block"] // 0')
[ $((div_frame_drop + div_frame_picked)) -eq 1 ] || fail "breaking the camo'd framed divided panel did not drop exactly 1 framed_divided_panel_horizontal (ground $div_frame_drop, picked up $div_frame_picked)"
[ $((div_gold_drop + div_gold_picked)) -eq 1 ] || fail "breaking the framed divided panel did not drop exactly 1 $CAMO (ground $div_gold_drop, picked up $div_gold_picked)"
[ $((div_diamond_drop + div_diamond_picked)) -eq 1 ] || fail "breaking the framed divided panel did not drop exactly 1 minecraft:diamond_block (ground $div_diamond_drop, picked up $div_diamond_picked)"
# The carried recipe crafts: two framed slab edges in a column into one
# divided panel (the jar's shaped recipe).
ctl interact 101 200 102 >/dev/null 2>&1 || true
ctl wait 10 >/dev/null
if [ "$(ctl screen | jq -r '.craft_size // 0')" != 3 ]; then
    ctl give minecraft:crafting_table 1 >/dev/null
    wait_item minecraft:crafting_table 1 >/dev/null
    select_item minecraft:crafting_table
    ctl place 101 200 102 >/dev/null
    ctl wait 10 >/dev/null
    ctl interact 101 200 102 >/dev/null
    ctl wait 10 >/dev/null
fi
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not open its 3x3 grid"
ctl command "clear @s framedblocks:framed_slab_edge" >/dev/null
ctl give framedblocks:framed_slab_edge 2 >/dev/null
ctl wait 10 >/dev/null
div_before=$(count_item framedblocks:framed_divided_panel_horizontal)
fill_grid framedblocks:framed_slab_edge 100 103
echo "  divided panel grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_divided_panel_horizontal 1" ] || fail "the divided panel recipe did not give 1 framed_divided_panel_horizontal"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
div_after=$(count_item framedblocks:framed_divided_panel_horizontal)
echo "  framed_divided_panel_horizontal: $div_before -> $div_after; slab edges left $(count_item framedblocks:framed_slab_edge)"
[ "$div_after" -eq $((div_before + 1)) ] || fail "crafting the divided panel recipe did not add 1 framed_divided_panel_horizontal"
[ "$(count_item framedblocks:framed_slab_edge)" -eq 0 ] || fail "the divided panel recipe did not consume its two slab edges"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
}

divided_vertical_phase() {
echo "== 53. the framed divided panel (vertical): two camos in one half-depth panel, each part read in its own screen region from the east, and a break returning the block plus both camos =="
# `FramedDividedPanelBlock`/`FramedDoubleBlockEntity`: the half-depth panel
# (CommonShapes.PANEL_GENERATOR) split by a vertical plane along its facing
# into two camo parts, the corner pillar facing `facing` first and the one
# facing its clockwise neighbour second (`calculateParts:70-78`); `facing`
# horizontal, one camo per part, the camo cut to its own quarter. Its loot is
# one divided panel (vertical) (`copy_components` of the camo list): the port
# returns the camos as items instead of attaching them to it.
DIVV_STATE_STR='framedblocks:framed_divided_panel_vertical[facing=east]'
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
place_frame framedblocks:framed_divided_panel_vertical
# The facing is fixed for the measured scenario (the placement rule picks it).
ctl command "setblock $FX $FY $FZ $DIVV_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
DIVV_STATE=$(frame_state)
echo "  framed divided panel (vertical) state: $DIVV_STATE"
[ "$DIVV_STATE" = "$DIVV_STATE_STR" ] || fail "the placed framed divided panel (vertical) is not the east-facing state (state: $DIVV_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the framed divided panel (vertical) has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl give minecraft:diamond_block 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
wait_item minecraft:diamond_block 1 >/dev/null
# The north face (the counter-clockwise side of facing=east) stores the first
# camo, the south face (the clockwise side) the second
# (`calculateCamoGetter:96-111`).
ctl command "teleport @s 100 200 98" >/dev/null
ctl wait 20 >/dev/null
select_item "$CAMO"
ctl wait 5 >/dev/null
divv_gold_before=$(count_item "$CAMO")
divv_north=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  north-face interact: $divv_north"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((divv_gold_before - 1)) ] || fail "applying the camo to the divided panel (vertical)'s first part did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / none" "the north-face click did not store the gold camo on the first part"
ctl command "teleport @s $PX $PY $PZ" >/dev/null
ctl wait 20 >/dev/null
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
divv_diamond_before=$(count_item minecraft:diamond_block)
divv_south=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  south-face interact: $divv_south"
ctl wait 10 >/dev/null
[ "$(count_item minecraft:diamond_block)" -eq $((divv_diamond_before - 1)) ] || fail "applying the camo to the divided panel (vertical)'s second part did not consume one diamond block"
expect_camo "$FX" "$FY" "$FZ" "/ minecraft:diamond_block (item minecraft:diamond_block)" "the south-face click did not store the diamond camo on the second part"
# From the east (ds_view aims at the block centre): facing=east puts the whole
# east half of the block in view, both parts' east faces coplanar at x=16, so
# the split plane is the image's middle column: the north part (first, gold)
# on the right, the south part (second, diamond) on the left.
ctl command "time set 6000" >/dev/null
ctl command "setblock 101 200 102 air" >/dev/null
ctl wait 5 >/dev/null
ds_view
divv_shot=$SCRATCH/divv-both.png
shot "$divv_shot"
DIVV_RIGHT_GOLD=$(count_in_box "$divv_shot" goldshade 0.51 0.45 0.545 0.60)
DIVV_LEFT_CYAN=$(count_in_box "$divv_shot" cyanshade 0.455 0.45 0.49 0.60)
DIVV_COL=$(div_vertical_boundary "$divv_shot")
echo "  divided panel (vertical) from the east: right box gold=$DIVV_RIGHT_GOLD; left box cyan=$DIVV_LEFT_CYAN; camo boundary column=$DIVV_COL (per mille)"
[ "$DIVV_RIGHT_GOLD" -ge 50 ] || fail "the divided panel (vertical)'s first part drew almost no gold ($DIVV_RIGHT_GOLD)"
[ "$DIVV_LEFT_CYAN" -ge 50 ] || fail "the divided panel (vertical)'s second part drew almost no diamond cyan ($DIVV_LEFT_CYAN)"
{ [ "$DIVV_COL" -ge 420 ] && [ "$DIVV_COL" -le 580 ]; } || fail "the camo boundary column $DIVV_COL (per mille) is not at the panel's centre"
if [ "${SELFTEST_DIVIDEDVERTICAL:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_DIVIDEDVERTICAL ]; then
    echo "== SELFTEST_DIVIDEDVERTICAL: the boundary was asserted to sit inside the gold half (it sits at the centre) =="
    [ "$DIVV_COL" -le 400 ] || fail "selftest: the camo boundary at $DIVV_COL per mille is at the centre as asserted (selftest: must fail)"
fi
# Break: upstream's loot is one divided panel (vertical) (the port returns the
# camos as items instead of attaching them to it).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
divv_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $divv_break"
divv_frame_drop=$(echo "$divv_break" | jq -r '[.on_ground[] | select(.item == "framedblocks:framed_divided_panel_vertical") | .count] | add // 0')
divv_frame_picked=$(echo "$divv_break" | jq -r '.picked_up["framedblocks:framed_divided_panel_vertical"] // 0')
divv_gold_drop=$(echo "$divv_break" | jq -r --arg i "$CAMO" '[.on_ground[] | select(.item == $i) | .count] | add // 0')
divv_gold_picked=$(echo "$divv_break" | jq -r --arg i "$CAMO" '.picked_up[$i] // 0')
divv_diamond_drop=$(echo "$divv_break" | jq -r '[.on_ground[] | select(.item == "minecraft:diamond_block") | .count] | add // 0')
divv_diamond_picked=$(echo "$divv_break" | jq -r '.picked_up["minecraft:diamond_block"] // 0')
[ $((divv_frame_drop + divv_frame_picked)) -eq 1 ] || fail "breaking the camo'd framed divided panel (vertical) did not drop exactly 1 framed_divided_panel_vertical (ground $divv_frame_drop, picked up $divv_frame_picked)"
[ $((divv_gold_drop + divv_gold_picked)) -eq 1 ] || fail "breaking the framed divided panel (vertical) did not drop exactly 1 $CAMO (ground $divv_gold_drop, picked up $divv_gold_picked)"
[ $((divv_diamond_drop + divv_diamond_picked)) -eq 1 ] || fail "breaking the framed divided panel (vertical) did not drop exactly 1 minecraft:diamond_block (ground $divv_diamond_drop, picked up $divv_diamond_picked)"
# The carried recipe crafts: two corner pillars in a row into one divided
# panel (vertical) (the jar's shaped recipe).
ctl interact 101 200 102 >/dev/null 2>&1 || true
ctl wait 10 >/dev/null
if [ "$(ctl screen | jq -r '.craft_size // 0')" != 3 ]; then
    ctl give minecraft:crafting_table 1 >/dev/null
    wait_item minecraft:crafting_table 1 >/dev/null
    select_item minecraft:crafting_table
    ctl place 101 200 102 >/dev/null
    ctl wait 10 >/dev/null
    ctl interact 101 200 102 >/dev/null
    ctl wait 10 >/dev/null
fi
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not open its 3x3 grid"
ctl command "clear @s framedblocks:framed_corner_pillar" >/dev/null
ctl give framedblocks:framed_corner_pillar 2 >/dev/null
ctl wait 10 >/dev/null
divv_before=$(count_item framedblocks:framed_divided_panel_vertical)
fill_grid framedblocks:framed_corner_pillar 100 101
echo "  divided panel (vertical) grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_divided_panel_vertical 1" ] || fail "the divided panel (vertical) recipe did not give 1 framed_divided_panel_vertical"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
divv_after=$(count_item framedblocks:framed_divided_panel_vertical)
echo "  framed_divided_panel_vertical: $divv_before -> $divv_after; corner pillars left $(count_item framedblocks:framed_corner_pillar)"
[ "$divv_after" -eq $((divv_before + 1)) ] || fail "crafting the divided panel (vertical) recipe did not add 1 framed_divided_panel_vertical"
[ "$(count_item framedblocks:framed_corner_pillar)" -eq 0 ] || fail "the divided panel (vertical) recipe did not consume its two corner pillars"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
}


# Phase 54, callable early for the same reason as phases 49-53: the hosted
# inverted leg's timeout is shorter than this scenario.
divided_slab_phase() {
echo "== 54. the framed divided slab: two camo slab edges in one slab, each part read in its own screen region from the east, and a break returning the block plus both camos =="
# `FramedDividedSlabBlock`/`FramedDoubleBlockEntity`: the slab half `top`
# names (CommonShapes.SLAB_GENERATOR) split along its `facing` axis into two
# camo parts, the slab edge facing the opposite of `facing` first, the one
# facing `facing` second (`calculateParts:74-84`), one camo per part, the
# camo cut to its own half. Its loot is one divided slab (`copy_components`
# of the camo list): the port returns the camos as items instead of
# attaching them to it.
DIVS_STATE_STR='framedblocks:framed_divided_slab[facing=north,top=false]'
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
place_frame framedblocks:framed_divided_slab
# The facing is fixed for the measured scenario (the placement rule picks it).
ctl command "setblock $FX $FY $FZ $DIVS_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
DIVS_STATE=$(frame_state)
echo "  framed divided slab state: $DIVS_STATE"
[ "$DIVS_STATE" = "$DIVS_STATE_STR" ] || fail "the placed framed divided slab is not the north-facing bottom state (state: $DIVS_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the framed divided slab has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl give minecraft:diamond_block 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
wait_item minecraft:diamond_block 1 >/dev/null
# The south face is the first part's exposed face (the first part is the slab
# edge facing the opposite of `facing`), the north face the second's. The
# aim picks a point inside the slab near the chosen face at the shape's mid
# height, so the ray enters well inside the bottom half - no trench needed.
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 20 >/dev/null
select_item "$CAMO"
ctl wait 5 >/dev/null
divs_gold_before=$(count_item "$CAMO")
divs_south=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  south-face interact: $divs_south"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((divs_gold_before - 1)) ] || fail "applying the camo to the divided slab's first part did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / none" "the south-face click did not store the gold camo on the first part"
ctl command "teleport @s 100.5 200 98.5" >/dev/null
ctl wait 30 >/dev/null
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
divs_diamond_before=$(count_item minecraft:diamond_block)
divs_north=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  north-face interact: $divs_north"
ctl wait 10 >/dev/null
[ "$(count_item minecraft:diamond_block)" -eq $((divs_diamond_before - 1)) ] || fail "applying the camo to the divided slab's second part did not consume one diamond block"
expect_camo "$FX" "$FY" "$FZ" "/ minecraft:diamond_block (item minecraft:diamond_block)" "the north-face click did not store the diamond camo on the second part"
# From the east (ds_view aims at the block centre): facing=north puts the
# south half (first part, gold) on the image's left and the north half
# (second, diamond) on its right; the slab occupies the projection's lower
# band, so the colour boxes are y 0.50-0.66 inside each x half.
ctl command "time set 6000" >/dev/null
# The crafting table behind the block would read as gold in a wide scan.
ctl command "setblock 101 200 102 air" >/dev/null
ctl wait 5 >/dev/null
ds_view
divs_shot=$SCRATCH/divs-both.png
shot "$divs_shot"
DIVS_LEFT_GOLD=$(count_in_box "$divs_shot" goldshade 0.43 0.50 0.495 0.66)
DIVS_RIGHT_CYAN=$(count_in_box "$divs_shot" cyanshade 0.505 0.50 0.57 0.66)
DIVS_COL=$(div_slab_boundary "$divs_shot")
echo "  divided slab from the east: left box gold=$DIVS_LEFT_GOLD; right box cyan=$DIVS_RIGHT_CYAN; camo boundary column=$DIVS_COL (per mille)"
[ "$DIVS_LEFT_GOLD" -ge 50 ] || fail "the divided slab's first part drew almost no gold ($DIVS_LEFT_GOLD)"
[ "$DIVS_RIGHT_CYAN" -ge 50 ] || fail "the divided slab's second part drew almost no diamond cyan ($DIVS_RIGHT_CYAN)"
{ [ "$DIVS_COL" -ge 420 ] && [ "$DIVS_COL" -le 580 ]; } || fail "the camo boundary column $DIVS_COL (per mille) is not at the slab's centre"
if [ "${SELFTEST_DIVIDEDSLAB:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_DIVIDEDSLAB ]; then
    echo "== SELFTEST_DIVIDEDSLAB: the boundary was asserted to sit inside the gold half (it sits at the slab's centre) =="
    [ "$DIVS_COL" -le 400 ] || fail "selftest: the camo boundary at $DIVS_COL per mille is at the centre as asserted (selftest: must fail)"
fi
# Break: upstream's loot is one divided slab (the port returns the camos as
# items instead of attaching them to it).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
divs_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $divs_break"
divs_frame_drop=$(echo "$divs_break" | jq -r '[.on_ground[] | select(.item == "framedblocks:framed_divided_slab") | .count] | add // 0')
divs_frame_picked=$(echo "$divs_break" | jq -r '.picked_up["framedblocks:framed_divided_slab"] // 0')
divs_gold_drop=$(echo "$divs_break" | jq -r --arg i "$CAMO" '[.on_ground[] | select(.item == $i) | .count] | add // 0')
divs_gold_picked=$(echo "$divs_break" | jq -r --arg i "$CAMO" '.picked_up[$i] // 0')
divs_diamond_drop=$(echo "$divs_break" | jq -r '[.on_ground[] | select(.item == "minecraft:diamond_block") | .count] | add // 0')
divs_diamond_picked=$(echo "$divs_break" | jq -r '.picked_up["minecraft:diamond_block"] // 0')
[ $((divs_frame_drop + divs_frame_picked)) -eq 1 ] || fail "breaking the camo'd framed divided slab did not drop exactly 1 framed_divided_slab (ground $divs_frame_drop, picked up $divs_frame_picked)"
[ $((divs_gold_drop + divs_gold_picked)) -eq 1 ] || fail "breaking the framed divided slab did not drop exactly 1 $CAMO (ground $divs_gold_drop, picked up $divs_gold_picked)"
[ $((divs_diamond_drop + divs_diamond_picked)) -eq 1 ] || fail "breaking the framed divided slab did not drop exactly 1 minecraft:diamond_block (ground $divs_diamond_drop, picked up $divs_diamond_picked)"
# The carried recipe crafts: two slab edges in a column into one divided slab
# (the jar's shaped recipe).
ctl interact 101 200 102 >/dev/null 2>&1 || true
ctl wait 10 >/dev/null
if [ "$(ctl screen | jq -r '.craft_size // 0')" != 3 ]; then
    ctl give minecraft:crafting_table 1 >/dev/null
    wait_item minecraft:crafting_table 1 >/dev/null
    select_item minecraft:crafting_table
    ctl place 101 200 102 >/dev/null
    ctl wait 10 >/dev/null
    ctl interact 101 200 102 >/dev/null
    ctl wait 10 >/dev/null
fi
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not open its 3x3 grid"
ctl command "clear @s framedblocks:framed_slab_edge" >/dev/null
ctl give framedblocks:framed_slab_edge 2 >/dev/null
ctl wait 10 >/dev/null
divs_before=$(count_item framedblocks:framed_divided_slab)
fill_grid framedblocks:framed_slab_edge 100 101
echo "  divided slab grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_divided_slab 1" ] || fail "the divided slab recipe did not give 1 framed_divided_slab"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
divs_after=$(count_item framedblocks:framed_divided_slab)
echo "  framed_divided_slab: $divs_before -> $divs_after; slab edges left $(count_item framedblocks:framed_slab_edge)"
[ "$divs_after" -eq $((divs_before + 1)) ] || fail "crafting the divided slab recipe did not add 1 framed_divided_slab"
[ "$(count_item framedblocks:framed_slab_edge)" -eq 0 ] || fail "the divided slab recipe did not consume its two slab edges"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
}


# Phase 55, callable early for the same reason as phases 49-54: the hosted
# inverted leg's timeout is shorter than this scenario.
# The verified viewpoint: teleport, aim twice, and gate on the reported block
# position (the phase-13 pattern: `state`'s crosshair target is unreliable,
# the position is the gate and the screenshot's hue counts are the aim
# evidence).
divsl_view() { # x y z look-x look-y look-z expected-block-pos
    local attempt pos
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s $1 $2 $3" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at "$4" "$5" "$6" >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at "$4" "$5" "$6" >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "$7" ] && return 0
    done
    echo "  last position: $pos (wanted $7)"
    return 1
}

divided_slope_phase() {
echo "== 55. the framed divided slope: two camo half slopes in one wedge, each part read in its own screen region from the south, and a break returning the block plus both camos =="
# `FramedDividedSlopeBlock`/`FramedDoubleBlockEntity`: the slope wedge
# (`SlopeShapes.INSTANCE`, `BlockType.java:49`) split into two camo parts
# (`calculateParts`), each a half slope - for a vertical `slope_type` the
# west half first and the east second (`HalfSlopeShapes`), for `horizontal`
# the bottom vertical half slope first and the top second
# (`VerticalHalfSlopeShapes`) - one camo per part, the camo cut to its own
# half. Its loot is one divided slope (`copy_components` of the camo list):
# the port returns the camos as items instead of attaching them to it.
DIVSL_STATE_STR='framedblocks:framed_divided_slope[alt_slope=false,facing=north,slope_type=bottom]'
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
place_frame framedblocks:framed_divided_slope
# The facing and type are fixed for the measured scenario (the placement rule
# picks them upstream; this port does not port it).
ctl command "setblock $FX $FY $FZ $DIVSL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
DIVSL_STATE=$(frame_state)
echo "  framed divided slope state: $DIVSL_STATE"
[ "$DIVSL_STATE" = "$DIVSL_STATE_STR" ] || fail "the placed framed divided slope is not the north-facing bottom state (state: $DIVSL_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the framed divided slope has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl give minecraft:diamond_block 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
wait_item minecraft:diamond_block 1 >/dev/null
# The west face belongs to the first part (the west half) and the east face
# to the second: click each from outside it in survival, consuming exactly
# one item.
divsl_view 98.5 200 100.5 100.5 200.5 100.5 '[98,200,100]' || fail "the divided slope's west viewpoint never verified"
select_item "$CAMO"
ctl wait 5 >/dev/null
divsl_gold_before=$(count_item "$CAMO")
divsl_west=$(ctl interact "$FX" "$FY" "$FZ" west)
echo "  west-face interact: $divsl_west"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((divsl_gold_before - 1)) ] || fail "applying the camo to the divided slope's first part did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / none" "the west-face click did not store the gold camo on the first part"
divsl_view 101.5 200 100.5 100.5 200.5 100.5 '[101,200,100]' || fail "the divided slope's east viewpoint never verified"
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
divsl_diamond_before=$(count_item minecraft:diamond_block)
divsl_east=$(ctl interact "$FX" "$FY" "$FZ" east)
echo "  east-face interact: $divsl_east"
ctl wait 10 >/dev/null
[ "$(count_item minecraft:diamond_block)" -eq $((divsl_diamond_before - 1)) ] || fail "applying the camo to the divided slope's second part did not consume one diamond block"
expect_camo "$FX" "$FY" "$FZ" "/ minecraft:diamond_block (item minecraft:diamond_block)" "the east-face click did not store the diamond camo on the second part"
# From the south both halves are side by side (the split plane is parallel to
# that view): the west half (first, gold) on the image's left, the east half
# (second, diamond) on its right.
ctl command "time set 6000" >/dev/null
# The crafting table beside the viewpoint would read as gold in a wide scan.
ctl command "setblock 101 200 102 air" >/dev/null
ctl wait 5 >/dev/null
divsl_view 100.5 200 102 100.5 200.5 100.5 '[100,200,102]' || fail "the divided slope's south viewpoint never verified"
divsl_shot=$SCRATCH/divsl-both.png
shot "$divsl_shot"
# The block is centred on the split plane (the camera sits on it, x=0.5 of the
# image), so a wide box on each side is scale-independent evidence: whatever
# the projection, the first part can only draw left of the plane and the
# second only right of it. From this south viewpoint (looking down ~37 deg)
# the horizon is above the top edge, so no sky shares the cyan predicate.
DIVSL_LEFT_GOLD=$(count_in_box "$divsl_shot" goldshade 0.35 0.30 0.499 0.75)
DIVSL_LEFT_CYAN=$(count_in_box "$divsl_shot" cyanshade 0.35 0.30 0.499 0.75)
DIVSL_RIGHT_CYAN=$(count_in_box "$divsl_shot" cyanshade 0.501 0.30 0.65 0.75)
DIVSL_RIGHT_GOLD=$(count_in_box "$divsl_shot" goldshade 0.501 0.30 0.65 0.75)
echo "  divided slope from the south: left box gold=$DIVSL_LEFT_GOLD cyan=$DIVSL_LEFT_CYAN; right box cyan=$DIVSL_RIGHT_CYAN gold=$DIVSL_RIGHT_GOLD"
[ "$DIVSL_LEFT_GOLD" -ge 50 ] || fail "the divided slope's first part drew almost no gold ($DIVSL_LEFT_GOLD)"
[ "$DIVSL_RIGHT_CYAN" -ge 50 ] || fail "the divided slope's second part drew almost no diamond cyan ($DIVSL_RIGHT_CYAN)"
if [ "${SELFTEST_DIVIDEDSLOPE:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_DIVIDEDSLOPE ]; then
    echo "== SELFTEST_DIVIDEDSLOPE: the left region was asserted to read cyan (it reads gold: the first camo is cut to the west half) =="
    [ "$DIVSL_LEFT_CYAN" -gt "$DIVSL_LEFT_GOLD" ] || fail "selftest: the left region reads gold as asserted (selftest: must fail)"
fi
# Break: upstream's loot is one divided slope (the port returns the camos as
# items instead of attaching them to it).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
divsl_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $divsl_break"
divsl_frame_drop=$(echo "$divsl_break" | jq -r '[.on_ground[] | select(.item == "framedblocks:framed_divided_slope") | .count] | add // 0')
divsl_frame_picked=$(echo "$divsl_break" | jq -r '.picked_up["framedblocks:framed_divided_slope"] // 0')
divsl_gold_drop=$(echo "$divsl_break" | jq -r --arg i "$CAMO" '[.on_ground[] | select(.item == $i) | .count] | add // 0')
divsl_gold_picked=$(echo "$divsl_break" | jq -r --arg i "$CAMO" '.picked_up[$i] // 0')
divsl_diamond_drop=$(echo "$divsl_break" | jq -r '[.on_ground[] | select(.item == "minecraft:diamond_block") | .count] | add // 0')
divsl_diamond_picked=$(echo "$divsl_break" | jq -r '.picked_up["minecraft:diamond_block"] // 0')
[ $((divsl_frame_drop + divsl_frame_picked)) -eq 1 ] || fail "breaking the camo'd framed divided slope did not drop exactly 1 framed_divided_slope (ground $divsl_frame_drop, picked up $divsl_frame_picked)"
[ $((divsl_gold_drop + divsl_gold_picked)) -eq 1 ] || fail "breaking the framed divided slope did not drop exactly 1 $CAMO (ground $divsl_gold_drop, picked up $divsl_gold_picked)"
[ $((divsl_diamond_drop + divsl_diamond_picked)) -eq 1 ] || fail "breaking the framed divided slope did not drop exactly 1 minecraft:diamond_block (ground $divsl_diamond_drop, picked up $divsl_diamond_picked)"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
}


# Phase 56, callable early for the same reason as phases 49-55: the hosted
# inverted leg's timeout is shorter than this scenario.
half_slope_east_view() { # z -> verified [102,200,100] east viewpoint aimed at that z
    local z=$1 attempt pos
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 $z" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 "$z" >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 "$z" >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && return 0
    done
    echo "  half slope east viewpoint (z=$z) never verified (pos $pos)"
    return 1
}

half_slope_phase() {
echo "== 56. the framed half slope: the slope cut to its east half wearing gold on that half, crafted from a slope and a hammer, two crafting the divided slope, and placed by its exact facing/half/side =="
# `FramedHalfSlopeBlock` (`FBContent.java:183`): state `facing`, `top` and
# `right` (`:30-33`, default `top=false`, `right=false`) plus the SlopeToggle
# Block `alt_slope` (`BlockUtils.java:68-70`, declared inert as on the slope).
# Shapes `HalfSlopeShapes` = SlopeShapes intersected with the west/east PANEL
# (`CommonShapes.java:30-34`, `:26-40`); placement `withHorizontalFacing` +
# `withTop` + `withRight` (`:44-51`); wrench PRIMARY turns FACING with the
# camo carried, SECONDARY cycles TOP (clockwise) / RIGHT (counter-clockwise)
# without notifying (`:53-58`, `:85`, `WrenchRotationMode.java:50-55`). The
# jar recipes: shapeless slope + hammer -> 2 half slopes, shaped SS (two half
# slopes) -> 1 divided slope.
HS_STATE_STR='framedblocks:framed_half_slope[alt_slope=false,facing=east,right=true,top=false]'
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null 2>&1 || true
ctl wait 10 >/dev/null
if [ "$(ctl screen | jq -r '.craft_size // 0')" != 3 ]; then
    ctl give minecraft:crafting_table 1 >/dev/null
    wait_item minecraft:crafting_table 1 >/dev/null
    select_item minecraft:crafting_table
    ctl place 101 200 102 >/dev/null
    ctl wait 10 >/dev/null
    ctl interact 101 200 102 >/dev/null
    ctl wait 10 >/dev/null
fi
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed half slope recipes"
ctl give framedblocks:framed_slope 1 >/dev/null
ctl give framedblocks:framed_hammer 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_slope 1 >/dev/null
wait_item framedblocks:framed_hammer 1 >/dev/null
hs_before=$(count_item framedblocks:framed_half_slope)
fill_grid_checked framedblocks:framed_slope 100
fill_grid_checked framedblocks:framed_hammer 101
return_cursor
echo "  half slope grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_half_slope 2" ] || fail "the half slope recipe (framed slope + framed hammer) did not give 2 framed_half_slope"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
hs_after=$(count_item framedblocks:framed_half_slope)
echo "  half slopes: $hs_before -> $hs_after; slope left $(count_item framedblocks:framed_slope); hammer left $(count_item framedblocks:framed_hammer)"
[ "$hs_after" -eq $((hs_before + 2)) ] || fail "the half slope recipe did not give 2 framed_half_slope ($hs_before -> $hs_after)"
[ "$(count_item framedblocks:framed_slope)" -eq 0 ] || fail "the half slope recipe did not consume its framed slope"
[ "$(count_item framedblocks:framed_hammer)" -eq 0 ] || fail "the half slope recipe did not consume its framed hammer"
# The divided slope's shaped recipe SS (two half slopes -> 1 divided slope),
# carried now that its ingredient ships.
divsl_before=$(count_item framedblocks:framed_divided_slope)
fill_grid_checked framedblocks:framed_half_slope 100 101
return_cursor
echo "  divided slope grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_divided_slope 1" ] || fail "the divided slope recipe (two half slopes) did not give 1 framed_divided_slope"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
divsl_after=$(count_item framedblocks:framed_divided_slope)
echo "  framed_divided_slope: $divsl_before -> $divsl_after; half slopes left $(count_item framedblocks:framed_half_slope)"
[ "$divsl_after" -eq $((divsl_before + 1)) ] || fail "crafting the divided slope recipe did not add 1 framed_divided_slope"
[ "$(count_item framedblocks:framed_half_slope)" -eq 0 ] || fail "the divided slope recipe did not consume its two half slopes"
# Place by exact state (east-facing bottom east half = south half), prove
# its block entity exists (`none`), then apply gold by a survival right
# click on the visible south half of the east face.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl command "setblock 101 200 102 air" >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $HS_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
HS_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed half slope state: $HS_STATE"
frame_is "$HS_STATE_STR" || fail "the placed framed half slope is not the east right bottom state (state: $HS_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed half slope has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
half_slope_east_view 100.75 || fail "the half slope east click viewpoint never verified"
select_item "$CAMO"
ctl wait 5 >/dev/null
hs_gold_before=$(count_item "$CAMO")
hs_click=$(ctl interact "$FX" "$FY" "$FZ" east)
echo "  half slope interact: $hs_click"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((hs_gold_before - 1)) ] || fail "applying the camo to the framed half slope did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the framed half slope did not store the applied camo"
# From the east the east face at x=16 spans the full height but only the
# right=true state's world z 8..16 (south half = image left), while the full
# east-facing slope fills both halves.
ctl command "time set 6000" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl wait 5 >/dev/null
half_slope_east_view 100.5 || fail "the half slope east screenshot viewpoint never verified"
hs_shot=$SCRATCH/halfsl-east.png
shot "$hs_shot"
HS_LEFT_GOLD=$(count_in_box "$hs_shot" "$PRESENT" 0.35 0.30 0.499 0.75)
HS_RIGHT_GOLD=$(count_in_box "$hs_shot" "$PRESENT" 0.501 0.30 0.65 0.75)
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 5 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_slope[alt_slope=false,facing=east,slope_type=bottom]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the full-slope control did not store the camo"
half_slope_east_view 100.5 || fail "the full slope east screenshot viewpoint never verified"
hs_ctrl_shot=$SCRATCH/halfsl-control.png
shot "$hs_ctrl_shot"
HS_CTRL_LEFT=$(count_in_box "$hs_ctrl_shot" "$PRESENT" 0.35 0.30 0.499 0.75)
HS_CTRL_RIGHT=$(count_in_box "$hs_ctrl_shot" "$PRESENT" 0.501 0.30 0.65 0.75)
echo "  half slope from the east: south-half(left) $PRESENT=$HS_LEFT_GOLD; north-half(right) $PRESENT=$HS_RIGHT_GOLD"
echo "  full-slope control from the east: south-half(left) $PRESENT=$HS_CTRL_LEFT; north-half(right) $PRESENT=$HS_CTRL_RIGHT"
[ "$HS_LEFT_GOLD" -ge 50 ] || fail "the framed half slope drew almost no $PRESENT in its own south-half region from the east ($HS_LEFT_GOLD)"
[ "$HS_CTRL_LEFT" -ge 200 ] || fail "the full-slope control drew almost no $PRESENT in the south half from the east ($HS_CTRL_LEFT)"
[ "$HS_CTRL_RIGHT" -ge 200 ] || fail "the full-slope control drew almost no $PRESENT in the north half from the east ($HS_CTRL_RIGHT)"
[ $((HS_LEFT_GOLD * 100)) -ge $((HS_CTRL_LEFT * 50)) ] \
    || fail "the half slope's south half drew far less $PRESENT than the full slope's ($HS_LEFT_GOLD vs $HS_CTRL_LEFT), so its own half is not drawn"
[ $((HS_RIGHT_GOLD * 4)) -le "$HS_CTRL_RIGHT" ] \
    || fail "the half slope drew $PRESENT in the empty north half too ($HS_RIGHT_GOLD vs full-slope $HS_CTRL_RIGHT), so its camo is not cut to the half"
if [ "${SELFTEST_HALFSLOPE:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_HALFSLOPE ]; then
    echo "== SELFTEST_HALFSLOPE: the half slope's north half was asserted to fill like the full slope's (it is empty: the camo is cut to the south half) =="
    [ "$HS_RIGHT_GOLD" -ge "$HS_CTRL_RIGHT" ] || fail "selftest: the half slope's north half read $HS_RIGHT_GOLD against the full slope's $HS_CTRL_RIGHT (selftest: must fail)"
fi
# Wrench: PRIMARY turns FACING and notifies the block entity (the camo
# carrier-rotates), the sneaking click turns back; resetting the state
# between the two legs keeps the visible half under the same verified ray.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 5 >/dev/null
ctl command "setblock $FX $FY $FZ $HS_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the wrench-leg half slope did not store the camo"
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
half_slope_east_view 100.75 || fail "the half slope wrench viewpoint never verified"
hs_wrench1=$(ctl interact "$FX" "$FY" "$FZ" east)
echo "  half slope wrench click 1: $hs_wrench1"
ctl wait 20 >/dev/null
HS_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after wrench click 1: $HS_WRENCH1"
frame_is 'framedblocks:framed_half_slope[alt_slope=false,facing=south,right=true,top=false]' \
    || fail "the wrench did not turn the half slope facing east -> south (state: $HS_WRENCH1)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the wrench click changed the half slope's camo"
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 5 >/dev/null
ctl command "setblock $FX $FY $FZ $HS_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the sneaking-wrench-leg half slope did not store the camo"
half_slope_east_view 100.75 || fail "the half slope sneaking-wrench viewpoint never verified"
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
hs_wrench2=$(ctl interact "$FX" "$FY" "$FZ" east)
echo "  half slope wrench click 2 (sneaking): $hs_wrench2"
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
HS_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after wrench click 2: $HS_WRENCH2"
frame_is 'framedblocks:framed_half_slope[alt_slope=false,facing=north,right=true,top=false]' \
    || fail "the sneaking wrench did not turn the half slope facing east -> north (state: $HS_WRENCH2)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the sneaking wrench click changed the half slope's camo"
# Placement: withHorizontalFacing + withTop + withRight
# (`FramedHalfSlopeBlock.getStateForPlacement:44-51`).
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_half_slope 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_half_slope 1 >/dev/null
hs_place1_before=$(count_item framedblocks:framed_half_slope)
ctl command "teleport @s 100.25 200 98" >/dev/null
ctl wait 20 >/dev/null
ctl look-at 100.25 200.0 100.5 >/dev/null
ctl wait 20 >/dev/null
HS_POS1=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  half slope up-face placement viewpoint: $HS_POS1"
[ "$HS_POS1" = "[100,200,98]" ] || fail "the half slope up-face placement viewpoint never verified (pos $HS_POS1)"
select_item framedblocks:framed_half_slope
ctl wait 5 >/dev/null
hs_place1=$(ctl interact 100 199 100 up)
echo "  half slope placement (up face) interact: $hs_place1"
ctl wait 20 >/dev/null
HS_PLACED1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed half slope state (up face): $HS_PLACED1"
frame_is 'framedblocks:framed_half_slope[alt_slope=false,facing=south,right=true,top=false]' \
    || fail "placing the half slope on an up face by a south-looking player did not take facing=south,right=true,top=false (state: $HS_PLACED1)"
[ "$(count_item framedblocks:framed_half_slope)" -eq $((hs_place1_before - 1)) ] || fail "placing the half slope on the up face did not consume one framed_half_slope"
expect_camo "$FX" "$FY" "$FZ" "= none" "the player-placed half slope has no block entity on its template"
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 5 >/dev/null
ctl command "setblock 99 200 100 minecraft:stone" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_half_slope 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_half_slope 1 >/dev/null
hs_place2_before=$(count_item framedblocks:framed_half_slope)
ctl command "teleport @s 101.8 200 100.25" >/dev/null
ctl wait 20 >/dev/null
ctl look-at 100.0 200.75 100.25 >/dev/null
ctl wait 20 >/dev/null
HS_POS2=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  half slope east-face placement viewpoint: $HS_POS2"
[ "$HS_POS2" = "[101,200,100]" ] || fail "the half slope east-face placement viewpoint never verified (pos $HS_POS2)"
select_item framedblocks:framed_half_slope
ctl wait 5 >/dev/null
hs_place2=$(ctl interact 99 200 100 east)
echo "  half slope placement (east face) interact: $hs_place2"
ctl wait 20 >/dev/null
HS_PLACED2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed half slope state (east face): $HS_PLACED2"
frame_is 'framedblocks:framed_half_slope[alt_slope=false,facing=west,right=true,top=true]' \
    || fail "placing the half slope against an east face at the upper south quarter did not take facing=west,right=true,top=true (state: $HS_PLACED2)"
[ "$(count_item framedblocks:framed_half_slope)" -eq $((hs_place2_before - 1)) ] || fail "placing the half slope against the east face did not consume one framed_half_slope"
expect_camo "$FX" "$FY" "$FZ" "= none" "the east-face-placed half slope has no block entity on its template"
ctl command "setblock 99 200 100 air" >/dev/null
ctl wait 10 >/dev/null
# Break: the half slope and its camo item return together.
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $HS_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the break-leg half slope did not store the camo"
ctl command "teleport @s 101.8 200 100.75" >/dev/null
ctl wait 20 >/dev/null
ctl look-at 100.95 200.5 100.75 >/dev/null
ctl wait 10 >/dev/null
ctl look-at 100.95 200.5 100.75 >/dev/null
ctl wait 10 >/dev/null
HS_BREAK_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg viewpoint player: $HS_BREAK_POS"
[ "$HS_BREAK_POS" = "[101,200,100]" ] || fail "the half slope break-leg teleport never verified (pos $HS_BREAK_POS)"
hs_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $hs_break"
hs_frame_drop=$(echo "$hs_break" | jq -r '[.on_ground[] | select(.item == "framedblocks:framed_half_slope") | .count] | add // 0')
hs_frame_picked=$(echo "$hs_break" | jq -r '.picked_up["framedblocks:framed_half_slope"] // 0')
hs_gold_drop=$(echo "$hs_break" | jq -r --arg i "$CAMO" '[.on_ground[] | select(.item == $i) | .count] | add // 0')
hs_gold_picked=$(echo "$hs_break" | jq -r --arg i "$CAMO" '.picked_up[$i] // 0')
echo "  break drops: half_slope ground=$hs_frame_drop picked=$hs_frame_picked; $CAMO ground=$hs_gold_drop picked=$hs_gold_picked"
[ $((hs_frame_drop + hs_frame_picked)) -eq 1 ] || fail "breaking the camo'd framed half slope did not drop exactly 1 framed_half_slope (ground $hs_frame_drop, picked up $hs_frame_picked)"
[ $((hs_gold_drop + hs_gold_picked)) -eq 1 ] || fail "breaking the framed half slope did not drop exactly 1 $CAMO (ground $hs_gold_drop, picked up $hs_gold_picked)"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
}


cleanup() {
    rc=$?
    trap - DEBUG
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    # A ctl command can fail without a line of its own (its reply is often
    # redirected): the game's log is where the reason is, so keep its tail in
    # the transcript artifact when the run fails.
    if [ "$rc" -ne 0 ] && [ -n "${LOG:-}" ] && [ -f "$HORIZON_HOME/logs/latest.log" ]; then
        {
            echo "== game log tail (the run failed with $rc) =="
            tail -n 160 "$HORIZON_HOME/logs/latest.log"
        } >> "$LOG" 2>/dev/null || true
    fi
    if [ "$rc" -ne 0 ]; then
        echo "  last command: line ${E2E_LAST_LINE:-?}: ${E2E_LAST:-?}"
    fi
    if [ "$KEEP" = 1 ]; then
        echo "  kept: $SCRATCH"
    else
        rm -rf "$SCRATCH" || true
    fi
    echo "EXIT:$rc"
}
trap cleanup EXIT

if [ "${DEV_MOD_CONTENT:-0}" = 1 ]; then
    echo "== launch (creative scene, survival accounting, offscreen renderer, content .hmod only) =="
else
    echo "== launch (creative scene, survival accounting, offscreen renderer, mod in the launcher build) =="
fi
launch
echo "  state: $(ctl state | jq -c '{pos:.player.position,on_ground:.player.on_ground,screen:.screen}')"

# The inverted SELFTEST leg is cut at 2400 s before the last phase would run:
# with the family inversion set, run that phase here, right after the launch.
if [ "${SELFTEST:-0}" = SELFTEST_ADJDOUBLESLAB ] || [ "${SELFTEST_ADJDOUBLESLAB:-0}" = 1 ]; then
    adj_double_slab_phase
fi
if [ "${SELFTEST:-0}" = SELFTEST_ADJDOUBLEPANEL ] || [ "${SELFTEST_ADJDOUBLEPANEL:-0}" = 1 ]; then
    adj_double_panel_phase
fi
if [ "${SELFTEST:-0}" = SELFTEST_DIVIDEDPANEL ] || [ "${SELFTEST_DIVIDEDPANEL:-0}" = 1 ]; then
    divided_panel_phase
fi
if [ "${SELFTEST:-0}" = SELFTEST_DIVIDEDVERTICAL ] || [ "${SELFTEST_DIVIDEDVERTICAL:-0}" = 1 ]; then
    divided_vertical_phase
fi
if [ "${SELFTEST:-0}" = SELFTEST_DIVIDEDSLAB ] || [ "${SELFTEST_DIVIDEDSLAB:-0}" = 1 ]; then
    divided_slab_phase
fi
if [ "${SELFTEST:-0}" = SELFTEST_DIVIDEDSLOPE ] || [ "${SELFTEST_DIVIDEDSLOPE:-0}" = 1 ]; then
    divided_slope_phase
fi
if [ "${SELFTEST:-0}" = SELFTEST_HALFSLOPE ] || [ "${SELFTEST_HALFSLOPE:-0}" = 1 ]; then
    half_slope_phase
fi
if [ "${SELFTEST:-0}" = SELFTEST_COLLAPSIBLE ] || [ "${SELFTEST_COLLAPSIBLE:-0}" = 1 ]; then
    collapsible_phase
fi
if [ "${SELFTEST:-0}" = shape ] || [ "${SELFTEST_BESHAPE:-0}" = 1 ]; then
    collapsible_phase
fi

echo "== 1. the frame draws its own texture =="
ctl setblock "$FX" "$FY" "$FZ" framedblocks:framed_cube >/dev/null
ctl wait 20 >/dev/null
aim
BEFORE=$SCRATCH/before.png
shot "$BEFORE"
expect_colour "$BEFORE" brown 1500 "the framed cube drew no frame texture"
expect_no_colour "$BEFORE" "$PRESENT" 300 "the frame already shows the camo colour before any camo was applied"

echo "== 2. the block entity starts without a camo =="
expect_camo "$FX" "$FY" "$FZ" "= none" "the fresh frame's block entity already holds a camo"

echo "== 3. a right click with $CAMO applies the camo =="
ctl give "$CAMO" 4 >/dev/null
wait_item "$CAMO" 1 >/dev/null
before_count=$(count_item "$CAMO")
[ "$before_count" -ge 1 ] || fail "the client never saw the $CAMO the server gave"
apply_camo "$CAMO"
after_count=$(count_item "$CAMO")
echo "  $CAMO before: $before_count, after: $after_count"
[ "$after_count" -eq $((before_count - 1)) ] || fail "applying the camo did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the block entity does not store the applied camo"
if [ "$SELFTEST" = 1 ]; then
    # The hosted SELFTEST step accepts only an inversion whose log carries its
    # marker (`(selftest, must fail)` for the generic leg, `(selftest: must
    # fail)` for a family one): a leg that exits non-zero elsewhere is retried,
    # never accepted (template-pipeline.yml SELFTEST step).
    echo "== SELFTEST: the applied camo must read minecraft:diamond_block (selftest, must fail) =="
    expect_camo "$FX" "$FY" "$FZ" "minecraft:diamond_block" \
        "selftest: the stored camo was asserted to be a diamond block (selftest, must fail)"
fi
AFTER=$SCRATCH/after.png
shot "$AFTER"
expect_colour "$AFTER" "$PRESENT" 3000 "the camo was not drawn in the frame's place"
# The full cube's pixel count is the ruler the cut-to-shape phases measure against.
CUBE_GOLD=$(count_colour "$AFTER" "$PRESENT")
echo "  full-cube $PRESENT pixels: $CUBE_GOLD"

echo "== 4. breaking the frame drops the frame and the camo item =="
aim
broken=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $broken"
frame_drop=$(echo "$broken" | jq -r '.drops["framedblocks:framed_cube"] // 0')
camo_drop=$(echo "$broken" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$frame_drop" -ge 1 ] || fail "breaking the frame dropped no framed_cube"
[ "$camo_drop" -ge 1 ] || fail "breaking the camo'd frame dropped no $CAMO"

echo "== 5. the framed hammer removes a camo and gives it back =="
ctl setblock "$FX" "$FY" "$FZ" framedblocks:framed_cube >/dev/null
ctl wait 20 >/dev/null
apply_camo "$CAMO"
gold_before=$(count_item "$CAMO")
ctl give framedblocks:framed_hammer 1 >/dev/null
wait_item framedblocks:framed_hammer 1 >/dev/null
select_item framedblocks:framed_hammer
ctl wait 5 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_removed "the hammer did not clear the camo"
gold_after=$(count_item "$CAMO")
echo "  $CAMO before the hammer: $gold_before, after: $gold_after"
[ "$gold_after" -eq $((gold_before + 1)) ] || fail "the hammer did not give the camo item back"
expect_camo "$FX" "$FY" "$FZ" "= none" "the hammer did not clear the camo"
aim
cleared=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
cleared_camo=$(echo "$cleared" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
echo "  break after removal: $cleared"
[ "$cleared_camo" -eq 0 ] || fail "a frame whose camo the hammer removed dropped $CAMO anyway"

echo "== 6. a frame with no camo drops no camo item =="
ctl setblock "$FX" "$FY" "$FZ" framedblocks:framed_cube >/dev/null
ctl wait 20 >/dev/null
aim
plain=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $plain"
plain_frame=$(echo "$plain" | jq -r '.drops["framedblocks:framed_cube"] // 0')
plain_camo=$(echo "$plain" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$plain_frame" -ge 1 ] || fail "breaking the plain frame dropped no framed_cube"
[ "$plain_camo" -eq 0 ] || fail "a frame without a camo dropped $CAMO anyway"

echo "== 7. the camo is a block state and the client draws its properties =="
ctl setblock "$FX" "$FY" "$FZ" framedblocks:framed_cube >/dev/null
ctl wait 20 >/dev/null
# The default state of a grass block has no snow: its side is dirt and grass, no white.
ctl chat "/framedblocks camo $FX $FY $FZ minecraft:grass_block" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:grass_block[snowy=false]" \
    "the command did not store the block's default state"
if [ "$SELFTEST_STATE" = 1 ]; then
    echo "== SELFTEST_STATE: the stored state must read minecraft:grass_block[snowy=true] (it does not) =="
    expect_camo "$FX" "$FY" "$FZ" "minecraft:grass_block[snowy=true]" \
        "selftest: the stored state was asserted to be snowy=true after snowy=false"
fi
aim
PLAIN_STATE=$SCRATCH/state-plain.png
shot "$PLAIN_STATE"
# The snow band is measured in the two shots of the same scene: the plain state has 153
# "snow" pixels, the snowy one 20,840 (2026-11-21), so the state is what is being drawn.
expect_no_colour "$PLAIN_STATE" snow 1200 "a grass camo with snowy=false already drew snow"
# `/setblock`'s own state syntax: the same block, one property changed.
ctl chat "/framedblocks camo $FX $FY $FZ minecraft:grass_block[snowy=true]" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:grass_block[snowy=true]" \
    "the command did not store the state's property"
aim
SNOWY=$SCRATCH/state-snowy.png
shot "$SNOWY"
expect_colour "$SNOWY" snow 8000 "the snowy state was not drawn at all"
expect_more_colour "$SNOWY" "$PLAIN_STATE" snow 6000 \
    "the renderer ignored the state's properties: snowy=true drew no more snow than snowy=false"
# A property the block does not have is refused, and the stored camo is untouched.
ctl chat "/framedblocks camo $FX $FY $FZ minecraft:stone[nope=1]" >/dev/null
ctl wait 10 >/dev/null
refusal=$(ctl messages 40 | jq -r '(.chat // [])[]' | grep -F "is not a block state" | head -1 || true)
echo "  refusal: $refusal"
[ -n "$refusal" ] || fail "a property the block does not have was not refused"
expect_camo "$FX" "$FY" "$FZ" "minecraft:grass_block[snowy=true]" \
    "a refused state replaced the stored camo"
# The drop is the state's own item, not a phantom of the property.
aim
state_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $state_break"
state_frame=$(echo "$state_break" | jq -r '.drops["framedblocks:framed_cube"] // 0')
state_camo=$(echo "$state_break" | jq -r '.drops["minecraft:grass_block"] // 0')
[ "$state_frame" -ge 1 ] || fail "breaking a state-camo'd frame dropped no framed_cube"
[ "$state_camo" -ge 1 ] || fail "breaking a state-camo'd frame dropped no minecraft:grass_block"

echo "== 8. the carried recipes craft (frame, then hammer) =="
# Both are 3x3 shaped recipes, so a crafting table: its grid is slots 100-108 and its
# result 200. The grid is filled one item at a time from a cursor stack, so each `give`
# is exactly the number of slots that recipe uses and the cursor is empty afterwards.
ctl give minecraft:crafting_table 1 >/dev/null
wait_item minecraft:crafting_table 1 >/dev/null
select_item minecraft:crafting_table
ctl place 101 200 102 >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not open its 3x3 grid"
planks_before=$(count_item minecraft:oak_planks)
sticks_before=$(count_item minecraft:stick)
frames_before=$(count_item framedblocks:framed_cube)
# `PSP / S S / PSP`: P at the four corners, S at the four sides.
ctl give minecraft:oak_planks 4 >/dev/null
ctl wait 10 >/dev/null
ctl give minecraft:stick 4 >/dev/null
ctl wait 10 >/dev/null
fill_grid minecraft:oak_planks 100 102 106 108
fill_grid minecraft:stick 101 103 105 107
echo "  frame grid result: $(result_stack)"
if [ "$SELFTEST_RECIPE" = 1 ]; then
    echo "== SELFTEST_RECIPE: the frame grid must give a framed_hammer (it does not) =="
    [ "$(result_stack)" = "framedblocks:framed_hammer 1" ] || fail "selftest: the frame grid was asserted to give a framed hammer"
fi
[ "$(result_stack)" = "framedblocks:framed_cube 4" ] || fail "the frame recipe did not give 4 framed_cube"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
frames_after=$(count_item framedblocks:framed_cube)
planks_after=$(count_item minecraft:oak_planks)
sticks_after=$(count_item minecraft:stick)
echo "  framed_cube: $frames_before -> $frames_after; planks $planks_before -> $planks_after; sticks $sticks_before -> $sticks_after"
[ "$frames_after" -eq $((frames_before + 4)) ] || fail "crafting the frame recipe did not add 4 framed_cube"
[ "$planks_after" -eq "$planks_before" ] || fail "the frame recipe did not consume its planks"
[ "$sticks_after" -eq "$sticks_before" ] || fail "the frame recipe did not consume its sticks"
# ` F / SF / S`: F above and right of the middle, S in the middle and bottom left.
hammer_before=$(count_item framedblocks:framed_hammer)
ctl give minecraft:stick 2 >/dev/null
ctl wait 10 >/dev/null
fill_grid minecraft:stick 104 106
ctl click-slot "$(menu_slot framedblocks:framed_cube)" >/dev/null
for slot in 101 105; do ctl click-slot "$slot" right >/dev/null; done
# Two frames are left on the cursor; a plain click on the menu's free slot puts them
# back (a shift-click there quick-moves the empty slot and leaves them carried).
ctl click-slot "$(free_menu_slot)" >/dev/null
ctl wait 5 >/dev/null
echo "  hammer grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_hammer 1" ] || fail "the hammer recipe did not give a framed_hammer"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
hammer_after=$(count_item framedblocks:framed_hammer)
echo "  framed_hammer: $hammer_before -> $hammer_after; sticks left $(count_item minecraft:stick)"
[ "$hammer_after" -eq $((hammer_before + 1)) ] || fail "crafting the hammer recipe did not add a framed_hammer"
[ "$(count_item minecraft:stick)" -eq "$sticks_before" ] || fail "the hammer recipe did not consume its sticks"
[ "$(count_item framedblocks:framed_cube)" -eq $((frames_after - 2)) ] || fail "the hammer recipe did not consume two frames"

echo "== 9. the four new shapes wear the camo cut to their own shape =="
# Each shape: the block entity exists on the vanilla-shape template (the readout answers
# `none`, not `no block entity`), a gold camo stores and draws — above a floor (the shape
# is really drawn) and below a ceiling derived from the full cube's count in phase 3 (a
# full-cube draw would exceed it) — and the break drops frame + camo.
shape_phase() { # label state min-gold max-percent-of-cube frame-id
    # The shape's gold count is measured against a full cube shot from the same aim
    # immediately afterwards: the cube's count in phase 3 is no ruler, because the aim
    # pitch follows the shape's own centre, so a bottom slab's top face fills the crop
    # differently from a cube's front face. A shape drawn as a full cube fails here.
    local label=$1 state=$2 min=$3 pct=$4 frame=$5
    echo "  -- $label: $state --"
    ctl command "setblock $FX $FY $FZ $state" >/dev/null
    ctl wait 20 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= none" "the $label frame has no block entity on its template"
    ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
    ctl wait 10 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the $label frame did not store the camo"
    # Breaks knock the player about; the pixel counts are only comparable from the
    # launch position, so return there before every measured shot.
    ctl tp "$PX" "$PY" "$PZ" >/dev/null
    ctl wait 20 >/dev/null
    aim
    local shot_p=$SCRATCH/shape-$label.png
    shot "$shot_p"
    expect_colour "$shot_p" "${PRESENT}wide" "$min" "the $label frame did not draw its camo cut to shape"
    local shape_gold
    shape_gold=$(count_colour "$shot_p" "${PRESENT}wide")
    local dropped fd cd
    dropped=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
    echo "  break: $dropped"
    fd=$(echo "$dropped" | jq -r --arg i "$frame" '.drops[$i] // 0')
    cd=$(echo "$dropped" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
    [ "$fd" -ge 1 ] || fail "breaking the camo'd $label frame dropped no $frame"
    [ "$cd" -ge 1 ] || fail "breaking the camo'd $label frame dropped no $CAMO"
    # The full-cube reference, same position, same camo, same aim.
    ctl setblock "$FX" "$FY" "$FZ" framedblocks:framed_cube >/dev/null
    ctl wait 20 >/dev/null
    ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
    ctl wait 10 >/dev/null
    ctl tp "$PX" "$PY" "$PZ" >/dev/null
    ctl wait 20 >/dev/null
    aim
    local ref=$SCRATCH/shape-$label-cube-ref.png
    shot "$ref"
    local ref_gold
    ref_gold=$(count_colour "$ref" "${PRESENT}wide")
    echo "  $label gold: $shape_gold; full cube from the same aim: $ref_gold; allowed at most $pct%"
    [ $((shape_gold * 100)) -le $((ref_gold * pct)) ] || \
        fail "the $label frame drew a full cube, not its own shape ($shape_gold gold pixels against the cube's $ref_gold)"
    ctl command "setblock $FX $FY $FZ air" >/dev/null
    ctl wait 10 >/dev/null
}
shape_phase slab "framedblocks:framed_slab[type=bottom]" 1500 85 framedblocks:framed_slab
shape_phase stairs "framedblocks:framed_stairs[facing=east,half=bottom,shape=straight]" 1500 90 framedblocks:framed_stairs
shape_phase fence "framedblocks:framed_fence" 400 50 framedblocks:framed_fence
shape_phase gate "framedblocks:framed_fence_gate[facing=south]" 800 75 framedblocks:framed_fence_gate
# A double slab is two slabs' worth: its loot table doubles the count.
ctl command "setblock $FX $FY $FZ framedblocks:framed_slab[type=double]" >/dev/null
ctl wait 20 >/dev/null
# A slab entity a shape break left on the platform would be picked up inside this
# break's window and counted as a third drop; clear the ground first.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl wait 10 >/dev/null
aim
double_drop=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  double slab break: $double_drop"
double_count=$(echo "$double_drop" | jq -r '.drops["framedblocks:framed_slab"] // 0')
[ "$double_count" -eq 2 ] || fail "a double framed slab dropped $double_count framed_slab, expected 2"

echo "== 10. a camo whose model draws nothing (a chest) falls back to the frame =="
ctl setblock "$FX" "$FY" "$FZ" framedblocks:framed_cube >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ minecraft:chest" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:chest" "the command did not store the chest camo"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 20 >/dev/null
aim
VANISH=$SCRATCH/vanish-chest.png
shot "$VANISH"
expect_colour "$VANISH" brown 1500 "a chest camo left the frame invisible instead of drawing the frame texture"
if [ "$SELFTEST_VANISH" = 1 ]; then
    echo "== SELFTEST_VANISH: a chest camo must draw no frame texture (it does) =="
    expect_no_colour "$VANISH" brown 0 "selftest: a chest camo was asserted to draw no frame texture"
fi
chest_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $chest_break"
chest_frame=$(echo "$chest_break" | jq -r '.drops["framedblocks:framed_cube"] // 0')
chest_drop=$(echo "$chest_break" | jq -r '.drops["minecraft:chest"] // 0')
[ "$chest_frame" -ge 1 ] || fail "breaking the chest-camo'd frame dropped no framed_cube"
[ "$chest_drop" -ge 1 ] || fail "breaking the chest-camo'd frame dropped no minecraft:chest"

echo "== 11. the four new carried recipes craft =="
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen its 3x3 grid"
# Filling picks up the whole stack found (the `give` merges into frames the breaks left
# behind), so the cursor remainder goes back to a free slot before the next fill, as the
# hammer recipe in phase 8 does.
return_cursor() {
    # A plain click on an empty slot puts the carried stack down; a shift-click there
    # quick-moves the (empty) slot and leaves the cursor stack where it was, which
    # then merges into the next fill's pickup instead of placing from it.
    local slot
    slot=$(free_menu_slot)
    [ "$slot" -ge 0 ] || fail "no free menu slot to return the cursor stack to"
    ctl click-slot "$slot" >/dev/null || fail "returning the cursor stack to slot $slot failed"
    ctl wait 5 >/dev/null
}
# Slab: FFF -> 6 framed slabs.
slab_before=$(count_item framedblocks:framed_slab)
frames_before_slab=$(count_item framedblocks:framed_cube)
ctl give framedblocks:framed_cube 3 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_cube 100 101 102
return_cursor
echo "  slab grid result: $(result_stack)"
if [ "$SELFTEST_SHAPE" = 1 ]; then
    echo "== SELFTEST_SHAPE: the slab grid must give framed stairs (it does not) =="
    [ "$(result_stack)" = "framedblocks:framed_stairs 4" ] || fail "selftest: the slab grid was asserted to give framed stairs"
fi
[ "$(result_stack)" = "framedblocks:framed_slab 6" ] || fail "the slab recipe did not give 6 framed_slab"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
[ "$(count_item framedblocks:framed_slab)" -eq $((slab_before + 6)) ] || fail "crafting the slab recipe did not add 6 framed_slab"
[ "$(count_item framedblocks:framed_cube)" -eq "$frames_before_slab" ] || fail "the slab recipe did not consume its 3 frames"
# Stairs: F../FF./FFF -> 4 framed stairs.
stairs_before=$(count_item framedblocks:framed_stairs)
frames_before_stairs=$(count_item framedblocks:framed_cube)
ctl give framedblocks:framed_cube 6 >/dev/null
ctl wait 10 >/dev/null
echo "  stairs pre-fill: menu_slot=$(menu_slot framedblocks:framed_cube) count=$(count_item framedblocks:framed_cube) screen=$(ctl screen | jq -c '{craft_size, slots:[.slots[] | select(.item != null) | "\(.slot)=\(.item)x\(.count)"] }')"
# Manual fill with a dump after the pickup and after the first placement: the six-slot
# fill via fill_grid silently placed nothing (every grid slot null), and the log must
# show whether the pickup itself failed.
stairs_from=$(menu_slot framedblocks:framed_cube)
ctl click-slot "$stairs_from" >/dev/null
ctl wait 5 >/dev/null
echo "  stairs after pickup from=$stairs_from: $(ctl screen | jq -c '[.slots[] | select(.item != null) | "\(.slot)=\(.item)x\(.count)"]')"
ctl click-slot 100 right >/dev/null
ctl wait 5 >/dev/null
echo "  stairs after placing slot 100: $(ctl screen | jq -c '[.slots[] | select(.item != null) | "\(.slot)=\(.item)x\(.count)"]')"
for slot in 103 104 106 107 108; do
    ctl click-slot "$slot" right >/dev/null
    ctl wait 3 >/dev/null
done
echo "  stairs grid after fill: $(ctl screen | jq -c '[.slots[] | select(.slot >= 100 and .slot <= 108) | "\(.slot)=\(.item)x\(.count)"] | join(" ")')"
return_cursor
echo "  stairs grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_stairs 4" ] || fail "the stairs recipe did not give 4 framed_stairs"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
[ "$(count_item framedblocks:framed_stairs)" -eq $((stairs_before + 4)) ] || fail "crafting the stairs recipe did not add 4 framed_stairs"
[ "$(count_item framedblocks:framed_cube)" -eq "$frames_before_stairs" ] || fail "the stairs recipe did not consume its 6 frames"
# Fence: FSF/FSF -> 3 framed fences.
fence_before=$(count_item framedblocks:framed_fence)
frames_before_fence=$(count_item framedblocks:framed_cube)
sticks_before_fence=$(count_item minecraft:stick)
ctl give framedblocks:framed_cube 4 >/dev/null
ctl wait 10 >/dev/null
ctl give minecraft:stick 2 >/dev/null
ctl wait 10 >/dev/null
fill_grid minecraft:stick 101 104
fill_grid framedblocks:framed_cube 100 102 103 105
return_cursor
echo "  fence grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_fence 3" ] || fail "the fence recipe did not give 3 framed_fence"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
[ "$(count_item framedblocks:framed_fence)" -eq $((fence_before + 3)) ] || fail "crafting the fence recipe did not add 3 framed_fence"
[ "$(count_item framedblocks:framed_cube)" -eq "$frames_before_fence" ] || fail "the fence recipe did not consume its 4 frames"
[ "$(count_item minecraft:stick)" -eq "$sticks_before_fence" ] || fail "the fence recipe did not consume its 2 sticks"
# Fence gate: SFS/SFS -> 1 framed fence gate.
gate_before=$(count_item framedblocks:framed_fence_gate)
frames_before_gate=$(count_item framedblocks:framed_cube)
sticks_before_gate=$(count_item minecraft:stick)
ctl give framedblocks:framed_cube 2 >/dev/null
ctl wait 10 >/dev/null
ctl give minecraft:stick 4 >/dev/null
ctl wait 10 >/dev/null
fill_grid minecraft:stick 100 102 103 105
fill_grid framedblocks:framed_cube 101 104
return_cursor
echo "  gate grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_fence_gate 1" ] || fail "the fence gate recipe did not give a framed_fence_gate"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
[ "$(count_item framedblocks:framed_fence_gate)" -eq $((gate_before + 1)) ] || fail "crafting the gate recipe did not add a framed_fence_gate"
[ "$(count_item framedblocks:framed_cube)" -eq "$frames_before_gate" ] || fail "the gate recipe did not consume its 2 frames"
[ "$(count_item minecraft:stick)" -eq "$sticks_before_gate" ] || fail "the gate recipe did not consume its 4 sticks"
ctl close >/dev/null
ctl wait 5 >/dev/null

echo "== 12. connected fence bars and the corner stair step draw in place =="
# Pixel count restricted to a box of the frame (fractions of the whole image):
# file colour x0 y0 x1 y1. The stair-corner proof below is a region count, not
# a wide-crop total, so this is the counter it uses.
# Colour counts inside the SELECTED hotbar cell (phase 19): the cell is found
# from its bright selection frame in the bottom strip (measured on the kept
# 0.2.7 shots: a 60x60 px frame at 1280x720), inset 6 px to the icon. Prints
# "gold cyan brown slime red".
hotbar_counts() { # file
    "$PIL_PYTHON" - "$1" <<'PY'
import sys
from PIL import Image
image = Image.open(sys.argv[1]).convert("RGB")
w, h = image.size
px = image.load()
def bright(x, y):
    r, g, b = px[x, y]
    return r > 185 and g > 185 and b > 185 and abs(r - g) < 12 and abs(g - b) < 12
xs, ys = [], []
for y in range(int(h * 0.85), h):
    for x in range(int(w * 0.2), int(w * 0.8)):
        if bright(x, y):
            xs.append(x); ys.append(y)
if xs and max(xs) - min(xs) > 30 and max(ys) - min(ys) > 30:
    x0, x1, y0, y1 = min(xs) + 6, max(xs) - 6, min(ys) + 6, max(ys) - 6
else:
    x0, x1, y0, y1 = int(w*0.292), int(w*0.326), int(h*0.919), int(h*0.983)
def gold(r, g, b):
    return r > 150 and g > 110 and b < 110 and r - b > 80 and g - b > 50
def cyan(r, g, b):
    return r < 140 and g > 120 and b > 120 and g >= b - 10 and b - r > 40 and g - r > 40
def brown(r, g, b):
    return 25 <= r <= 150 and 15 <= g <= 120 and b <= 90 and r >= g >= b and r - b >= 18
def slime(r, g, b):
    return g > 90 and g > r + 25 and g > b + 25 and b < 170 and r < 210
def red(r, g, b):
    return r > 90 and r - g > 70 and g < 80 and b < 60
counts = [0, 0, 0, 0, 0]
for y in range(y0, y1):
    for x in range(x0, x1):
        r, g, b = px[x, y]
        if gold(r, g, b): counts[0] += 1
        if cyan(r, g, b): counts[1] += 1
        if brown(r, g, b): counts[2] += 1
        if slime(r, g, b): counts[3] += 1
        if red(r, g, b): counts[4] += 1
print(" ".join(str(c) for c in counts))
PY
}
# Poll-until-stable median predicates (phase37fix, 2026-12-15): a single
# frame right after teleport/aim is taken at unsettled framing (player
# still settling, aim interpolating), and hosted lavapipe frame timing
# differs from local — the phase-12 south wide-count ratio failed hosted
# on single frames while the same binary passes locally and the frames
# themselves show the bars present (CircleCI read-open verdict). These
# helpers settle the player position, aim once, then poll every 0.2s until the last 3
# counts span <=3% (or <=5px), budget 25 polls, then the predicate value
# is the median of that stable window; exhausting the budget is a FAIL.
# Thresholds and control differentials are unchanged, so a missing bar
# (post-only count) still fails: the median of a post-only scene is the
# post-only count.
median_of() { # ints... -> median
    printf '%s\n' "$@" | sort -n | sed -n "$(( ($# + 1) / 2 ))p"
}
stable3() { # a b c -> success when span <=3% of median (or <=5px)
    local a=$1 b=$2 c=$3 med lo hi
    med=$(median_of "$a" "$b" "$c")
    lo=$(printf '%s\n' "$a" "$b" "$c" | sort -n | head -n 1)
    hi=$(printf '%s\n' "$a" "$b" "$c" | sort -n | tail -n 1)
    [ $((hi - lo)) -le 5 ] && return 0
    [ $((hi - lo)) -le $((med * 3 / 100)) ]
}
stable_wide_median() { # basepng aimcmd... -- echoes median wide count; leaves last frame at basepng
    local base=$1; shift
    # Settle first: poll the player position until 3 reads agree (0.2s
    # apart, budget 25), because a still-falling/settling player walks
    # the framing during the shot polls (measured: connected counts
    # drifting 15068 -> 5881 across polls, run 49578257126). Then aim
    # ONCE (re-aiming per poll walks the camera the same way) and poll
    # shots only.
    local -a spos=()
    local si=0
    while [ $si -lt 25 ]; do
        spos+=("$(ctl state 2>/dev/null | jq -c 'try (.player.pos // .pos) catch []' 2>/dev/null || echo '[]')")
        si=$((si + 1))
        if [ "${#spos[@]}" -ge 3 ]; then
            local sn=${#spos[@]}
            if [ "${spos[$((sn-3))]}" = "${spos[$((sn-2))]}" ] && [ "${spos[$((sn-2))]}" = "${spos[$((sn-1))]}" ]; then
                break
            fi
        fi
        sleep 0.2
    done
    [ "${#spos[@]}" -ge 3 ] || fail "the player position never settled before $base"
    "$@" >/dev/null 2>&1 || true
    sleep 0.2
    local -a vals=()
    local i=0 c
    while [ $i -lt 25 ]; do
        shot "$base.poll.png"
        c=$(count_colour "$base.poll.png" "${PRESENT}wide")
        vals+=("$c")
        i=$((i + 1))
        if [ "${#vals[@]}" -ge 3 ]; then
            local n=${#vals[@]}
            if stable3 "${vals[$((n-3))]}" "${vals[$((n-2))]}" "${vals[$((n-1))]}"; then
                cp "$base.poll.png" "$base"
                median_of "${vals[$((n-3))]}" "${vals[$((n-2))]}" "${vals[$((n-1))]}"
                echo "  (stable median of ${#vals[@]} polls: ${vals[*]})" >&2
                return 0
            fi
        fi
        sleep 0.2
    done
    fail "the wide count at $base never stabilised in 25 polls (values: ${vals[*]})"
}

# Geometry the assertions are derived from (runtime.rs `fence`/`stairs`,
# texels, 16 to a block): the post is 4x16x4; each connection adds two bars of
# 2x3x6. Seen square-on from a connected side, the post's face toward the
# viewer is 4*16 = 64 texels^2 and the two bars toward that viewer add their
# 6*3 faces, 36 more -- a connected fence should therefore show about 56%
# more gold from the south (east bars, with the north bars behind the post)
# and the same again from the east (north bars). The assertions below require
# only 25% more than the post-only shot from the same viewpoint, under half
# the frontal-area prediction, so perspective losses cannot pass a draw with
# the bars missing (which would read 100%).
# The platform is 98..102; the east viewpoint stands on its edge, and the
# elevated stair viewpoint stands on a pillar two blocks south of the frame.
ctl fill 100 199 103 100 202 103 stone >/dev/null
ctl wait 10 >/dev/null
fence_shot() { # label state -- sets FENCE_SOUTH / FENCE_EAST gold counts
    local label=$1 state=$2
    echo "  -- fence $label: $state --"
    # Clearing first matters: setblock to another state of the same block
    # keeps its block entity (and the camo on it), so the `none` readout
    # below would read the previous shot's camo instead of a fresh frame.
    ctl command "setblock $FX $FY $FZ air" >/dev/null
    ctl wait 10 >/dev/null
    ctl command "setblock $FX $FY $FZ $state" >/dev/null
    ctl wait 20 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= none" "the $label fence has no block entity"
    ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
    ctl wait 10 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the $label fence did not store the camo"
    # The previous leg's break drops a gold item entity, and the wide crop
    # counts it: its pickup during the polls is the measured drift
    # (run 49888020626: connected-east 20531 -> 14401, never stable).
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    # Noon before every measured shot: a long run drifts toward dusk, and
    # dimmer gold faces lose pixels to the predicate (the stair_shot fix).
    ctl command "time set 6000" >/dev/null
    ctl wait 5 >/dev/null
    ctl tp "$PX" "$PY" "$PZ" >/dev/null
    ctl wait 20 >/dev/null
    local south=$SCRATCH/conn-fence-$label-south.png
    FENCE_SOUTH=$(stable_wide_median "$south" aim)
    echo "  $label fence from the south: $FENCE_SOUTH ${PRESENT}wide pixels (median) in $(basename "$south")"
    ctl tp 102 "$PY" 100 >/dev/null
    ctl wait 20 >/dev/null
    local east=$SCRATCH/conn-fence-$label-east.png
    FENCE_EAST=$(stable_wide_median "$east" aim)
    echo "  $label fence from the east: $FENCE_EAST ${PRESENT}wide pixels (median) in $(basename "$east")"
    ctl tp "$PX" "$PY" "$PZ" >/dev/null
    ctl wait 10 >/dev/null
    aim
    dropped=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
    echo "  break: $dropped"
    fd=$(echo "$dropped" | jq -r '.drops["framedblocks:framed_fence"] // 0')
    cd_=$(echo "$dropped" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
    [ "$fd" -ge 1 ] || fail "breaking the camo'd $label fence dropped no framed_fence"
    [ "$cd_" -ge 1 ] || fail "breaking the camo'd $label fence dropped no $CAMO"
}
fence_shot post "framedblocks:framed_fence"
POST_SOUTH=$FENCE_SOUTH
POST_EAST=$FENCE_EAST
fence_shot connected "framedblocks:framed_fence[north=true,east=true,south=false,west=false]"
echo "  connected vs post-only, south: $FENCE_SOUTH vs $POST_SOUTH; east: $FENCE_EAST vs $POST_EAST (frontal-area prediction +56%, required +25%)"
[ "$POST_SOUTH" -ge 300 ] || fail "the post-only fence drew almost no gold from the south ($POST_SOUTH)"
[ "$POST_EAST" -ge 300 ] || fail "the post-only fence drew almost no gold from the east ($POST_EAST)"
[ $((FENCE_SOUTH * 100)) -ge $((POST_SOUTH * 125)) ] || \
    fail "the north+east fence did not beat the post from the south (connected $FENCE_SOUTH, post $POST_SOUTH; the east bars' frontal share predicts about +56%)"
[ $((FENCE_EAST * 100)) -ge $((POST_EAST * 125)) ] || \
    fail "the north+east fence did not beat the post from the east (connected $FENCE_EAST, post $POST_EAST; the north bars' frontal share predicts about +56%)"
# Stair corners from an elevated viewpoint south of the frame, looking north
# and down: screen right is east, and the aim centres the block on the
# crosshair, so the block's own centre is the image centre. In the kept
# elevated shots the block (hand and hotbar set aside) spans x 0.44-0.56,
# y 0.41-0.65 of the frame; the quadrant boxes below are that span split at
# the crosshair (0.50, 0.50). The north-east corner step (`outer_left`
# facing east: runtime boxes [8,8,0]-[16,16,8], the upper layer's east-north
# quarter) puts its top face in the NE quadrant, while the SE quadrant
# carries the base slab's front face in every shape -- so NE alone cannot
# beat SE within one shot. The proof is the cross-shape differential from
# the same viewpoint: only the corner step moves between the shots, so
# outer_left must beat outer_right in NE (its step's top face is there and
# outer_right's is not), with the straight stair (step over the whole east
# half) at or above outer_left in NE.
stair_regions() { # label file -- sets STAIR_NE / STAIR_SE / STAIR_NW / STAIR_SW
    STAIR_NE=$(count_in_box "$2" "$PRESENT" 0.50 0.42 0.56 0.50)
    STAIR_SE=$(count_in_box "$2" "$PRESENT" 0.50 0.50 0.56 0.65)
    STAIR_NW=$(count_in_box "$2" "$PRESENT" 0.44 0.42 0.50 0.50)
    STAIR_SW=$(count_in_box "$2" "$PRESENT" 0.44 0.50 0.50 0.65)
    echo "  $1 regions in $(basename "$2"): NE=$STAIR_NE SE=$STAIR_SE NW=$STAIR_NW SW=$STAIR_SW"
}
stair_shot() { # label state frame-id
    local label=$1 state=$2 frame=$3
    echo "  -- stairs $label: $state --"
    ctl command "setblock $FX $FY $FZ air" >/dev/null
    ctl wait 10 >/dev/null
    ctl command "setblock $FX $FY $FZ $state" >/dev/null
    ctl wait 20 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= none" "the $label stair has no block entity"
    ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
    ctl wait 10 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the $label stair did not store the camo"
    ctl tp "$FX" 203 103 >/dev/null
    # Noon before every measured shot: a long run drifts toward dusk, and the
    # dimmer gold faces then lose pixels to the colour predicate (the straight
    # control read NE=2097/SE=1984 at dusk against 2399/4375 at noon).
    ctl command "time set 6000" >/dev/null
    ctl wait 20 >/dev/null
    # Fixed aim point (7ec3f5b): `look-at block` there aims at a face of
    # the stair's outline boxes, making the framing state-dependent and
    # jittery between runs (OR NE read 600 on four attempts, then 1167).
    # (100.5,200.95,100.5) is the top-face point 11cd443's cell-centre
    # aim produced from this viewpoint, under which these boxes were
    # calibrated.
    ctl look-at 100.5 200.95 100.5 >/dev/null
    local p=$SCRATCH/conn-stair-$label.png
    shot "$p"
    local wide
    wide=$(count_colour "$p" "${PRESENT}wide")
    echo "  $label stair wide: $wide ${PRESENT}wide pixels in $(basename "$p")"
    [ "$wide" -ge 500 ] || fail "the $label stair drew almost no gold ($wide)"
    stair_regions "$label" "$p"
    dropped=$(ctl tp "$PX" "$PY" "$PZ" >/dev/null; ctl wait 10 >/dev/null; aim; ctl break "$FX" "$FY" "$FZ" --timeout 30)
    echo "  break: $dropped"
    fd=$(echo "$dropped" | jq -r --arg i "$frame" '.drops[$i] // 0')
    cd_=$(echo "$dropped" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
    [ "$fd" -ge 1 ] || fail "breaking the camo'd $label stair dropped no $frame"
    [ "$cd_" -ge 1 ] || fail "breaking the camo'd $label stair dropped no $CAMO"
}
stair_shot outer_left "framedblocks:framed_stairs[facing=east,half=bottom,shape=outer_left]" framedblocks:framed_stairs
OL_NE=$STAIR_NE; OL_SE=$STAIR_SE
stair_shot outer_right "framedblocks:framed_stairs[facing=east,half=bottom,shape=outer_right]" framedblocks:framed_stairs
OR_NE=$STAIR_NE; OR_SE=$STAIR_SE
stair_shot straight "framedblocks:framed_stairs[facing=east,half=bottom,shape=straight]" framedblocks:framed_stairs
ST_NE=$STAIR_NE; ST_SE=$STAIR_SE
echo "  corner derivation: outer_left (NE step) NE=$OL_NE SE=$OL_SE; outer_right (SE step) NE=$OR_NE SE=$OR_SE; straight (both) NE=$ST_NE SE=$ST_SE"
# Cross-shape differentials (same viewpoint, same base slab; only the corner
# step moves). The NE quadrant holds the step's top face plus the exposed
# base top behind the step: outer_left's step quarter fills it, outer_right
# leaves base top only there, so outer_left must beat outer_right in NE by
# at least 40% (the one-eighth step over the base's exposed quarter predicts
# roughly double the top-face area; measured on the kept shots +66% and
# +206% on a rerun). The SE quadrant (base front face, common to both
# shots, plus outer_right's step front face) is printed but not asserted
# between the mirrors: its expected margin is small and the two measured
# runs read +6% and -10% under aim jitter, so it cannot carry the proof.
# The straight control -- step over the whole east half -- must at least
# match outer_left in NE. Its NE top face is the identical east-north quarter
# at y=16, so the two should read equal; measured across runs they differ by
# aim/lighting jitter (+6% one run, -13% the next), so the floor is 70% --
# still more than twice the base-top-only mirror's ~30%.
[ "$OL_NE" -ge 800 ] || fail "the outer_left east stair drew almost no gold in the NE region ($OL_NE)"
[ $((OL_NE * 100)) -ge $((OR_NE * 140)) ] || \
    fail "the outer_left east stair's step did not land in the NE region (OL NE=$OL_NE, OR NE=$OR_NE)"
[ "$OR_SE" -ge 800 ] || fail "the outer_right east stair drew almost no gold in the SE region ($OR_SE)"
[ "$OR_NE" -ge 300 ] || fail "the outer_right east stair (mirror) drew almost no gold in the NE region ($OR_NE)"
[ "$ST_NE" -ge 800 ] || fail "the straight east stair (control) drew almost no gold in the NE region ($ST_NE)"
# Recut recalibration (7ec3f5b, measured): under 7ec3f5b's outline-box
# aim the straight control projected left of the narrow SE box (SE
# alone read 651 while the read-opened shot showed the full gold front
# face; the SW+SE union box read 2723). stair_shot now aims at the
# fixed 11cd443-equivalent point, but the floor keeps the union box:
# its purpose is "the control drew gold" (the NE differentials above
# carry the shape proof), and the union reads high under either aim.
ST_SE_WIDE=$(count_in_box "$SCRATCH/conn-stair-straight.png" "$PRESENT" 0.44 0.50 0.56 0.65)
echo "  straight control front-face gold (SW+SE union): $ST_SE_WIDE (SE box alone: $ST_SE)"
[ "$ST_SE_WIDE" -ge 800 ] || fail "the straight east stair (control) drew almost no gold on its front face (union=$ST_SE_WIDE, SE box=$ST_SE)"
[ $((ST_NE * 100)) -ge $((OL_NE * 70)) ] || \
    fail "the straight east stair (control) fell below outer_left in the NE region (ST NE=$ST_NE, OL NE=$OL_NE)"
if [ "${SELFTEST_CONNECTED:-0}" = 1 ]; then
    echo "== SELFTEST_CONNECTED: the connected fence must NOT beat the post (it does) =="
    [ $((FENCE_SOUTH * 100)) -lt $((POST_SOUTH * 125)) ] || \
        fail "selftest: the connected fence was asserted to stay at the post-only count from the south"
fi
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null

echo "== 13. inner-corner and top-half stairs, south/west fence bars draw in place =="
# Geometry this phase is derived from (`runtime.rs` `stairs`/`fence`, texels,
# 16 to a block), stated before any assertion:
# - inner_left facing east, half=bottom: base [0,0,0]-[16,8,16], step east
#   [8,8,0]-[16,16,16], added corner north-west [0,8,0]-[8,16,8]. outer_left
#   is base plus north-east [8,8,0]-[16,16,8] only. In the NW quadrant box
#   (phase 12's boxes, same elevated south viewpoint) outer_left shows the
#   exposed base top (y=8) alone -- 866 in phase 12 -- while inner_left shows
#   the NW step's top (y=16) in its place. Phase 12's mirror pair measured a
#   step quarter over base-top-only at 2252 vs 707 (3.2x); this phase requires
#   only 1.4x, under half that measured ratio. inner_left's east step is the
#   whole east half, identical to the straight stair's, so its NE must stay
#   near the straight control's (>=70%, the phase-12 jitter floor).
# - straight facing east, half=top: base [0,8,0]-[16,16,16], step east-low
#   [8,0,0]-[16,8,16], against half=bottom (base [0,0,0]-[16,8,16], step
#   [8,8,0]-[16,16,16]) re-shot here at the same viewpoint. The east top face
#   (y=16, east half, full depth) is identical in the two halves, so NE must
#   stay near the bottom control's (>=70%, the phase-12 jitter floor) -- a
#   fall toward base-top-only would mean the top slab's east top face was
#   missing. SE/SW are printed against the bottom control (front-face
#   placement in the fixed boxes moves with the half, so they carry no
#   threshold). The west top face moves from the base top (y=8) to the full
#   top slab (y=16), so NW must rise over the bottom-half NW by the same
#   1.4x step-quarter derivation.
# - fence south/west bars: phase 12's derivation (post face 4*16=64, two bars
#   6*3 each toward a side viewer, +56% frontal, +25% floor). A bar is seen
#   sideways from a perpendicular viewpoint (south bar from the east, west
#   bar from the south) and asserted there. From the opposite viewpoint
#   (south bar from the north, west bar from the east) the 2-texel-wide bar
#   sits centred behind the 4-texel post, so its frontal share is zero;
#   those counts are printed against same-viewpoint post-only baselines.
# Ground gold drops from earlier breaks fall inside the wide crop, so item
# entities are cleared before every measured fence shot.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl wait 10 >/dev/null
fence13_state() { # label state
    echo "  -- fence13 $1: $2 --"
    ctl command "setblock $FX $FY $FZ air" >/dev/null
    ctl wait 10 >/dev/null
    ctl command "setblock $FX $FY $FZ $2" >/dev/null
    ctl wait 20 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= none" "the $1 fence has no block entity"
    ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
    ctl wait 10 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the $1 fence did not store the camo"
}
# Runs in the main shell and sets F13_N (phase 12's fence_shot pattern): a
# version captured in $() did not move the player between viewpoints -- the
# east/north shots came out identical to the south view they started from.
fence13_view() { # label view -- sets F13_N
    local label=$1 view=$2 tx ty tz
    case "$view" in
        south) tx=$PX; ty=$PY; tz=$PZ ;;
        east) tx=102; ty=$PY; tz=100 ;;
        north) tx=100; ty=$PY; tz=98 ;;
        *) fail "unknown fence13 viewpoint $view" ;;
    esac
    # Teleport and aim are verified, not assumed: under campaign load both
    # intermittently lag (probe runs logged the south position for an east
    # view, and an east shot whose crosshair never reached the block). Retry
    # until `state` reports the requested position and the crosshair target,
    # and fail loudly instead of measuring the wrong view.
    local attempt pos tgt want_pos want_tgt st
    want_pos="[$tx,$ty,$tz]"
    want_tgt="[$FX,$FY,$FZ]"
    pos=""; tgt=""
    ctl command "time set 6000" >/dev/null
    # Position is the gate (a failed teleport silently measures the previous
    # viewpoint). The crosshair target is logged but not gated: from the
    # north viewpoint `state` reports target null even with the aim yaw/pitch
    # on the post (probe: yaw -13.7, pitch 28.0 from (100,201.6,98) passes
    # through the post), so the screenshot itself is the aim evidence.
    for attempt in 1 2 3 4 5 6; do
        # Console teleport for every fence13 view, baselines included: the
        # direct tp intermittently never lands (probe: east-view attempts
        # leaving the player at the south viewpoint), and mixing its corner
        # landing with the console centre landing made post/bar ratios compare
        # two different distances. One landing for all fence13 shots.
        ctl command "teleport @s $tx $ty $tz" >/dev/null
        ctl wait 30 >/dev/null
        aim
        ctl wait 10 >/dev/null
        aim
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        tgt=$(ctl state 2>/dev/null | jq -c 'try (if (.target.pos|type) == "array" then .target.pos elif (.target.pos|type) == "object" then [.target.pos.x, .target.pos.y, .target.pos.z] else [] end | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "$want_pos" ] && break
    done
    if [ "$pos" != "$want_pos" ]; then
        echo "  $label fence viewpoint $view raw state: $(ctl state 2>&1 | jq -c '{player: .player, target: .target}' 2>&1 | head -c 2000)"
        fail "the $label fence viewpoint $view teleport never verified (pos $pos want $want_pos, target $tgt want $want_tgt)"
    fi
    echo "  $label fence viewpoint $view player: $pos target: $tgt"
    local p=$SCRATCH/shape2-fence-$label-$view.png
    shot "$p"
    F13_N=$(count_colour "$p" "${PRESENT}wide")
    echo "  $label fence from $view: $F13_N ${PRESENT}wide pixels in $(basename "$p")"
}
fence13_break() { # label
    ctl tp "$PX" "$PY" "$PZ" >/dev/null
    ctl wait 10 >/dev/null
    aim
    dropped=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
    echo "  break: $dropped"
    fd=$(echo "$dropped" | jq -r '.drops["framedblocks:framed_fence"] // 0')
    cd_=$(echo "$dropped" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
    [ "$fd" -ge 1 ] || fail "breaking the camo'd $1 fence dropped no framed_fence"
    [ "$cd_" -ge 1 ] || fail "breaking the camo'd $1 fence dropped no $CAMO"
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
}
fence13_state post "framedblocks:framed_fence"
fence13_view post north; POST_NORTH=$F13_N
fence13_view post east; POST_EAST13=$F13_N
fence13_view post south; POST_SOUTH13=$F13_N
fence13_break post
echo "  post-only baselines (phase 13): south=$POST_SOUTH13 east=$POST_EAST13 north=$POST_NORTH (phase 12 south=$POST_SOUTH east=$POST_EAST)"
[ "$POST_NORTH" -ge 300 ] || fail "the post-only fence drew almost no gold from the north ($POST_NORTH)"
[ "$POST_EAST13" -ge 300 ] || fail "the post-only fence drew almost no gold from the east ($POST_EAST13)"
[ "$POST_SOUTH13" -ge 300 ] || fail "the post-only fence drew almost no gold from the south ($POST_SOUTH13)"
fence13_state southbar "framedblocks:framed_fence[north=false,east=false,south=true,west=false]"
fence13_view southbar north; S2_SOUTH_NORTH=$F13_N
fence13_view southbar east; S2_SOUTH_EAST=$F13_N
fence13_break southbar
echo "  south bar: from-east (perpendicular) $S2_SOUTH_EAST vs post-east $POST_EAST13, required +25%; from-north (opposite) $S2_SOUTH_NORTH vs post-north $POST_NORTH, printed"
[ $((S2_SOUTH_EAST * 100)) -ge $((POST_EAST13 * 125)) ] || \
    fail "the south fence bar did not beat the post from the east (south-bar $S2_SOUTH_EAST, post $POST_EAST13; the bar's side faces predict about +56%)"
fence13_state westbar "framedblocks:framed_fence[north=false,east=false,south=false,west=true]"
fence13_view westbar east; S2_WEST_EAST=$F13_N
fence13_view westbar south; S2_WEST_SOUTH=$F13_N
fence13_break westbar
echo "  west bar: from-south (perpendicular) $S2_WEST_SOUTH vs post-south $POST_SOUTH13, required +25%; from-east (opposite) $S2_WEST_EAST vs post-east $POST_EAST13, printed"
[ $((S2_WEST_SOUTH * 100)) -ge $((POST_SOUTH13 * 125)) ] || \
    fail "the west fence bar did not beat the post from the south (west-bar $S2_WEST_SOUTH, post $POST_SOUTH13; the bar's side faces predict about +56%)"
stair_shot shape2_outer_left "framedblocks:framed_stairs[facing=east,half=bottom,shape=outer_left]" framedblocks:framed_stairs
OL2_NE=$STAIR_NE; OL2_SE=$STAIR_SE; OL2_NW=$STAIR_NW; OL2_SW=$STAIR_SW
stair_shot shape2_inner_left "framedblocks:framed_stairs[facing=east,half=bottom,shape=inner_left]" framedblocks:framed_stairs
IL_NE=$STAIR_NE; IL_SE=$STAIR_SE; IL_NW=$STAIR_NW; IL_SW=$STAIR_SW
stair_shot shape2_straight_bottom "framedblocks:framed_stairs[facing=east,half=bottom,shape=straight]" framedblocks:framed_stairs
BOT_NE=$STAIR_NE; BOT_SE=$STAIR_SE; BOT_NW=$STAIR_NW; BOT_SW=$STAIR_SW
stair_shot shape2_straight_top "framedblocks:framed_stairs[facing=east,half=top,shape=straight]" framedblocks:framed_stairs
TOP_NE=$STAIR_NE; TOP_SE=$STAIR_SE; TOP_NW=$STAIR_NW; TOP_SW=$STAIR_SW
echo "  shape2 stair derivation: inner_left (NW added) NW=$IL_NW vs outer_left NW=$OL2_NW (required 1.4x); inner NE=$IL_NE vs straight-bottom NE=$BOT_NE (required 70%)"
echo "  shape2 top-half vs bottom-half straight (same viewpoint): NE top=$TOP_NE bottom=$BOT_NE; SE top=$TOP_SE bottom=$BOT_SE; NW top=$TOP_NW bottom=$BOT_NW (required 1.4x); SW top=$TOP_SW bottom=$BOT_SW (printed)"
[ "$OL2_NW" -ge 300 ] || fail "the outer_left control drew almost no gold in the NW region ($OL2_NW)"
[ "$IL_NW" -ge 800 ] || fail "the inner_left east stair drew almost no gold in the NW region ($IL_NW)"
[ $((IL_NW * 100)) -ge $((OL2_NW * 140)) ] || \
    fail "the inner_left east stair's NW quarter did not raise the NW region over outer_left (IL NW=$IL_NW, OL NW=$OL2_NW; the step quarter over base top predicts roughly double or more, phase 12 measured 3.2x on the mirror)"
[ $((IL_NE * 100)) -ge $((BOT_NE * 70)) ] || \
    fail "the inner_left east stair's east step fell well below the straight control in NE (IL NE=$IL_NE, straight NE=$BOT_NE)"
if [ "${SELFTEST_SHAPE2:-0}" = 1 ]; then
    echo "== SELFTEST_SHAPE2: the inner_left NW must NOT beat 1.4x outer_left (it does) =="
    [ $((IL_NW * 100)) -lt $((OL2_NW * 140)) ] || \
        fail "selftest: the inner_left NW quadrant was asserted to stay below 1.4x outer_left NW"
fi
[ "$TOP_NW" -ge 800 ] || fail "the top-half straight east stair drew almost no gold in the NW region ($TOP_NW)"
# The NW differential below is the original 11cd443 assertion. (Under
# 7ec3f5b's outline-box aim the TOP top face projected into the NE box
# instead — TOP NW=1600 < BOT NW=3700 measured on kept shots, vision
# agreeing both shapes draw correctly — which is why stair_shot now
# aims at the fixed 11cd443-equivalent point; see stair_shot.)
[ $((TOP_NW * 100)) -ge $((BOT_NW * 140)) ] || \
    fail "the top-half straight east stair's full top slab did not raise the NW region over the bottom-half straight (TOP NW=$TOP_NW, BOT NW=$BOT_NW; the west top face moves from y=8 to y=16)"
[ "$TOP_NE" -ge 800 ] || fail "the top-half straight east stair drew almost no gold in the NE region ($TOP_NE)"
[ $((TOP_NE * 100)) -ge $((BOT_NE * 70)) ] || \
    fail "the top-half straight east stair's NE fell well below the bottom-half control (TOP NE=$TOP_NE, BOT NE=$BOT_NE; the east top face at y=16 is identical in both halves, so NE parity -- not a fall to base-top-only -- is the geometry-derived expectation)"
[ "$TOP_SE" -ge 800 ] || fail "the top-half straight east stair drew almost no gold in the SE region ($TOP_SE)"
[ "$BOT_NW" -ge 300 ] || fail "the bottom-half straight control drew almost no gold in the NW region ($BOT_NW)"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null

echo "== 14. inner_right SW quarter and the fence gate open/in-wall states draw in place =="
# Geometry this phase is derived from (`runtime.rs` `stairs`/`gate`, texels,
# 16 to a block), stated before any assertion:
# - inner_right facing east, half=bottom: base [0,0,0]-[16,8,16] + east step
#   [8,8,0]-[16,16,16] + added south-west quarter [0,8,8]-[8,16,16].
#   outer_right is base + south-east quarter [8,8,8]-[16,16,16] only, so in
#   the west half the only difference is that SW quarter. From the elevated
#   SOUTH viewpoint that quarter is the near one: raising it moves gold
#   rather than adding it -- its new front face (z=16, y8-16 over the base
#   front y0-8 west half) takes the screen place of the exposed base-top
#   strip (y=8) it covers, gold on gold. Measured on the first phase-14 run:
#   south SW 4691 vs 4641 (+1%) and SW-top sub-box 2903 vs 2783 (+4%) -- no
#   1.4x count differential exists in the south SW boxes, and none can: the
#   brief's parenthetical ("raises SW over outer_right's SW by the same 1.4x")
#   is corrected here by the geometry and the measurement (recorded in
#   notes.md). The same quarter from the NORTH is the far quarter, exactly
#   phase 13's NW situation mirrored: its top face (y=16) fills the far box
#   (image NE box from the north: far = south, screen right = west, so the
#   SW quarter's top lands at x0.50-0.56, y0.42-0.50) where outer_right
#   shows exposed base top alone -- the step-quarter-over-base-top derivation
#   phase 13 measured at 2100 vs 467 (4.5x). The asserted SW differential is
#   therefore that far-box count from the north, floored at the same 1.4x.
#   From the south, inner_right's east step (the whole east half, straight's
#   identical surface) must still raise NE over outer_right's base-top-only
#   NE by the same floor; the south SW counts are printed for the record.
# - gate facing south, closed: posts [0,5,7]-[2,16,9] and [14,5,7]-[16,16,9]
#   plus centre bars [2,6,7]-[14,9,9], [2,12,7]-[14,15,9] and the middle
#   [6,9,7]-[10,12,9]. open=true folds those bars away: each side gains leaf
#   bars extending south ([0,6,9]-[2,9,13] and [0,12,9]-[2,15,13], mirrored at
#   x14-16) and an end plank ([0,6,13]-[2,15,15], mirrored). From the south
#   the centre band (x texels ~6-10, the middle bar's span) therefore holds
#   the closed bars' front faces but is empty when open, while the side
#   bands keep the posts (now fronted by the leaf end planks). Asserted as a
#   centre-band differential at the same aim: closed centre >= 1.4x open
#   centre, open side bands at least half the closed ones.
# - in_wall=true drops every gate box by 3 texels (posts y5-16 -> y2-13), so
#   at the same verified south viewpoint the topmost gold row of the gate
#   sits lower by 3/16 of the block's screen height. Asserted as a measured
#   pixel-row differential: the in-wall top row must sit at least 12 px
#   below the closed control's (the aim jitter between identical shots is a
#   few px; the phase-12/13 kept shots' gold tops coincide to the row).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl wait 10 >/dev/null
stair_shot shape3_outer_right "framedblocks:framed_stairs[facing=east,half=bottom,shape=outer_right]" framedblocks:framed_stairs
OR3_NE=$STAIR_NE; OR3_SE=$STAIR_SE; OR3_NW=$STAIR_NW; OR3_SW=$STAIR_SW
OR3_SWTOP=$(count_in_box "$SCRATCH/conn-stair-shape3_outer_right.png" "$PRESENT" 0.44 0.47 0.50 0.57)
stair_shot shape3_inner_right "framedblocks:framed_stairs[facing=east,half=bottom,shape=inner_right]" framedblocks:framed_stairs
IR3_NE=$STAIR_NE; IR3_SE=$STAIR_SE; IR3_NW=$STAIR_NW; IR3_SW=$STAIR_SW
IR3_SWTOP=$(count_in_box "$SCRATCH/conn-stair-shape3_inner_right.png" "$PRESENT" 0.44 0.47 0.50 0.57)
echo "  shape3 stair derivation (south): inner_right NE=$IR3_NE vs outer_right NE=$OR3_NE (required 1.4x, east step); SW inner=$IR3_SW outer=$OR3_SW and SW-top inner=$IR3_SWTOP outer=$OR3_SWTOP (near quarter is gold-on-gold from the south -- printed, not asserted; the SW quarter's differential is measured from the north below)"
echo "  SW-top gold (south, printed): $IR3_SWTOP in conn-stair-shape3_inner_right.png, $OR3_SWTOP in conn-stair-shape3_outer_right.png"
[ "$OR3_SWTOP" -ge 300 ] || fail "the outer_right control drew almost no gold in the SW-top region ($OR3_SWTOP)"
[ "$IR3_SWTOP" -ge 800 ] || fail "the inner_right east stair drew almost no gold in the SW-top region ($IR3_SWTOP)"
[ $((IR3_NE * 100)) -ge $((OR3_NE * 140)) ] || \
    fail "the inner_right east stair's full east step did not raise NE over outer_right from the south (IR NE=$IR3_NE, OR NE=$OR3_NE)"
# The SW quarter from the north (the far quarter there): same elevated
# viewpoint mirrored -- pillar two blocks north of the frame, looking south
# and down, so the added SW quarter [0,8,8]-[8,16,16] is far-west and its
# top face lands in the image's NE box (x0.50-0.56, y0.42-0.50), where
# outer_right shows exposed base top alone (phase 13's NW derivation,
# 2100 vs 467 there). Ground items are cleared before the shot: a drop
# south of the block would otherwise sit in the far box.
ctl fill 100 199 97 100 202 97 stone >/dev/null
ctl wait 10 >/dev/null
aim_north() { # explicit look from the north pillar, yaw/pitch verified
    # `look-at block` does not land from the north pillar (measured: the leg
    # died under set -e on the direct-tp version, and with the aim masked it
    # shot the sky, wide=6 -- a yaw-180 boundary harness defect, not a shape
    # defect). The centre landing puts the eye at (100.5, 204.62, 97.5), the
    # block centre at (100.5, 200.5, 100.5): yaw 0 faces south (+Z, the pin's
    # convention), pitch atan(4.12/3) = 54 deg down. Gated on `state`'s
    # reported yaw/pitch: its crosshair `target` is null from these
    # viewpoints even when aimed correctly (phase 13's fence13 note), so the
    # target cannot be the gate -- the screenshot's gold count is.
    local attempt rot yaw pitch ok=0
    for attempt in 1 2 3; do
        ctl look 0 54 >/dev/null || fail "the north look failed"
        ctl wait 10 >/dev/null
        rot=$(ctl state 2>/dev/null | jq -c '[.player.yaw // .yaw // 999, .player.pitch // .pitch // 999]' 2>/dev/null || echo '[999,999]')
        yaw=$(echo "$rot" | jq -r '.[0]'); pitch=$(echo "$rot" | jq -r '.[1]')
        echo "  north aim attempt $attempt: yaw=$yaw pitch=$pitch"
        if python3 -c "import sys; y=float(sys.argv[1]); sys.exit(0 if (abs(y)<=3 or abs(y-360)<=3 or abs(y+360)<=3) else 1)" "$yaw" 2>/dev/null && python3 -c "import sys; sys.exit(0 if 48 <= float(sys.argv[1]) <= 60 else 1)" "$pitch" 2>/dev/null; then
            ok=1; break
        fi
    done
    [ "$ok" = 1 ] || fail "the north aim never reported yaw~0 pitch~54 (last yaw=$yaw pitch=$pitch)"
}
stair_shot_north() { # label state frame-id
    local label=$1 state=$2 frame=$3
    echo "  -- stairs-north $label: $state --"
    ctl command "setblock $FX $FY $FZ air" >/dev/null
    ctl wait 10 >/dev/null
    ctl command "setblock $FX $FY $FZ $state" >/dev/null
    ctl wait 20 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= none" "the $label stair has no block entity"
    ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
    ctl wait 10 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the $label stair did not store the camo"
    # Console teleport with a verified landing (the fence13 pattern): the
    # direct tp to the north pillar silently failed on the first north run
    # (the leg died under set -e before any screenshot, no FAIL line), so
    # position is gated on `state` and every step fails loudly by name.
    local attempt pos want_pos="[$FX,203,97]"
    pos=""
    ctl command "time set 6000" >/dev/null || fail "the $label stair north shot: time set failed"
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s $FX 203 97" >/dev/null || fail "the $label stair north shot: console teleport failed"
        ctl wait 30 >/dev/null
        aim_north || fail "the $label stair north shot: aim failed"
        ctl wait 10 >/dev/null
        aim_north || fail "the $label stair north shot: second aim failed"
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "$want_pos" ] && break
    done
    [ "$pos" = "$want_pos" ] || fail "the $label stair north teleport never verified (pos $pos want $want_pos)"
    echo "  $label stair north player: $pos"
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    aim_north || fail "the $label stair north shot: aim after item clear failed"
    local p=$SCRATCH/conn-stair-$label.png
    shot "$p" || fail "the $label stair north screenshot failed"
    local wide
    wide=$(count_colour "$p" "${PRESENT}wide")
    echo "  $label stair (north) wide: $wide ${PRESENT}wide pixels in $(basename "$p")"
    [ "$wide" -ge 500 ] || fail "the $label stair drew almost no gold from the north ($wide)"
    stair_regions "$label" "$p"
    dropped=$(ctl tp "$PX" "$PY" "$PZ" >/dev/null; ctl wait 10 >/dev/null; aim; ctl break "$FX" "$FY" "$FZ" --timeout 30)
    echo "  break: $dropped"
    fd=$(echo "$dropped" | jq -r --arg i "$frame" '.drops[$i] // 0')
    cd_=$(echo "$dropped" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
    [ "$fd" -ge 1 ] || fail "breaking the camo'd $label stair dropped no $frame"
    [ "$cd_" -ge 1 ] || fail "breaking the camo'd $label stair dropped no $CAMO"
}
stair_shot_north shape3n_outer_right "framedblocks:framed_stairs[facing=east,half=bottom,shape=outer_right]" framedblocks:framed_stairs
ORN_NE=$STAIR_NE; ORN_SE=$STAIR_SE; ORN_NW=$STAIR_NW; ORN_SW=$STAIR_SW
stair_shot_north shape3n_inner_right "framedblocks:framed_stairs[facing=east,half=bottom,shape=inner_right]" framedblocks:framed_stairs
IRN_NE=$STAIR_NE; IRN_SE=$STAIR_SE; IRN_NW=$STAIR_NW; IRN_SW=$STAIR_SW
echo "  shape3 stair derivation (north, SW quarter is the far-west quarter): inner_right far-box NE=$IRN_NE vs outer_right far-box NE=$ORN_NE (required 1.4x); full regions inner NE=$IRN_NE SE=$IRN_SE NW=$IRN_NW SW=$IRN_SW, outer NE=$ORN_NE SE=$ORN_SE NW=$ORN_NW SW=$ORN_SW"
[ "$ORN_NE" -ge 300 ] || fail "the outer_right control drew almost no gold in the far box from the north ($ORN_NE)"
[ "$IRN_NE" -ge 800 ] || fail "the inner_right east stair drew almost no gold in the far box from the north ($IRN_NE)"
[ $((IRN_NE * 100)) -ge $((ORN_NE * 140)) ] || \
    fail "the inner_right east stair's SW quarter did not raise the far box over outer_right from the north (IR far NE=$IRN_NE, OR far NE=$ORN_NE; the added quarter's top face over exposed base top is phase 13's NW derivation mirrored, 2100 vs 467 measured there, floored at 1.4x)"
# The gate shots: south viewpoint only, the phase-13 fence13 pattern (console
# centre landing, verified block_pos, double aim, noon), because one landing
# must serve closed, open and in-wall alike for the region differentials.
gold_top_row() { # file colour -- topmost matching row (px) in the centre band
    "$PIL_PYTHON" - "$1" "$2" <<'PY'
import sys
from PIL import Image
path, kind = sys.argv[1], sys.argv[2]
image = Image.open(path).convert("RGB")
w, h = image.size

def gold(r, g, b):
    return r > 150 and g > 110 and b < 110 and r - b > 80 and g - b > 50

def cyan(r, g, b):
    return r < 140 and g > 120 and b > 120 and g >= b - 10 and b - r > 40 and g - r > 40

match = {"gold": gold, "cyan": cyan}[kind]
x0, x1 = int(w * 0.40), int(w * 0.60)
top = -1
for y in range(int(h * 0.08), int(h * 0.75)):
    for x in range(x0, x1):
        if match(*image.getpixel((x, y))):
            top = y
            break
    if top >= 0:
        break
print(top)
PY
}
gate14_state() { # label state
    echo "  -- gate14 $1: $2 --"
    ctl command "setblock $FX $FY $FZ air" >/dev/null
    ctl wait 10 >/dev/null
    ctl command "setblock $FX $FY $FZ $2" >/dev/null
    ctl wait 20 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= none" "the $1 gate has no block entity"
    ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
    ctl wait 10 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the $1 gate did not store the camo"
}
gate14_view() { # label -- sets GATE_WIDE GATE_CENTRE GATE_SIDE GATE_TOP
    local label=$1 attempt pos want_pos
    want_pos="[$PX,$PY,$PZ]"
    pos=""
    ctl command "time set 6000" >/dev/null
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s $PX $PY $PZ" >/dev/null
        ctl wait 30 >/dev/null
        # Fixed pitch at 7ec3f5b (measured): `look-at block` there aims
        # at a face of the block's outline boxes (agent_aim.rs), whose
        # point differs between the closed and in-wall states enough to
        # cancel the 3-texel drop on screen (both gates read top_row=354
        # under `aim`). A fixed look-at point keeps the camera identical
        # for every gate state, so the drop reads as pixels again.
        ctl look-at 100.5 200.7 100.6 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.5 200.7 100.6 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "$want_pos" ] && break
    done
    if [ "$pos" != "$want_pos" ]; then
        echo "  $label gate viewpoint south raw state: $(ctl state 2>&1 | jq -c '{player: .player, target: .target}' 2>&1 | head -c 2000)"
        fail "the $label gate viewpoint teleport never verified (pos $pos want $want_pos)"
    fi
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    echo "  $label gate viewpoint south player: $pos"
    local p=$SCRATCH/shape3-gate-$label-south.png
    # Poll-until-stable median (phase37fix): same unsettled-framing hazard
    # as phase 12 hosted (open side band read 5034 on a single unsettled
    # frame vs closed 12628, run 49575163055); re-aim fixed point per poll.
    local -a poll_w=() poll_c=() poll_s=() poll_t=()
    local poll_i=0 poll_ok=0 side_l side_r
    while [ $poll_i -lt 25 ]; do
        shot "$p.poll.png"
        poll_w+=("$(count_colour "$p.poll.png" "${PRESENT}wide")")
        poll_c+=("$(count_in_box "$p.poll.png" "$PRESENT" 0.47 0.35 0.53 0.65)")
        side_l=$(count_in_box "$p.poll.png" "$PRESENT" 0.40 0.35 0.45 0.65)
        side_r=$(count_in_box "$p.poll.png" "$PRESENT" 0.55 0.35 0.60 0.65)
        poll_s+=("$((side_l + side_r))")
        poll_t+=("$(gold_top_row "$p.poll.png" "$PRESENT")")
        poll_i=$((poll_i + 1))
        if [ $poll_i -ge 3 ]; then
            local pn=${#poll_w[@]}
            if stable3 "${poll_w[$((pn-3))]}" "${poll_w[$((pn-2))]}" "${poll_w[$((pn-1))]}" \
               && stable3 "${poll_c[$((pn-3))]}" "${poll_c[$((pn-2))]}" "${poll_c[$((pn-1))]}" \
               && stable3 "${poll_s[$((pn-3))]}" "${poll_s[$((pn-2))]}" "${poll_s[$((pn-1))]}" \
               && stable3 "${poll_t[$((pn-3))]}" "${poll_t[$((pn-2))]}" "${poll_t[$((pn-1))]}"; then
                poll_ok=1
                break
            fi
        fi
        sleep 0.2
    done
    [ "$poll_ok" = 1 ] || fail "the $label gate view never stabilised in 25 polls (wide: ${poll_w[*]})"
    cp "$p.poll.png" "$p"
    local pn=${#poll_w[@]}
    GATE_WIDE=$(median_of "${poll_w[$((pn-3))]}" "${poll_w[$((pn-2))]}" "${poll_w[$((pn-1))]}")
    GATE_CENTRE=$(median_of "${poll_c[$((pn-3))]}" "${poll_c[$((pn-2))]}" "${poll_c[$((pn-1))]}")
    GATE_SIDE=$(median_of "${poll_s[$((pn-3))]}" "${poll_s[$((pn-2))]}" "${poll_s[$((pn-1))]}")
    GATE_TOP=$(median_of "${poll_t[$((pn-3))]}" "${poll_t[$((pn-2))]}" "${poll_t[$((pn-1))]}")
    echo "  $label gate from the south (stable median of $pn polls): wide=$GATE_WIDE centre=$GATE_CENTRE side=$GATE_SIDE top_row=$GATE_TOP in $(basename "$p")"
}
gate14_break() { # label
    ctl tp "$PX" "$PY" "$PZ" >/dev/null
    ctl wait 10 >/dev/null
    aim
    dropped=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
    echo "  break: $dropped"
    fd=$(echo "$dropped" | jq -r '.drops["framedblocks:framed_fence_gate"] // 0')
    cd_=$(echo "$dropped" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
    [ "$fd" -ge 1 ] || fail "breaking the camo'd $1 gate dropped no framed_fence_gate"
    [ "$cd_" -ge 1 ] || fail "breaking the camo'd $1 gate dropped no $CAMO"
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
}
gate14_state closed "framedblocks:framed_fence_gate[facing=south,open=false,in_wall=false]"
gate14_view closed; GC_CENTRE=$GATE_CENTRE; GC_SIDE=$GATE_SIDE; GC_TOP=$GATE_TOP; GC_WIDE=$GATE_WIDE
gate14_break closed
gate14_state open "framedblocks:framed_fence_gate[facing=south,open=true,in_wall=false]"
gate14_view open; GO_CENTRE=$GATE_CENTRE; GO_SIDE=$GATE_SIDE; GO_TOP=$GATE_TOP; GO_WIDE=$GATE_WIDE
gate14_break open
gate14_state wall "framedblocks:framed_fence_gate[facing=south,open=false,in_wall=true]"
gate14_view wall; GW_CENTRE=$GATE_CENTRE; GW_SIDE=$GATE_SIDE; GW_TOP=$GATE_TOP; GW_WIDE=$GATE_WIDE
gate14_break wall
echo "  gate derivation: closed centre=$GC_CENTRE side=$GC_SIDE top=$GC_TOP; open centre=$GO_CENTRE side=$GO_SIDE top=$GO_TOP; in-wall centre=$GW_CENTRE side=$GW_SIDE top=$GW_TOP (required: closed centre >= 1.4x open centre, open side >= 50% closed side, in-wall top at least 12px below closed top)"
[ "$GC_CENTRE" -ge 500 ] || fail "the closed gate drew almost no gold in the centre band ($GC_CENTRE)"
[ "$GC_TOP" -ge 0 ] || fail "the closed gate drew no detectable gold in the centre band (top_row=$GC_TOP)"
[ $((GC_CENTRE * 100)) -ge $((GO_CENTRE * 140)) ] || \
    fail "the closed gate's centre bars did not beat the open gate's centre band (closed $GC_CENTRE, open $GO_CENTRE; open=true folds the bars to the side posts, leaving the centre empty)"
[ $((GO_SIDE * 100)) -ge $((GC_SIDE * 50)) ] || \
    fail "the open gate lost its side posts (open side $GO_SIDE vs closed side $GC_SIDE; the leaves front the posts, so the side bands must stay populated)"
if [ "${SELFTEST_FENCEGATE:-0}" = 1 ]; then
    echo "== SELFTEST_FENCEGATE: the open gate's centre band must NOT stay at or above 1.4x closed (it does not) =="
    [ $((GO_CENTRE * 100)) -ge $((GC_CENTRE * 140)) ] || \
        fail "selftest: the open gate's centre band was asserted to stay at or above 1.4x the closed gate's"
fi
[ "$GW_TOP" -gt "$GC_TOP" ] || fail "the in-wall gate's top edge did not sit below the closed control's (wall top=$GW_TOP, closed top=$GC_TOP)"
[ $((GW_TOP - GC_TOP)) -ge 12 ] || \
    fail "the in-wall gate did not sink by 3 texels against the closed control (wall top=$GW_TOP, closed top=$GC_TOP, differential $((GW_TOP - GC_TOP))px, required at least 12px; 3 texels at this viewpoint is several dozen px)"
[ "$GW_WIDE" -ge 500 ] || fail "the in-wall gate drew almost no gold wide ($GW_WIDE)"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null

echo "== 15. an explosion break returns the camo beside the frame =="
# Upstream appends the camo as a loot dynamic drop whenever the frame's block
# entity is in the loot context (`IFramedBlock.getCamoDrops` ->
# `FramedBlockEntity.addAdditionalDrops`), so a blast that rolls the frame's
# loot returns it exactly like a player's break; this port pre-captures it in
# `explosion_detonate`, while the block entity still exists, and the same
# loot roll hands it back. Collection method: the ground item entities at the
# blast site, parsed from `ctl entities` (.item.item / .item.count) before
# anything is picked up, from a TNT block beside the frame primed by a
# redstone signal (a summoned primed_tnt is refused at this pin: there is no
# such entity type; flint and steel would need a free hotbar slot, which
# phase 15 cannot promise) with the player teleported clear while it burns.
# The pad under the frame is bedrock for these legs so the blast cannot take
# the floor from under the drops (which would rain them
# onto the terrain far below); the stone platform is restored afterwards.
# The player-break return is the unchanged path proven in phases 4-14 of this
# same run.
ground_count() { # item
    # A transient ctl failure is not "no drop": retry, and only a successful
    # query may answer (an empty one answers 0). The old `|| echo 0` reported
    # a lost camo when the socket hiccuped (run 49971439954).
    local attempt out counted
    for attempt in 1 2 3 4 5; do
        out=$(ctl entities 16 minecraft:item 2>/dev/null) || out=""
        counted=$(printf '%s' "$out" | jq -r --arg i "$1" \
            '[(.entities // [])[] | select(.kind == "item") | select(.item.item == $i) | .item.count] | add // 0' 2>/dev/null) || counted=""
        if [ -n "$counted" ]; then
            printf '%s\n' "$counted"
            return 0
        fi
        ctl wait 10 >/dev/null
    done
    fail "the ground item query failed five times (ctl entities 16 minecraft:item)"
}
explosion_leg() { # label camoed
    local label=$1 camoed=$2 ground_frame ground_camo
    echo "  -- explosion $label (camoed=$camoed) --"
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 10 >/dev/null
    ctl command "fill 97 199 97 103 199 103 bedrock" >/dev/null
    ctl wait 10 >/dev/null
    ctl command "setblock $FX $FY $FZ air" >/dev/null
    ctl wait 10 >/dev/null
    ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
    ctl wait 20 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= none" "the $label explosion frame has no block entity"
    if [ "$camoed" = 1 ]; then
        ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
        ctl wait 10 >/dev/null
        expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the $label explosion frame did not store the camo"
    fi
    # Prime the TNT with a redstone signal: a redstone block placed beside
    # it primes it at this pin, with no held item involved. The player is
    # teleported clear (creative, well south of the blast) before the signal
    # block is placed, so no fall or blast can reach them.
    ctl command "setblock 100 200 101 minecraft:tnt" >/dev/null
    ctl wait 10 >/dev/null
    ctl command "gamemode creative @s" >/dev/null
    ctl command "teleport @s 100 205 118" >/dev/null
    echo "  redstone signal: $(ctl command "setblock 100 200 102 minecraft:redstone_block")"
    ctl wait 20 >/dev/null
    [ "$(ctl block 100 200 101 | jq -r .block)" = "minecraft:air" ] || \
        fail "the redstone signal did not prime the TNT beside the $label frame"
    ctl wait 160 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= no block entity" "the $label frame survived the explosion"
    # Read the drops from the ground before picking anything up: a vantage
    # inside the entities radius but outside pickup range.
    ctl command "teleport @s 100 200 108" >/dev/null
    ctl wait 10 >/dev/null
    echo "  ground items near the blast: $(ctl entities 16 minecraft:item 2>/dev/null | jq -c '[.entities[] | select(.kind == "item") | {item: .item.item, count: .item.count, pos: .pos}]')"
    ground_frame=$(ground_count framedblocks:framed_cube)
    ground_camo=$(ground_count "$CAMO")
    echo "  explosion drops on the ground: framedblocks:framed_cube $ground_frame, $CAMO $ground_camo"
    [ "$ground_frame" -eq 1 ] || fail "the $label explosion dropped $ground_frame framed_cube on the ground, expected 1"
    if [ "$camoed" = 1 ]; then
        [ "$ground_camo" -eq 1 ] || fail "the $label explosion dropped $ground_camo $CAMO on the ground, expected 1 (the camo was lost)"
        if [ "$SELFTEST_CAMOEXPLOSION" = 1 ]; then
            echo "== SELFTEST_CAMOEXPLOSION: the explosion must drop no $CAMO (it does) =="
            [ "$ground_camo" -eq 0 ] || fail "selftest: the explosion was asserted to lose the $CAMO"
        fi
    else
        [ "$ground_camo" -eq 0 ] || fail "the uncamo'd $label explosion dropped $ground_camo $CAMO on the ground, expected 0"
    fi
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 10 >/dev/null
}
explosion_leg camoed 1
explosion_leg uncamoed 0
ctl command "fill 98 199 98 102 199 102 stone" >/dev/null
ctl command "teleport @s $PX $PY $PZ" >/dev/null
ctl wait 20 >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 16. a level-side break (/setblock destroy) returns the camo beside the frame =="
# A level-side break is never asked loot_drops (the pin's loot_drops hears only
# player, explosion and mob breaks), so upstream's dynamic drop is mirrored in
# block_drops instead: no breaker, no breaker entity, block entity present.
# Collection method as phase 15: ground item entities parsed from
# `ctl entities` before anything is picked up, from a vantage outside pickup
# range. Exactly one gold proves no double-add (the player and explosion
# phases of this same run stay green).
levelbreak_leg() { # label camoed
    local label=$1 camoed=$2 ground_frame ground_camo
    echo "  -- levelbreak $label (camoed=$camoed) --"
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 10 >/dev/null
    ctl command "setblock $FX $FY $FZ air" >/dev/null
    ctl wait 10 >/dev/null
    ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
    ctl wait 20 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= none" "the $label level-break frame has no block entity"
    if [ "$camoed" = 1 ]; then
        ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
        ctl wait 10 >/dev/null
        expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the $label level-break frame did not store the camo"
    fi
    ctl command "gamemode creative @s" >/dev/null
    ctl command "teleport @s 100 200 118" >/dev/null
    ctl wait 10 >/dev/null
    echo "  setblock destroy: $(ctl command "setblock $FX $FY $FZ air destroy")"
    ctl wait 20 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= no block entity" "the $label frame survived setblock destroy"
    ctl command "teleport @s 100 200 108" >/dev/null
    ctl wait 10 >/dev/null
    # Count from this one read, not a re-read: a floorless vantage falls
    # between reads and a second entities query sees an empty radius even
    # though the drops are on the ground (the 2026-12-13 slope run printed
    # frame 1 + gold 1 and then counted 0/0).
    local ground_json
    ground_json=$(ctl entities 16 minecraft:item 2>/dev/null)
    echo "  ground items near the break: $(echo "$ground_json" | jq -c '[.entities[] | select(.kind == "item") | {item: .item.item, count: .item.count, pos: .pos}]')"
    ground_frame=$(echo "$ground_json" | jq -r '[.entities[] | select(.kind == "item") | select(.item.item == "framedblocks:framed_cube") | .item.count] | add // 0')
    ground_camo=$(echo "$ground_json" | jq -r --arg i "$CAMO" '[.entities[] | select(.kind == "item") | select(.item.item == $i) | .item.count] | add // 0')
    echo "  level-break drops on the ground: framedblocks:framed_cube $ground_frame, $CAMO $ground_camo"
    [ "$ground_frame" -eq 1 ] || fail "the $label setblock destroy dropped $ground_frame framed_cube on the ground, expected 1"
    if [ "$camoed" = 1 ]; then
        [ "$ground_camo" -eq 1 ] || fail "the $label setblock destroy dropped $ground_camo $CAMO on the ground, expected 1 (the camo was lost or doubled)"
        if [ "$SELFTEST_LEVELBREAK" = 1 ]; then
            echo "== SELFTEST_LEVELBREAK: the setblock destroy must drop no $CAMO (it does) =="
            [ "$ground_camo" -eq 0 ] || fail "selftest: the setblock destroy was asserted to lose the $CAMO"
        fi
    else
        [ "$ground_camo" -eq 0 ] || fail "the uncamo'd $label setblock destroy dropped $ground_camo $CAMO on the ground, expected 0"
    fi
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 10 >/dev/null
}
levelbreak_leg camoed 1
levelbreak_leg uncamoed 0
ctl command "teleport @s $PX $PY $PZ" >/dev/null
ctl wait 20 >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 17. a mob break (a hurt wither's block break) returns the camo beside the frame =="
# A mob's loot break passes loot_drops without a stash, so the camo returns in
# block_drops (no player breaker, the mob named as breaker entity, block
# entity still live: the block is set to air only after its drops spawn).
# The mob is a summoned wither -- the only mob that breaks arbitrary blocks
# with drops (a ravager tramples only leaves/crops) -- hurt once so its
# block-break clock starts; a summoned wither never charges, and no skull is
# fired at the boxed-in frame in this window, so the break is the wither's
# block break, not an explosion (an explosion already returned the camo on
# 0.2.5; the probe on that binary read ground frame 1, gold 0). The frame
# stands alone inside a bedrock enclosure (wither-immune), so the wither can
# break nothing else and cannot fly away. Collection as phases 15/16: parsed
# ground item entities from a vantage outside pickup range, with the wither
# killed first (its nether star is among the ground items but never counted).
mobbreak_leg() { # label camoed
    local label=$1 camoed=$2 ground_frame ground_camo dmg try broke
    echo "  -- mobbreak $label (camoed=$camoed) --"
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 10 >/dev/null
    ctl command "fill 98 199 98 102 199 102 bedrock" >/dev/null
    ctl command "fill 98 200 98 102 205 102 bedrock" >/dev/null
    ctl command "fill 99 200 99 101 204 101 air" >/dev/null
    ctl wait 10 >/dev/null
    ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
    ctl wait 20 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= none" "the $label mob-break frame has no block entity"
    if [ "$camoed" = 1 ]; then
        ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
        ctl wait 10 >/dev/null
        expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the $label mob-break frame did not store the camo"
    fi
    echo "  griefing: $(ctl command 'gamerule mob_griefing true')"
    ctl command "gamemode creative @s" >/dev/null
    ctl command "teleport @s 100 200 108" >/dev/null
    ctl wait 10 >/dev/null
    echo "  summon: $(ctl command 'summon minecraft:wither 100.5 200 100.5')"
    ctl wait 10 >/dev/null
    dmg=$(ctl command 'damage @e[type=minecraft:wither,limit=1] 1')
    echo "  damage (starts the wither's block-break clock): $dmg"
    case "$dmg" in
        *"Applied 1.0 damage"*) ;;
        *) fail "the wither was not hurt, so its block-break clock never started ($dmg)" ;;
    esac
    broke=0
    for try in 1 2 3 4 5 6 7 8; do
        ctl wait 40 >/dev/null
        if [ "$(ctl block "$FX" "$FY" "$FZ" | jq -r .block)" = "minecraft:air" ]; then
            broke=1; break
        fi
    done
    [ "$broke" = 1 ] || fail "the hurt wither did not break the $label frame"
    # Re-teleport for every entities read: the vantage at z=108 has no floor
    # under it, so the player falls during the waits above and an entities
    # query from the fallen player sees nothing (first phase-17 run: frame
    # broken, ground read empty).
    ctl command "teleport @s 100 200 108" >/dev/null
    ctl wait 5 >/dev/null
    echo "  wither near the frame: $(ctl entities 16 minecraft:wither 2>/dev/null | jq -c '[.entities[] | {kind, pos}]')"
    expect_camo "$FX" "$FY" "$FZ" "= no block entity" "the $label frame survived the wither's block break"
    ctl command "kill @e[type=minecraft:wither]" >/dev/null || true
    ctl wait 10 >/dev/null
    ctl command "teleport @s 100 200 108" >/dev/null
    ctl wait 5 >/dev/null
    # Count from this one read, not a re-read: a floorless vantage falls
    # between reads and a second entities query sees an empty radius even
    # though the drops are on the ground (the 2026-12-13 slope run printed
    # frame 1 + gold 1 and then counted 0/0).
    local ground_json
    ground_json=$(ctl entities 16 minecraft:item 2>/dev/null)
    echo "  ground items near the break: $(echo "$ground_json" | jq -c '[.entities[] | select(.kind == "item") | {item: .item.item, count: .item.count, pos: .pos}]')"
    ground_frame=$(echo "$ground_json" | jq -r '[.entities[] | select(.kind == "item") | select(.item.item == "framedblocks:framed_cube") | .item.count] | add // 0')
    ground_camo=$(echo "$ground_json" | jq -r --arg i "$CAMO" '[.entities[] | select(.kind == "item") | select(.item.item == $i) | .item.count] | add // 0')
    echo "  mob-break drops on the ground: framedblocks:framed_cube $ground_frame, $CAMO $ground_camo"
    [ "$ground_frame" -eq 1 ] || fail "the $label wither break dropped $ground_frame framed_cube on the ground, expected 1"
    if [ "$camoed" = 1 ]; then
        [ "$ground_camo" -eq 1 ] || fail "the $label wither break dropped $ground_camo $CAMO on the ground, expected 1 (the camo was lost or doubled)"
        if [ "$SELFTEST_MOBBREAK" = 1 ]; then
            echo "== SELFTEST_MOBBREAK: the wither break must drop no $CAMO (it does) =="
            [ "$ground_camo" -eq 0 ] || fail "selftest: the wither break was asserted to lose the $CAMO"
        fi
    else
        [ "$ground_camo" -eq 0 ] || fail "the uncamo'd $label wither break dropped $ground_camo $CAMO on the ground, expected 0"
    fi
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 10 >/dev/null
}
mobbreak_leg camoed 1
mobbreak_leg uncamoed 0
# Dismantle the enclosure and restore the stone platform for the reload leg.
ctl command "fill 98 200 98 102 205 102 air" >/dev/null
ctl command "fill 98 199 98 102 199 102 stone" >/dev/null
ctl wait 10 >/dev/null
ctl command "teleport @s $PX $PY $PZ" >/dev/null
ctl wait 20 >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 18. the marked special cubes wear their aux frame over a camo =="
# Geometry this phase is derived from (upstream `FramedMarkedCubeGeometry` +
# the aux models): the aux model is a `cube_all` of slime_frame/redstone_frame
# scaled 1.002 about the centre, drawn over the camo only (never uncamo'd).
# Each aux texture is 12 opaque corner texels on a fully transparent centre,
# so from the phase-3 aim the wide crop must carry hundreds of slime/red
# pixels at the face corners while the front-face centre box carries none and
# stays gold. The plain cube and slab gold controls from the same aim carry
# neither colour (both predicates read 0 on the 0.2.6 plain-gold shot).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "time set 6000" >/dev/null
ctl wait 10 >/dev/null
marked_centre_overlay=0
marked_leg() { # label frame-id colour other-colour
    local label=$1 frame=$2 colour=$3 other=$4
    echo "  -- marked $label: $frame --"
    ctl command "setblock $FX $FY $FZ air" >/dev/null
    ctl wait 10 >/dev/null
    ctl command "setblock $FX $FY $FZ $frame" >/dev/null
    ctl wait 20 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= none" "the $label frame has no block entity"
    ctl tp "$PX" "$PY" "$PZ" >/dev/null
    ctl wait 20 >/dev/null
    aim
    local plain_p=$SCRATCH/marked-$label-plain.png
    shot "$plain_p"
    local plain_n
    plain_n=$(count_colour "$plain_p" "${colour}wide")
    echo "  uncamo'd $label $colour pixels in $(basename "$plain_p"): $plain_n (expected at most 50)"
    [ "$plain_n" -le 50 ] || fail "the uncamo'd $label frame already wore its $colour overlay ($plain_n pixels)"
    ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
    ctl wait 10 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the $label frame did not store the camo"
    ctl tp "$PX" "$PY" "$PZ" >/dev/null
    ctl wait 20 >/dev/null
    aim
    local p=$SCRATCH/marked-$label-camo.png
    shot "$p"
    local wide_n other_n centre_gold centre_overlay
    wide_n=$(count_colour "$p" "${colour}wide")
    other_n=$(count_colour "$p" "${other}wide")
    centre_gold=$(count_colour "$p" "$PRESENT")
    centre_overlay=$(count_in_box "$p" "$colour" 0.47 0.45 0.53 0.60)
    echo "  camo'd $label: $colour wide=$wide_n, $other wide=$other_n, $PRESENT centre-40%=$centre_gold, $colour front-centre box=$centre_overlay in $(basename "$p")"
    [ "$centre_gold" -ge 3000 ] || fail "the camo'd $label frame drew almost no $PRESENT in the centre ($centre_gold)"
    [ "$wide_n" -ge 400 ] || fail "the camo'd $label frame wore no $colour corner ticks in the wide crop ($wide_n, expected at least 400)"
    [ "$other_n" -le 50 ] || fail "the camo'd $label frame wore the wrong marked colour ($other wide=$other_n)"
    [ "$centre_overlay" -le 50 ] || fail "the $label overlay covered the front-face centre ($centre_overlay $colour pixels; the aux texture is transparent there)"
    MARKED_WIDE=$wide_n
    dropped=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
    echo "  break: $dropped"
    fd=$(echo "$dropped" | jq -r --arg i "$frame" '.drops[$i] // 0')
    cd_=$(echo "$dropped" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
    [ "$fd" -ge 1 ] || fail "breaking the camo'd $label frame dropped no $frame"
    [ "$cd_" -ge 1 ] || fail "breaking the camo'd $label frame dropped no $CAMO"
}
marked_leg bouncy framedblocks:framed_bouncy_cube slime red
BOUNCY_SLIME=$MARKED_WIDE
marked_leg redstone framedblocks:framed_redstone_block red slime
REDSTONE_RED=$MARKED_WIDE
if [ "$SELFTEST_MARKED" = 1 ]; then
    echo "== SELFTEST_MARKED: the bouncy cube's camo must wear no slime ticks (it does) =="
    [ "$BOUNCY_SLIME" -le 50 ] || fail "selftest: the bouncy cube was asserted to wear no slime overlay (wide=$BOUNCY_SLIME)"
fi
# Controls from the same aim: a gold plain cube and a gold slab wear neither mark.
marked_control() { # label state
    echo "  -- marked control $1: $2 --"
    ctl command "setblock $FX $FY $FZ air" >/dev/null
    ctl wait 10 >/dev/null
    ctl command "setblock $FX $FY $FZ $2" >/dev/null
    ctl wait 20 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "= none" "the $1 control frame has no block entity"
    ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
    ctl wait 10 >/dev/null
    expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the $1 control frame did not store the camo"
    ctl tp "$PX" "$PY" "$PZ" >/dev/null
    ctl wait 20 >/dev/null
    aim
    local p=$SCRATCH/marked-control-$1.png
    shot "$p"
    local s_n r_n g_n
    s_n=$(count_colour "$p" slimewide)
    r_n=$(count_colour "$p" redwide)
    g_n=$(count_colour "$p" "$PRESENT")
    echo "  $1 control: slime wide=$s_n, red wide=$r_n, $PRESENT centre-40%=$g_n in $(basename "$p") (expected both marks at most 50)"
    [ "$g_n" -ge 1500 ] || fail "the $1 control drew almost no $PRESENT ($g_n)"
    [ "$s_n" -le 50 ] || fail "the $1 control wore slime ticks it must not wear ($s_n)"
    [ "$r_n" -le 50 ] || fail "the $1 control wore redstone ticks it must not wear ($r_n)"
    ctl command "setblock $FX $FY $FZ air" >/dev/null
    ctl wait 10 >/dev/null
}
marked_control plaincube "framedblocks:framed_cube"
marked_control slab "framedblocks:framed_slab[type=bottom]"
# The two new carried recipes craft: slime balls in a cross around a frame,
# redstone dust in a ring around a frame, each consuming its ingredients.
if [ "$(ctl block 101 200 102 2>/dev/null | jq -r .block 2>/dev/null || echo none)" != "minecraft:crafting_table" ]; then
    # The phase-8 table did not survive the phase-15 blast, and by now the
    # hotbar is full (select only searches it): place the table by console
    # instead of by hand, as the phase-15/16 legs place their blocks.
    ctl command "setblock 101 200 102 minecraft:crafting_table" >/dev/null
    ctl wait 10 >/dev/null
    [ "$(ctl block 101 200 102 2>/dev/null | jq -r .block 2>/dev/null || echo none)" = "minecraft:crafting_table" ] || \
        fail "the crafting table could not be placed for the marked recipes"
fi
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen its 3x3 grid for the marked recipes"
slime_before=$(count_item minecraft:slime_ball)
ctl give minecraft:slime_ball 4 >/dev/null
ctl wait 10 >/dev/null
fill_grid minecraft:slime_ball 101 103 105 107
return_cursor
ctl give framedblocks:framed_cube 1 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_cube 104
return_cursor
echo "  bouncy grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_bouncy_cube 1" ] || fail "the bouncy recipe did not give 1 framed_bouncy_cube"
[ "$(count_item minecraft:slime_ball)" -eq "$slime_before" ] || fail "the bouncy recipe did not consume its 4 slime balls"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
redstone_before=$(count_item minecraft:redstone)
ctl give minecraft:redstone 8 >/dev/null
ctl wait 10 >/dev/null
fill_grid minecraft:redstone 100 101 102 103 105 106 107 108
return_cursor
ctl give framedblocks:framed_cube 1 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_cube 104
return_cursor
echo "  redstone-frame grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_redstone_block 1" ] || fail "the redstone recipe did not give 1 framed_redstone_block"
[ "$(count_item minecraft:redstone)" -eq "$redstone_before" ] || fail "the redstone recipe did not consume its 8 redstone"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null

echo "== 19. a camo'd framed item previews its camo in the hotbar =="
# Upstream `FramedBlockItemModel.update` (:123-124) + the marked geometry:
# with `renderItemModelsWithCamo` on (the default), a framed-cube stack
# carrying a camo draws the camo block's model instead of the frame; a
# marked cube wears its aux ticks over it; an uncamo'd stack draws the
# frame. The carrier here is the component patch upstream's
# DC_TYPE_CAMO_LIST maps to (`minecraft:custom_data`), written by the
# console give. The selected hotbar cell is a ~48x48 px icon: a gold cube
# icon is mostly gold texels (floor 400 of ~2300 px), the frame lattice is
# mostly brown (floor 300), and the bouncy cube's corner ticks are a few
# texels at each visible corner scaled up (floor 20 slime px). The camo
# colour's absence on the uncamo'd control is floored at 80. No brown bound
# is asserted on the camo'd icon: at icon scale the gold model's shaded
# side/top faces fall inside the brown predicate (first run measured 738
# brown beside 863 gold on an icon vision shows is a solid gold cube; the
# lattice discriminator is the uncamo'd control's brown count with ~no
# camo colour, and a renderer that drew the frame for the camo'd stack
# would read like that control and fail the gold floor).
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
give_camod() { # item-id -- gives one stack carrying the $CAMO camo, selects it
    ctl command "give @s $1[custom_data={framedblocks:{camo:\"$CAMO\"}}]" >/dev/null
    ctl wait 10 >/dev/null
    wait_item "$1" 1 >/dev/null
    select_item "$1"
    ctl wait 40 >/dev/null
}
give_camod framedblocks:framed_cube
echo "  inventory after give: $(ctl inventory)"
ITEMCAMO_P=$SCRATCH/itemcamo-cube.png
shot "$ITEMCAMO_P"
read -r HC_GOLD HC_CYAN HC_BROWN HC_SLIME HC_RED <<< "$(hotbar_counts "$ITEMCAMO_P")"
if [ "$PRESENT" = gold ]; then HC_CAMO=$HC_GOLD; else HC_CAMO=$HC_CYAN; fi
echo "  camo'd cube hotbar cell: $PRESENT=$HC_CAMO brown=$HC_BROWN slime=$HC_SLIME red=$HC_RED in $(basename "$ITEMCAMO_P")"
[ "$HC_CAMO" -ge 400 ] || fail "the camo'd framed cube item drew no $PRESENT in its hotbar cell ($HC_CAMO, expected at least 400)"
ITEMCAMO_GOLD=$HC_CAMO
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_cube 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_cube 1 >/dev/null
select_item framedblocks:framed_cube
ctl wait 40 >/dev/null
ITEMCAMO_PLAIN_P=$SCRATCH/itemcamo-plain.png
shot "$ITEMCAMO_PLAIN_P"
read -r HC_GOLD HC_CYAN HC_BROWN HC_SLIME HC_RED <<< "$(hotbar_counts "$ITEMCAMO_PLAIN_P")"
if [ "$PRESENT" = gold ]; then HC_CAMO=$HC_GOLD; else HC_CAMO=$HC_CYAN; fi
echo "  uncamo'd cube hotbar cell: $PRESENT=$HC_CAMO brown=$HC_BROWN in $(basename "$ITEMCAMO_PLAIN_P")"
[ "$HC_BROWN" -ge 300 ] || fail "the uncamo'd framed cube item drew no frame lattice in its hotbar cell ($HC_BROWN brown, expected at least 300)"
[ "$HC_CAMO" -le 80 ] || fail "the uncamo'd framed cube item drew a camo colour ($HC_CAMO $PRESENT pixels)"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
give_camod framedblocks:framed_bouncy_cube
ITEMCAMO_BOUNCY_P=$SCRATCH/itemcamo-bouncy.png
shot "$ITEMCAMO_BOUNCY_P"
read -r HC_GOLD HC_CYAN HC_BROWN HC_SLIME HC_RED <<< "$(hotbar_counts "$ITEMCAMO_BOUNCY_P")"
if [ "$PRESENT" = gold ]; then HC_CAMO=$HC_GOLD; else HC_CAMO=$HC_CYAN; fi
echo "  camo'd bouncy hotbar cell: $PRESENT=$HC_CAMO brown=$HC_BROWN slime=$HC_SLIME red=$HC_RED in $(basename "$ITEMCAMO_BOUNCY_P")"
[ "$HC_CAMO" -ge 400 ] || fail "the camo'd bouncy cube item drew no $PRESENT in its hotbar cell ($HC_CAMO, expected at least 400)"
[ "$HC_SLIME" -ge 20 ] || fail "the camo'd bouncy cube item wore no slime corner ticks in its hotbar cell ($HC_SLIME, expected at least 20)"
if [ "$SELFTEST_ITEMCAMO" = 1 ]; then
    echo "== SELFTEST_ITEMCAMO: the camo'd cube item must draw no $PRESENT (it does) =="
    [ "$ITEMCAMO_GOLD" -le 80 ] || fail "selftest: the camo'd framed cube item was asserted to draw no $PRESENT (saw $ITEMCAMO_GOLD)"
fi
# The carried camo round-trips placement: placing the camo'd item puts the
# camo on the frame (upstream `applyImplicitComponents`), and breaking it
# returns frame + camo item exactly once, as phases 4/15/16/17 proved.
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
give_camod framedblocks:framed_cube
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl place "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "placing the camo'd framed item did not put its camo on the frame"
# A leftover ground stack of the same item merges with this break's drop and
# the reply counts the merged stack (run 49978829429 read gold 2). Clear the
# ground first so the count is this break's own.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl wait 10 >/dev/null
placed_drops=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break of the placed camo'd item: $placed_drops"
placed_frame=$(echo "$placed_drops" | jq -r '.drops["framedblocks:framed_cube"] // 0')
placed_camo=$(echo "$placed_drops" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$placed_frame" -ge 1 ] || fail "breaking the placed camo'd frame dropped no framed_cube"
[ "$placed_camo" -eq 1 ] || fail "breaking the placed camo'd frame dropped $placed_camo $CAMO (expected exactly 1)"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 20. the framed wrench turns a frame, the screwdriver cycles its camo =="
# Upstream splits the tools (gate.log): the wrench (ACTION_WRENCH_ROTATE)
# rotates the FRAME — stairs/gate facing turns and their camo carrier-rotates
# with it, the slab flips its half, cube/fence/marked do not turn — while the
# screwdriver (ACTION_WRENCH_CONFIGURE) cycles the camo's first
# axis/direction property. Both tools and their recipes are new here; the
# recipes craft first, exactly as phases 8/11/18 proved theirs.
frame_is() { # state -> success when the block at FX FY FZ is exactly that state
    [ "$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)" = "$1" ]
}
if [ "$(ctl block 101 200 102 2>/dev/null | jq -r .block 2>/dev/null || echo none)" != "minecraft:crafting_table" ]; then
    ctl command "setblock 101 200 102 minecraft:crafting_table" >/dev/null
    ctl wait 10 >/dev/null
    [ "$(ctl block 101 200 102 2>/dev/null | jq -r .block 2>/dev/null || echo none)" = "minecraft:crafting_table" ] || \
        fail "the crafting table could not be placed for the tool recipes"
fi
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen its 3x3 grid for the tool recipes"
frame_before=$(count_item framedblocks:framed_cube)
stick_before=$(count_item minecraft:stick)
ctl give framedblocks:framed_cube 2 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_cube 100 102
return_cursor
ctl give minecraft:stick 2 >/dev/null
ctl wait 10 >/dev/null
fill_grid minecraft:stick 104 107
return_cursor
echo "  wrench grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_wrench 1" ] || fail "the wrench recipe did not give 1 framed_wrench"
[ "$(count_item framedblocks:framed_cube)" -eq "$frame_before" ] || fail "the wrench recipe did not consume its 2 framed cubes"
[ "$(count_item minecraft:stick)" -eq "$stick_before" ] || fail "the wrench recipe did not consume its 2 sticks"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_cube 1 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_cube 104
return_cursor
ctl give minecraft:stick 1 >/dev/null
ctl wait 10 >/dev/null
fill_grid minecraft:stick 100
return_cursor
echo "  screwdriver grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_screwdriver 1" ] || fail "the screwdriver recipe did not give 1 framed_screwdriver"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
# The crafted tools may sit outside the hotbar `select` searches; the legs
# below re-give them into a cleared inventory, as phase 5/19 do.
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl give framedblocks:framed_screwdriver 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
wait_item framedblocks:framed_screwdriver 1 >/dev/null
# Wrench leg: a gold-camo'd framed_stairs facing east turns to south, its
# camo untouched (gold has no facing to carrier-rotate), and the step drawn
# from the phase-12 viewpoint visibly turns with the frame.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the wrench-leg stairs did not store the camo"
echo "  frame block before the wrench: $(ctl block $FX $FY $FZ)"
frame_is 'framedblocks:framed_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]' || fail "the wrench-leg frame did not start facing east"
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
ctl tp "$FX" 203 103 >/dev/null
ctl command "time set 6000" >/dev/null
ctl wait 20 >/dev/null
aim
WRENCH_EAST=$SCRATCH/wrench-stairs-east.png
shot "$WRENCH_EAST"
echo "  east stair ${PRESENT}wide: $(count_colour "$WRENCH_EAST" "${PRESENT}wide") in $(basename "$WRENCH_EAST")"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
echo "  frame block after the wrench: $(ctl block $FX $FY $FZ)"
frame_is 'framedblocks:framed_stairs[facing=south,half=bottom,shape=straight,waterlogged=false]' || fail "the wrench did not turn the stairs frame east -> south"
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the wrench changed the gold camo it must leave alone"
ctl tp "$FX" 203 103 >/dev/null
ctl wait 20 >/dev/null
aim
WRENCH_SOUTH=$SCRATCH/wrench-stairs-south.png
shot "$WRENCH_SOUTH"
echo "  south stair ${PRESENT}wide: $(count_colour "$WRENCH_SOUTH" "${PRESENT}wide") in $(basename "$WRENCH_SOUTH")"
[ "$(count_colour "$WRENCH_SOUTH" "${PRESENT}wide")" -ge 500 ] || fail "the turned stair drew almost no $PRESENT ($WRENCH_SOUTH)"
if [ "$SELFTEST_WRENCH" = 1 ]; then
    echo "== SELFTEST_WRENCH: the frame must still read facing=east (it does not) =="
    frame_is 'framedblocks:framed_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]' || fail "selftest: the turned frame was asserted to still face east"
fi
# Sneaking turns the other way (`RotationDirection.of(true)`). The shift
# key is held across the click: `interact --sneak` alone did not leave the
# server's shift flag set when the hook read it (the first run turned
# clockwise again, south -> west, and cycled a sneaking screwdriver).
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
echo "  keys while shift is held: $(ctl state | jq -c .keys)"
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
echo "  frame block after the sneaking wrench: $(ctl block $FX $FY $FZ)"
frame_is 'framedblocks:framed_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]' || fail "the sneaking wrench did not turn the stairs frame south -> east"
# Carrier leg: an oak-stairs camo on the same frame turns with it, read back
# in the camo readout (was east, reads south).
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ minecraft:oak_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:oak_stairs[facing=east" "the carrier-leg camo did not store facing=east"
select_item framedblocks:framed_wrench
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:oak_stairs[facing=south" "the camo did not carrier-rotate east -> south with its frame"
frame_is 'framedblocks:framed_stairs[facing=south,half=bottom,shape=straight,waterlogged=false]' || fail "the carrier-leg frame did not turn south with its camo"
# Screwdriver legs: a log camo's axis cycles x -> y -> z, a stairs camo's
# facing cycles in definition order, and a gold camo (nothing to cycle) and
# an uncamo'd frame are untouched.
wait_item framedblocks:framed_screwdriver 1 >/dev/null
select_item framedblocks:framed_screwdriver
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= none" "the screwdriver touched an uncamo'd frame"
ctl chat "/framedblocks camo $FX $FY $FZ minecraft:oak_log[axis=x]" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:oak_log[axis=x]" "the log camo did not store axis=x"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:oak_log[axis=y]" "the screwdriver did not cycle axis x -> y"
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:oak_log[axis=z]" "the screwdriver did not cycle axis y -> z"
# Sneaking with the screwdriver leaves the camo alone (upstream's gate);
# shift held across the click, as in the wrench leg above.
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:oak_log[axis=z]" "the sneaking screwdriver cycled the camo it must leave alone"
ctl chat "/framedblocks camo $FX $FY $FZ minecraft:oak_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]" >/dev/null
ctl wait 10 >/dev/null
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
# Vanilla `cycle` walks the property's possible values in definition order
# ([north,south,west,east] for a horizontal facing — the Direction enum
# order): east wraps to north. The brief's "east -> south" is the wrench's
# Y-rotation (proved above, frame and carrier); the screwdriver cycles.
expect_camo "$FX" "$FY" "$FZ" "minecraft:oak_stairs[facing=north" "the screwdriver did not cycle facing east -> north"
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the screwdriver changed a camo with nothing to cycle"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 21. the framed blueprint copies a frame and stamps its camo on another =="
# Upstream (`FramedBlueprintItem`): sneak-use on a frame copies (block + camo,
# `writeBlueprint`); a plain click with a written blueprint stamps the camo
# (upstream places a new block instead — this port's recorded deviation, the
# brief's apply-to-frame shape); a blank blueprint falls through; sneak-use
# in air clears the copy. The recipe is the jar's cross: 4 framed cubes
# around a paper.
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the blueprint recipe"
frames_before_bp=$(count_item framedblocks:framed_cube)
paper_before=$(count_item minecraft:paper)
ctl give framedblocks:framed_cube 4 >/dev/null
ctl wait 10 >/dev/null
ctl give minecraft:paper 1 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_cube 101 103 105 107
return_cursor
fill_grid minecraft:paper 104
return_cursor
echo "  blueprint grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_blueprint 1" ] || fail "the blueprint recipe did not give 1 framed_blueprint"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_cube)" -eq "$frames_before_bp" ] || fail "the blueprint recipe did not consume its 4 framed cubes"
[ "$(count_item minecraft:paper)" -eq "$paper_before" ] || fail "the blueprint recipe did not consume its paper"
wait_item framedblocks:framed_blueprint 1 >/dev/null
# Blank differential first: a plain click with the blank blueprint on a
# gold-camo'd stairs leaves the camo exactly as it was.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_stairs[facing=south,half=bottom,shape=straight,waterlogged=false]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the blueprint source stairs did not store the camo"
select_item framedblocks:framed_blueprint
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
BLANK_BP=$SCRATCH/blueprint-blank.png
shot "$BLANK_BP"
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the blank blueprint changed the frame it must leave untouched"
# Copy: shift held across the click on the gold-camo'd stairs (the phase-20
# sneak pattern; the right_click_block override delivers it to use_item_on).
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
aim
COPIED_BP=$SCRATCH/blueprint-written.png
shot "$COPIED_BP"
echo "  blueprint count after the copy: $(count_item framedblocks:framed_blueprint) (copying consumes nothing)"
# Apply: a plain click on an empty framed cube stamps the copied gold camo.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= none" "the blueprint target cube was not empty"
# The stamp's camo material (PR #1946 item 5, phase 32): survival holds the
# camo items the stamp consumes, one per stamp.
ctl give "$CAMO" 3 >/dev/null
ctl wait 10 >/dev/null
bp21_gold_before=$(count_item "$CAMO")
echo "  $CAMO before the blueprint stamp: $bp21_gold_before"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the written blueprint did not stamp its camo on the empty cube"
bp21_gold_after=$(count_item "$CAMO")
echo "  $CAMO after the blueprint stamp: $bp21_gold_after"
[ "$bp21_gold_after" -eq $((bp21_gold_before - 1)) ] \
    || fail "the blueprint stamp did not consume exactly one $CAMO ($bp21_gold_before -> $bp21_gold_after)"
if [ "$SELFTEST_BLUEPRINT" = 1 ]; then
    echo "== SELFTEST_BLUEPRINT: the stamped cube must read none (it does not) =="
    expect_camo "$FX" "$FY" "$FZ" "= none" "selftest: the stamped cube was asserted to keep no camo"
fi
aim
APPLIED_BP=$SCRATCH/blueprint-applied.png
shot "$APPLIED_BP"
expect_colour "$APPLIED_BP" "$PRESENT" 3000 "the stamped camo was not drawn on the cube"
frame_is 'framedblocks:framed_cube' || fail "applying the blueprint changed the cube frame itself"
# Clear: a sneak-use erases the copy (upstream's air use; here the click
# lands on the stone floor, which passes the click to the item — a frame
# would copy instead). Shift held across the click, as in phase 20.
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl look-at block 100 199 102 >/dev/null
ctl wait 5 >/dev/null
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
ctl interact 100 199 102 >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
echo "  held after the clear click: $(ctl inventory | jq -c .held)"
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= none" "the cleared blueprint stamped a camo it no longer carries"
# Copied-empty clears: copy the uncamo'd cube, apply to a gold frame.
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the copied-empty target did not store the gold camo"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= none" "applying a copied-empty blueprint did not clear the camo"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

if [ "$SKIP_RELOAD" = 1 ]; then
    echo "SKIP_RELOAD=1: the save/reopen leg is skipped"
else
    echo "== 22. the camo survives save and reopen =="
    ctl setblock "$FX" "$FY" "$FZ" framedblocks:framed_cube >/dev/null
    ctl wait 20 >/dev/null
    # Phase 19 cleared the inventory; the reload leg's click needs its camo item.
    ctl give "$CAMO" 1 >/dev/null
    ctl wait 10 >/dev/null
    apply_camo "$CAMO"
    # The collapsible's published shape is saved with its block entity too: set
    # one up beside the frame, store offsets on it, and publish them from the
    # wrench path (a wrench click re-publishes after its own block change).
    ctl setblock 101 200 100 'framedblocks:framed_collapsible_block[nullable_face=east,rotate_split_line=false]' >/dev/null
    ctl wait 10 >/dev/null
    ctl command "data merge block 101 200 100 {offsets:270600}" >/dev/null
    ctl wait 5 >/dev/null
    ctl command "teleport @s 102 200 100" >/dev/null
    ctl wait 20 >/dev/null
    ctl give framedblocks:framed_wrench 1 >/dev/null
    wait_item framedblocks:framed_wrench 1 >/dev/null
    select_item framedblocks:framed_wrench
    ctl look-at block 101 200 100 >/dev/null
    ctl wait 5 >/dev/null
    ctl attack >/dev/null
    ctl wait 10 >/dev/null
    coll_reload_shape=$(shape_read 101 200 100)
    echo "  shape before reopen: $coll_reload_shape"
    [ "$(shape_max "$(shape_field "$coll_reload_shape" collision)" 0)" = 0.5 ] || \
        fail "the collapsible did not publish its half shape before the save ($coll_reload_shape)"
    ctl save >/dev/null
    ctl quit >/dev/null
    sleep 3
    launch
    coll_reopened_shape=
    coll_reopened_max=
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        coll_reopened_shape=$(shape_read 101 200 100)
        coll_reopened_max=$(shape_max "$(shape_field "$coll_reopened_shape" collision)" 0)
        [ "$coll_reopened_max" = 0.5 ] && break
        ctl wait 10 >/dev/null
    done
    echo "  shape after reopen: $coll_reopened_shape"
    [ "$coll_reopened_max" = 0.5 ] || \
        fail "the published shape did not survive save and reopen (east extent $coll_reopened_max, expected 0.5)"
    expect_solid "$coll_reopened_shape" east false "the reopened collapsible's receded east face still collides"
    # The receded east face (x = 101.5) makes the player's break ray miss this
    # fixture; clear the test fixture by command so it cannot occlude reload.png
    # or phase 24's aim at 100 199 102.
    ctl command "setblock 101 200 100 minecraft:air" >/dev/null
    ctl wait 10 >/dev/null
    [ "$(ctl block 101 200 100 | jq -r .block)" = "minecraft:air" ] || \
        fail "the collapsible fixture at 101 200 100 was not cleared after the reopen shape check"
    aim
    expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the camo was not stored after reopening the world"
    RELOAD=$SCRATCH/reload.png
    shot "$RELOAD"
    expect_colour "$RELOAD" "$PRESENT" 3000 "the camo was not drawn after reopening the world"
    aim
    reopened=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
    echo "  break: $reopened"
    reopened_frame=$(echo "$reopened" | jq -r '.drops["framedblocks:framed_cube"] // 0')
    reopened_camo=$(echo "$reopened" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
    [ "$reopened_frame" -ge 1 ] || fail "the reopened frame dropped no framed_cube"
    [ "$reopened_camo" -ge 1 ] || fail "the reopened frame dropped no $CAMO"
fi

echo "== 23. the camo write command is operator-only, and a patch refuses a foreign block entity =="
# Phase 22's break can leave the gold camo item on the ground beside the
# player; it would be picked up during this phase and make phase 24's
# "give 3" become 4. Clear the drop before it can be collected.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl wait 5 >/dev/null
# PR #1946 review item 5: the write form stored a camo with no item consumed,
# so any level-0 survival player could conjure free block items. The readout
# stays level 0; the write is `Command::op(..., 2)` and re-checked in the
# handler. The low-permission caller cannot be made by `/deop` (the integrated
# owner keeps level 4 whatever it says, measured in other ports), so it is a
# LAN guest at level 0, with the readout as its differential. The owner here
# is the integrated player whose chat writes have run in every phase above.
ctl setblock "$FX" "$FY" "$FZ" framedblocks:framed_cube >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the owner's camo write did not store the camo"
LAN_PORT=$(ctl lan open 0 | jq -r '.port')
[ "$LAN_PORT" != "null" ] && [ -n "$LAN_PORT" ] || fail "the host did not open its world to LAN"
echo "  LAN port $LAN_PORT (guest commands off: a guest joins at level 0)"
rm -f "$GSOCK"
gctl() { "$CTL" --socket "$GSOCK" "$@"; }
HORIZON_HOME=$SCRATCH/guest-home HORIZON_LAUNCHER_HOME=$SCRATCH/guest-launcher \
    XDG_DATA_HOME=$SCRATCH/guest-data XDG_CONFIG_HOME=$SCRATCH/guest-config \
    HORIZON_NO_AUDIO=1 "$CTL" --socket "$GSOCK" launch \
    --game "$GAME" --headless --resources "$RES" --no-pause >/dev/null
sleep 3
CONNECT=$(gctl connect "127.0.0.1:$LAN_PORT" Guest 2>&1 || true)
echo "  guest connect: $CONNECT"
JOINED=false
for _ in $(seq 1 60); do
    if [ "$(gctl status 2>/dev/null | jq -r '.server.joined // false')" = true ] \
        && [ "$(gctl status 2>/dev/null | jq -r '.server.loaded // false')" = true ]; then
        JOINED=true
        break
    fi
    sleep 2
done
[ "$JOINED" = true ] || fail "the LAN guest never joined"
# The differential: the same guest runs the level-0 readout and gets the camo.
gctl chat "/framedblocks camo $FX $FY $FZ" >/dev/null
GUEST_READ=""
for _ in $(seq 1 20); do
    GUEST_READ=$(gctl messages 12 | jq -r '.chat[]?' 2>/dev/null | grep -F "framedblocks camo $FX $FY $FZ = $CAMO" | head -1 || true)
    [ -n "$GUEST_READ" ] && break
    sleep 1
done
echo "  the level-0 guest runs the readout: ${GUEST_READ:-<none>}"
[ -n "$GUEST_READ" ] \
    || fail "the level-0 guest cannot run the readout, so a refusal below would prove nothing"
# The guest's write (a distinct emerald camo) must be refused parsed, and must
# not reach the stored camo.
gctl chat "/framedblocks camo $FX $FY $FZ minecraft:emerald_block" >/dev/null
GUEST_WINDOW=""
for _ in $(seq 1 20); do
    GUEST_WINDOW=$(gctl messages 6 | jq -r '.chat[]?' 2>/dev/null || true)
    grep -qiE 'unknown or incomplete command|incorrect argument|permission|needs permission|not an operator|only an operator' <<<"$GUEST_WINDOW" && break
    sleep 1
done
echo "  the level-0 guest runs the write -> $(grep -iE 'unknown|incorrect|permission|operator' <<<"$GUEST_WINDOW" | tail -1)"
grep -qiE 'unknown or incomplete command|incorrect argument|permission|needs permission|not an operator|only an operator' <<<"$GUEST_WINDOW" \
    || fail "a level-0 guest's camo write was not refused: $GUEST_WINDOW"
if grep -qF "= minecraft:emerald_block" <<<"$GUEST_WINDOW"; then
    fail "a level-0 guest wrote an emerald camo: $GUEST_WINDOW"
fi
gctl quit >/dev/null 2>&1 || true
sleep 1
ctl lan close >/dev/null 2>&1 || true
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the refused guest write changed the stored camo"
if [ "$SELFTEST_CAMOAUTHZ" = 1 ]; then
    echo "== SELFTEST_CAMOAUTHZ: the guest write must have stored an emerald camo (it did not) =="
    expect_camo "$FX" "$FY" "$FZ" "minecraft:emerald_block" \
        "selftest: a level-0 guest write was asserted to store a camo"
fi
# `patch_camo` must refuse a block entity that is not the frame's type: the
# owner's write onto a chest answers "no framed block there" (the old code
# patched any block entity and then described it as "another block entity"),
# and the chest's saved data afterwards holds no Camo tag.
CX=98; CY=200; CZ=98
ctl command "setblock $CX $CY $CZ minecraft:chest" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $CX $CY $CZ minecraft:gold_block" >/dev/null
ctl wait 10 >/dev/null
PATCH_LINE=$(ctl messages 40 | jq -r '(.chat // [])[]' | grep -F "framedblocks camo $CX $CY $CZ =" | head -1 || true)
echo "  patch on a chest: $PATCH_LINE"
[ "$PATCH_LINE" = "framedblocks camo $CX $CY $CZ = no framed block there" ] \
    || fail "a camo patch onto a foreign block entity was not refused by kind: $PATCH_LINE"
CHEST_DATA=$(ctl command "data get block $CX $CY $CZ" | jq -r '.chat | join("\n")')
echo "  chest data: $CHEST_DATA"
[ -n "$CHEST_DATA" ] || fail "data get on the chest returned nothing"
case "$CHEST_DATA" in
    *Camo:*) fail "a refused patch scribbled a Camo tag into the chest block entity: $CHEST_DATA" ;;
esac

echo "== 24. the camo applicator loads $CAMO blocks, stamps an empty frame, and takes them back =="
# Upstream (`CamoApplicatorItem`/`Impl`): the applicator holds camo stacks
# inside itself (loaded through its GUI, opened by sneak-use), a plain click
# on an empty frame stamps the selected slot's camo, survival extracts
# exactly 1 from the inside stack, and a blank applicator FAILs the click
# without writing. This port's menu is a native chest menu whose clicks the
# mod routes itself (the pin's no-click-moves-anything surface — the gate's
# recorded subset); the recipe is the jar pattern with concrete ingredients.
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl wait 10 >/dev/null
ctl command "gamemode survival @s" >/dev/null
ctl wait 5 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the applicator recipe"
iron_before=$(count_item minecraft:iron_ingot)
hammer_before=$(count_item framedblocks:framed_hammer)
redstone_before=$(count_item minecraft:redstone_block)
chest_before=$(count_item minecraft:chest)
ctl give minecraft:iron_ingot 6 >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_hammer 1 >/dev/null
ctl wait 10 >/dev/null
ctl give minecraft:redstone_block 1 >/dev/null
ctl wait 10 >/dev/null
ctl give minecraft:chest 1 >/dev/null
ctl wait 10 >/dev/null
fill_grid minecraft:iron_ingot 100 102 103 105 106 108
return_cursor
fill_grid framedblocks:framed_hammer 101
return_cursor
fill_grid minecraft:redstone_block 104
return_cursor
fill_grid minecraft:chest 107
return_cursor
echo "  applicator grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:camo_applicator 1" ] || fail "the applicator recipe did not give 1 camo_applicator"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item minecraft:iron_ingot)" -eq "$iron_before" ] || fail "the applicator recipe did not consume its 6 iron ingots"
[ "$(count_item framedblocks:framed_hammer)" -eq "$hammer_before" ] || fail "the applicator recipe did not consume its framed hammer"
[ "$(count_item minecraft:redstone_block)" -eq "$redstone_before" ] || fail "the applicator recipe did not consume its redstone block"
[ "$(count_item minecraft:chest)" -eq "$chest_before" ] || fail "the applicator recipe did not consume its chest"
wait_item framedblocks:camo_applicator 1 >/dev/null
# The held applicator's carried internal count, parsed from its components:
# held_components prints the components string (the carrier counts read
# `count:3`), or nothing for a blank applicator.
held_components() { ctl inventory | jq -r '.held.components // ""'; }
expect_internal_count() { # count message
    local comps
    comps=$(held_components)
    echo "  held applicator components: $comps"
    echo "$comps" | grep -qE "\"?count\"?[:=] ?$1([^0-9]|$)" \
        || fail "$2 (held components: $comps)"
}
# Blank differential first: a plain click with the blank applicator on an
# empty cube writes no camo (upstream FAILs the click there).
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= none" "the applicator target cube was not empty"
select_item framedblocks:camo_applicator
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= none" "the blank applicator wrote a camo it does not carry"
# Load: give 3 camo blocks, sneak-use on the stone floor to open the
# applicator menu (the blueprint-clear pattern), and click the camo stack
# in the menu's player slots to deposit it inside.
ctl give "$CAMO" 3 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 3 >/dev/null
select_item framedblocks:camo_applicator
tp_home
# Aim at the top face of the floor block under the player: an implicit side
# face ray can be occluded by the adjacent floor stone at [101, 199, 101].
echo "  applicator-open state: $(ctl state | jq -c '{block_pos:(.player.block_pos|map(floor)),screen}')"
ctl look-at block 100 199 102 up >/dev/null
ctl wait 5 >/dev/null
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
app_open=$(ctl interact 100 199 102 up || true)
echo "  open click: $app_open"
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
echo "  screen after the sneak-use: $(ctl screen | jq -c '{screen: .screen, title: .title, filled: [.slots[] | select(.item != null) | {slot, item, count}]}')"
CAMO_SLOT=$(menu_slot "$CAMO")
[ "$CAMO_SLOT" -ge 0 ] || fail "the camo stack never reached the applicator menu (screen: $(ctl screen | jq -c '{screen: .screen, filled: [.slots[] | select(.item != null) | {slot, item, count}]}'))"
ctl click-slot "$CAMO_SLOT" >/dev/null
ctl wait 20 >/dev/null
echo "  menu after the deposit click: $(ctl screen | jq -c '{screen: .screen, filled: [.slots[] | select(.item != null) | {slot, item, count}]}')"
ctl close >/dev/null
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq 0 ] || fail "the deposit click did not move the camo blocks off the player"
expect_internal_count 3 "the applicator did not load exactly 3 camo blocks inside itself"
# Apply: a plain click on the empty cube stamps the camo; survival takes
# exactly 1 from inside (3 -> 2 parsed) and keeps the applicator itself.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= none" "the applicator target cube was not empty before applying"
select_item framedblocks:camo_applicator
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "the loaded applicator did not stamp its camo on the empty cube"
if [ "$SELFTEST_APPLICATOR" = 1 ]; then
    echo "== SELFTEST_APPLICATOR: the stamped cube must read none (it does not) =="
    expect_camo "$FX" "$FY" "$FZ" "= none" "selftest: the applicator-stamped cube was asserted to keep no camo"
fi
expect_internal_count 2 "applying did not take exactly 1 camo block from inside the applicator"
[ "$(count_item framedblocks:camo_applicator)" -eq 1 ] || fail "applying consumed the applicator itself"
[ "$(count_item "$CAMO")" -eq 0 ] || fail "applying put a camo block back on the player"
aim
APPLIED_APP=$SCRATCH/applicator-applied.png
shot "$APPLIED_APP"
expect_colour "$APPLIED_APP" "$PRESENT" 3000 "the applicator-stamped camo was not drawn on the cube"
frame_is 'framedblocks:framed_cube' || fail "applying the applicator changed the cube frame itself"
# Withdraw: reopen the menu and click the applicator's slot to take the
# exact remainder (2) back onto the player; the frame keeps its camo.
tp_home
ctl look-at block 100 199 102 up >/dev/null
ctl wait 5 >/dev/null
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
ctl interact 100 199 102 up >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
APP_SLOT=$(menu_slot "$CAMO")
[ "$APP_SLOT" -ge 0 ] || fail "the applicator's loaded slot never showed in its menu (screen: $(ctl screen | jq -c '{screen: .screen, filled: [.slots[] | select(.item != null) | {slot, item, count}]}'))"
ctl click-slot "$APP_SLOT" >/dev/null
ctl wait 20 >/dev/null
ctl close >/dev/null
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq 2 ] || fail "withdrawing did not return exactly the 2 remaining camo blocks (player has $(count_item "$CAMO"))"
echo "  held applicator components after the withdraw: $(held_components)"
case "$(held_components)" in
    *"$CAMO"*) fail "the applicator still carries camo blocks after the withdraw" ;;
esac
expect_camo "$FX" "$FY" "$FZ" "$CAMO" "withdrawing from the applicator changed the frame's camo"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 25. the framed slope wears its gold camo cut to the wedge =="
# Recipe first (the jar pattern `F /FF` -> 3 slopes; F = framed cube), the
# crafting table from phase 8 still at (101,200,102).
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the slope recipe"
frames_before_slope=$(count_item framedblocks:framed_cube)
ctl give framedblocks:framed_cube 3 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_cube 100 103 104
return_cursor
echo "  slope grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_slope 3" ] || fail "the slope recipe did not give 3 framed_slope"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_cube)" -eq "$frames_before_slope" ] || fail "the slope recipe did not consume its 3 framed cubes"
# Place a south-facing bottom slope by its exact state, prove its block
# entity exists (`none`, not `no block entity`), then apply the camo by a
# survival right click: exactly one item consumed, readout parsed exact.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_slope[alt_slope=false,facing=south,slope_type=bottom]" >/dev/null
ctl wait 20 >/dev/null
SLOPE_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  slope state: $SLOPE_STATE"
frame_is 'framedblocks:framed_slope[alt_slope=false,facing=south,slope_type=bottom]' \
    || fail "the placed slope is not the south-facing bottom slope (state: $SLOPE_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the slope frame has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
slope_gold_before=$(count_item "$CAMO")
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
apply_camo "$CAMO"
slope_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the slope click: $slope_gold_before, after: $slope_gold_after"
[ "$slope_gold_after" -eq $((slope_gold_before - 1)) ] || fail "applying the camo to the slope did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the slope frame did not store the applied camo"
# The wedge profile is read from the east (phase 13's console-teleport
# pattern, verified by block_pos): facing west, the slope's high side
# (south) is the image's left and its low side (north) the right. The
# bottom slope's bands (`SlopeShapes`) put gold in the upper-left region
# but only the bottom band at the north edge, so the upper-right region
# stays empty against the plain-cube control from the same viewpoint,
# whose both upper regions are gold. Region boxes are fractions of the
# whole image around the crosshair-centred block (phase 12's pattern),
# re-derived from the first slope screenshot's bbox (block x~0.37-0.58,
# tall wall x~0.37-0.47, steps descending right): the first boxes
# (x0.38-0.50 / 0.50-0.62, y0.34-0.47) straddled the bright step tops and
# read high=4597 low=5475 on a correctly drawn wedge; the boxes below sit
# on the tall wall's upper face and in the empty air above the low step.
# East-viewpoint shots (this and every *_east_shot below) aim at the
# fixed east-face point (100.95,200.5,100.5) instead of `aim`: at
# 7ec3f5b `look-at block` aims at a face of the block's outline boxes
# (agent_aim.rs), which is state-dependent and shifts the framing
# enough to empty these region boxes (measured phase 25: high-upper=0
# with the wedge drawn correctly). The fixed point is the aim
# 11cd443's cell-centre aim produced from this viewpoint, under which
# every box below was calibrated.
slope_east_shot() { # label -- sets SLOPE_HI SLOPE_LO SLOPE_WIDE
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/slope-$label.png
    shot "$p"
    SLOPE_HI=$(count_in_box "$p" "$PRESENT" 0.39 0.31 0.46 0.40)
    SLOPE_LO=$(count_in_box "$p" "$PRESENT" 0.52 0.31 0.58 0.39)
    SLOPE_WIDE=$(count_colour "$p" "${PRESENT}wide")
    echo "  $label east profile: high-upper=$SLOPE_HI low-upper=$SLOPE_LO wide=$SLOPE_WIDE in $(basename "$p")"
}
slope_east_shot slope
SLOPE_HI_GOLD=$SLOPE_HI; SLOPE_LO_GOLD=$SLOPE_LO; SLOPE_WIDE_GOLD=$SLOPE_WIDE
[ "$SLOPE_HI_GOLD" -ge 300 ] || fail "the slope's high side drew almost no $PRESENT from the east ($SLOPE_HI_GOLD)"
if [ "$SELFTEST_SLOPE" = 1 ]; then
    echo "== SELFTEST_SLOPE: the low side's upper region must reach half the high side's (it does not) =="
    [ $((SLOPE_LO_GOLD * 2)) -ge "$SLOPE_HI_GOLD" ] \
        || fail "selftest: the slope low side was asserted to read like a full cube"
fi
[ $((SLOPE_LO_GOLD * 100)) -le $((SLOPE_HI_GOLD * 35)) ] \
    || fail "the slope drew its camo up the low (north) side too, not as a wedge (high=$SLOPE_HI_GOLD low=$SLOPE_LO_GOLD)"
# Plain-cube control from the same viewpoint: both upper regions gold.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the cube control did not store the camo"
slope_east_shot cube
[ "$SLOPE_HI" -ge 300 ] || fail "the cube control's high side drew almost no $PRESENT from the east ($SLOPE_HI)"
[ $((SLOPE_LO * 100)) -ge $((SLOPE_HI * 50)) ] \
    || fail "the cube control's low side is empty too, so the slope differential proves nothing (cube high=$SLOPE_HI low=$SLOPE_LO)"
# No wide-total assertion: from this elevated close viewpoint the slope's
# step tops present more gold-predicate area than the cube's two faces
# (measured slope wide 25,228 vs cube 21,886 on the correctly drawn wedge),
# and the wide crop also holds the held gold block. The region boxes above
# are the wedge proof; the wide counts are printed for the record.
# Break the slope: slope + camo item come back, exactly as the cube's do.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_slope[alt_slope=false,facing=south,slope_type=bottom]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg slope did not store the camo"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
slope_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $slope_break"
slope_frame_drop=$(echo "$slope_break" | jq -r '.drops["framedblocks:framed_slope"] // 0')
slope_camo_drop=$(echo "$slope_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$slope_frame_drop" -ge 1 ] || fail "breaking the camo'd slope dropped no framed_slope"
[ "$slope_camo_drop" -ge 1 ] || fail "breaking the camo'd slope dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 26. the framed slope panel wears its gold camo cut to half a slope =="
# Recipe first (the jar pattern S/S/S -> 6 panels; S = framed slope), the
# crafting table from phase 8 still at (101,200,102): the vertical column
# is grid slots 100, 103, 106.
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the slope panel recipe"
slopes_before_panel=$(count_item framedblocks:framed_slope)
ctl give framedblocks:framed_slope 3 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_slope 100 103 106
return_cursor
echo "  slope panel grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_slope_panel 6" ] || fail "the slope panel recipe did not give 6 framed_slope_panel"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_slope)" -eq "$slopes_before_panel" ] || fail "the slope panel recipe did not consume its 3 framed slopes"
# Place a south-facing up/back panel by its exact state, prove its block
# entity exists (`none`, not `no block entity`), then apply the camo by a
# survival right click: exactly one item consumed, readout parsed exact.
PANEL_STATE_STR='framedblocks:framed_slope_panel[alt_slope=false,facing=south,front=false,rotation=up]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $PANEL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
PANEL_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  slope panel state: $PANEL_STATE"
frame_is "$PANEL_STATE_STR" \
    || fail "the placed slope panel is not the south-facing up/back panel (state: $PANEL_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the slope panel frame has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
panel_gold_before=$(count_item "$CAMO")
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
apply_camo "$CAMO"
panel_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the slope panel click: $panel_gold_before, after: $panel_gold_after"
[ "$panel_gold_after" -eq $((panel_gold_before - 1)) ] || fail "applying the camo to the slope panel did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the slope panel frame did not store the applied camo"
# The half-depth profile is read from the east (phase 25's viewpoint,
# verified by block_pos): facing west, the panel's south half is the
# image's left. Its bands (the south/up/back panel: full height at the
# south quarter, bottom half beside it, north half empty) put gold in the
# upper-left region but nothing in either north region — against the full
# slope control from the same viewpoint, whose bottom band spans the
# whole depth so its lower-north region is gold too. Region boxes are
# phase 25's fractions for the upper pair, plus a lower-north box over
# the lowest step's front face in the slope screenshots.
panel_east_shot() { # label -- sets PANEL_HI PANEL_LO PANEL_LOLOW PANEL_WIDE
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/panel-$label.png
    shot "$p"
    PANEL_HI=$(count_in_box "$p" "$PRESENT" 0.39 0.31 0.46 0.40)
    PANEL_LO=$(count_in_box "$p" "$PRESENT" 0.52 0.31 0.58 0.39)
    PANEL_LOLOW=$(count_in_box "$p" "$PRESENT" 0.52 0.47 0.58 0.56)
    PANEL_WIDE=$(count_colour "$p" "${PRESENT}wide")
    echo "  $label east profile: high-upper=$PANEL_HI low-upper=$PANEL_LO low-lower=$PANEL_LOLOW wide=$PANEL_WIDE in $(basename "$p")"
}
panel_east_shot panel
PANEL_HI_GOLD=$PANEL_HI; PANEL_LO_GOLD=$PANEL_LO; PANEL_LOLOW_GOLD=$PANEL_LOLOW
[ "$PANEL_HI_GOLD" -ge 300 ] || fail "the slope panel's south side drew almost no $PRESENT from the east ($PANEL_HI_GOLD)"
if [ "$SELFTEST_PANEL" = 1 ]; then
    echo "== SELFTEST_PANEL: the panel's lower-north region must reach half its upper-south region's (it does not) =="
    [ $((PANEL_LOLOW_GOLD * 2)) -ge "$PANEL_HI_GOLD" ] \
        || fail "selftest: the slope panel's north half was asserted to read like a full slope"
fi
[ $((PANEL_LO_GOLD * 100)) -le $((PANEL_HI_GOLD * 35)) ] \
    || fail "the slope panel drew its camo up the north (low) side too, not as half a slope (high=$PANEL_HI_GOLD low=$PANEL_LO_GOLD)"
[ $((PANEL_LOLOW_GOLD * 100)) -le $((PANEL_HI_GOLD * 35)) ] \
    || fail "the slope panel filled its north half at the bottom too, not as half a slope (high=$PANEL_HI_GOLD low-lower=$PANEL_LOLOW_GOLD)"
# Full-slope control from the same viewpoint: the bottom band spans the
# whole depth, so the lower-north region is gold here.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_slope[alt_slope=false,facing=south,slope_type=bottom]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the full-slope control did not store the camo"
panel_east_shot slope
[ "$PANEL_HI" -ge 300 ] || fail "the full-slope control's south side drew almost no $PRESENT from the east ($PANEL_HI)"
[ $((PANEL_LOLOW * 100)) -ge $((PANEL_HI * 50)) ] \
    || fail "the full-slope control's lower-north region is empty too, so the panel differential proves nothing (slope high=$PANEL_HI low-lower=$PANEL_LOLOW)"
# Break the panel: panel + camo item come back, exactly as the slope's do.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $PANEL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg slope panel did not store the camo"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
panel_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $panel_break"
panel_frame_drop=$(echo "$panel_break" | jq -r '.drops["framedblocks:framed_slope_panel"] // 0')
panel_camo_drop=$(echo "$panel_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$panel_frame_drop" -ge 1 ] || fail "breaking the camo'd slope panel dropped no framed_slope_panel"
[ "$panel_camo_drop" -ge 1 ] || fail "breaking the camo'd slope panel dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 27. the framed extended slope panel wears its gold camo cut to its three bands =="
# No recipe leg here (its jar pattern is phase 28, with framed_panel).
# Place a south-facing up extended panel by its
# exact state, prove its block entity exists (`none`), then apply the
# camo by a survival right click: exactly one item consumed, readout
# parsed exact.
EXTPANEL_STATE_STR='framedblocks:framed_extended_slope_panel[alt_slope=false,facing=south,rotation=up]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $EXTPANEL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
EXTPANEL_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  extended slope panel state: $EXTPANEL_STATE"
frame_is "$EXTPANEL_STATE_STR" \
    || fail "the placed extended slope panel is not the south-facing up panel (state: $EXTPANEL_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the extended slope panel frame has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
extpanel_gold_before=$(count_item "$CAMO")
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
apply_camo "$CAMO"
extpanel_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the extended slope panel click: $extpanel_gold_before, after: $extpanel_gold_after"
[ "$extpanel_gold_after" -eq $((extpanel_gold_before - 1)) ] || fail "applying the camo to the extended slope panel did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the extended slope panel frame did not store the applied camo"
# The extended profile is read from the east (phase 26's viewpoint,
# verified by block_pos): facing west, the panel's south half is the
# image's left. Its bands (the south/up extended panel: full height at
# the south half, bottom half at the north half, upper band beside it)
# put gold in the upper-left AND the lower-north region — the bottom
# band spans the whole depth — against the plain slope-panel control
# from the same viewpoint, whose north half is empty in both regions
# (phase 26 measured 2301/0/0). Same region boxes as phase 26.
extpanel_east_shot() { # label -- sets EXT_HI EXT_LO EXT_LOLOW EXT_WIDE
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/extpanel-$label.png
    shot "$p"
    EXT_HI=$(count_in_box "$p" "$PRESENT" 0.39 0.31 0.46 0.40)
    EXT_LO=$(count_in_box "$p" "$PRESENT" 0.52 0.31 0.58 0.39)
    EXT_LOLOW=$(count_in_box "$p" "$PRESENT" 0.52 0.47 0.58 0.56)
    EXT_WIDE=$(count_colour "$p" "${PRESENT}wide")
    echo "  $label east profile: high-upper=$EXT_HI low-upper=$EXT_LO low-lower=$EXT_LOLOW wide=$EXT_WIDE in $(basename "$p")"
}
extpanel_east_shot extended
EXT_HI_GOLD=$EXT_HI; EXT_LO_GOLD=$EXT_LO; EXT_LOLOW_GOLD=$EXT_LOLOW
[ "$EXT_HI_GOLD" -ge 300 ] || fail "the extended slope panel's south side drew almost no $PRESENT from the east ($EXT_HI_GOLD)"
if [ "$SELFTEST_EXTPANEL" = 1 ]; then
    echo "== SELFTEST_EXTPANEL: the extended panel's lower-north region must stay empty like a plain panel's (it does not) =="
    [ $((EXT_LOLOW_GOLD * 100)) -le $((EXT_HI_GOLD * 35)) ] \
        || fail "selftest: the extended slope panel's north half was asserted empty like a plain panel's"
fi
[ $((EXT_LOLOW_GOLD * 100)) -ge $((EXT_HI_GOLD * 50)) ] \
    || fail "the extended slope panel's lower-north region is empty too, not its full-depth bottom band (high=$EXT_HI_GOLD low-lower=$EXT_LOLOW_GOLD)"
# Plain slope-panel control from the same viewpoint: its north half is
# empty in both regions (phase 26's south/up/back panel), so the
# extended differential proves the extra bands, not the viewpoint.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $PANEL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the plain slope-panel control did not store the camo"
extpanel_east_shot panelctrl
[ "$EXT_HI" -ge 300 ] || fail "the plain slope-panel control's south side drew almost no $PRESENT from the east ($EXT_HI)"
[ $((EXT_LO * 100)) -le $((EXT_HI * 35)) ] \
    || fail "the plain slope-panel control drew its camo up the north (low) side too (high=$EXT_HI low=$EXT_LO)"
[ $((EXT_LOLOW * 100)) -le $((EXT_HI * 35)) ] \
    || fail "the plain slope-panel control filled its north half at the bottom too, so the extended differential proves nothing (high=$EXT_HI low-lower=$EXT_LOLOW)"
# Break the extended panel: panel + camo item come back, exactly as the
# plain panel's do.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $EXTPANEL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg extended slope panel did not store the camo"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
extpanel_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $extpanel_break"
extpanel_frame_drop=$(echo "$extpanel_break" | jq -r '.drops["framedblocks:framed_extended_slope_panel"] // 0')
extpanel_camo_drop=$(echo "$extpanel_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$extpanel_frame_drop" -ge 1 ] || fail "breaking the camo'd extended slope panel dropped no framed_extended_slope_panel"
[ "$extpanel_camo_drop" -ge 1 ] || fail "breaking the camo'd extended slope panel dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 28. the framed panel wears its gold camo cut to its half depth, and panel plus slope panel craft the extended panel =="
# Recipe first (the jar pattern F/F/F -> 6 panels; F = framed cube), the
# crafting table still at (101,200,102): the vertical column is grid
# slots 100, 103, 106.
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed panel recipe"
cubes_before_fpanel=$(count_item framedblocks:framed_cube)
ctl give framedblocks:framed_cube 3 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_cube 100 103 106
return_cursor
echo "  framed panel grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_panel 6" ] || fail "the framed panel recipe did not give 6 framed_panel"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_cube)" -eq "$cubes_before_fpanel" ] || fail "the framed panel recipe did not consume its 3 framed cubes"
# Place a south-facing panel by its exact state, prove its block entity
# exists (`none`), then apply the camo by a survival right click: exactly
# one item consumed, readout parsed exact.
FPANEL_STATE_STR='framedblocks:framed_panel[facing=south]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $FPANEL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
FPANEL_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed panel state: $FPANEL_STATE"
frame_is "$FPANEL_STATE_STR" \
    || fail "the placed framed panel is not the south-facing panel (state: $FPANEL_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed panel has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
fpanel_gold_before=$(count_item "$CAMO")
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
apply_camo "$CAMO"
fpanel_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the framed panel click: $fpanel_gold_before, after: $fpanel_gold_after"
[ "$fpanel_gold_after" -eq $((fpanel_gold_before - 1)) ] || fail "applying the camo to the framed panel did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the framed panel did not store the applied camo"
# The half-depth profile is read from the east (phases 25-27's viewpoint,
# verified by block_pos): facing west, the panel's south half is the
# image's left. A south-facing panel is full height over its south half
# and empty over its north half, so gold fills the upper-left region and
# neither north region — against the full gold cube control from the
# same viewpoint, whose both north regions are gold too. Same region
# boxes as phases 26/27 (the panel-box rule: `CommonShapes.PANEL`,
# Block.box(0,0,0,16,16,8) turned by facing).
framedpanel_east_shot() { # label -- sets FPANEL_HI FPANEL_LO FPANEL_LOLOW FPANEL_WIDE
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/framedpanel-$label.png
    shot "$p"
    FPANEL_HI=$(count_in_box "$p" "$PRESENT" 0.39 0.31 0.46 0.40)
    FPANEL_LO=$(count_in_box "$p" "$PRESENT" 0.52 0.31 0.58 0.39)
    FPANEL_LOLOW=$(count_in_box "$p" "$PRESENT" 0.52 0.47 0.58 0.56)
    FPANEL_WIDE=$(count_colour "$p" "${PRESENT}wide")
    echo "  $label east profile: high-upper=$FPANEL_HI low-upper=$FPANEL_LO low-lower=$FPANEL_LOLOW wide=$FPANEL_WIDE in $(basename "$p")"
}
framedpanel_east_shot panel
FPANEL_HI_GOLD=$FPANEL_HI; FPANEL_LO_GOLD=$FPANEL_LO; FPANEL_LOLOW_GOLD=$FPANEL_LOLOW
[ "$FPANEL_HI_GOLD" -ge 300 ] || fail "the framed panel's south side drew almost no $PRESENT from the east ($FPANEL_HI_GOLD)"
if [ "$SELFTEST_FRAMEDPANEL" = 1 ]; then
    echo "== SELFTEST_FRAMEDPANEL: the panel's lower-north region must reach half its upper-south region's (it does not) =="
    [ $((FPANEL_LOLOW_GOLD * 2)) -ge "$FPANEL_HI_GOLD" ] \
        || fail "selftest: the framed panel's north half was asserted to read like a full cube"
fi
[ $((FPANEL_LO_GOLD * 100)) -le $((FPANEL_HI_GOLD * 35)) ] \
    || fail "the framed panel drew its camo up the north (low) side too, not as a half-depth panel (high=$FPANEL_HI_GOLD low=$FPANEL_LO_GOLD)"
[ $((FPANEL_LOLOW_GOLD * 100)) -le $((FPANEL_HI_GOLD * 35)) ] \
    || fail "the framed panel filled its north half at the bottom too, not as a half-depth panel (high=$FPANEL_HI_GOLD low-lower=$FPANEL_LOLOW_GOLD)"
# Plain-cube control from the same viewpoint: a full cube fills both
# north regions, so the panel differential proves the half depth.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the plain-cube control did not store the camo"
framedpanel_east_shot cube
[ "$FPANEL_HI" -ge 300 ] || fail "the plain-cube control's high side drew almost no $PRESENT from the east ($FPANEL_HI)"
[ $((FPANEL_LO * 100)) -ge $((FPANEL_HI * 50)) ] \
    || fail "the plain-cube control's low-upper region is empty too, so the panel differential proves nothing (cube high=$FPANEL_HI low=$FPANEL_LO)"
# No low-lower assertion on the cube control: that box sits on the cube's
# dim front face (outside the gold predicate; measured 0 on the correctly
# drawn cube in `framedpanel-cube.png`), unlike the slope control in
# phase 26 whose front band faces the light. The cube differential is
# the upper pair (its north top face is gold: low-upper 967 >= 50% of
# high-upper 1157 in the first phase-28 run); low-lower is printed.
# Break the panel: panel + camo item come back, exactly as the other frames'.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $FPANEL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg framed panel did not store the camo"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
fpanel_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $fpanel_break"
fpanel_frame_drop=$(echo "$fpanel_break" | jq -r '.drops["framedblocks:framed_panel"] // 0')
fpanel_camo_drop=$(echo "$fpanel_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$fpanel_frame_drop" -ge 1 ] || fail "breaking the camo'd framed panel dropped no framed_panel"
[ "$fpanel_camo_drop" -ge 1 ] || fail "breaking the camo'd framed panel dropped no $CAMO"
# The extended panel's jar recipe, unblocked now the panel ships (gate P7):
# PS (P = framed panel, S = framed slope panel) -> 1 extended panel, both
# ingredients consumed parsed.
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the extended panel recipe"
fpanel_before_ext=$(count_item framedblocks:framed_panel)
slopepanel_before_ext=$(count_item framedblocks:framed_slope_panel)
ctl give framedblocks:framed_panel 1 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_panel 100
return_cursor
ctl give framedblocks:framed_slope_panel 1 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_slope_panel 101
return_cursor
echo "  extended panel grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_extended_slope_panel 1" ] || fail "the extended panel recipe (PS) did not give 1 framed_extended_slope_panel"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_panel)" -eq "$fpanel_before_ext" ] || fail "the extended panel recipe did not consume its framed panel"
[ "$(count_item framedblocks:framed_slope_panel)" -eq "$slopepanel_before_ext" ] || fail "the extended panel recipe did not consume its framed slope panel"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 29. the framed double panel wears a gold camo on each half, crafts from two panels, and a panel placed into a panel makes it =="
# Recipe first (the jar pattern FF -> 1 double panel; F = framed panel),
# the crafting table still at (101,200,102): the top row is slots 100, 101.
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed double panel recipe"
panels_before_dpanel=$(count_item framedblocks:framed_panel)
ctl give framedblocks:framed_panel 2 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_panel 100 101
return_cursor
echo "  framed double panel grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_double_panel 1" ] || fail "the framed double panel recipe (FF) did not give 1 framed_double_panel"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_panel)" -eq "$panels_before_dpanel" ] || fail "the framed double panel recipe did not consume its 2 framed panels"
# Place a south-facing double panel by its exact state, prove its block
# entity exists (both halves `none`), then apply gold to each half by a
# survival right click: on the south face for the first half (the player
# stands south, phase 28's aim), on the north face for the second (the
# player stands north on the platform's north edge). One item consumed
# per application, readout parsed exact in the two-half form.
DPANEL_STATE_STR='framedblocks:framed_double_panel[facing=south]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $DPANEL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
DPANEL_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed double panel state: $DPANEL_STATE"
frame_is "$DPANEL_STATE_STR" \
    || fail "the placed framed double panel is not the south-facing double panel (state: $DPANEL_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the framed double panel has no block entity on its template"
ctl give "$CAMO" 3 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
dpanel_gold_before=$(count_item "$CAMO")
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
dpanel_reply=$(ctl interact "$FX" "$FY" "$FZ")
echo "  first-half interact: $dpanel_reply"
ctl wait 10 >/dev/null
dpanel_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the first-half click: $dpanel_gold_before, after: $dpanel_gold_after"
[ "$dpanel_gold_after" -eq $((dpanel_gold_before - 1)) ] || fail "applying the camo to the double panel's first half did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / none" "the double panel's first half did not store the applied camo"
ctl command "teleport @s 100 200 98" >/dev/null
ctl wait 20 >/dev/null
NORTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  north viewpoint player: $NORTH_POS"
[ "$NORTH_POS" = "[100,200,98]" ] || fail "the north viewpoint teleport never verified (pos $NORTH_POS)"
aim
dpanel_gold_before2=$(count_item "$CAMO")
select_item "$CAMO"
ctl wait 5 >/dev/null
dpanel_reply2=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  second-half interact: $dpanel_reply2"
ctl wait 10 >/dev/null
dpanel_gold_after2=$(count_item "$CAMO")
echo "  $CAMO before the second-half click: $dpanel_gold_before2, after: $dpanel_gold_after2"
[ "$dpanel_gold_after2" -eq $((dpanel_gold_before2 - 1)) ] || fail "applying the camo to the double panel's second half did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / $CAMO (item $CAMO)" "the double panel's second half did not store the applied camo"
# The both-halves profile is read from the east (phases 25-28's
# viewpoint, verified by block_pos): facing west, the south half is the
# image's left. Both halves gold fill the upper pair (south top face and
# north top face), against the single framed panel control from the
# same viewpoint whose north regions are empty (phase 28 measured
# 1157/0/0). Same region boxes as phases 26-28; the lower-north box sits
# on the dim front face (the cube control read 0 there in phase 28), so
# the differential is the upper pair and low-lower is printed.
doublepanel_east_shot() { # label -- sets DPANEL_HI DPANEL_LO DPANEL_LOLOW DPANEL_WIDE
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/doublepanel-$label.png
    shot "$p"
    DPANEL_HI=$(count_in_box "$p" "$PRESENT" 0.39 0.31 0.46 0.40)
    DPANEL_LO=$(count_in_box "$p" "$PRESENT" 0.52 0.31 0.58 0.39)
    DPANEL_LOLOW=$(count_in_box "$p" "$PRESENT" 0.52 0.47 0.58 0.56)
    DPANEL_WIDE=$(count_colour "$p" "${PRESENT}wide")
    echo "  $label east profile: high-upper=$DPANEL_HI low-upper=$DPANEL_LO low-lower=$DPANEL_LOLOW wide=$DPANEL_WIDE in $(basename "$p")"
}
doublepanel_east_shot double
DPANEL_HI_GOLD=$DPANEL_HI; DPANEL_LO_GOLD=$DPANEL_LO; DPANEL_LOLOW_GOLD=$DPANEL_LOLOW
[ "$DPANEL_HI_GOLD" -ge 300 ] || fail "the framed double panel's south side drew almost no $PRESENT from the east ($DPANEL_HI_GOLD)"
if [ "$SELFTEST_DOUBLEPANEL" = 1 ]; then
    echo "== SELFTEST_DOUBLEPANEL: the double panel's upper-north region must stay empty like a single panel's (it does not) =="
    [ $((DPANEL_LO_GOLD * 100)) -le $((DPANEL_HI_GOLD * 35)) ] \
        || fail "selftest: the framed double panel's north half was asserted empty like a single panel's"
fi
[ $((DPANEL_LO_GOLD * 100)) -ge $((DPANEL_HI_GOLD * 50)) ] \
    || fail "the framed double panel's north half drew no $PRESENT from the east, so its second camo is not cut to the north half (high=$DPANEL_HI_GOLD low=$DPANEL_LO_GOLD)"
# Single-panel control from the same viewpoint: its north half is empty,
# so the double-panel differential proves the second half, not the view.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $FPANEL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the single-panel control did not store the camo"
doublepanel_east_shot panelctrl
[ "$DPANEL_HI" -ge 300 ] || fail "the single-panel control's south side drew almost no $PRESENT from the east ($DPANEL_HI)"
[ $((DPANEL_LO * 100)) -le $((DPANEL_HI * 35)) ] \
    || fail "the single-panel control filled its north half too, so the double-panel differential proves nothing (control high=$DPANEL_HI low=$DPANEL_LO)"
# Break the double panel with both camos set (the command writes the
# first half; the north-face click sets the second): upstream's drops are
# two framed panels, one per half, plus each half's camo item.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $DPANEL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / none" "the break-leg double panel's first half did not store the camo"
ctl command "teleport @s 100 200 98" >/dev/null
ctl wait 20 >/dev/null
NORTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  north viewpoint player: $NORTH_POS"
[ "$NORTH_POS" = "[100,200,98]" ] || fail "the break-leg north viewpoint teleport never verified (pos $NORTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
dpanel_reply3=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  break-leg second-half interact: $dpanel_reply3"
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / $CAMO (item $CAMO)" "the break-leg double panel's second half did not store the camo"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
dpanel_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $dpanel_break"
# The reply's drops map counts item entities as first seen, so two panel
# entities that merge into one ground stack double-count (measured: map
# framed_panel 3 against a ground stack of 2 and nothing picked up). The
# exact total is what landed on the ground plus what was picked up.
dpanel_frame_drop=$(echo "$dpanel_break" | jq -r '[.on_ground[] | select(.item == "framedblocks:framed_panel") | .count] | add // 0')
dpanel_frame_picked=$(echo "$dpanel_break" | jq -r '.picked_up["framedblocks:framed_panel"] // 0')
dpanel_camo_drop=$(echo "$dpanel_break" | jq -r --arg i "$CAMO" '[.on_ground[] | select(.item == $i) | .count] | add // 0')
dpanel_camo_picked=$(echo "$dpanel_break" | jq -r --arg i "$CAMO" '.picked_up[$i] // 0')
[ $((dpanel_frame_drop + dpanel_frame_picked)) -eq 2 ] || fail "breaking the camo'd framed double panel did not drop exactly 2 framed_panel (ground $dpanel_frame_drop, picked up $dpanel_frame_picked)"
[ $((dpanel_camo_drop + dpanel_camo_picked)) -eq 2 ] || fail "breaking the camo'd framed double panel did not drop exactly 2 $CAMO (ground $dpanel_camo_drop, picked up $dpanel_camo_picked)"
# Placement replacement: a panel facing south wearing gold, a panel item
# clicked on its inner (north) face from the north side, replaces it with
# the double panel keeping the first camo (one panel item consumed).
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $FPANEL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the replacement-leg panel did not store the camo"
# Kill the break leg's ground drops before counting: at the north viewpoint
# the player picks the two ground panels back up between the before/after
# counts (measured twice in the corner-pillar slice: interact -1, count 1->2).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_panel 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_panel 1 >/dev/null
replace_panels_before=$(count_item framedblocks:framed_panel)
ctl command "teleport @s 100 200 98" >/dev/null
ctl wait 20 >/dev/null
NORTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  north viewpoint player: $NORTH_POS"
[ "$NORTH_POS" = "[100,200,98]" ] || fail "the replacement north viewpoint teleport never verified (pos $NORTH_POS)"
aim
select_item framedblocks:framed_panel
ctl wait 5 >/dev/null
replace_reply=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  replacement interact: $replace_reply"
ctl wait 20 >/dev/null
REPLACED_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  replaced state: $REPLACED_STATE"
frame_is "$DPANEL_STATE_STR" \
    || fail "placing a panel into the panel's inner face did not replace it with the double panel (state: $REPLACED_STATE)"
replace_panels_after=$(count_item framedblocks:framed_panel)
echo "  framedblocks:framed_panel before the replacement click: $replace_panels_before, after: $replace_panels_after"
[ "$replace_panels_after" -eq $((replace_panels_before - 1)) ] || fail "the placement replacement did not consume exactly one framed panel"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / none" "the replaced double panel did not keep the panel's camo as its first camo"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 30. the framed corner pillar wears its gold camo cut to its quarter, crafted from two framed cubes =="
# Recipe first (the jar pattern F/F -> 4 corner pillars; F = framed cube,
# the vertical pair in column slots 100, 103), the crafting table still at
# (101,200,102).
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed corner pillar recipe"
cubes_before_cpillar=$(count_item framedblocks:framed_cube)
ctl give framedblocks:framed_cube 2 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_cube 100 103
return_cursor
echo "  framed corner pillar grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_corner_pillar 4" ] || fail "the framed corner pillar recipe (F/F) did not give 4 framed_corner_pillar"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_cube)" -eq "$cubes_before_cpillar" ] || fail "the framed corner pillar recipe did not consume its 2 framed cubes"
# Place a south-facing corner pillar by its exact state (the SE quarter:
# x east half, z south half), prove its block entity exists (`none`), then
# apply gold by a survival right click on its south face. The click stands
# east of centre (feet x=100.8 in the player's own cell — 101,200,102 is the
# crafting table's cell, which pushes the player out) so the aim ray crosses
# the south face inside the quarter (at the centre aim it would graze the
# quarter boundary).
CPILLAR_STATE_STR='framedblocks:framed_corner_pillar[facing=south]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $CPILLAR_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
CPILLAR_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed corner pillar state: $CPILLAR_STATE"
frame_is "$CPILLAR_STATE_STR" \
    || fail "the placed framed corner pillar is not the south-facing corner pillar (state: $CPILLAR_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed corner pillar has no block entity on its template"
ctl give "$CAMO" 3 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
cpillar_gold_before=$(count_item "$CAMO")
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
cpillar_reply=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  corner pillar interact: $cpillar_reply"
ctl wait 10 >/dev/null
cpillar_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the corner pillar click: $cpillar_gold_before, after: $cpillar_gold_after"
[ "$cpillar_gold_after" -eq $((cpillar_gold_before - 1)) ] || fail "applying the camo to the framed corner pillar did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the framed corner pillar did not store the applied camo"
# The quarter profile is read from the east (phases 25-29's viewpoint,
# verified by block_pos): facing west, the south side is the image's left.
# A south-facing corner pillar is the SE quarter only, so gold fills the
# upper-south region and neither north region — against the single framed
# panel control from the same viewpoint, whose south half (but only its
# south half) is gold with a full-width top: the corner pillar's wide
# total must read strictly below the panel's (its top face and south face
# are half the panel's), while both north regions stay empty in both. Same
# region boxes as phases 26-29; the differential against the panel is the
# wide total plus the top face the read-opened assertion compares by eye.
cornerpillar_east_shot() { # label -- sets CPILLAR_HI CPILLAR_LO CPILLAR_LOLOW CPILLAR_WIDE
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/cornerpillar-$label.png
    shot "$p"
    CPILLAR_HI=$(count_in_box "$p" "$PRESENT" 0.39 0.31 0.46 0.40)
    CPILLAR_LO=$(count_in_box "$p" "$PRESENT" 0.52 0.31 0.58 0.39)
    CPILLAR_LOLOW=$(count_in_box "$p" "$PRESENT" 0.52 0.47 0.58 0.56)
    CPILLAR_WIDE=$(count_colour "$p" "${PRESENT}wide")
    CPILLAR_TOP=$(count_in_box "$p" "$PRESENT" 0.36 0.19 0.41 0.27)
    echo "  $label east profile: high-upper=$CPILLAR_HI low-upper=$CPILLAR_LO low-lower=$CPILLAR_LOLOW wide=$CPILLAR_WIDE top-west=$CPILLAR_TOP in $(basename "$p")"
}
cornerpillar_east_shot corner
CPILLAR_HI_GOLD=$CPILLAR_HI; CPILLAR_LO_GOLD=$CPILLAR_LO; CPILLAR_LOLOW_GOLD=$CPILLAR_LOLOW
CPILLAR_WIDE_GOLD=$CPILLAR_WIDE; CPILLAR_TOP_GOLD=$CPILLAR_TOP
[ "$CPILLAR_HI_GOLD" -ge 300 ] || fail "the framed corner pillar's south side drew almost no $PRESENT from the east ($CPILLAR_HI_GOLD)"
if [ "$SELFTEST_CORNERPILLAR" = 1 ]; then
    echo "== SELFTEST_CORNERPILLAR: the corner pillar's upper-north region must reach half its upper-south region's (it does not) =="
    [ $((CPILLAR_LO_GOLD * 100)) -ge $((CPILLAR_HI_GOLD * 50)) ] \
        || fail "selftest: the framed corner pillar's north half was asserted to read like a full cube's"
fi
[ $((CPILLAR_LO_GOLD * 100)) -le $((CPILLAR_HI_GOLD * 35)) ] \
    || fail "the framed corner pillar drew its camo up the north (low) side too, not as the SE quarter (high=$CPILLAR_HI_GOLD low=$CPILLAR_LO_GOLD)"
[ $((CPILLAR_LOLOW_GOLD * 100)) -le $((CPILLAR_HI_GOLD * 35)) ] \
    || fail "the framed corner pillar filled its north half at the bottom too, not as the SE quarter (high=$CPILLAR_HI_GOLD low-lower=$CPILLAR_LOLOW_GOLD)"
# Single-panel control from the same viewpoint: its south half is gold too
# (so the north-empty assertions prove the quarter, not the view), and its
# top face spans the full width, so its wide total and its top-west region
# read above the corner pillar's half-width top.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $FPANEL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the single-panel control did not store the camo"
cornerpillar_east_shot panelctrl
[ "$CPILLAR_HI" -ge 300 ] || fail "the single-panel control's south side drew almost no $PRESENT from the east ($CPILLAR_HI)"
[ $((CPILLAR_LO * 100)) -le $((CPILLAR_HI * 35)) ] \
    || fail "the single-panel control filled its north half too, so the corner-pillar differential proves nothing (control high=$CPILLAR_HI low=$CPILLAR_LO)"
[ "$CPILLAR_WIDE_GOLD" -lt "$CPILLAR_WIDE" ] \
    || fail "the framed corner pillar drew at least the single panel's wide gold total, so its top and south faces are not the panel's halves (corner wide=$CPILLAR_WIDE_GOLD, panel wide=$CPILLAR_WIDE)"
# Break the corner pillar: corner pillar + camo item come back, exactly as
# the other frames'.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $CPILLAR_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg framed corner pillar did not store the camo"
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the break-leg south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
cpillar_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $cpillar_break"
cpillar_frame_drop=$(echo "$cpillar_break" | jq -r '.drops["framedblocks:framed_corner_pillar"] // 0')
cpillar_camo_drop=$(echo "$cpillar_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$cpillar_frame_drop" -ge 1 ] || fail "breaking the camo'd framed corner pillar dropped no framed_corner_pillar"
[ "$cpillar_camo_drop" -ge 1 ] || fail "breaking the camo'd framed corner pillar dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 31. the framed pillar wears its gold camo cut to its central column, crafted shapelessly from a framed corner pillar =="
# Start from a known-empty inventory and ground (phase 30's break drops
# are still on the floor): kill the ground items and clear, the phase-29
# ground-clear pattern, so the craft counts below are exact.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
# Recipes first (the jar shapeless pair): 1 framed corner pillar -> 1
# framed pillar, and back. The crafting table still at (101,200,102),
# the single shapeless ingredient in slot 100.
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed pillar recipe"
corners_before_pillar=$(count_item framedblocks:framed_corner_pillar)
pillars_before_pillar=$(count_item framedblocks:framed_pillar)
ctl give framedblocks:framed_corner_pillar 1 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_corner_pillar 100
return_cursor
echo "  framed pillar grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_pillar 1" ] || fail "the framed pillar shapeless recipe did not give 1 framed_pillar"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_corner_pillar)" -eq "$corners_before_pillar" ] || fail "the framed pillar shapeless recipe did not consume its framed corner pillar"
[ "$(count_item framedblocks:framed_pillar)" -eq $((pillars_before_pillar + 1)) ] || fail "the framed pillar shapeless recipe did not give exactly 1 framed pillar"
# The reverse shapeless (jar framed_corner_pillar_from_pillar): the
# just-crafted pillar goes back to a corner pillar.
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the reverse framed pillar recipe"
pillars_before_rev=$(count_item framedblocks:framed_pillar)
corners_before_rev=$(count_item framedblocks:framed_corner_pillar)
fill_grid framedblocks:framed_pillar 100
return_cursor
echo "  framed corner pillar (reverse) grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_corner_pillar 1" ] || fail "the reverse shapeless recipe did not give 1 framed_corner_pillar"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_pillar)" -eq $((pillars_before_rev - 1)) ] || fail "the reverse shapeless recipe did not consume its framed pillar (before $pillars_before_rev, now $(count_item framedblocks:framed_pillar))"
[ "$(count_item framedblocks:framed_corner_pillar)" -eq $((corners_before_rev + 1)) ] || fail "the reverse shapeless recipe did not give exactly 1 framed corner pillar"
# Place an axis=y pillar by its exact state (the central column), prove
# its block entity exists (`none`), then apply gold by a survival right
# click from phase 30's verified south viewpoint (feet x=100.8 in the
# player's own cell): the centre aim crosses the pillar's south face
# (the column spans x 4..12, so the centre is inside it).
PILLAR_STATE_STR='framedblocks:framed_pillar[axis=y]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $PILLAR_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
PILLAR_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed pillar state: $PILLAR_STATE"
frame_is "$PILLAR_STATE_STR" \
    || fail "the placed framed pillar is not the axis=y framed pillar (state: $PILLAR_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed pillar has no block entity on its template"
ctl give "$CAMO" 3 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
pillar_gold_before=$(count_item "$CAMO")
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
pillar_reply=$(ctl interact "$FX" "$FY" "$FZ")
echo "  pillar interact: $pillar_reply"
ctl wait 10 >/dev/null
pillar_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the pillar click: $pillar_gold_before, after: $pillar_gold_after"
[ "$pillar_gold_after" -eq $((pillar_gold_before - 1)) ] || fail "applying the camo to the framed pillar did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the framed pillar did not store the applied camo"
# The wrench cycles the pillar's axis (y -> z -> x -> y, both spins the
# same way) and never notifies the block entity, so the camo readout
# stays the gold camo throughout (no carrier rotation).
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
PILLAR_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed pillar after the wrench click: $PILLAR_WRENCH1"
frame_is 'framedblocks:framed_pillar[axis=z]' \
    || fail "the wrench did not cycle the framed pillar axis y -> z (state: $PILLAR_WRENCH1)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the wrench click changed the framed pillar's camo (it must not carrier-rotate)"
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
PILLAR_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed pillar after the sneaking wrench click: $PILLAR_WRENCH2"
frame_is 'framedblocks:framed_pillar[axis=x]' \
    || fail "the sneaking wrench did not cycle the framed pillar axis z -> x the same way (state: $PILLAR_WRENCH2)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the sneaking wrench click changed the framed pillar's camo (it must not carrier-rotate)"
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
PILLAR_WRENCH3=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed pillar after the second wrench click: $PILLAR_WRENCH3"
frame_is "$PILLAR_STATE_STR" \
    || fail "the second wrench click did not cycle the framed pillar axis x -> y (state: $PILLAR_WRENCH3)"
# Placement axis-from-face: a pillar placed by clicking a stone block's
# east face (the support at (99,200,100), the pillar landing at FX)
# takes axis=x, off the y default; its block entity reads `none`.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock 99 200 100 minecraft:stone" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_pillar 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_pillar 1 >/dev/null
ctl command "teleport @s 101.5 200 100" >/dev/null
ctl wait 20 >/dev/null
EAST_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  placement east viewpoint player: $EAST_POS"
[ "$EAST_POS" = "[101,200,100]" ] || fail "the placement east viewpoint teleport never verified (pos $EAST_POS)"
ctl look-at block 99 200 100 >/dev/null
ctl wait 5 >/dev/null
select_item framedblocks:framed_pillar
ctl wait 5 >/dev/null
pillar_place_reply=$(ctl interact 99 200 100 east)
echo "  pillar placement interact: $pillar_place_reply"
ctl wait 20 >/dev/null
PILLAR_PLACED_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed pillar state: $PILLAR_PLACED_STATE"
frame_is 'framedblocks:framed_pillar[axis=x]' \
    || fail "placing the framed pillar against an east face did not take axis=x from the clicked face (state: $PILLAR_PLACED_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the player-placed framed pillar has no block entity on its template"
ctl command "setblock 99 200 100 air" >/dev/null
ctl wait 10 >/dev/null
# The column profile is read from the east (phases 25-30's viewpoint,
# verified by block_pos): facing west, the south side is the image's
# left. An axis=y pillar's east face is its central column's front
# rectangle, spanning the middle depth, so gold fills BOTH its south
# half and its north half, against the south-facing corner-pillar
# control from the same viewpoint whose east face fills only the south
# half (its north half is empty): the north differential proves the
# column, not the view. The boxes sit on that east face (see
# pillar_east_shot); phases 25-30's top-face strips read 0/0 here.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $PILLAR_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the screenshot-leg framed pillar did not store the camo"
pillar_east_shot() { # label -- sets PILLAR_HI PILLAR_LO PILLAR_LOLOW PILLAR_WIDE PILLAR_MID
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/pillar-$label.png
    shot "$p"
    # The pillar boxes sit on its EAST FACE (the column's front face from
    # this viewpoint), not on the top-face strips phases 25-30 used: an
    # axis=y pillar's east face is the central vertical rectangle, south
    # half image-left (0.46-0.50) and north half image-right (0.50-0.54),
    # both gold; the south corner-pillar control's east face fills only
    # the south half. (Measured on the kept pillar-pillar.png: pillar
    # 1126/1104, corner control 2518/0 in these boxes; the inherited
    # top-face boxes read 0/0 on the pillar.)
    PILLAR_HI=$(count_in_box "$p" "$PRESENT" 0.46 0.26 0.50 0.45)
    PILLAR_LO=$(count_in_box "$p" "$PRESENT" 0.50 0.26 0.54 0.45)
    PILLAR_LOLOW=$(count_in_box "$p" "$PRESENT" 0.52 0.47 0.58 0.56)
    PILLAR_MID=$(count_in_box "$p" "$PRESENT" 0.46 0.31 0.52 0.40)
    PILLAR_WIDE=$(count_colour "$p" "${PRESENT}wide")
    PILLAR_TOP=$(count_in_box "$p" "$PRESENT" 0.36 0.19 0.41 0.27)
    echo "  $label east profile: high-upper=$PILLAR_HI low-upper=$PILLAR_LO low-lower=$PILLAR_LOLOW mid-upper=$PILLAR_MID wide=$PILLAR_WIDE top-west=$PILLAR_TOP in $(basename "$p")"
}
pillar_east_shot pillar
PILLAR_HI_GOLD=$PILLAR_HI; PILLAR_LO_GOLD=$PILLAR_LO; PILLAR_LOLOW_GOLD=$PILLAR_LOLOW
PILLAR_MID_GOLD=$PILLAR_MID; PILLAR_WIDE_GOLD=$PILLAR_WIDE
[ "$PILLAR_HI_GOLD" -ge 300 ] || fail "the framed pillar's south side drew almost no $PRESENT from the east ($PILLAR_HI_GOLD)"
if [ "$SELFTEST_PILLAR" = 1 ]; then
    echo "== SELFTEST_PILLAR: the pillar's upper-north region must stay empty like a corner pillar's (it does not) =="
    [ $((PILLAR_LO_GOLD * 100)) -le $((PILLAR_HI_GOLD * 35)) ] \
        || fail "selftest: the framed pillar's north top was asserted empty like a corner pillar's"
fi
[ $((PILLAR_LO_GOLD * 100)) -ge $((PILLAR_HI_GOLD * 35)) ] \
    || fail "the framed pillar's north top drew almost no $PRESENT from the east, so its camo is not cut to the central column (high=$PILLAR_HI_GOLD low=$PILLAR_LO_GOLD)"
# Corner-pillar control from the same viewpoint: its north regions are
# empty (phase 30 measured 1157/0/0), so the pillar differential proves
# the column's north span, not the view.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $CPILLAR_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the corner-pillar control did not store the camo"
pillar_east_shot cornerctrl
[ "$PILLAR_HI" -ge 300 ] || fail "the corner-pillar control's south side drew almost no $PRESENT from the east ($PILLAR_HI)"
[ $((PILLAR_LO * 100)) -le $((PILLAR_HI * 35)) ] \
    || fail "the corner-pillar control filled its north top too, so the pillar differential proves nothing (control high=$PILLAR_HI low=$PILLAR_LO)"
# Break the pillar: pillar + camo item come back, exactly as the other
# frames'.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $PILLAR_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg framed pillar did not store the camo"
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the break-leg south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
pillar_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $pillar_break"
pillar_frame_drop=$(echo "$pillar_break" | jq -r '.drops["framedblocks:framed_pillar"] // 0')
pillar_camo_drop=$(echo "$pillar_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$pillar_frame_drop" -ge 1 ] || fail "breaking the camo'd framed pillar dropped no framed_pillar"
[ "$pillar_camo_drop" -ge 1 ] || fail "breaking the camo'd framed pillar dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 32. the blueprint stamp consumes exactly one matching camo item in survival, refuses without one, and is free in creative =="
# PR #1946 item 5: upstream `FramedBlueprintItem` refuses a survival apply
# whose camo material is missing (`checkMissingMaterials`) and consumes
# exactly one camo item from the inventory after a successful apply
# (`consumeItems`, creative exempt). Phase 21 stamps with the material
# held; this phase proves the count, the refusal, and the creative exempt.
ctl command "gamemode survival @s" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_blueprint 1 >/dev/null
ctl wait 10 >/dev/null
ctl give "$CAMO" 3 >/dev/null
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq 3 ] || fail "the blueprint-consume setup did not hold 3 $CAMO (parsed $(count_item "$CAMO"))"
echo "  $CAMO held for the stamp: $(count_item "$CAMO")"
# Source: a gold-camo'd stairs, copied by a sneak click (phase 21 pattern).
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_stairs[facing=south,half=bottom,shape=straight,waterlogged=false]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the blueprint-consume source stairs did not store the camo"
select_item framedblocks:framed_blueprint
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
# Survival stamp on an empty cube: succeeds, consumes exactly one.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= none" "the blueprint-consume target cube was not empty"
bp32_gold_before=$(count_item "$CAMO")
echo "  $CAMO before the survival stamp: $bp32_gold_before"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the survival blueprint stamp did not land its camo"
bp32_gold_after=$(count_item "$CAMO")
echo "  $CAMO after the survival stamp: $bp32_gold_after"
[ "$bp32_gold_after" -eq $((bp32_gold_before - 1)) ] \
    || fail "the survival blueprint stamp did not consume exactly one $CAMO ($bp32_gold_before -> $bp32_gold_after)"
if [ "$SELFTEST_BLUEPRINT_CONSUME" = 1 ]; then
    echo "== SELFTEST_BLUEPRINT_CONSUME: the camo count must be unchanged by the stamp (it is not) =="
    [ "$bp32_gold_after" -eq "$bp32_gold_before" ] \
        || fail "selftest: the survival blueprint stamp was asserted to consume no $CAMO"
fi
aim
BP32_SHOT=$SCRATCH/blueprintconsume-stamped.png
shot "$BP32_SHOT"
expect_colour "$BP32_SHOT" "$PRESENT" 3000 "the survival-stamped camo was not drawn on the cube"
frame_is 'framedblocks:framed_cube' || fail "the survival blueprint stamp changed the target frame itself"
# Refusal: an emerald copy with no emerald held stamps nothing in survival.
[ "$(count_item minecraft:emerald_block)" -eq 0 ] \
    || fail "the refusal leg needs 0 emerald_block held (parsed $(count_item minecraft:emerald_block))"
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_stairs[facing=south,half=bottom,shape=straight,waterlogged=false]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ minecraft:emerald_block" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:emerald_block (item minecraft:emerald_block)" "the refusal-leg source stairs did not store the emerald camo"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= none" "the refusal-leg target cube was not empty"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= none" "the survival blueprint stamp with no matching camo item held was not refused"
frame_is 'framedblocks:framed_cube' || fail "the refused blueprint stamp changed the target frame"
[ "$(count_item minecraft:emerald_block)" -eq 0 ] \
    || fail "the refused blueprint stamp changed the emerald count (parsed $(count_item minecraft:emerald_block))"
echo "  refusal parsed: readout = none, emerald_block held = $(count_item minecraft:emerald_block), frame unchanged"
# Creative: the same emerald stamp lands and consumes nothing.
ctl command "gamemode creative @s" >/dev/null
ctl wait 10 >/dev/null
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:emerald_block (item minecraft:emerald_block)" "the creative blueprint stamp did not land its camo"
[ "$(count_item minecraft:emerald_block)" -eq 0 ] \
    || fail "the creative blueprint stamp consumed an emerald_block (parsed $(count_item minecraft:emerald_block))"
echo "  creative stamp parsed: readout = minecraft:emerald_block, emerald_block held = $(count_item minecraft:emerald_block)"
ctl command "gamemode survival @s" >/dev/null
ctl wait 10 >/dev/null
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 33. the framed post wears its gold camo cut to its narrow column, crafted shapelessly from a framed fence =="
# Start from a known-empty inventory and ground (phase 32's drops may
# still be about): kill the ground items and clear, the phase-31 pattern,
# so the craft counts below are exact.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
# Recipes first (the jar shapeless pair): 1 framed fence -> 1 framed
# post, and back. The crafting table still at (101,200,102), the single
# shapeless ingredient in slot 100.
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed post recipe"
fences_before_post=$(count_item framedblocks:framed_fence)
posts_before_post=$(count_item framedblocks:framed_post)
ctl give framedblocks:framed_fence 1 >/dev/null
ctl wait 10 >/dev/null
fill_grid framedblocks:framed_fence 100
return_cursor
echo "  framed post grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_post 1" ] || fail "the framed post shapeless recipe did not give 1 framed_post"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_fence)" -eq "$fences_before_post" ] || fail "the framed post shapeless recipe did not consume its framed fence"
[ "$(count_item framedblocks:framed_post)" -eq $((posts_before_post + 1)) ] || fail "the framed post shapeless recipe did not give exactly 1 framed post"
# The reverse shapeless (jar framed_fence_from_post): the just-crafted
# post goes back to a fence.
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the reverse framed post recipe"
posts_before_revpost=$(count_item framedblocks:framed_post)
fences_before_revpost=$(count_item framedblocks:framed_fence)
fill_grid framedblocks:framed_post 100
return_cursor
echo "  framed fence (reverse) grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_fence 1" ] || fail "the reverse shapeless recipe did not give 1 framed_fence"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_post)" -eq $((posts_before_revpost - 1)) ] || fail "the reverse shapeless recipe did not consume its framed post (before $posts_before_revpost, now $(count_item framedblocks:framed_post))"
[ "$(count_item framedblocks:framed_fence)" -eq $((fences_before_revpost + 1)) ] || fail "the reverse shapeless recipe did not give exactly 1 framed fence"
# Place an axis=y post by its exact state (the narrow column), prove
# its block entity exists (`none`), then apply gold by a survival right
# click from phase 31's verified south viewpoint (feet x=100.8 in the
# player's own cell): the centre aim crosses the post's south face
# (the column spans x 6..10, so the centre is inside it).
POST_STATE_STR='framedblocks:framed_post[axis=y]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $POST_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
POST_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed post state: $POST_STATE"
frame_is "$POST_STATE_STR" \
    || fail "the placed framed post is not the axis=y framed post (state: $POST_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed post has no block entity on its template"
ctl give "$CAMO" 3 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
post_gold_before=$(count_item "$CAMO")
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
post_reply=$(ctl interact "$FX" "$FY" "$FZ")
echo "  post interact: $post_reply"
ctl wait 10 >/dev/null
post_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the post click: $post_gold_before, after: $post_gold_after"
[ "$post_gold_after" -eq $((post_gold_before - 1)) ] || fail "applying the camo to the framed post did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the framed post did not store the applied camo"
# The wrench cycles the post's axis (y -> z -> x -> y, both spins the
# same way) and never notifies the block entity, so the camo readout
# stays the gold camo throughout (no carrier rotation).
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
POST_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed post after the wrench click: $POST_WRENCH1"
frame_is 'framedblocks:framed_post[axis=z]' \
    || fail "the wrench did not cycle the framed post axis y -> z (state: $POST_WRENCH1)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the wrench click changed the framed post's camo (it must not carrier-rotate)"
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
POST_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed post after the sneaking wrench click: $POST_WRENCH2"
frame_is 'framedblocks:framed_post[axis=x]' \
    || fail "the sneaking wrench did not cycle the framed post axis z -> x the same way (state: $POST_WRENCH2)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the sneaking wrench click changed the framed post's camo (it must not carrier-rotate)"
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
POST_WRENCH3=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed post after the second wrench click: $POST_WRENCH3"
frame_is "$POST_STATE_STR" \
    || fail "the second wrench click did not cycle the framed post axis x -> y (state: $POST_WRENCH3)"
# Placement axis-from-face: a post placed by clicking a stone block's
# east face (the support at (99,200,100), the post landing at FX)
# takes axis=x, off the y default; its block entity reads `none`.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock 99 200 100 minecraft:stone" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_post 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_post 1 >/dev/null
ctl command "teleport @s 101.5 200 100" >/dev/null
ctl wait 20 >/dev/null
EAST_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  placement east viewpoint player: $EAST_POS"
[ "$EAST_POS" = "[101,200,100]" ] || fail "the placement east viewpoint teleport never verified (pos $EAST_POS)"
ctl look-at block 99 200 100 >/dev/null
ctl wait 5 >/dev/null
select_item framedblocks:framed_post
ctl wait 5 >/dev/null
post_place_reply=$(ctl interact 99 200 100 east)
echo "  post placement interact: $post_place_reply"
ctl wait 20 >/dev/null
POST_PLACED_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed post state: $POST_PLACED_STATE"
frame_is 'framedblocks:framed_post[axis=x]' \
    || fail "placing the framed post against an east face did not take axis=x from the clicked face (state: $POST_PLACED_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the player-placed framed post has no block entity on its template"
ctl command "setblock 99 200 100 air" >/dev/null
ctl wait 10 >/dev/null
# The column profile is read from the east (phase 31's viewpoint,
# verified by block_pos): facing west, the south side is the image's
# left. An axis=y post's east face is its narrow column's front
# rectangle, centred in the depth, so gold fills the middle of BOTH
# its south half and its north half in phase 31's pillar boxes, but
# the total is narrower than the framed pillar control from the same
# viewpoint (4 texels of depth against the pillar's 8): the wide
# differential proves the narrow column, not the view.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $POST_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the screenshot-leg framed post did not store the camo"
post_east_shot() { # label -- sets POST_HI POST_LO POST_LOLOW POST_WIDE POST_MID POST_TOP
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/post-$label.png
    shot "$p"
    # Phase 31's pillar boxes on the EAST FACE: south half image-left
    # (0.46-0.50), north half image-right (0.50-0.54), both partly gold
    # for the post (its column is the centred half of the pillar's
    # span), and the wide total narrower than the pillar control's.
    POST_HI=$(count_in_box "$p" "$PRESENT" 0.46 0.26 0.50 0.45)
    POST_LO=$(count_in_box "$p" "$PRESENT" 0.50 0.26 0.54 0.45)
    POST_LOLOW=$(count_in_box "$p" "$PRESENT" 0.52 0.47 0.58 0.56)
    POST_MID=$(count_in_box "$p" "$PRESENT" 0.46 0.31 0.52 0.40)
    POST_WIDE=$(count_colour "$p" "${PRESENT}wide")
    POST_TOP=$(count_in_box "$p" "$PRESENT" 0.36 0.19 0.41 0.27)
    echo "  $label east profile: high-upper=$POST_HI low-upper=$POST_LO low-lower=$POST_LOLOW mid-upper=$POST_MID wide=$POST_WIDE top-west=$POST_TOP in $(basename "$p")"
}
post_east_shot post
POST_HI_GOLD=$POST_HI; POST_LO_GOLD=$POST_LO; POST_LOLOW_GOLD=$POST_LOLOW
POST_MID_GOLD=$POST_MID; POST_WIDE_GOLD=$POST_WIDE
[ "$POST_HI_GOLD" -ge 150 ] || fail "the framed post's south side drew almost no $PRESENT from the east ($POST_HI_GOLD)"
[ "$POST_LO_GOLD" -ge 150 ] || fail "the framed post's north side drew almost no $PRESENT from the east, so its camo is not cut to the centred narrow column (high=$POST_HI_GOLD low=$POST_LO_GOLD)"
# Pillar control from the same viewpoint: its column is twice the
# post's thickness in depth, so its wide gold total must exceed the
# post's — the differential proves the post's narrow column, not the
# view.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $PILLAR_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the pillar control did not store the camo"
post_east_shot pillarctrl
[ "$POST_HI" -ge 300 ] || fail "the pillar control's south side drew almost no $PRESENT from the east ($POST_HI)"
[ "$POST_LO" -ge 300 ] || fail "the pillar control's north side drew almost no $PRESENT from the east ($POST_LO)"
[ "$POST_WIDE_GOLD" -lt "$POST_WIDE" ] \
    || fail "the framed post drew at least the pillar control's wide gold total, so its column is not the narrow one (post wide=$POST_WIDE_GOLD, pillar wide=$POST_WIDE)"
if [ "$SELFTEST_POST" = 1 ]; then
    echo "== SELFTEST_POST: the post's wide gold total must reach the pillar control's (it does not) =="
    [ "$POST_WIDE_GOLD" -ge "$POST_WIDE" ] \
        || fail "selftest: the framed post was asserted to draw as wide as the framed pillar"
fi
# Break the post: post + camo item come back, exactly as the other
# frames'.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $POST_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg framed post did not store the camo"
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the break-leg south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
post_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $post_break"
post_frame_drop=$(echo "$post_break" | jq -r '.drops["framedblocks:framed_post"] // 0')
post_camo_drop=$(echo "$post_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$post_frame_drop" -ge 1 ] || fail "breaking the camo'd framed post dropped no framed_post"
[ "$post_camo_drop" -ge 1 ] || fail "breaking the camo'd framed post dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 34. the framed slab corner wears its gold camo cut to its quarter slab, crafted four slabs into eight corners =="
# Start from a known-empty inventory and ground (phase 33's drops may
# still be about): kill the ground items and clear, the phase-31 pattern,
# so the craft counts below are exact.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
# Recipe first (the jar shaped pattern FF/FF -> 8 slab corners; F =
# framed slab, the 2x2 slots 100, 101, 103, 104), the crafting table
# still at (101,200,102).
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed slab corner recipe"
slabs_before_scorner=$(count_item framedblocks:framed_slab)
corners_before_scorner=$(count_item framedblocks:framed_slab_corner)
ctl give framedblocks:framed_slab 4 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_slab 4 >/dev/null
fill_grid framedblocks:framed_slab 100 101 103 104
return_cursor
echo "  framed slab corner grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_slab_corner 8" ] || fail "the framed slab corner recipe (FF/FF) did not give 8 framed_slab_corner"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_slab)" -eq "$slabs_before_scorner" ] || fail "the framed slab corner recipe did not consume its 4 framed slabs"
[ "$(count_item framedblocks:framed_slab_corner)" -eq $((corners_before_scorner + 8)) ] || fail "the framed slab corner recipe did not give exactly 8 slab corners"
# Place a south-facing top slab corner by its exact state (the SE
# upper quarter: x east half, z south half, y upper half), prove its
# block entity exists (`none`), then apply gold by a survival right
# click from phase 30's verified south viewpoint. The upper half is
# the leg state because `ctl interact` re-aims itself at the block's
# centre-inset points (`aim_block` in the pin's agent runtime): from
# eye height the ray crosses the south face above the lower half's
# top, so a bottom corner has no visible face to click there, while
# the upper quarter's south face takes the centre aim.
SCORNER_STATE_STR='framedblocks:framed_slab_corner[facing=south,top=true]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $SCORNER_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
SCORNER_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed slab corner state: $SCORNER_STATE"
frame_is "$SCORNER_STATE_STR" \
    || fail "the placed framed slab corner is not the south-facing top slab corner (state: $SCORNER_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed slab corner has no block entity on its template"
ctl give "$CAMO" 3 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
scorner_gold_before=$(count_item "$CAMO")
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
scorner_reply=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  slab corner interact: $scorner_reply"
ctl wait 10 >/dev/null
scorner_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the slab corner click: $scorner_gold_before, after: $scorner_gold_after"
[ "$scorner_gold_after" -eq $((scorner_gold_before - 1)) ] || fail "applying the camo to the framed slab corner did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the framed slab corner did not store the applied camo"
# The wrench PRIMARY turns the facing (south -> west plain, west ->
# south sneaking, south -> west plain) and notifies the block entity,
# so the camo carrier-rotates with it; a gold camo carries no facing
# or top, so the readout stays the gold camo throughout. After the
# first turn the box is the SW upper quarter, whose south face the
# centre aim from the x=100.8 viewpoint crosses east of the box, so
# the later clicks stand at the standard viewpoint (x=100: the aim
# crosses the south face inside the west half), with shift held
# across the sneaking click as in the stairs wrench leg.
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
aim
ctl interact "$FX" "$FY" "$FZ" south >/dev/null
ctl wait 20 >/dev/null
SCORNER_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed slab corner after the wrench click: $SCORNER_WRENCH1"
frame_is 'framedblocks:framed_slab_corner[facing=west,top=true]' \
    || fail "the wrench did not turn the framed slab corner facing south -> west (state: $SCORNER_WRENCH1)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the wrench click changed the framed slab corner's camo"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
echo "  keys while shift is held: $(ctl state | jq -c .keys)"
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
SCORNER_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed slab corner after the sneaking wrench click: $SCORNER_WRENCH2"
frame_is 'framedblocks:framed_slab_corner[facing=south,top=true]' \
    || fail "the sneaking wrench did not turn the framed slab corner facing west -> south (state: $SCORNER_WRENCH2)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the sneaking wrench click changed the framed slab corner's camo"
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
SCORNER_WRENCH3=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed slab corner after the second wrench click: $SCORNER_WRENCH3"
frame_is 'framedblocks:framed_slab_corner[facing=west,top=true]' \
    || fail "the second wrench click did not turn the framed slab corner facing south -> west (state: $SCORNER_WRENCH3)"
# Placement quadrant, vertical face: from a south-east viewpoint
# the interact's own aim at the platform top face centre lands in
# the SE quarter of the cell (100,199,100), placing
# facing=south, top=false (UP face), off the north/false default.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_slab_corner 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_slab_corner 1 >/dev/null
ctl command "teleport @s 101.5 200 101.5" >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_slab_corner
ctl wait 5 >/dev/null
scorner_place1=$(ctl interact 100 199 100 up)
echo "  slab corner placement (up face) interact: $scorner_place1"
ctl wait 20 >/dev/null
SCORNER_PLACED1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed slab corner state: $SCORNER_PLACED1"
frame_is 'framedblocks:framed_slab_corner[facing=south,top=false]' \
    || fail "placing the framed slab corner on an up face in its SE quarter did not take facing=south,top=false from the click (state: $SCORNER_PLACED1)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the player-placed framed slab corner has no block entity on its template"
# Placement quadrant, horizontal face: from a close north-east
# viewpoint the interact's own aim at the support's east face
# centre lands in its north half, upper part, placing
# facing=north, top=true at FX.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock 99 200 100 minecraft:stone" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_slab_corner 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_slab_corner 1 >/dev/null
ctl command "teleport @s 100.8 200 99.8" >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_slab_corner
ctl wait 5 >/dev/null
scorner_place2=$(ctl interact 99 200 100 east)
echo "  slab corner placement (east face) interact: $scorner_place2"
ctl wait 20 >/dev/null
SCORNER_PLACED2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed slab corner state: $SCORNER_PLACED2"
frame_is 'framedblocks:framed_slab_corner[facing=north,top=true]' \
    || fail "placing the framed slab corner against an east face in its north-half upper click did not take facing=north,top=true from the click (state: $SCORNER_PLACED2)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the east-face-placed framed slab corner has no block entity on its template"
ctl command "setblock 99 200 100 air" >/dev/null
ctl wait 10 >/dev/null
# The quarter profile is read from the east (phase 31's viewpoint,
# verified by block_pos): facing west, the south side is the image's
# left. A south-facing top slab corner is the SE quarter of the
# UPPER half only, so gold fills the up-south region and neither
# north region nor the lower half — against the framed slab (top)
# control from the same viewpoint, whose up-north region is gold
# too (the full-depth upper half): the up-north differential proves
# the quarter, not the view.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $SCORNER_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the screenshot-leg framed slab corner did not store the camo"
scorner_east_shot() { # label -- sets SCORNER_UPSOUTH SCORNER_UPNORTH SCORNER_LOWSOUTH SCORNER_WIDE
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/slabcorner-$label.png
    shot "$p"
    SCORNER_UPSOUTH=$(count_in_box "$p" "$PRESENT" 0.42 0.26 0.50 0.41)
    SCORNER_UPNORTH=$(count_in_box "$p" "$PRESENT" 0.50 0.26 0.58 0.41)
    SCORNER_LOWSOUTH=$(count_in_box "$p" "$PRESENT" 0.42 0.41 0.50 0.56)
    SCORNER_WIDE=$(count_colour "$p" "${PRESENT}wide")
    echo "  $label east profile: up-south=$SCORNER_UPSOUTH up-north=$SCORNER_UPNORTH low-south=$SCORNER_LOWSOUTH wide=$SCORNER_WIDE in $(basename "$p")"
}
scorner_east_shot corner
SCORNER_UPSOUTH_GOLD=$SCORNER_UPSOUTH; SCORNER_UPNORTH_GOLD=$SCORNER_UPNORTH
SCORNER_WIDE_GOLD=$SCORNER_WIDE
[ "$SCORNER_UPSOUTH_GOLD" -ge 300 ] || fail "the framed slab corner's up-south quarter drew almost no $PRESENT from the east ($SCORNER_UPSOUTH_GOLD)"
if [ "$SELFTEST_SLABCORNER" = 1 ]; then
    echo "== SELFTEST_SLABCORNER: the slab corner's up-north region must reach half its up-south region's (it does not) =="
    [ $((SCORNER_UPNORTH_GOLD * 100)) -ge $((SCORNER_UPSOUTH_GOLD * 50)) ] \
        || fail "selftest: the framed slab corner's north half was asserted to read like a full slab's"
fi
[ $((SCORNER_UPNORTH_GOLD * 100)) -le $((SCORNER_UPSOUTH_GOLD * 35)) ] \
    || fail "the framed slab corner drew its camo up the north side too, not as the SE upper quarter (up-south=$SCORNER_UPSOUTH_GOLD up-north=$SCORNER_UPNORTH_GOLD)"
# Framed slab control from the same viewpoint: a top slab's gold
# fills the full depth of the upper half, so its up-north region is
# gold too, and its wide total exceeds the corner's quarter.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_slab[type=top]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the framed slab control did not store the camo"
scorner_east_shot slabctrl
[ "$SCORNER_UPSOUTH" -ge 300 ] || fail "the framed slab control's up-south drew almost no $PRESENT from the east ($SCORNER_UPSOUTH)"
[ "$SCORNER_UPNORTH" -ge 300 ] || fail "the framed slab control's up-north drew almost no $PRESENT from the east, so the slab-corner differential proves nothing (up-north=$SCORNER_UPNORTH)"
[ "$SCORNER_WIDE_GOLD" -lt "$SCORNER_WIDE" ] \
    || fail "the framed slab corner drew at least the framed slab's wide gold total, so its quarter is not the slab's half (corner wide=$SCORNER_WIDE_GOLD, slab wide=$SCORNER_WIDE)"
# Break the slab corner: slab corner + camo item come back, exactly as
# the other frames'.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $SCORNER_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg framed slab corner did not store the camo"
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the break-leg south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
scorner_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $scorner_break"
scorner_frame_drop=$(echo "$scorner_break" | jq -r '.drops["framedblocks:framed_slab_corner"] // 0')
scorner_camo_drop=$(echo "$scorner_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$scorner_frame_drop" -ge 1 ] || fail "breaking the camo'd framed slab corner dropped no framed_slab_corner"
[ "$scorner_camo_drop" -ge 1 ] || fail "breaking the camo'd framed slab corner dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 35. the framed half pillar wears its gold camo cut to its half toward facing, crafted shapelessly from a framed slab corner =="
# Start from a known-empty inventory and ground (phase 34's drops may
# still be about): kill the ground items and clear, the phase-31 pattern,
# so the craft counts below are exact.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
# Recipes first (the jar shapeless pair): 1 framed slab corner -> 1
# framed half pillar, and back. The crafting table still at
# (101,200,102), the single shapeless ingredient in slot 100.
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed half pillar recipe"
corners_before_half=$(count_item framedblocks:framed_slab_corner)
halfs_before_half=$(count_item framedblocks:framed_half_pillar)
ctl give framedblocks:framed_slab_corner 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_slab_corner 1 >/dev/null
fill_grid framedblocks:framed_slab_corner 100
return_cursor
echo "  framed half pillar grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_half_pillar 1" ] || fail "the framed half pillar shapeless recipe did not give 1 framed_half_pillar"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_slab_corner)" -eq "$corners_before_half" ] || fail "the framed half pillar shapeless recipe did not consume its framed slab corner"
[ "$(count_item framedblocks:framed_half_pillar)" -eq $((halfs_before_half + 1)) ] || fail "the framed half pillar shapeless recipe did not give exactly 1 framed half pillar"
# The reverse shapeless (jar framed_slab_corner_from_half_pillar): the
# just-crafted half pillar goes back to a slab corner.
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the reverse framed half pillar recipe"
halfs_before_revhalf=$(count_item framedblocks:framed_half_pillar)
corners_before_revhalf=$(count_item framedblocks:framed_slab_corner)
fill_grid framedblocks:framed_half_pillar 100
return_cursor
echo "  framed slab corner (reverse) grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_slab_corner 1" ] || fail "the reverse shapeless recipe did not give 1 framed_slab_corner"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_half_pillar)" -eq $((halfs_before_revhalf - 1)) ] || fail "the reverse shapeless recipe did not consume its framed half pillar (before $halfs_before_revhalf, now $(count_item framedblocks:framed_half_pillar))"
[ "$(count_item framedblocks:framed_slab_corner)" -eq $((corners_before_revhalf + 1)) ] || fail "the reverse shapeless recipe did not give exactly 1 framed slab corner"
# Place a south-facing half pillar by its exact state (the pillar
# cross-section over the south half: x centre, z south half, y centre
# band), prove its block entity exists (`none`), then apply gold by a
# survival right click from phase 30's verified south viewpoint: the
# centre aim crosses the south face inside the box (x 4..12 and the
# middle y band both contain the centre).
HALF_STATE_STR='framedblocks:framed_half_pillar[facing=south]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $HALF_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
HALF_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed half pillar state: $HALF_STATE"
frame_is "$HALF_STATE_STR" \
    || fail "the placed framed half pillar is not the south-facing framed half pillar (state: $HALF_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed half pillar has no block entity on its template"
ctl give "$CAMO" 3 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
half_gold_before=$(count_item "$CAMO")
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
half_reply=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  half pillar interact: $half_reply"
ctl wait 10 >/dev/null
half_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the half pillar click: $half_gold_before, after: $half_gold_after"
[ "$half_gold_after" -eq $((half_gold_before - 1)) ] || fail "applying the camo to the framed half pillar did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the framed half pillar did not store the applied camo"
# The wrench cycles the six-direction FACING in the DOWN, UP, NORTH,
# SOUTH, WEST, EAST order (south -> west plain, west -> south sneaking,
# south -> west plain) and never notifies the block entity, so the camo
# carrier never rotates and the gold readout stays exact throughout.
# After the first turn the box is the west half, whose south face the
# centre aim from the x=100.8 viewpoint crosses east of the box, so the
# later clicks stand at the standard viewpoint (x=100: the aim crosses
# the south face inside the west half), with shift held across the
# sneaking click as in the slab corner leg.
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
aim
ctl interact "$FX" "$FY" "$FZ" south >/dev/null
ctl wait 20 >/dev/null
HALF_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed half pillar after the wrench click: $HALF_WRENCH1"
frame_is 'framedblocks:framed_half_pillar[facing=west]' \
    || fail "the wrench did not cycle the framed half pillar facing south -> west (state: $HALF_WRENCH1)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the wrench click changed the framed half pillar's camo (its carrier must never rotate)"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
echo "  keys while shift is held: $(ctl state | jq -c .keys)"
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
HALF_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed half pillar after the sneaking wrench click: $HALF_WRENCH2"
frame_is 'framedblocks:framed_half_pillar[facing=south]' \
    || fail "the sneaking wrench did not cycle the framed half pillar facing west -> south (state: $HALF_WRENCH2)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the sneaking wrench click changed the framed half pillar's camo (its carrier must never rotate)"
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
HALF_WRENCH3=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed half pillar after the second wrench click: $HALF_WRENCH3"
frame_is 'framedblocks:framed_half_pillar[facing=west]' \
    || fail "the second wrench click did not cycle the framed half pillar facing south -> west (state: $HALF_WRENCH3)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the second wrench click changed the framed half pillar's camo (its carrier must never rotate)"
# Placement opposite-face, horizontal: a half pillar placed by
# clicking a stone block's east face (the support at (99,200,100), the
# half pillar landing at FX) takes facing=west, the opposite of the
# clicked face, off the north default; one item is consumed (parsed)
# and its block entity reads `none`.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock 99 200 100 minecraft:stone" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_half_pillar 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_half_pillar 1 >/dev/null
half_place_before=$(count_item framedblocks:framed_half_pillar)
ctl command "teleport @s 101.5 200 100" >/dev/null
ctl wait 20 >/dev/null
EAST_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  placement east viewpoint player: $EAST_POS"
[ "$EAST_POS" = "[101,200,100]" ] || fail "the placement east viewpoint teleport never verified (pos $EAST_POS)"
ctl look-at block 99 200 100 >/dev/null
ctl wait 5 >/dev/null
select_item framedblocks:framed_half_pillar
ctl wait 5 >/dev/null
half_place_reply=$(ctl interact 99 200 100 east)
echo "  half pillar placement (east face) interact: $half_place_reply"
ctl wait 20 >/dev/null
HALF_PLACED1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed half pillar state: $HALF_PLACED1"
frame_is 'framedblocks:framed_half_pillar[facing=west]' \
    || fail "placing the framed half pillar against an east face did not take facing=west, the opposite of the clicked face (state: $HALF_PLACED1)"
[ "$(count_item framedblocks:framed_half_pillar)" -eq $((half_place_before - 1)) ] || fail "placing the framed half pillar against the east face did not consume one framed_half_pillar"
expect_camo "$FX" "$FY" "$FZ" "= none" "the player-placed framed half pillar has no block entity on its template"
ctl command "setblock 99 200 100 air" >/dev/null
ctl wait 10 >/dev/null
# Placement opposite-face, vertical: placing on the platform's up
# face takes facing=down, the opposite of up, off the north default.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_half_pillar 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_half_pillar 1 >/dev/null
half_place2_before=$(count_item framedblocks:framed_half_pillar)
ctl command "teleport @s 101.5 200 101.5" >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_half_pillar
ctl wait 5 >/dev/null
half_place2=$(ctl interact 100 199 100 up)
echo "  half pillar placement (up face) interact: $half_place2"
ctl wait 20 >/dev/null
HALF_PLACED2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed half pillar state: $HALF_PLACED2"
frame_is 'framedblocks:framed_half_pillar[facing=down]' \
    || fail "placing the framed half pillar on an up face did not take facing=down, the opposite of the clicked face (state: $HALF_PLACED2)"
[ "$(count_item framedblocks:framed_half_pillar)" -eq $((half_place2_before - 1)) ] || fail "placing the framed half pillar on the up face did not consume one framed_half_pillar"
expect_camo "$FX" "$FY" "$FZ" "= none" "the up-face-placed framed half pillar has no block entity on its template"
# The half profile is read from the east (phase 31's viewpoint,
# verified by block_pos): facing west, the south side is the image's
# left. An east-facing half pillar's east face is the centred middle
# band (z 4..12, y 4..12), so gold fills the middle of BOTH its south
# half and its north half in phase 33's pillar boxes — against the
# south corner-pillar control from the same viewpoint, whose east
# face is the south half only (its north region stays empty): the
# north-side differential proves the half box, not the view.
HALF_EAST_STR='framedblocks:framed_half_pillar[facing=east]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $HALF_EAST_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the screenshot-leg framed half pillar did not store the camo"
halfpillar_east_shot() { # label -- sets HALFP_HI HALFP_LO HALFP_LOLOW HALFP_WIDE
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/halfpillar-$label.png
    shot "$p"
    HALFP_HI=$(count_in_box "$p" "$PRESENT" 0.46 0.26 0.50 0.45)
    HALFP_LO=$(count_in_box "$p" "$PRESENT" 0.50 0.26 0.54 0.45)
    HALFP_LOLOW=$(count_in_box "$p" "$PRESENT" 0.52 0.47 0.58 0.56)
    HALFP_WIDE=$(count_colour "$p" "${PRESENT}wide")
    HALFP_TOP=$(count_in_box "$p" "$PRESENT" 0.36 0.19 0.41 0.27)
    echo "  $label east profile: high-upper=$HALFP_HI low-upper=$HALFP_LO low-lower=$HALFP_LOLOW wide=$HALFP_WIDE top-west=$HALFP_TOP in $(basename "$p")"
}
halfpillar_east_shot half
HALFP_HI_GOLD=$HALFP_HI; HALFP_LO_GOLD=$HALFP_LO
HALFP_WIDE_GOLD=$HALFP_WIDE
[ "$HALFP_HI_GOLD" -ge 100 ] || fail "the framed half pillar's south side drew almost no $PRESENT from the east ($HALFP_HI_GOLD)"
[ "$HALFP_LO_GOLD" -ge 100 ] || fail "the framed half pillar's north side drew almost no $PRESENT from the east, so its camo is not cut to the centred half box (high=$HALFP_HI_GOLD low=$HALFP_LO_GOLD)"
if [ "$SELFTEST_HALFPILLAR" = 1 ]; then
    echo "== SELFTEST_HALFPILLAR: the half pillar's north region must stay below a third of its south region's (it does not) =="
    [ $((HALFP_LO_GOLD * 100)) -lt $((HALFP_HI_GOLD * 33)) ] \
        || fail "selftest: the framed half pillar's north half was asserted to read like a corner pillar's empty side"
fi
[ $((HALFP_LO_GOLD * 100)) -ge $((HALFP_HI_GOLD * 30)) ] \
    || fail "the framed half pillar drew its camo only on the south side, not as the centred east half box (high=$HALFP_HI_GOLD low=$HALFP_LO_GOLD)"
# Corner-pillar control from the same viewpoint: a south corner
# pillar's east face is the south half only, so its low (north)
# region stays empty while its high (south) region fills. Its wide
# gold total reads BELOW the half pillar's: the east-facing half box
# presents its whole 8x8 east face square to the east camera, while
# the corner quarter presents that face foreshortened to the south
# half of the depth plus its south face edge-on (measured on the
# first phase-35 run: half wide 8923, corner wide 8065, with the
# read-opened screenshots agreeing).
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $CPILLAR_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the corner-pillar control did not store the camo"
halfpillar_east_shot cornerctrl
[ "$HALFP_HI" -ge 300 ] || fail "the corner-pillar control's south side drew almost no $PRESENT from the east ($HALFP_HI)"
[ $((HALFP_LO * 100)) -le $((HALFP_HI * 35)) ] \
    || fail "the corner-pillar control filled its north half too, so the half-pillar differential proves nothing (control high=$HALFP_HI low=$HALFP_LO)"
[ "$HALFP_WIDE_GOLD" -gt "$HALFP_WIDE" ] \
    || fail "the framed half pillar drew at most the corner-pillar control's wide gold total, so its east face is not square to the east camera (half wide=$HALFP_WIDE_GOLD, corner wide=$HALFP_WIDE)"
# Break the half pillar: half pillar + camo item come back, exactly as
# the other frames'.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $HALF_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg framed half pillar did not store the camo"
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the break-leg south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
half_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $half_break"
half_frame_drop=$(echo "$half_break" | jq -r '.drops["framedblocks:framed_half_pillar"] // 0')
half_camo_drop=$(echo "$half_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$half_frame_drop" -ge 1 ] || fail "breaking the camo'd framed half pillar dropped no framed_half_pillar"
[ "$half_camo_drop" -ge 1 ] || fail "breaking the camo'd framed half pillar dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 36. the framed slab edge wears its gold camo cut to its half band, crafted three slabs into six edges =="
# Start from a known-empty inventory and ground (phase 35's drops may
# still be about): kill the ground items and clear, the phase-34 pattern,
# so the craft counts below are exact.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
# Recipe first (the jar shaped pattern FFF -> 6 slab edges; F =
# framed slab, the top-row slots 100, 101, 102), the crafting table
# still at (101,200,102).
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed slab edge recipe"
sedges_before=$(count_item framedblocks:framed_slab)
edges_before=$(count_item framedblocks:framed_slab_edge)
ctl give framedblocks:framed_slab 3 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_slab 3 >/dev/null
fill_grid framedblocks:framed_slab 100 101 102
return_cursor
echo "  framed slab edge grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_slab_edge 6" ] || fail "the framed slab edge recipe (FFF) did not give 6 framed_slab_edge"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_slab)" -eq "$sedges_before" ] || fail "the framed slab edge recipe did not consume its 3 framed slabs"
[ "$(count_item framedblocks:framed_slab_edge)" -eq $((edges_before + 6)) ] || fail "the framed slab edge recipe did not give exactly 6 slab edges"
# Place a south-facing top slab edge by its exact state (the south
# half-depth band of the UPPER half: z south half, y upper half), prove
# its block entity exists (`none`), then apply gold by a survival right
# click from phase 30's verified south viewpoint. The upper half is
# the leg state because `ctl interact` re-aims itself at the block's
# centre-inset points: from eye height the ray crosses the south face
# above a bottom band's top, so a bottom edge has no visible face
# there, while the upper band's south face takes the centre aim.
SEDGE_STATE_STR='framedblocks:framed_slab_edge[facing=south,top=true]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $SEDGE_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
SEDGE_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed slab edge state: $SEDGE_STATE"
frame_is "$SEDGE_STATE_STR" \
    || fail "the placed framed slab edge is not the south-facing top slab edge (state: $SEDGE_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed slab edge has no block entity on its template"
ctl give "$CAMO" 3 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
sedge_gold_before=$(count_item "$CAMO")
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
sedge_reply=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  slab edge interact: $sedge_reply"
ctl wait 10 >/dev/null
sedge_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the slab edge click: $sedge_gold_before, after: $sedge_gold_after"
[ "$sedge_gold_after" -eq $((sedge_gold_before - 1)) ] || fail "applying the camo to the framed slab edge did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the framed slab edge did not store the applied camo"
# The wrench PRIMARY turns the facing (south -> west plain, west ->
# south sneaking, south -> west plain) and notifies the block entity,
# so the camo carrier-rotates with it; a gold camo carries no facing
# or top, so the readout stays the gold camo throughout (the slab
# corner leg's viewpoint pattern).
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
aim
ctl interact "$FX" "$FY" "$FZ" south >/dev/null
ctl wait 20 >/dev/null
SEDGE_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed slab edge after the wrench click: $SEDGE_WRENCH1"
frame_is 'framedblocks:framed_slab_edge[facing=west,top=true]' \
    || fail "the wrench did not turn the framed slab edge facing south -> west (state: $SEDGE_WRENCH1)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the wrench click changed the framed slab edge's camo"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
echo "  keys while shift is held: $(ctl state | jq -c .keys)"
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
SEDGE_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed slab edge after the sneaking wrench click: $SEDGE_WRENCH2"
frame_is 'framedblocks:framed_slab_edge[facing=south,top=true]' \
    || fail "the sneaking wrench did not turn the framed slab edge facing west -> south (state: $SEDGE_WRENCH2)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the sneaking wrench click changed the framed slab edge's camo"
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
SEDGE_WRENCH3=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed slab edge after the second wrench click: $SEDGE_WRENCH3"
frame_is 'framedblocks:framed_slab_edge[facing=west,top=true]' \
    || fail "the second wrench click did not turn the framed slab edge facing south -> west (state: $SEDGE_WRENCH3)"
# Placement: the slab edge takes the PLACER's horizontal facing
# (`withHorizontalFacing`, `PlacementStateBuilder.java:70-88`) on every
# face and its half from `withTop` (`:262-287`). Up-face leg from the
# north side: the player at [100,200,98] looks south at the platform
# top, so the placed edge reads facing=south, top=false (UP face) —
# off the north/false default in facing. (The slab corner's south-east
# up-face leg at the same platform read its facing from the click
# quarter instead; the directions differ by rule, not by viewpoint.)
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_slab_edge 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_slab_edge 1 >/dev/null
sedge_place1_before=$(count_item framedblocks:framed_slab_edge)
ctl command "teleport @s 100 200 98" >/dev/null
ctl wait 20 >/dev/null
# Set the placer's facing explicitly first: at 7ec3f5b the direction
# read at placement time lags the interact aim's own rotation (probe:
# without this the leg placed the north default, with it south,false),
# so look at the target face and let it sync before interacting.
ctl look-at block 100 199 100 up >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_slab_edge
ctl wait 5 >/dev/null
sedge_place1=$(ctl interact 100 199 100 up)
echo "  slab edge placement (up face, from north) interact: $sedge_place1"
ctl wait 20 >/dev/null
SEDGE_PLACED1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed slab edge state: $SEDGE_PLACED1"
frame_is 'framedblocks:framed_slab_edge[facing=south,top=false]' \
    || fail "placing the framed slab edge on an up face by a south-looking player did not take facing=south,top=false from the placer (state: $SEDGE_PLACED1)"
[ "$(count_item framedblocks:framed_slab_edge)" -eq $((sedge_place1_before - 1)) ] || fail "placing the framed slab edge on the up face did not consume one framed_slab_edge"
expect_camo "$FX" "$FY" "$FZ" "= none" "the player-placed framed slab edge has no block entity on its template"
# Vertical-face leg: against a stone east face the player looks west,
# and the interact's centre aim clicks the east face's upper half, so
# the placed edge reads facing=west (the placer), top=true (the
# clicked half) — both off the north/false default. The viewpoint is
# x102, not the slab corner leg's close x100.8: there the default
# north band (full width, z100-100.5) intersects the player AABB and
# vanilla refuses the placement outright (measured in the probe:
# inventory_change {} from x100.8, placed west,true from x102). The
# look-at point first syncs the placer's west facing (see leg 1).
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock 99 200 100 minecraft:stone" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_slab_edge 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_slab_edge 1 >/dev/null
sedge_place2_before=$(count_item framedblocks:framed_slab_edge)
ctl command "teleport @s 102 200 99.8" >/dev/null
ctl wait 20 >/dev/null
ctl look-at 100.0 200.5 100.5 >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_slab_edge
ctl wait 5 >/dev/null
sedge_place2=$(ctl interact 99 200 100 east)
echo "  slab edge placement (east face) interact: $sedge_place2"
ctl wait 20 >/dev/null
SEDGE_PLACED2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed slab edge state: $SEDGE_PLACED2"
frame_is 'framedblocks:framed_slab_edge[facing=west,top=true]' \
    || fail "placing the framed slab edge against an east face by a west-looking player in the upper half did not take facing=west,top=true (state: $SEDGE_PLACED2)"
[ "$(count_item framedblocks:framed_slab_edge)" -eq $((sedge_place2_before - 1)) ] || fail "placing the framed slab edge against the east face did not consume one framed_slab_edge"
expect_camo "$FX" "$FY" "$FZ" "= none" "the east-face-placed framed slab edge has no block entity on its template"
ctl command "setblock 99 200 100 air" >/dev/null
ctl wait 10 >/dev/null
# The half-band profile is read from the east (phase 31's viewpoint,
# verified by block_pos): facing west, the south side is the image's
# left. A south-facing top slab edge is the south half-depth band of
# the UPPER half across the full width, so gold fills the up-south
# region and neither north region nor the lower half — against the
# slab corner control from the same viewpoint, whose SE upper quarter
# fills the same up-south region but only the near (east) half of the
# width, so the edge's wide total exceeds the corner's: the wide
# differential proves the full-width band, not the view.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $SEDGE_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the screenshot-leg framed slab edge did not store the camo"
sedge_east_shot() { # label -- sets SEDGE_UPSOUTH SEDGE_UPNORTH SEDGE_LOWSOUTH SEDGE_WIDE
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/slabedge-$label.png
    shot "$p"
    SEDGE_UPSOUTH=$(count_in_box "$p" "$PRESENT" 0.42 0.26 0.50 0.41)
    SEDGE_UPNORTH=$(count_in_box "$p" "$PRESENT" 0.50 0.26 0.58 0.41)
    SEDGE_LOWSOUTH=$(count_in_box "$p" "$PRESENT" 0.42 0.41 0.50 0.56)
    SEDGE_WIDE=$(count_colour "$p" "${PRESENT}wide")
    echo "  $label east profile: up-south=$SEDGE_UPSOUTH up-north=$SEDGE_UPNORTH low-south=$SEDGE_LOWSOUTH wide=$SEDGE_WIDE in $(basename "$p")"
}
sedge_east_shot edge
SEDGE_UPSOUTH_GOLD=$SEDGE_UPSOUTH; SEDGE_UPNORTH_GOLD=$SEDGE_UPNORTH
SEDGE_WIDE_GOLD=$SEDGE_WIDE
[ "$SEDGE_UPSOUTH_GOLD" -ge 300 ] || fail "the framed slab edge's up-south band drew almost no $PRESENT from the east ($SEDGE_UPSOUTH_GOLD)"
if [ "$SELFTEST_SLABEDGE" = 1 ]; then
    echo "== SELFTEST_SLABEDGE: the slab edge's up-north region must reach half its up-south region's (it does not) =="
    [ $((SEDGE_UPNORTH_GOLD * 100)) -ge $((SEDGE_UPSOUTH_GOLD * 50)) ] \
        || fail "selftest: the framed slab edge's north half was asserted to read like a full slab's"
fi
[ $((SEDGE_UPNORTH_GOLD * 100)) -le $((SEDGE_UPSOUTH_GOLD * 35)) ] \
    || fail "the framed slab edge drew its camo up the north side too, not as the south half band (up-south=$SEDGE_UPSOUTH_GOLD up-north=$SEDGE_UPNORTH_GOLD)"
# Slab-corner control from the same viewpoint: the SE upper quarter
# fills the up-south region and leaves up-north empty like the edge,
# but its wide total is the quarter's, below the full-width band's.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $SCORNER_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the slab-corner control did not store the camo"
sedge_east_shot cornerctrl
[ "$SEDGE_UPSOUTH" -ge 300 ] || fail "the slab-corner control's up-south drew almost no $PRESENT from the east ($SEDGE_UPSOUTH)"
[ $((SEDGE_UPNORTH * 100)) -le $((SEDGE_UPSOUTH * 35)) ] \
    || fail "the slab-corner control filled its north half too, so the slab-edge differential proves nothing (up-south=$SEDGE_UPSOUTH up-north=$SEDGE_UPNORTH)"
[ "$SEDGE_WIDE_GOLD" -gt "$SEDGE_WIDE" ] \
    || fail "the framed slab edge drew at most the slab corner's wide gold total, so its band is not the full-width half slab (edge wide=$SEDGE_WIDE_GOLD, corner wide=$SEDGE_WIDE)"
# Break the slab edge: slab edge + camo item come back, exactly as
# the other frames'.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $SEDGE_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg framed slab edge did not store the camo"
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the break-leg south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
sedge_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $sedge_break"
sedge_frame_drop=$(echo "$sedge_break" | jq -r '.drops["framedblocks:framed_slab_edge"] // 0')
sedge_camo_drop=$(echo "$sedge_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$sedge_frame_drop" -ge 1 ] || fail "breaking the camo'd framed slab edge dropped no framed_slab_edge"
[ "$sedge_camo_drop" -ge 1 ] || fail "breaking the camo'd framed slab edge dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 37. the framed threeway corner pillar wears its gold camo cut to its three quadrants, crafted corner pillar over slab edge =="
# Start from a known-empty inventory and ground (phase 36's drops may
# still be about): kill the ground items and clear, the phase-36 pattern,
# so the craft counts below are exact.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
# Recipe first (the jar shaped pattern P/E -> 1 threeway corner pillar;
# P = framed corner pillar in the top slot 100, E = framed slab edge in
# the middle slot 103), the crafting table still at (101,200,102).
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed threeway corner pillar recipe"
cpillars_before=$(count_item framedblocks:framed_corner_pillar)
sedges_before37=$(count_item framedblocks:framed_slab_edge)
three_before=$(count_item framedblocks:framed_threeway_corner_pillar)
ctl give framedblocks:framed_corner_pillar 1 >/dev/null
ctl give framedblocks:framed_slab_edge 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_corner_pillar 1 >/dev/null
wait_item framedblocks:framed_slab_edge 1 >/dev/null
fill_grid framedblocks:framed_corner_pillar 100
fill_grid framedblocks:framed_slab_edge 103
return_cursor
echo "  framed threeway corner pillar grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_threeway_corner_pillar 1" ] || fail "the framed threeway corner pillar recipe (P/E) did not give 1 framed_threeway_corner_pillar"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_corner_pillar)" -eq "$cpillars_before" ] || fail "the framed threeway corner pillar recipe did not consume its framed corner pillar"
[ "$(count_item framedblocks:framed_slab_edge)" -eq "$sedges_before37" ] || fail "the framed threeway corner pillar recipe did not consume its framed slab edge"
[ "$(count_item framedblocks:framed_threeway_corner_pillar)" -eq $((three_before + 1)) ] || fail "the framed threeway corner pillar recipe did not give exactly 1 threeway corner pillar"
# Place a south-facing bottom-half threeway corner pillar by its exact
# state (SE full quadrant + SW and NE top quadrants; the NW quadrant is
# missing), prove its block entity exists (`none`), then apply gold by a
# survival right click from phase 30's verified south viewpoint: the
# south face there is the SE full quadrant's east half plus the SW top
# quadrant, so the centre aim crosses gold-bearing face.
THREEWAY_STATE_STR='framedblocks:framed_threeway_corner_pillar[facing=south,top=false]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $THREEWAY_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
THREEWAY_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed threeway corner pillar state: $THREEWAY_STATE"
frame_is "$THREEWAY_STATE_STR" \
    || fail "the placed framed threeway corner pillar is not the south-facing bottom-half threeway corner pillar (state: $THREEWAY_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed threeway corner pillar has no block entity on its template"
ctl give "$CAMO" 3 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
three_gold_before=$(count_item "$CAMO")
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
three_reply=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  threeway corner pillar interact: $three_reply"
ctl wait 10 >/dev/null
three_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the threeway corner pillar click: $three_gold_before, after: $three_gold_after"
[ "$three_gold_after" -eq $((three_gold_before - 1)) ] || fail "applying the camo to the framed threeway corner pillar did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the framed threeway corner pillar did not store the applied camo"
# The wrench PRIMARY turns the facing (south -> west plain, west ->
# south sneaking, south -> west plain) and notifies the block entity,
# so the camo carrier-rotates with it; a gold camo carries no facing
# or top, so the readout stays the gold camo throughout (the slab
# edge leg's viewpoint pattern).
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
aim
ctl interact "$FX" "$FY" "$FZ" south >/dev/null
ctl wait 20 >/dev/null
THREEWAY_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed threeway corner pillar after the wrench click: $THREEWAY_WRENCH1"
frame_is 'framedblocks:framed_threeway_corner_pillar[facing=west,top=false]' \
    || fail "the wrench did not turn the framed threeway corner pillar facing south -> west (state: $THREEWAY_WRENCH1)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the wrench click changed the framed threeway corner pillar's camo"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
echo "  keys while shift is held: $(ctl state | jq -c .keys)"
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
THREEWAY_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed threeway corner pillar after the sneaking wrench click: $THREEWAY_WRENCH2"
frame_is 'framedblocks:framed_threeway_corner_pillar[facing=south,top=false]' \
    || fail "the sneaking wrench did not turn the framed threeway corner pillar facing west -> south (state: $THREEWAY_WRENCH2)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the sneaking wrench click changed the framed threeway corner pillar's camo"
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
THREEWAY_WRENCH3=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed threeway corner pillar after the second wrench click: $THREEWAY_WRENCH3"
frame_is 'framedblocks:framed_threeway_corner_pillar[facing=west,top=false]' \
    || fail "the second wrench click did not turn the framed threeway corner pillar facing south -> west (state: $THREEWAY_WRENCH3)"
# Y-face placement: `withHalfFacing` on an up face takes the placer's
# horizontal direction (turned clockwise past the clicked half) and
# `withTop` takes bottom=false for UP. From the north side looking
# south the placer reads south; the click lands east of centre, along
# south's clockwise (west) the fraction is not past the half, so the
# placed state is facing=south, top=false — off the north/false
# default in facing. The direction is synced with a look-at first (the
# measured phase-36 lag).
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_threeway_corner_pillar 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_threeway_corner_pillar 1 >/dev/null
three_place1_before=$(count_item framedblocks:framed_threeway_corner_pillar)
ctl command "teleport @s 100.8 200 98" >/dev/null
ctl wait 20 >/dev/null
ctl look-at block 100 199 100 up >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_threeway_corner_pillar
ctl wait 5 >/dev/null
three_place1=$(ctl interact 100 199 100 up)
echo "  threeway corner pillar placement (up face, from north) interact: $three_place1"
ctl wait 20 >/dev/null
THREEWAY_PLACED1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed threeway corner pillar state: $THREEWAY_PLACED1"
frame_is 'framedblocks:framed_threeway_corner_pillar[facing=south,top=false]' \
    || fail "placing the framed threeway corner pillar on an up face by a south-looking player did not take facing=south,top=false (state: $THREEWAY_PLACED1)"
[ "$(count_item framedblocks:framed_threeway_corner_pillar)" -eq $((three_place1_before - 1)) ] || fail "placing the framed threeway corner pillar on the up face did not consume one framed_threeway_corner_pillar"
expect_camo "$FX" "$FY" "$FZ" "= none" "the player-placed framed threeway corner pillar has no block entity on its template"
# Vertical-face placement: the shipped slab-corner vertical arm
# (`withHalfOrHorizontalFacing`). Phase 34's close north-east viewpoint
# against a stone east face placed north,true there; the same geometry
# here places facing=north, top=true — off the default in top. The
# viewpoint is x102, not phase 34's close x100.8: there the default
# north,false threeway's full-height NW quadrant intersects the player
# AABB and vanilla refuses the placement outright (measured hosted run
# 49511079669: inventory_change {} from x100.8). From x102 the look-at
# first aims at the east face's north-half upper point
# (100.0,200.75,100.25), so the click lands there.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock 99 200 100 minecraft:stone" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_threeway_corner_pillar 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_threeway_corner_pillar 1 >/dev/null
three_place2_before=$(count_item framedblocks:framed_threeway_corner_pillar)
ctl command "teleport @s 102 200 99.8" >/dev/null
ctl wait 20 >/dev/null
ctl look-at 100.0 200.75 100.25 >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_threeway_corner_pillar
ctl wait 5 >/dev/null
three_place2=$(ctl interact 99 200 100 east)
echo "  threeway corner pillar placement (east face) interact: $three_place2"
ctl wait 20 >/dev/null
THREEWAY_PLACED2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed threeway corner pillar state: $THREEWAY_PLACED2"
frame_is 'framedblocks:framed_threeway_corner_pillar[facing=north,top=true]' \
    || fail "placing the framed threeway corner pillar against an east face in its north-half upper click did not take facing=north,top=true (state: $THREEWAY_PLACED2)"
[ "$(count_item framedblocks:framed_threeway_corner_pillar)" -eq $((three_place2_before - 1)) ] || fail "placing the framed threeway corner pillar against the east face did not consume one framed_threeway_corner_pillar"
expect_camo "$FX" "$FY" "$FZ" "= none" "the east-face-placed framed threeway corner pillar has no block entity on its template"
ctl command "setblock 99 200 100 air" >/dev/null
ctl wait 10 >/dev/null
# The three-quadrant profile is read from the east (phase 36's
# viewpoint, verified by block_pos): facing west, the south side is
# the image's left. A south-facing bottom-half threeway corner pillar
# is the SE full quadrant plus the SW and NE top quadrants, so gold
# fills up-south (SE upper + SW top), up-north (NE top — present here,
# empty for the slab edge and corner pillar) and low-south (SE lower),
# while low-north stays empty (the missing NW quadrant) — against the
# framed corner pillar control from the same viewpoint, whose SE
# quarter fills up-south and low-south only: threeway up-north gold
# and a strictly larger wide total prove the three quadrants.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $THREEWAY_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the screenshot-leg framed threeway corner pillar did not store the camo"
threeway_east_shot() { # label -- sets THREE_UPSOUTH THREE_UPNORTH THREE_LOWSOUTH THREE_LOWNORTH THREE_WIDE
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/threewaypillar-$label.png
    # Poll-until-stable median over every box (phase37fix): same
    # unsettled-framing hazard as phase 12 hosted; re-aim each poll.
    local -a poll_us=() poll_un=() poll_ls=() poll_ln=() poll_wd=()
    local poll_i=0 poll_ok=0
    while [ $poll_i -lt 25 ]; do
        shot "$p.poll.png"
        poll_us+=("$(count_in_box "$p.poll.png" "$PRESENT" 0.42 0.26 0.50 0.41)")
        poll_un+=("$(count_in_box "$p.poll.png" "$PRESENT" 0.50 0.26 0.58 0.41)")
        poll_ls+=("$(count_in_box "$p.poll.png" "$PRESENT" 0.42 0.41 0.50 0.56)")
        poll_ln+=("$(count_in_box "$p.poll.png" "$PRESENT" 0.50 0.41 0.58 0.56)")
        poll_wd+=("$(count_colour "$p.poll.png" "${PRESENT}wide")")
        poll_i=$((poll_i + 1))
        if [ $poll_i -ge 3 ]; then
            local pn=${#poll_us[@]}
            if stable3 "${poll_us[$((pn-3))]}" "${poll_us[$((pn-2))]}" "${poll_us[$((pn-1))]}" \
               && stable3 "${poll_un[$((pn-3))]}" "${poll_un[$((pn-2))]}" "${poll_un[$((pn-1))]}" \
               && stable3 "${poll_ls[$((pn-3))]}" "${poll_ls[$((pn-2))]}" "${poll_ls[$((pn-1))]}" \
               && stable3 "${poll_ln[$((pn-3))]}" "${poll_ln[$((pn-2))]}" "${poll_ln[$((pn-1))]}" \
               && stable3 "${poll_wd[$((pn-3))]}" "${poll_wd[$((pn-2))]}" "${poll_wd[$((pn-1))]}"; then
                poll_ok=1
                break
            fi
        fi
        sleep 0.2
    done
    [ "$poll_ok" = 1 ] || fail "the $label east profile never stabilised in 25 polls (up-south: ${poll_us[*]})"
    cp "$p.poll.png" "$p"
    local pn=${#poll_us[@]}
    THREE_UPSOUTH=$(median_of "${poll_us[$((pn-3))]}" "${poll_us[$((pn-2))]}" "${poll_us[$((pn-1))]}")
    THREE_UPNORTH=$(median_of "${poll_un[$((pn-3))]}" "${poll_un[$((pn-2))]}" "${poll_un[$((pn-1))]}")
    THREE_LOWSOUTH=$(median_of "${poll_ls[$((pn-3))]}" "${poll_ls[$((pn-2))]}" "${poll_ls[$((pn-1))]}")
    THREE_LOWNORTH=$(median_of "${poll_ln[$((pn-3))]}" "${poll_ln[$((pn-2))]}" "${poll_ln[$((pn-1))]}")
    THREE_WIDE=$(median_of "${poll_wd[$((pn-3))]}" "${poll_wd[$((pn-2))]}" "${poll_wd[$((pn-1))]}")
    echo "  $label east profile (stable median of $pn polls): up-south=$THREE_UPSOUTH up-north=$THREE_UPNORTH low-south=$THREE_LOWSOUTH low-north=$THREE_LOWNORTH wide=$THREE_WIDE in $(basename "$p")"
}
threeway_east_shot threeway
THREE_UPSOUTH_GOLD=$THREE_UPSOUTH; THREE_LOWSOUTH_GOLD=$THREE_LOWSOUTH; THREE_WIDE_GOLD=$THREE_WIDE
[ "$THREE_UPSOUTH_GOLD" -ge 300 ] || fail "the framed threeway corner pillar's up-south drew almost no $PRESENT from the east ($THREE_UPSOUTH_GOLD)"
[ "$THREE_UPNORTH" -ge 100 ] || fail "the framed threeway corner pillar's up-north drew almost no $PRESENT from the east, so its NE top quadrant is missing (up-north=$THREE_UPNORTH up-south=$THREE_UPSOUTH_GOLD)"
[ $((THREE_UPNORTH * 100)) -ge $((THREE_UPSOUTH_GOLD * 35)) ] \
    || fail "the framed threeway corner pillar's up-north stayed slab-edge-empty, so its NE top quadrant is missing (up-north=$THREE_UPNORTH up-south=$THREE_UPSOUTH_GOLD)"
# The lower east face is in shade and fails the bright-gold predicate
# (measured: both low boxes read 0 on the kept screenshot, whose
# read-opened frame shows the SE lower column with the NE lower
# quadrant missing); the lower half is therefore proved by vision on
# that screenshot plus the wide differential below, not by a count.
if [ "$SELFTEST_THREEWAYPILLAR" = 1 ]; then
    echo "== SELFTEST_THREEWAYPILLAR: the threeway corner pillar's up-north must stay empty like a slab edge's (it does not) =="
    [ $((THREE_UPNORTH * 100)) -le $((THREE_UPSOUTH_GOLD * 35)) ] \
        || fail "selftest: the framed threeway corner pillar's NE top quadrant was asserted away like a slab edge's empty north half"
fi
# Corner-pillar control from the same viewpoint: the SE quarter fills
# up-south and low-south but leaves up-north empty, and its wide total
# is the quarter's, below the three quadrants'.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $CPILLAR_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the corner-pillar control did not store the camo"
threeway_east_shot cornerctrl
[ "$THREE_UPSOUTH" -ge 300 ] || fail "the corner-pillar control's up-south drew almost no $PRESENT from the east ($THREE_UPSOUTH)"
[ $((THREE_UPNORTH * 100)) -le $((THREE_UPSOUTH * 35)) ] \
    || fail "the corner-pillar control filled its up-north too, so the threeway differential proves nothing (up-south=$THREE_UPSOUTH up-north=$THREE_UPNORTH)"
[ "$THREE_WIDE_GOLD" -gt "$THREE_WIDE" ] \
    || fail "the framed threeway corner pillar drew at most the corner pillar's wide gold total, so its three quadrants are not there (threeway wide=$THREE_WIDE_GOLD, corner wide=$THREE_WIDE)"
# Break the threeway corner pillar: threeway corner pillar + camo item
# come back, exactly as the other frames'.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $THREEWAY_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg framed threeway corner pillar did not store the camo"
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the break-leg south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
three_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $three_break"
three_frame_drop=$(echo "$three_break" | jq -r '.drops["framedblocks:framed_threeway_corner_pillar"] // 0')
three_camo_drop=$(echo "$three_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$three_frame_drop" -ge 1 ] || fail "breaking the camo'd framed threeway corner pillar dropped no framed_threeway_corner_pillar"
[ "$three_camo_drop" -ge 1 ] || fail "breaking the camo'd framed threeway corner pillar dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 38. the framed pillar socket wears its gold camo cut to plate and seated column, crafted half pillar over slab =="
# Start from a known-empty inventory and ground (phase 37's drops may
# still be about): kill the ground items and clear, the phase-37 pattern,
# so the craft counts below are exact.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
# Recipe first (the jar shaped pattern P/S -> 1 pillar socket; P =
# framed half pillar in the top slot 100, S = framed slab in the middle
# slot 103), the crafting table still at (101,200,102).
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed pillar socket recipe"
halfp_before=$(count_item framedblocks:framed_half_pillar)
slab_before38=$(count_item framedblocks:framed_slab)
socket_before=$(count_item framedblocks:framed_pillar_socket)
ctl give framedblocks:framed_half_pillar 1 >/dev/null
ctl give framedblocks:framed_slab 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_half_pillar 1 >/dev/null
wait_item framedblocks:framed_slab 1 >/dev/null
fill_grid framedblocks:framed_half_pillar 100
fill_grid framedblocks:framed_slab 103
return_cursor
echo "  framed pillar socket grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_pillar_socket 1" ] || fail "the framed pillar socket recipe (P/S) did not give 1 framed_pillar_socket"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
ctl close >/dev/null
ctl wait 5 >/dev/null
[ "$(count_item framedblocks:framed_half_pillar)" -eq "$halfp_before" ] || fail "the framed pillar socket recipe did not consume its framed half pillar"
[ "$(count_item framedblocks:framed_slab)" -eq "$slab_before38" ] || fail "the framed pillar socket recipe did not consume its framed slab"
[ "$(count_item framedblocks:framed_pillar_socket)" -eq $((socket_before + 1)) ] || fail "the framed pillar socket recipe did not give exactly 1 pillar socket"
# Place a downward pillar socket by its exact state (bottom slab plate
# plus the pillar column seated in the UPPER half), prove its block
# entity exists (`none`), then apply gold by a survival right click
# from phase 30's verified south viewpoint: the south face there is
# the plate's full-width lower band plus the column's centre face.
SOCKET_STATE_STR='framedblocks:framed_pillar_socket[facing=down]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $SOCKET_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
SOCKET_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed pillar socket state: $SOCKET_STATE"
frame_is "$SOCKET_STATE_STR" \
    || fail "the placed framed pillar socket is not the downward pillar socket (state: $SOCKET_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed pillar socket has no block entity on its template"
ctl give "$CAMO" 3 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
socket_gold_before=$(count_item "$CAMO")
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
socket_reply=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  pillar socket interact: $socket_reply"
ctl wait 10 >/dev/null
socket_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the pillar socket click: $socket_gold_before, after: $socket_gold_after"
[ "$socket_gold_after" -eq $((socket_gold_before - 1)) ] || fail "applying the camo to the framed pillar socket did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the framed pillar socket did not store the applied camo"
# The wrench cycles FACING in both modes (down -> up -> north plain,
# north -> up sneaking) and never notifies the block entity, so the
# camo readout stays the gold camo throughout (the half pillar leg).
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
aim
ctl interact "$FX" "$FY" "$FZ" south >/dev/null
ctl wait 20 >/dev/null
SOCKET_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed pillar socket after the wrench click: $SOCKET_WRENCH1"
frame_is 'framedblocks:framed_pillar_socket[facing=up]' \
    || fail "the wrench did not cycle the framed pillar socket facing down -> up (state: $SOCKET_WRENCH1)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the wrench click changed the framed pillar socket's camo"
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
SOCKET_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed pillar socket after the second wrench click: $SOCKET_WRENCH2"
frame_is 'framedblocks:framed_pillar_socket[facing=north]' \
    || fail "the wrench did not cycle the framed pillar socket facing up -> north (state: $SOCKET_WRENCH2)"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
echo "  keys while shift is held: $(ctl state | jq -c .keys)"
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
SOCKET_WRENCH3=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed pillar socket after the sneaking wrench click: $SOCKET_WRENCH3"
frame_is 'framedblocks:framed_pillar_socket[facing=up]' \
    || fail "the sneaking wrench did not cycle the framed pillar socket facing north -> up (state: $SOCKET_WRENCH3)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the sneaking wrench click changed the framed pillar socket's camo"
# Placement: `withTargetFacing` takes the OPOSITE of the clicked face.
# Up-face leg: placing on the platform top reads facing=down (the
# item-source state) — off the north default. No placer-direction read
# is involved, so no lag sync is needed.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_pillar_socket 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_pillar_socket 1 >/dev/null
socket_place1_before=$(count_item framedblocks:framed_pillar_socket)
ctl command "teleport @s 100 200 98" >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_pillar_socket
ctl wait 5 >/dev/null
socket_place1=$(ctl interact 100 199 100 up)
echo "  pillar socket placement (up face) interact: $socket_place1"
ctl wait 20 >/dev/null
SOCKET_PLACED1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed pillar socket state: $SOCKET_PLACED1"
frame_is 'framedblocks:framed_pillar_socket[facing=down]' \
    || fail "placing the framed pillar socket on an up face did not take facing=down, the opposite of the clicked face (state: $SOCKET_PLACED1)"
[ "$(count_item framedblocks:framed_pillar_socket)" -eq $((socket_place1_before - 1)) ] || fail "placing the framed pillar socket on the up face did not consume one framed_pillar_socket"
expect_camo "$FX" "$FY" "$FZ" "= none" "the player-placed framed pillar socket has no block entity on its template"
# Vertical-face leg: against a stone east face the placed socket reads
# facing=west (opposite the clicked east face). Viewpoint x102 (the
# default north plate intersects a close player's AABB, as phase 37
# measured for the threeway).
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock 99 200 100 minecraft:stone" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_pillar_socket 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_pillar_socket 1 >/dev/null
socket_place2_before=$(count_item framedblocks:framed_pillar_socket)
ctl command "teleport @s 102 200 99.8" >/dev/null
ctl wait 20 >/dev/null
ctl look-at 100.0 200.5 100.5 >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_pillar_socket
ctl wait 5 >/dev/null
socket_place2=$(ctl interact 99 200 100 east)
echo "  pillar socket placement (east face) interact: $socket_place2"
ctl wait 20 >/dev/null
SOCKET_PLACED2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed pillar socket state: $SOCKET_PLACED2"
frame_is 'framedblocks:framed_pillar_socket[facing=west]' \
    || fail "placing the framed pillar socket against an east face did not take facing=west, the opposite of the clicked face (state: $SOCKET_PLACED2)"
[ "$(count_item framedblocks:framed_pillar_socket)" -eq $((socket_place2_before - 1)) ] || fail "placing the framed pillar socket against the east face did not consume one framed_pillar_socket"
expect_camo "$FX" "$FY" "$FZ" "= none" "the east-face-placed framed pillar socket has no block entity on its template"
ctl command "setblock 99 200 100 air" >/dev/null
ctl wait 10 >/dev/null
# The plate-and-column profile is read from the east (phase 37's
# viewpoint, verified by block_pos): a downward socket is the full
# bottom slab plate plus the central column in the UPPER half. From
# the elevated east aim the slab's TOP face fills the up-centre box
# across the full width, while the socket's column (8 texels wide)
# replaces the centre of that top face — so the socket's up-centre
# reads BELOW the framed slab (bottom) control's, both measured this
# slice (hosted: socket 1694 vs slab 3034, ratio 56%): a socket with
# no column would read ~100% of the slab control, and no camo at all
# would read ~0. Asserted: socket up-centre >= 300 (column drawn),
# socket up-centre <= 75% of the slab control's (column seated,
# replacing top centre), low-south >= 300 for both (plate drawn).
# Stable-median polls (phase37fix).
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $SOCKET_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the screenshot-leg framed pillar socket did not store the camo"
socket_east_shot() { # label -- sets SOCKET_UPCENTRE SOCKET_LOWSOUTH SOCKET_WIDE
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/pillarsocket-$label.png
    local -a poll_uc=() poll_ls=() poll_wd=()
    local poll_i=0 poll_ok=0
    while [ $poll_i -lt 25 ]; do
        shot "$p.poll.png"
        poll_uc+=("$(count_in_box "$p.poll.png" "$PRESENT" 0.47 0.26 0.53 0.41)")
        poll_ls+=("$(count_in_box "$p.poll.png" "$PRESENT" 0.42 0.41 0.50 0.56)")
        poll_wd+=("$(count_colour "$p.poll.png" "${PRESENT}wide")")
        poll_i=$((poll_i + 1))
        if [ $poll_i -ge 3 ]; then
            local pn=${#poll_uc[@]}
            if stable3 "${poll_uc[$((pn-3))]}" "${poll_uc[$((pn-2))]}" "${poll_uc[$((pn-1))]}" \
               && stable3 "${poll_ls[$((pn-3))]}" "${poll_ls[$((pn-2))]}" "${poll_ls[$((pn-1))]}" \
               && stable3 "${poll_wd[$((pn-3))]}" "${poll_wd[$((pn-2))]}" "${poll_wd[$((pn-1))]}"; then
                poll_ok=1
                break
            fi
        fi
        sleep 0.2
    done
    [ "$poll_ok" = 1 ] || fail "the $label east profile never stabilised in 25 polls (up-centre: ${poll_uc[*]})"
    cp "$p.poll.png" "$p"
    local pn=${#poll_uc[@]}
    SOCKET_UPCENTRE=$(median_of "${poll_uc[$((pn-3))]}" "${poll_uc[$((pn-2))]}" "${poll_uc[$((pn-1))]}")
    SOCKET_LOWSOUTH=$(median_of "${poll_ls[$((pn-3))]}" "${poll_ls[$((pn-2))]}" "${poll_ls[$((pn-1))]}")
    SOCKET_WIDE=$(median_of "${poll_wd[$((pn-3))]}" "${poll_wd[$((pn-2))]}" "${poll_wd[$((pn-1))]}")
    echo "  $label east profile (stable median of $pn polls): up-centre=$SOCKET_UPCENTRE low-south=$SOCKET_LOWSOUTH wide=$SOCKET_WIDE in $(basename "$p")"
}
socket_east_shot socket
SOCKET_UPCENTRE_GOLD=$SOCKET_UPCENTRE
[ "$SOCKET_UPCENTRE_GOLD" -ge 300 ] || fail "the framed pillar socket's seated column drew almost no $PRESENT in the up-centre region from the east ($SOCKET_UPCENTRE_GOLD)"
[ "$SOCKET_LOWSOUTH" -ge 300 ] || fail "the framed pillar socket's plate drew almost no $PRESENT in the low-south region from the east ($SOCKET_LOWSOUTH)"
# Framed slab (bottom) control from the same viewpoint: its low band
# is gold and its top face fills the up-centre box across the width.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_slab[type=bottom]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the slab control did not store the camo"
socket_east_shot slabctrl
[ "$SOCKET_LOWSOUTH" -ge 300 ] || fail "the slab control's low-south drew almost no $PRESENT from the east ($SOCKET_LOWSOUTH)"
if [ "$SELFTEST_PILLARSOCKET" = 1 ]; then
    echo "== SELFTEST_PILLARSOCKET: the pillar socket's up-centre must reach the slab control's (it does not: the column replaces top centre) =="
    [ $((SOCKET_UPCENTRE_GOLD * 100)) -ge $((SOCKET_UPCENTRE * 100)) ] \
        || fail "selftest: the framed pillar socket's seated column was asserted away like a plain slab's full top face"
fi
[ $((SOCKET_UPCENTRE_GOLD * 100)) -le $((SOCKET_UPCENTRE * 75)) ] \
    || fail "the framed pillar socket's up-centre read at slab level, so its column is not seated in the plate (socket=$SOCKET_UPCENTRE_GOLD, slab=$SOCKET_UPCENTRE)"
# Break the pillar socket: socket + camo item come back, exactly as
# the other frames'.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $SOCKET_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg framed pillar socket did not store the camo"
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the break-leg south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
socket_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $socket_break"
socket_frame_drop=$(echo "$socket_break" | jq -r '.drops["framedblocks:framed_pillar_socket"] // 0')
socket_camo_drop=$(echo "$socket_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$socket_frame_drop" -ge 1 ] || fail "breaking the camo'd framed pillar socket dropped no framed_pillar_socket"
[ "$socket_camo_drop" -ge 1 ] || fail "breaking the camo'd framed pillar socket dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 39. the framed split pillar socket wears a camo on each part, crafted from and back to the pillar socket =="
# Start from a known-empty inventory and ground (phase 38's drops may
# still be about): kill the ground items and clear, the phase-38 pattern.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
# Recipe legs: the jar's two shapeless conversions, pillar socket ->
# split socket (framed_split_pillar_socket.json) and back
# (framed_pillar_socket_from_split_pillar_socket.json). The crafting
# table is still at (101,200,102).
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed split pillar socket recipe"
ctl give framedblocks:framed_pillar_socket 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_pillar_socket 1 >/dev/null
socket39_before=$(count_item framedblocks:framed_pillar_socket)
split39_before=$(count_item framedblocks:framed_split_pillar_socket)
fill_grid framedblocks:framed_pillar_socket 100
return_cursor
echo "  framed split pillar socket grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_split_pillar_socket 1" ] || fail "the framed split pillar socket recipe (socket) did not give 1 framed_split_pillar_socket"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
[ "$(count_item framedblocks:framed_pillar_socket)" -eq $((socket39_before - 1)) ] || fail "the framed split pillar socket recipe did not consume its framed pillar socket"
[ "$(count_item framedblocks:framed_split_pillar_socket)" -eq $((split39_before + 1)) ] || fail "the framed split pillar socket recipe did not give exactly 1 split socket"
fill_grid framedblocks:framed_split_pillar_socket 100
return_cursor
echo "  framed pillar socket (back) grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_pillar_socket 1" ] || fail "the reverse recipe did not give 1 framed_pillar_socket"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
[ "$(count_item framedblocks:framed_split_pillar_socket)" -eq "$split39_before" ] || fail "the reverse recipe did not consume its framed split pillar socket"
[ "$(count_item framedblocks:framed_pillar_socket)" -eq "$socket39_before" ] || fail "the reverse recipe did not give exactly 1 pillar socket back"
ctl close >/dev/null
ctl wait 5 >/dev/null
# The split pillar socket is a double block: both parts take their own
# camo. Facing north, the north face is the panel part (first camo) and
# the south face the half pillar (second camo) — face-addressed clicks,
# no hit-point dependence.
SPLIT_STATE_STR='framedblocks:framed_split_pillar_socket[facing=north]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $SPLIT_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
SPLIT_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed split pillar socket state: $SPLIT_STATE"
frame_is "$SPLIT_STATE_STR" \
    || fail "the placed framed split pillar socket is not the north split socket (state: $SPLIT_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the framed split pillar socket has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl give minecraft:diamond_block 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
wait_item minecraft:diamond_block 1 >/dev/null
# South click: the half-pillar part (upstream's second camo).
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
split_diamond_before=$(count_item minecraft:diamond_block)
split_south=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  split socket south interact: $split_south"
ctl wait 10 >/dev/null
split_diamond_after=$(count_item minecraft:diamond_block)
echo "  minecraft:diamond_block before the south click: $split_diamond_before, after: $split_diamond_after"
[ "$split_diamond_after" -eq $((split_diamond_before - 1)) ] || fail "applying the camo to the split socket's second part did not consume one diamond block"
expect_camo "$FX" "$FY" "$FZ" "/ minecraft:diamond_block (item minecraft:diamond_block)" "the south click on the split pillar socket did not store the diamond camo on its second part"
# North click: the slab/panel part (upstream's first camo).
ctl command "teleport @s 100.8 200 98" >/dev/null
ctl wait 20 >/dev/null
NORTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  north viewpoint player: $NORTH_POS"
[ "$NORTH_POS" = "[100,200,98]" ] || fail "the north viewpoint teleport never verified (pos $NORTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
split_gold_before=$(count_item "$CAMO")
split_north=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  split socket north interact: $split_north"
ctl wait 10 >/dev/null
split_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the north click: $split_gold_before, after: $split_gold_after"
[ "$split_gold_after" -eq $((split_gold_before - 1)) ] || fail "applying the camo to the split socket's first part did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) /" "the north click on the split pillar socket did not store the gold camo on its first part"
# The wrench cycles FACING without touching either camo (the socket's
# inherited arm): north -> up -> down with two sneaking clicks from the
# south viewpoint phase 38 proved.
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
aim
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
split_wrench1=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  split socket wrench click 1: $split_wrench1"
ctl wait 20 >/dev/null
echo "  after wrench click 1: $(ctl block "$FX" "$FY" "$FZ" | jq -r .state)"
# The interact released the held key: release and press shift again for the
# second click (a fresh press is order-safe whatever the first left behind).
ctl key shift up >/dev/null
ctl key shift down >/dev/null
ctl wait 5 >/dev/null
split_wrench2=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  split socket wrench click 2: $split_wrench2"
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
SPLIT_WRENCH=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed split pillar socket after two sneaking wrench clicks: $SPLIT_WRENCH"
frame_is 'framedblocks:framed_split_pillar_socket[facing=down]' \
    || fail "the sneaking wrench did not cycle the split socket north -> up -> down (state: $SPLIT_WRENCH)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / minecraft:diamond_block (item minecraft:diamond_block)" "the wrench clicks changed the split socket's camos"
# The east profile: facing down, the first camo (gold) is the bottom
# slab plate and the second (diamond) the seated column in the upper
# half. From the east, the up-centre box sees the column (cyan) over the
# slab top around it (gold); the low-south box the plate's south band
# (gold, no cyan). The slab control from the same viewpoint measures the
# full top face the column cuts into. Stable-median polls (phase37fix).
split_east_shot() { # label -- sets SPLIT_UP_GOLD SPLIT_UP_CYAN SPLIT_LOW_GOLD SPLIT_LOW_CYAN
    local label=$1 attempt pos
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    pos=""
    for attempt in 1 2 3 4 5 6; do
        ctl command "teleport @s 102 200 100" >/dev/null
        ctl wait 30 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        ctl wait 10 >/dev/null
        ctl look-at 100.95 200.5 100.5 >/dev/null
        pos=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
        [ "$pos" = "[102,200,100]" ] && break
    done
    [ "$pos" = "[102,200,100]" ] || fail "the $label east viewpoint teleport never verified (pos $pos)"
    echo "  $label east viewpoint player: $pos"
    local p=$SCRATCH/splitsocket-$label.png
    local -a poll_ug=() poll_uc=() poll_lg=() poll_lc=()
    local poll_i=0 poll_ok=0
    while [ $poll_i -lt 25 ]; do
        shot "$p.poll.png"
        poll_ug+=("$(count_in_box "$p.poll.png" gold 0.47 0.26 0.53 0.41)")
        poll_uc+=("$(count_in_box "$p.poll.png" cyan 0.47 0.26 0.53 0.41)")
        poll_lg+=("$(count_in_box "$p.poll.png" gold 0.42 0.41 0.50 0.56)")
        poll_lc+=("$(count_in_box "$p.poll.png" cyan 0.42 0.41 0.50 0.56)")
        poll_i=$((poll_i + 1))
        if [ $poll_i -ge 3 ]; then
            local pn=${#poll_ug[@]}
            if stable3 "${poll_ug[$((pn-3))]}" "${poll_ug[$((pn-2))]}" "${poll_ug[$((pn-1))]}" \
               && stable3 "${poll_uc[$((pn-3))]}" "${poll_uc[$((pn-2))]}" "${poll_uc[$((pn-1))]}" \
               && stable3 "${poll_lg[$((pn-3))]}" "${poll_lg[$((pn-2))]}" "${poll_lg[$((pn-1))]}" \
               && stable3 "${poll_lc[$((pn-3))]}" "${poll_lc[$((pn-2))]}" "${poll_lc[$((pn-1))]}"; then
                poll_ok=1
                break
            fi
        fi
        sleep 0.2
    done
    [ "$poll_ok" = 1 ] || fail "the $label east profile never stabilised in 25 polls (up gold: ${poll_ug[*]})"
    cp "$p.poll.png" "$p"
    local pn=${#poll_ug[@]}
    SPLIT_UP_GOLD=$(median_of "${poll_ug[$((pn-3))]}" "${poll_ug[$((pn-2))]}" "${poll_ug[$((pn-1))]}")
    SPLIT_UP_CYAN=$(median_of "${poll_uc[$((pn-3))]}" "${poll_uc[$((pn-2))]}" "${poll_uc[$((pn-1))]}")
    SPLIT_LOW_GOLD=$(median_of "${poll_lg[$((pn-3))]}" "${poll_lg[$((pn-2))]}" "${poll_lg[$((pn-1))]}")
    SPLIT_LOW_CYAN=$(median_of "${poll_lc[$((pn-3))]}" "${poll_lc[$((pn-2))]}" "${poll_lc[$((pn-1))]}")
    echo "  $label east profile (stable median of $pn polls): up-gold=$SPLIT_UP_GOLD up-cyan=$SPLIT_UP_CYAN low-gold=$SPLIT_LOW_GOLD low-cyan=$SPLIT_LOW_CYAN in $(basename "$p")"
}
split_east_shot split
SPLIT_UP_GOLD_SPLIT=$SPLIT_UP_GOLD
SPLIT_UP_CYAN_SPLIT=$SPLIT_UP_CYAN
SPLIT_LOW_GOLD_SPLIT=$SPLIT_LOW_GOLD
SPLIT_LOW_CYAN_SPLIT=$SPLIT_LOW_CYAN
[ "$SPLIT_UP_CYAN_SPLIT" -ge 300 ] || fail "the split pillar socket's diamond column drew almost no cyan in the up-centre region from the east ($SPLIT_UP_CYAN_SPLIT)"
[ "$SPLIT_LOW_GOLD_SPLIT" -ge 300 ] || fail "the split pillar socket's gold plate drew almost no gold in the low-south region from the east ($SPLIT_LOW_GOLD_SPLIT)"
[ "$SPLIT_LOW_CYAN_SPLIT" -le $((SPLIT_UP_CYAN_SPLIT / 2)) ] || fail "the split pillar socket's column camo bled into the plate region (cyan $SPLIT_LOW_CYAN_SPLIT vs up $SPLIT_UP_CYAN_SPLIT)"
if [ "$SELFTEST_SPLITSOCKET" = 1 ]; then
    echo "== SELFTEST_SPLITSOCKET: the split socket's column must draw no cyan (it does: the column camo cuts there) =="
    [ "$SPLIT_UP_CYAN" -le 50 ] \
        || fail "selftest: the split socket's column camo was asserted away ($SPLIT_UP_CYAN cyan in up-centre)"
fi
# Break the split socket: it returns split socket + both camo items.
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
SOUTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg south viewpoint player: $SOUTH_POS"
[ "$SOUTH_POS" = "[100,200,102]" ] || fail "the break-leg south viewpoint teleport never verified (pos $SOUTH_POS)"
aim
split_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $split_break"
split_frame_drop=$(echo "$split_break" | jq -r '.drops["framedblocks:framed_split_pillar_socket"] // 0')
split_gold_drop=$(echo "$split_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
split_diamond_drop=$(echo "$split_break" | jq -r '.drops["minecraft:diamond_block"] // 0')
[ "$split_frame_drop" -ge 1 ] || fail "breaking the camo'd framed split pillar socket dropped no framed_split_pillar_socket"
[ "$split_gold_drop" -ge 1 ] || fail "breaking the split pillar socket dropped no $CAMO"
[ "$split_diamond_drop" -ge 1 ] || fail "breaking the split pillar socket dropped no diamond block"
# Slab control from the same viewpoint: its top face fills the up-centre
# box across the full width, so the split socket's gold there must stay
# below it (the column replaces the centre).
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_slab[type=bottom]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the slab control did not store the camo"
split_east_shot slabctrl
[ "$SPLIT_LOW_GOLD" -ge 300 ] || fail "the slab control's low-south drew almost no gold from the east ($SPLIT_LOW_GOLD)"
[ $((SPLIT_UP_GOLD_SPLIT * 100)) -le $((SPLIT_UP_GOLD * 75)) ] \
    || fail "the split socket's up-centre gold read at slab level, so its column is not seated in the plate (split=$SPLIT_UP_GOLD_SPLIT, slab=$SPLIT_UP_GOLD)"
# Placement: the split socket inherits `withTargetFacing` (the opposite of
# the clicked face). Up-face leg: platform top reads facing=down. East
# leg: a stone east face reads facing=west.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_split_pillar_socket 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_split_pillar_socket 1 >/dev/null
split_place1_before=$(count_item framedblocks:framed_split_pillar_socket)
ctl command "teleport @s 100 200 98" >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_split_pillar_socket
ctl wait 5 >/dev/null
split_place1=$(ctl interact 100 199 100 up)
echo "  split pillar socket placement (up face) interact: $split_place1"
ctl wait 20 >/dev/null
SPLIT_PLACED1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed split pillar socket state: $SPLIT_PLACED1"
frame_is 'framedblocks:framed_split_pillar_socket[facing=down]' \
    || fail "placing the framed split pillar socket on an up face did not take facing=down (state: $SPLIT_PLACED1)"
[ "$(count_item framedblocks:framed_split_pillar_socket)" -eq $((split_place1_before - 1)) ] || fail "placing the split socket on the up face did not consume one"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the player-placed split pillar socket has no block entity on its template"
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock 99 200 100 minecraft:stone" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_split_pillar_socket 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_split_pillar_socket 1 >/dev/null
split_place2_before=$(count_item framedblocks:framed_split_pillar_socket)
ctl command "teleport @s 102 200 99.8" >/dev/null
ctl wait 20 >/dev/null
ctl look-at 100.0 200.5 100.5 >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_split_pillar_socket
ctl wait 5 >/dev/null
split_place2=$(ctl interact 99 200 100 east)
echo "  split pillar socket placement (east face) interact: $split_place2"
ctl wait 20 >/dev/null
SPLIT_PLACED2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed split pillar socket state: $SPLIT_PLACED2"
frame_is 'framedblocks:framed_split_pillar_socket[facing=west]' \
    || fail "placing the split socket against an east face did not take facing=west (state: $SPLIT_PLACED2)"
[ "$(count_item framedblocks:framed_split_pillar_socket)" -eq $((split_place2_before - 1)) ] || fail "placing the split socket against the east face did not consume one"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the east-face-placed split pillar socket has no block entity on its template"
ctl command "setblock 99 200 100 air" >/dev/null
ctl wait 10 >/dev/null
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 40. the framed double slope wears a camo on each half, crafted from two slopes =="
# Start from a known-empty inventory and ground (phase 39's drops may still
# be about): kill the ground items and clear, the phase-39 pattern.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
# Recipe leg: the jar's framed_double_slope.json, two framed slopes side by
# side in one row -> one double slope. The crafting table is still at
# (101,200,102).
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed double slope recipe"
ctl give framedblocks:framed_slope 2 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_slope 2 >/dev/null
ds40_before=$(count_item framedblocks:framed_double_slope)
ds40_slopes=$(count_item framedblocks:framed_slope)
fill_grid framedblocks:framed_slope 100 101
echo "  framed double slope grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_double_slope 1" ] || fail "the framed double slope recipe (two slopes) did not give 1 framed_double_slope"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
[ "$(count_item framedblocks:framed_slope)" -eq $((ds40_slopes - 2)) ] || fail "the framed double slope recipe did not consume both framed slopes"
[ "$(count_item framedblocks:framed_double_slope)" -eq $((ds40_before + 1)) ] || fail "the framed double slope recipe did not give exactly 1 double slope"
ctl close >/dev/null
ctl wait 5 >/dev/null
# The double slope is a double block: each slope half takes its own camo.
# Facing north, bottom: the north face is the first part (bottom slope
# facing north) and the up face the second (side == UP on a bottom slope is
# upstream's second), per hitSecondary
# (FramedDoubleSlopeBlockEntity.java:41-63).
DS_STATE_STR='framedblocks:framed_double_slope[alt_slope=false,facing=north,slope_type=bottom]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $DS_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
DS_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed double slope state: $DS_STATE"
frame_is "$DS_STATE_STR" \
    || fail "the placed framed double slope is not the north bottom double slope (state: $DS_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the framed double slope has no block entity"
ctl give "$CAMO" 2 >/dev/null
ctl give minecraft:diamond_block 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
wait_item minecraft:diamond_block 1 >/dev/null
# North face: the first (bottom-north) half.
ctl command "teleport @s 100.8 200 98" >/dev/null
ctl wait 20 >/dev/null
DS_NORTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  north viewpoint player: $DS_NORTH_POS"
[ "$DS_NORTH_POS" = "[100,200,98]" ] || fail "the north viewpoint teleport never verified (pos $DS_NORTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
ds_gold_before=$(count_item "$CAMO")
ds_north=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  double slope north interact: $ds_north"
ctl wait 10 >/dev/null
ds_gold_after=$(count_item "$CAMO")
echo "  $CAMO before the north click: $ds_gold_before, after: $ds_gold_after"
[ "$ds_gold_after" -eq $((ds_gold_before - 1)) ] || fail "applying the camo to the double slope's first half did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) /" "the north click on the double slope did not store the gold camo on its first half"
# Up face: on a bottom slope side == UP addresses the second half
# (hitSecondary's facing/UP branch), so the diamond lands there.
ctl command "teleport @s 102 200 100" >/dev/null
ctl wait 20 >/dev/null
DS_EAST_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  east viewpoint player: $DS_EAST_POS"
[ "$DS_EAST_POS" = "[102,200,100]" ] || fail "the east viewpoint teleport never verified (pos $DS_EAST_POS)"
ctl look-at "$FX" "$FY" "$FZ" >/dev/null
ctl wait 10 >/dev/null
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
ds_diamond_before=$(count_item minecraft:diamond_block)
ds_up=$(ctl interact "$FX" "$FY" "$FZ" up)
echo "  double slope up-face interact: $ds_up"
ctl wait 10 >/dev/null
ds_diamond_after=$(count_item minecraft:diamond_block)
echo "  minecraft:diamond_block before the up click: $ds_diamond_before, after: $ds_diamond_after"
[ "$ds_diamond_after" -eq $((ds_diamond_before - 1)) ] || fail "applying the camo to the double slope's second half did not consume one diamond block"
expect_camo "$FX" "$FY" "$FZ" "/ minecraft:diamond_block (item minecraft:diamond_block)" "the up-face click on the double slope did not store the diamond camo on its second half"

# The per-half cut, differential and box-free: from one verified east
# viewpoint each half's camo must draw the same pixel area as the single
# framed slope of its own state (same boxes, same camo, same renderer path),
# and a full-cube control shows that a whole-model draw is much larger. The
# double slope's two halves are exactly those two slopes (unit-tested), so
# equality is the shape assertion; a hand-derived quadrant box is not used
# because the upper half's top face dominates the projected bbox from above.
ds_counts() { # file -- sets DS_GOLD DS_CYAN as the median of 3 stable polls
    local p=$1 i n
    local -a g=() c=()
    ctl command "time set 6000" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null || true
    ctl wait 5 >/dev/null
    for i in 1 2 3 4 5 6; do
        shot "$p.poll.png"
        g+=("$(count_colour "$p.poll.png" gold)")
        c+=("$(count_colour "$p.poll.png" cyan)")
        n=${#g[@]}
        if [ "$n" -ge 3 ] \
            && stable3 "${g[$((n-3))]}" "${g[$((n-2))]}" "${g[$((n-1))]}" \
            && stable3 "${c[$((n-3))]}" "${c[$((n-2))]}" "${c[$((n-1))]}"; then
            break
        fi
        sleep 0.2
    done
    cp "$p.poll.png" "$p"
    if [ -n "$SHOT_DIR" ]; then
        mkdir -p "$SHOT_DIR"
        cp "$p" "$SHOT_DIR/$(basename "$p")" 2>/dev/null || true
    fi
    n=${#g[@]}
    DS_GOLD=$(median_of "${g[$((n-3))]}" "${g[$((n-2))]}" "${g[$((n-1))]}")
    DS_CYAN=$(median_of "${c[$((n-3))]}" "${c[$((n-2))]}" "${c[$((n-1))]}")
    echo "  $(basename "$p"): gold=$DS_GOLD cyan=$DS_CYAN (stable median of $n polls)"
}
ds_view
ds_counts "$SCRATCH/doubleslope-both.png"
DS_GOLD_BOTH=$DS_GOLD
DS_CYAN_BOTH=$DS_CYAN
[ "$DS_GOLD_BOTH" -ge 200 ] || fail "the double slope's first-half camo drew almost no gold from the east ($DS_GOLD_BOTH)"
[ "$DS_CYAN_BOTH" -ge 200 ] || fail "the double slope's second-half camo drew almost no cyan from the east ($DS_CYAN_BOTH)"
# The wrench turns FACING (PRIMARY) without touching either camo: a plain
# click north -> east and a sneaking click east -> north (this port's sneak is
# the counter-clockwise spin, its standing no-mode-toggle deviation).
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
aim
ds_wrench1=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  double slope wrench click 1: $ds_wrench1"
ctl wait 20 >/dev/null
DS_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after wrench click 1: $DS_WRENCH1"
frame_is 'framedblocks:framed_double_slope[alt_slope=false,facing=east,slope_type=bottom]' \
    || fail "the wrench did not turn the double slope north -> east (state: $DS_WRENCH1)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / minecraft:diamond_block (item minecraft:diamond_block)" "the wrench click changed the double slope's camos"
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
ds_wrench2=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  double slope wrench click 2 (sneaking): $ds_wrench2"
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
DS_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after wrench click 2: $DS_WRENCH2"
frame_is 'framedblocks:framed_double_slope[alt_slope=false,facing=north,slope_type=bottom]' \
    || fail "the sneaking wrench did not turn the double slope east -> north (state: $DS_WRENCH2)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / minecraft:diamond_block (item minecraft:diamond_block)" "the sneaking wrench changed the double slope's camos"
# Break: both camos return beside the double slope.
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
DS_BREAK_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg south viewpoint player: $DS_BREAK_POS"
[ "$DS_BREAK_POS" = "[100,200,102]" ] || fail "the break-leg south viewpoint teleport never verified (pos $DS_BREAK_POS)"
aim
ds_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $ds_break"
ds_frame_drop=$(echo "$ds_break" | jq -r '.drops["framedblocks:framed_double_slope"] // 0')
ds_gold_drop=$(echo "$ds_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
ds_diamond_drop=$(echo "$ds_break" | jq -r '.drops["minecraft:diamond_block"] // 0')
[ "$ds_frame_drop" -ge 1 ] || fail "breaking the camo'd double slope dropped no framed_double_slope"
[ "$ds_gold_drop" -ge 1 ] || fail "breaking the double slope dropped no $CAMO"
[ "$ds_diamond_drop" -ge 1 ] || fail "breaking the double slope dropped no diamond block"
# Controls from the same viewpoint: each half against the single framed
# slope of its own state, and the full cube against the first half.
ctl command "setblock $FX $FY $FZ framedblocks:framed_slope[alt_slope=false,facing=north,slope_type=bottom]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the first-half slope control did not store the camo"
ds_view
ds_counts "$SCRATCH/doubleslope-slope1.png"
DS_GOLD_SLOPE=$DS_GOLD
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 5 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_slope[alt_slope=false,facing=south,slope_type=top]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ minecraft:diamond_block" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:diamond_block (item minecraft:diamond_block)" "the second-half slope control did not store the camo"
ds_view
ds_counts "$SCRATCH/doubleslope-slope2.png"
DS_CYAN_SLOPE=$DS_CYAN
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 5 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the cube control did not store the camo"
ds_view
ds_counts "$SCRATCH/doubleslope-cube.png"
DS_GOLD_CUBE=$DS_GOLD
# The mirror leg: on a top-type double slope the FIRST half is the upper
# wedge, whose full top face is the unoccluded surface, so its gold must
# match the single top-north slope control (the bottom case above proves the
# SECOND half the same way).
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 5 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_double_slope[alt_slope=false,facing=north,slope_type=top]" >/dev/null
ctl wait 20 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the top double slope has no block entity"
ctl command "teleport @s 100.8 200 98" >/dev/null
ctl wait 20 >/dev/null
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
ds_top_gold_before=$(count_item "$CAMO")
ds_top_north=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  top double slope north interact: $ds_top_north"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((ds_top_gold_before - 1)) ] || fail "applying the camo to the top double slope's first half did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) /" "the top double slope's first half did not store the camo"
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
aim
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
ds_top_diamond_before=$(count_item minecraft:diamond_block)
ds_top_south=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  top double slope south interact: $ds_top_south"
ctl wait 10 >/dev/null
[ "$(count_item minecraft:diamond_block)" -eq $((ds_top_diamond_before - 1)) ] || fail "applying the camo to the top double slope's second half did not consume one diamond block"
expect_camo "$FX" "$FY" "$FZ" "/ minecraft:diamond_block (item minecraft:diamond_block)" "the top double slope's second half did not store the camo"
ds_view
ds_counts "$SCRATCH/doubleslope-dstop.png"
DS_GOLD_DSTOP=$DS_GOLD
DS_CYAN_DSTOP=$DS_CYAN
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 5 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_slope[alt_slope=false,facing=north,slope_type=top]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the top-north slope control did not store the camo"
ds_view
ds_counts "$SCRATCH/doubleslope-slopetop.png"
# The first half wears exactly its slope's top face: a 40% band (the second
# half's geometry may hide a little of its lower faces from this view).
ds_close_tol() { # label measured control percent
    local label=$1 measured=$2 control=$3 pct=$4 diff
    diff=$((measured > control ? measured - control : control - measured))
    [ $((diff * 100)) -le $((control * pct)) ] \
        || fail "the $label count $measured is not within $pct% of its single-shape control $control"
}
ds_close_tol "double slope's first-half gold (top type)" "$DS_GOLD_DSTOP" "$DS_GOLD" 40
ds_close() { # label measured control
    local label=$1 measured=$2 control=$3 diff
    diff=$((measured > control ? measured - control : control - measured))
    [ $((diff * 100)) -le $((control * 25)) ] \
        || fail "the $label count $measured is not within 25% of its single-shape control $control"
}
# The second half is the upper wedge, fully visible from above-east: it must
# draw exactly its single slope (a wrong part or type changes the count).
ds_close "double slope's second-half cyan" "$DS_CYAN_BOTH" "$DS_CYAN_SLOPE"
# The first half is the lower wedge, occluded by the second's full top face
# from any viewpoint above the block (the single slope control shows its
# stepped top faces, the double cannot): what is provable is that it is CUT
# (a full-cube draw would read at cube level), not that it equals its slope.
[ "$DS_GOLD_BOTH" -le $((DS_GOLD_CUBE / 4)) ] \
    || fail "the double slope's first-half gold read at full-cube level ($DS_GOLD_BOTH vs cube $DS_GOLD_CUBE), so it is not cut to its part"
# The two parts together are the double block's full-cube outline
# (BlockType.java:46 Shapes.block()): their union matches the one-camo cube.
ds_union=$((DS_GOLD_BOTH + DS_CYAN_BOTH))
ds_close "double slope's two-part union" "$ds_union" "$DS_GOLD_CUBE"
# And the split is real: the visible area is nearly all the second half, so
# gold landing there (cross-bleed) or cyan vanishing fails both this and the
# control above.
[ "$DS_CYAN_BOTH" -ge $((DS_GOLD_BOTH * 10)) ] \
    || fail "the double slope's two camos did not split (gold=$DS_GOLD_BOTH cyan=$DS_CYAN_BOTH)"
if [ "$SELFTEST_DOUBLESLOPE" = 1 ]; then
    echo "== SELFTEST_DOUBLESLOPE: the double slope's second-half cyan must stay below its first-half gold (it does not: the second half draws the larger visible area) =="
    [ "$DS_CYAN_BOTH" -le "$DS_GOLD_BOTH" ] \
        || fail "selftest: the split was asserted the other way (gold=$DS_GOLD_BOTH cyan=$DS_CYAN_BOTH)"
fi
# Placement: withHorizontalFacingAndSlopeType
# (FramedDoubleSlopeBlock.getStateForPlacement:44-47). Up-face leg: bottom;
# east-face leg at mid height: horizontal with the clicked-quarter facing.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_double_slope 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_double_slope 1 >/dev/null
ds_place1_before=$(count_item framedblocks:framed_double_slope)
ctl command "teleport @s 100 200 98" >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_double_slope
ctl wait 5 >/dev/null
ds_place1=$(ctl interact 100 199 100 up)
echo "  double slope placement (up face) interact: $ds_place1"
ctl wait 20 >/dev/null
DS_PLACED1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed double slope state: $DS_PLACED1"
case "$DS_PLACED1" in
    *'slope_type=bottom'*) ;;
    *) fail "placing the double slope on an up face did not take slope_type=bottom (state: $DS_PLACED1)" ;;
esac
[ "$(count_item framedblocks:framed_double_slope)" -eq $((ds_place1_before - 1)) ] || fail "placing the double slope on the up face did not consume one"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the player-placed double slope has no block entity"
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock 99 200 100 minecraft:stone" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_double_slope 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_double_slope 1 >/dev/null
ds_place2_before=$(count_item framedblocks:framed_double_slope)
# Stand and aim at z=100.9, 0.4 into the east face's east quarter: the
# clicked-quarter rule compares against the 0.5 midline, and an aim at the
# exact centre sits on that boundary (the floating-point fraction decided it
# the other way in run 49891229460 and the placed facing read north).
ctl command "teleport @s 102 200 100.9" >/dev/null
ctl wait 20 >/dev/null
ctl look-at 100.0 200.5 100.9 >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_double_slope
ctl wait 5 >/dev/null
ds_place2=$(ctl interact 99 200 100 east)
echo "  double slope placement (east face) interact: $ds_place2"
ctl wait 20 >/dev/null
DS_PLACED2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed double slope state: $DS_PLACED2"
frame_is 'framedblocks:framed_double_slope[alt_slope=false,facing=west,slope_type=horizontal]' \
    || fail "placing the double slope against an east face at mid height did not take facing=west slope_type=horizontal (state: $DS_PLACED2)"
[ "$(count_item framedblocks:framed_double_slope)" -eq $((ds_place2_before - 1)) ] || fail "placing the double slope against the east face did not consume one"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the east-face-placed double slope has no block entity"
ctl command "setblock 99 200 100 air" >/dev/null
ctl wait 10 >/dev/null
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 41. the framed double stairs wears a camo on each part, crafted from a stairs and a slab edge =="
# Start from a known-empty inventory and ground (phase 40's drops may still
# be about): kill the ground items and clear, the phase-40 pattern.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
# Recipe leg: the jar's framed_double_stairs.json, one framed stairs beside
# one framed slab edge ("SE") -> one double stairs. The crafting table is
# still at (101,200,102).
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed double stairs recipe"
ctl give framedblocks:framed_stairs 1 >/dev/null
ctl give framedblocks:framed_slab_edge 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_stairs 1 >/dev/null
wait_item framedblocks:framed_slab_edge 1 >/dev/null
dst41_before=$(count_item framedblocks:framed_double_stairs)
fill_grid framedblocks:framed_stairs 100
fill_grid framedblocks:framed_slab_edge 101
echo "  framed double stairs grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_double_stairs 1" ] || fail "the framed double stairs recipe (stairs + slab edge) did not give 1 framed_double_stairs"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
[ "$(count_item framedblocks:framed_stairs)" -eq 0 ] || fail "the framed double stairs recipe did not consume the framed stairs"
[ "$(count_item framedblocks:framed_slab_edge)" -eq 0 ] || fail "the framed double stairs recipe did not consume the framed slab edge"
[ "$(count_item framedblocks:framed_double_stairs)" -eq $((dst41_before + 1)) ] || fail "the framed double stairs recipe did not give exactly 1 double stairs"
ctl close >/dev/null
ctl wait 5 >/dev/null
# The double stairs is a double block: the stairs part takes one camo, the
# complement part (here the top slab edge on the south half of a straight
# bottom north stairs) the other. hitSecondary clips the ray against both
# part shapes (FramedDoubleBlockEntity.java:249-275); this port routes by the
# hit point just inside the clicked face.
DST_STATE_STR='framedblocks:framed_double_stairs[facing=north,half=bottom,shape=straight,waterlogged=false]'
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $DST_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
DST_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed double stairs state: $DST_STATE"
frame_is "$DST_STATE_STR" || fail "the placed framed double stairs is not the north bottom straight double stairs (state: $DST_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the framed double stairs has no block entity"
ctl give "$CAMO" 2 >/dev/null
ctl give minecraft:diamond_block 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
wait_item minecraft:diamond_block 1 >/dev/null
# North face: the first part (the stairs' upper north step).
ctl command "teleport @s 100.8 200 98" >/dev/null
ctl wait 20 >/dev/null
DST_NORTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  north viewpoint player: $DST_NORTH_POS"
[ "$DST_NORTH_POS" = "[100,200,98]" ] || fail "the north viewpoint teleport never verified (pos $DST_NORTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
dst_gold_before=$(count_item "$CAMO")
dst_north=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  double stairs north interact: $dst_north"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((dst_gold_before - 1)) ] || fail "applying the camo to the double stairs' first part did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) /" "the north click on the double stairs did not store the gold camo on its first part"
# Up face over the south half: the second part (the top slab edge).
ctl command "teleport @s 100.5 200 102" >/dev/null
ctl wait 20 >/dev/null
ctl look-at 100.5 201.0 100.9 >/dev/null
ctl wait 20 >/dev/null
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
dst_diamond_before=$(count_item minecraft:diamond_block)
dst_up=$(ctl interact "$FX" "$FY" "$FZ" up)
echo "  double stairs up-face interact (south half): $dst_up"
ctl wait 10 >/dev/null
[ "$(count_item minecraft:diamond_block)" -eq $((dst_diamond_before - 1)) ] || fail "applying the camo to the double stairs' second part did not consume one diamond block"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / minecraft:diamond_block (item minecraft:diamond_block)" "the up-face click over the south half did not store the diamond camo on the second part"
# The per-part cut, differential: from one verified east viewpoint each
# part's camo must draw the same pixel area as the single frame of its own
# state (same boxes, same camo, same renderer path), and the two parts
# together must fill the cube control.
ds_view
ds_counts "$SCRATCH/doublestairs-both.png"
DST_GOLD_BOTH=$DS_GOLD
DST_CYAN_BOTH=$DS_CYAN
[ "$DST_GOLD_BOTH" -ge 200 ] || fail "the double stairs' first-part camo drew almost no gold from the east ($DST_GOLD_BOTH)"
[ "$DST_CYAN_BOTH" -ge 200 ] || fail "the double stairs' second-part camo drew almost no cyan from the east ($DST_CYAN_BOTH)"
# Wrench: PRIMARY turns the facing, carrying both camos; the sneaking click is
# the counter-clockwise spin (the standing no-mode-toggle deviation).
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
aim
dst_wrench1=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  double stairs wrench click 1: $dst_wrench1"
ctl wait 20 >/dev/null
DST_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after wrench click 1: $DST_WRENCH1"
frame_is 'framedblocks:framed_double_stairs[facing=east,half=bottom,shape=straight,waterlogged=false]' \
    || fail "the wrench did not turn the double stairs north -> east (state: $DST_WRENCH1)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / minecraft:diamond_block (item minecraft:diamond_block)" "the wrench click changed the double stairs' camos"
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
dst_wrench2=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  double stairs wrench click 2 (sneaking): $dst_wrench2"
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
DST_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after wrench click 2: $DST_WRENCH2"
frame_is 'framedblocks:framed_double_stairs[facing=north,half=bottom,shape=straight,waterlogged=false]' \
    || fail "the sneaking wrench did not turn the double stairs east -> north (state: $DST_WRENCH2)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / minecraft:diamond_block (item minecraft:diamond_block)" "the sneaking wrench changed the double stairs' camos"
# Break: both camos return beside the double stairs.
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
aim
dst_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $dst_break"
dst_frame_drop=$(echo "$dst_break" | jq -r '.drops["framedblocks:framed_double_stairs"] // 0')
dst_gold_drop=$(echo "$dst_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
dst_diamond_drop=$(echo "$dst_break" | jq -r '.drops["minecraft:diamond_block"] // 0')
[ "$dst_frame_drop" -ge 1 ] || fail "breaking the camo'd double stairs dropped no framed_double_stairs"
[ "$dst_gold_drop" -ge 1 ] || fail "breaking the double stairs dropped no $CAMO"
[ "$dst_diamond_drop" -ge 1 ] || fail "breaking the double stairs dropped no diamond block"
# Controls from the same viewpoint: each part against the single frame of
# its own state (the stairs north-bottom-straight, the upper slab edge
# facing south), and the full cube against both parts together.
ctl command "setblock $FX $FY $FZ framedblocks:framed_stairs[facing=north,half=bottom,shape=straight,waterlogged=false]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the stairs control did not store the camo"
ds_view
ds_counts "$SCRATCH/doublestairs-stairs.png"
DST_GOLD_STAIRS=$DS_GOLD
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 5 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_slab_edge[facing=south,top=true]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ minecraft:diamond_block" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "minecraft:diamond_block (item minecraft:diamond_block)" "the slab edge control did not store the camo"
ds_view
ds_counts "$SCRATCH/doublestairs-edge.png"
DST_CYAN_EDGE=$DS_CYAN
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 5 >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the cube control did not store the camo"
ds_view
ds_counts "$SCRATCH/doublestairs-cube.png"
DST_GOLD_CUBE=$DS_GOLD
dst_close() { # label measured control
    local label=$1 measured=$2 control=$3 diff
    diff=$((measured > control ? measured - control : control - measured))
    [ $((diff * 100)) -le $((control * 25)) ] \
        || fail "the $label count $measured is not within 25% of its single-shape control $control"
}
# The first part cannot be compared for equality: from an above-east view the
# second part legitimately hides part of the stairs (its south half), as the
# double slope slice also measured. What is provable is that it still draws a
# substantial cut of its own frame (a quarter of the single stairs at least),
# that the second part matches its own control exactly, and that the two
# parts together are the cube.
[ "$DST_GOLD_BOTH" -ge $((DST_GOLD_STAIRS / 4)) ] \
    || fail "the double stairs' first-part gold $DST_GOLD_BOTH is under a quarter of its single-stairs control $DST_GOLD_STAIRS"
dst_close "double stairs second-part cyan" "$DST_CYAN_BOTH" "$DST_CYAN_EDGE"
dst_close "double stairs two-part union" "$((DST_GOLD_BOTH + DST_CYAN_BOTH))" "$DST_GOLD_CUBE"
# The split is real: both camo colours are present and the first part's cut
# is not the whole cube (a stairs is three quarters of the east face, the
# slab edge the remaining quarter).
[ "$DST_GOLD_BOTH" -lt "$DST_GOLD_CUBE" ] \
    || fail "the double stairs' first-part gold read at cube level ($DST_GOLD_BOTH vs cube $DST_GOLD_CUBE), so it is not cut to its part"
if [ "$SELFTEST_DOUBLESTAIRS" = 1 ]; then
    echo "== SELFTEST_DOUBLESTAIRS: the double stairs' second-part cyan must stay below its first-part gold (selftest: must fail) =="
    [ "$DST_CYAN_BOTH" -le "$DST_GOLD_BOTH" ] \
        || fail "selftest: the split was asserted the other way (gold=$DST_GOLD_BOTH cyan=$DST_CYAN_BOTH) (selftest: must fail)"
fi
# Placement: the stairs template's own getStateForPlacement
# (FramedDoubleStairsBlock.java:46-59 is StairBlock's rule). Up-face leg:
# facing is the placer's horizontal direction, half bottom.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_double_stairs 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_double_stairs 1 >/dev/null
dst_place1_before=$(count_item framedblocks:framed_double_stairs)
# The tp must be a verified position: a bare `ctl tp` left the player at the
# previous east viewpoint in run 49999897475 and the placed facing read west.
ctl command "teleport @s $PX $PY $PZ" >/dev/null
ctl wait 20 >/dev/null
DST_PLACE1_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  up-face placement viewpoint player: $DST_PLACE1_POS"
[ "$DST_PLACE1_POS" = "[100,200,102]" ] || fail "the up-face placement viewpoint teleport never verified (pos $DST_PLACE1_POS)"
# The click packet carries the rotation the player had before `interact`'s own
# aim (measured: the up-face placement took the east viewpoint's yaw, west),
# so the view is set explicitly and settles first.
ctl look-at 100.5 200.5 100.5 >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_double_stairs
ctl wait 5 >/dev/null
dst_place1=$(ctl interact 100 199 100 up)
echo "  double stairs placement (up face) interact: $dst_place1"
ctl wait 20 >/dev/null
DST_PLACED1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed double stairs state: $DST_PLACED1"
case "$DST_PLACED1" in
    *'facing=north'*'half=bottom'*) ;;
    *) fail "placing the double stairs on an up face did not take facing=north half=bottom (state: $DST_PLACED1)" ;;
esac
[ "$(count_item framedblocks:framed_double_stairs)" -eq $((dst_place1_before - 1)) ] || fail "placing the double stairs on the up face did not consume one"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the player-placed double stairs has no block entity"
# East-face leg: facing from the placer (west, looking at the stone). The
# ctl aim ray lands a hair above the face centre (the 0.99 aim fraction), so
# the vanilla half rule (clickY - posY > .5 -> top) reads TOP; the exact half
# at the 0.5 boundary is the harness's knife edge, not asserted.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock 99 200 100 minecraft:stone" >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_double_stairs 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_double_stairs 1 >/dev/null
dst_place2_before=$(count_item framedblocks:framed_double_stairs)
ctl command "teleport @s 102 200 100.5" >/dev/null
ctl wait 20 >/dev/null
DST_PLACE2_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  east-face placement viewpoint player: $DST_PLACE2_POS"
[ "$DST_PLACE2_POS" = "[102,200,100]" ] || fail "the east-face placement viewpoint teleport never verified (pos $DST_PLACE2_POS)"
ctl look-at 100.0 200.25 100.5 >/dev/null
ctl wait 20 >/dev/null
select_item framedblocks:framed_double_stairs
ctl wait 5 >/dev/null
dst_place2=$(ctl interact 99 200 100 east)
echo "  double stairs placement (east face) interact: $dst_place2"
ctl wait 20 >/dev/null
DST_PLACED2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  placed framed double stairs state: $DST_PLACED2"
case "$DST_PLACED2" in
    *'facing=west'*'half=top'*) ;;
    *) fail "placing the double stairs against an east face did not take facing=west half=top (state: $DST_PLACED2)" ;;
esac
[ "$(count_item framedblocks:framed_double_stairs)" -eq $((dst_place2_before - 1)) ] || fail "placing the double stairs against the east face did not consume one"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the east-face-placed double stairs has no block entity"
ctl command "setblock 99 200 100 air" >/dev/null
ctl wait 10 >/dev/null
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 42. the framed vertical double stairs wears a camo on each part =="
# The block is `FramedVerticalDoubleStairsBlock` (FBContent.java:204): a
# vertical stairs (part one, the frame's own facing + stairs_type) over its
# complement (part two: a corner pillar for VERTICAL, a half stairs for the
# FWD/CCW types, the opposite vertical stairs for BOTH -
# FramedVerticalDoubleStairsBlock.calculateParts:40-88). The two parts are
# camo sources, not a partition. Its own shape is the full cube.
#
# The recipe leg comes first: its jar recipe
# (framed_vertical_double_stairs.json, "SE" of one vertical stairs and one
# corner pillar -> 1) was blocked until the vertical stairs shipped (0.2.31).
#
# This phase uses stairs_type=top_fwd facing north, whose parts are
#   first  = vertical stairs top_fwd north = [0,0,0]-[8,16,16] (west half)
#            + [8,0,0]-[16,8,8] (north-east low quarter);
#   second = vertical half stairs top, horizontal facing south =
#            [0,8,8]-[16,16,16] + [8,8,0]-[16,16,8] (the whole upper half).
# The band split is the crosshair: ds_view aims at the block centre, so
# screen y 0.50 is the block's own centre plane exactly. The second part is
# the upper half (y >= 8), so its camo must stay mostly above that line -
# only its near lower edge can project below it. Measured on run
# 50145895299 (frame read-open): all drawn cyan sits above the crosshair,
# so the boxes are 0.42-0.58 horizontally and 0.30-0.50 / 0.50-0.70
# vertically.
# A draw that ignored the per-part cut would spread cyan evenly over both
# boxes and fail the 1.4x floor. The first part's visible gold is only a top
# sliver (the second part's top face projects over its lower half, read-open
# on run 50145895299), so the gold counts are printed, not asserted; each
# camo is asserted below the full-cube control with the two together close
# to it.
VDS_STATE_STR='framedblocks:framed_vertical_double_stairs[facing=north,stairs_type=top_fwd]'
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
# Recipe: the jar's framed_vertical_double_stairs.json, one framed vertical
# stairs beside one framed corner pillar ("SE") -> one vertical double stairs.
# The vertical stairs ingredient ships since 0.2.31, so the recipe is no longer
# blocked. The crafting table is still at (101,200,102).
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed vertical double stairs recipe"
ctl give framedblocks:framed_vertical_stairs 1 >/dev/null
ctl give framedblocks:framed_corner_pillar 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_vertical_stairs 1 >/dev/null
wait_item framedblocks:framed_corner_pillar 1 >/dev/null
vds_craft_before=$(count_item framedblocks:framed_vertical_double_stairs)
fill_grid framedblocks:framed_vertical_stairs 100
fill_grid framedblocks:framed_corner_pillar 101
echo "  framed vertical double stairs grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_vertical_double_stairs 1" ] || fail "the framed vertical double stairs recipe (vertical stairs + corner pillar) did not give 1 framed_vertical_double_stairs"
if [ "${SELFTEST_VERTICALDOUBLESTAIRS_RECIPE:-0}" = 1 ]; then
    echo "== SELFTEST_VERTICALDOUBLESTAIRS_RECIPE: the grid was asserted to give a framed vertical stairs, not the double stairs (selftest: must fail) =="
    [ "$(result_stack)" = "framedblocks:framed_vertical_stairs 1" ] || fail "selftest: the grid gave '$(result_stack)', not the asserted framed_vertical_stairs 1 (selftest: must fail)"
fi
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
[ "$(count_item framedblocks:framed_vertical_stairs)" -eq 0 ] || fail "the framed vertical double stairs recipe did not consume the framed vertical stairs"
[ "$(count_item framedblocks:framed_corner_pillar)" -eq 0 ] || fail "the framed vertical double stairs recipe did not consume the framed corner pillar"
[ "$(count_item framedblocks:framed_vertical_double_stairs)" -eq $((vds_craft_before + 1)) ] || fail "the framed vertical double stairs recipe did not give exactly 1 vertical double stairs"
ctl close >/dev/null
ctl wait 5 >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $VDS_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
VDS_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed vertical double stairs state: $VDS_STATE"
frame_is "$VDS_STATE_STR" || fail "the placed framed vertical double stairs is not the north top_fwd state (state: $VDS_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the framed vertical double stairs has no block entity"
ctl give "$CAMO" 2 >/dev/null
ctl give minecraft:diamond_block 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
wait_item minecraft:diamond_block 1 >/dev/null
# Up face first: `ctl interact` aims its own ray at 99% of the face centre,
# not at the crosshair, so the hit is [8,16,8+eps]. The first part's west
# half (x <= 8) holds it, so the gold goes to slot one - deterministic, the
# x coordinate is exactly the block centre.
ctl command "teleport @s 100.5 200 102" >/dev/null
ctl wait 20 >/dev/null
VDS_UP_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  up-face viewpoint player: $VDS_UP_POS"
[ "$VDS_UP_POS" = "[100,200,102]" ] || fail "the up-face viewpoint teleport never verified (pos $VDS_UP_POS)"
select_item "$CAMO"
ctl wait 5 >/dev/null
vds_gold_before=$(count_item "$CAMO")
vds_up=$(ctl interact "$FX" "$FY" "$FZ" up)
echo "  vertical double stairs up-face interact: $vds_up"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((vds_gold_before - 1)) ] || fail "applying the camo to the vertical double stairs' first part did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / none" "the up-face click did not store the gold camo on the first part"
# North face from close to it and east of it: the 0.5%-inside target is
# pulled toward the eye, so the hit crosses the face at local
# [8 + dx*(1-t), 8 + dy*(1-t)] with dx=1.0, dy=1.12 blocks and
# 1-t = 0.005/0.3 ~ 0.017: about [8.3, 8.3] texels. That is in the second
# part's upper north-east quarter and outside the first part's west half
# (x > 8) and low quarter (y > 8). The exact frac (0.99, or lower) does not
# matter: every accepted aim from this viewpoint lands past the boundary.
ctl command "teleport @s 101.5 200 99.7" >/dev/null
ctl wait 20 >/dev/null
VDS_NORTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  north viewpoint player: $VDS_NORTH_POS"
[ "$VDS_NORTH_POS" = "[101,200,99]" ] || fail "the north viewpoint teleport never verified (pos $VDS_NORTH_POS)"
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
vds_diamond_before=$(count_item minecraft:diamond_block)
vds_north=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  vertical double stairs north interact: $vds_north"
ctl wait 10 >/dev/null
[ "$(count_item minecraft:diamond_block)" -eq $((vds_diamond_before - 1)) ] || fail "applying the camo to the vertical double stairs' second part did not consume one diamond block"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / minecraft:diamond_block (item minecraft:diamond_block)" "the north click did not store the diamond camo on the second part"
ds_view
ds_counts "$SCRATCH/verticaldoublestairs-both.png"
VDS_GOLD_BOTH=$DS_GOLD
VDS_CYAN_BOTH=$DS_CYAN
[ "$VDS_GOLD_BOTH" -ge 200 ] || fail "the vertical double stairs' first-part camo drew almost no gold from the east ($VDS_GOLD_BOTH)"
[ "$VDS_CYAN_BOTH" -ge 200 ] || fail "the vertical double stairs' second-part camo drew almost no cyan from the east ($VDS_CYAN_BOTH)"
VDS_BOTH=$SCRATCH/verticaldoublestairs-both.png
VDS_CYAN_TOP=$(count_in_box "$VDS_BOTH" cyan 0.42 0.30 0.58 0.50)
VDS_CYAN_BOTTOM=$(count_in_box "$VDS_BOTH" cyan 0.42 0.50 0.58 0.70)
VDS_GOLD_TOP=$(count_in_box "$VDS_BOTH" gold 0.42 0.30 0.58 0.50)
VDS_GOLD_BOTTOM=$(count_in_box "$VDS_BOTH" gold 0.42 0.50 0.58 0.70)
echo "  upper band: gold=$VDS_GOLD_TOP cyan=$VDS_CYAN_TOP; lower band: gold=$VDS_GOLD_BOTTOM cyan=$VDS_CYAN_BOTTOM"
[ $((VDS_CYAN_TOP * 10)) -ge $((VDS_CYAN_BOTTOM * 14)) ] \
    || fail "the second part's cyan is not concentrated above the block centre (upper $VDS_CYAN_TOP, lower $VDS_CYAN_BOTTOM)"
# Wrench: turn the facing (PRIMARY) without touching either camo, then the
# sneaking click back (this port's sneak is the counter-clockwise spin).
ctl command "teleport @s 100.8 200 98" >/dev/null
ctl wait 20 >/dev/null
ctl look-at 100.5 200.5 100.0 >/dev/null
ctl wait 10 >/dev/null
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
ctl wait 5 >/dev/null
vds_wrench1=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  vertical double stairs wrench click 1: $vds_wrench1"
ctl wait 20 >/dev/null
VDS_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after wrench click 1: $VDS_WRENCH1"
frame_is 'framedblocks:framed_vertical_double_stairs[facing=east,stairs_type=top_fwd]' \
    || fail "the wrench did not turn the vertical double stairs north -> east (state: $VDS_WRENCH1)"
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
vds_wrench2=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  vertical double stairs wrench click 2 (sneaking): $vds_wrench2"
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
VDS_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after wrench click 2: $VDS_WRENCH2"
frame_is 'framedblocks:framed_vertical_double_stairs[facing=north,stairs_type=top_fwd]' \
    || fail "the sneaking wrench did not turn the vertical double stairs east -> north (state: $VDS_WRENCH2)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / minecraft:diamond_block (item minecraft:diamond_block)" "the wrench legs changed the vertical double stairs' camos"
# Break: both camos return beside the frame.
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
aim
vds_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $vds_break"
vds_frame_drop=$(echo "$vds_break" | jq -r '.drops["framedblocks:framed_vertical_double_stairs"] // 0')
vds_gold_drop=$(echo "$vds_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
vds_diamond_drop=$(echo "$vds_break" | jq -r '.drops["minecraft:diamond_block"] // 0')
[ "$vds_frame_drop" -ge 1 ] || fail "breaking the camo'd vertical double stairs dropped no framed_vertical_double_stairs"
[ "$vds_gold_drop" -ge 1 ] || fail "breaking the vertical double stairs dropped no $CAMO"
[ "$vds_diamond_drop" -ge 1 ] || fail "breaking the vertical double stairs dropped no diamond block"
# Full-cube control from the same viewpoint.
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the cube control did not store the camo"
ds_view
ds_counts "$SCRATCH/verticaldoublestairs-cube.png"
VDS_GOLD_CUBE=$DS_GOLD
[ "$VDS_GOLD_BOTH" -lt "$VDS_GOLD_CUBE" ] || fail "the first-part gold read at cube level ($VDS_GOLD_BOTH vs $VDS_GOLD_CUBE), so it is not cut to its part"
[ "$VDS_CYAN_BOTH" -lt "$VDS_GOLD_CUBE" ] || fail "the second-part cyan read at cube level ($VDS_CYAN_BOTH vs $VDS_GOLD_CUBE), so it is not cut to its part"
vds_union=$((VDS_GOLD_BOTH + VDS_CYAN_BOTH))
vds_diff=$((vds_union > VDS_GOLD_CUBE ? vds_union - VDS_GOLD_CUBE : VDS_GOLD_CUBE - vds_union))
[ $((vds_diff * 100)) -le $((VDS_GOLD_CUBE * 25)) ] \
    || fail "the two parts together ($vds_union) are not within 25% of the cube control ($VDS_GOLD_CUBE)"
if [ "${SELFTEST_VERTICALDOUBLESTAIRS:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_VERTICALDOUBLESTAIRS ]; then
    echo "== SELFTEST_VERTICALDOUBLESTAIRS: the second part's cyan was asserted to sit in the lower band, not the upper (selftest: must fail) =="
    [ "$VDS_CYAN_TOP" -lt "$VDS_CYAN_BOTTOM" ] \
        || fail "selftest: the upper-band cyan $VDS_CYAN_TOP did not stay below the lower-band $VDS_CYAN_BOTTOM as asserted (selftest: must fail)"
fi
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 43. the framed vertical stairs wears its gold camo cut to its bands, crafted from framed cubes =="
# `FramedVerticalStairsBlock` (FBContent.java:203): the vertical stairs wedge
# (FACING_HOR + STAIRS_TYPE, seven types; VerticalStairsShapes.java:26-51,
# each defined at SOUTH or NORTH and turned to the facing) whose type follows
# its neighbours (updateShape:56-71 feeding getStateFromContext:73-144).
# Wrench = BlockUtils.rotate (facing turn only, camo carrier turns; no
# SECONDARY cycle), camo getter = IFramedBlock's default per side (:503),
# replaced by the port's per-box cut draw as on every frame.
VS_STATE_STR='framedblocks:framed_vertical_stairs[facing=north,stairs_type=top_ccw]'
# Recipe first: the jar's FFF/FF /F -> 4 (F = framed cube), 6 ingredients.
# The inventory is emptied first so the counts below are the whole state.
# The fill is checked slot by slot: under hosted load a right-click can land
# late, and one doubled slot would leave the pattern complete but an extra
# ingredient behind (measured: 6 slots holding 7 cubes on run 50293893925).
fill_grid_checked() { # item slot...
    local item=$1 slot n attempt
    shift
    local from
    from=$(menu_slot "$item")
    [ "$from" -ge 0 ] || fail "$item never reached the crafting menu"
    ctl click-slot "$from" >/dev/null
    ctl wait 5 >/dev/null
    for slot in "$@"; do
        n=0
        for attempt in 1 2 3 4 5 6; do
            n=$(ctl screen | jq -r --argjson s "$slot" \
                '[.slots[] | select(.slot == $s) | (.count // 0)] | add // 0')
            [ "$n" = 1 ] && break
            [ "$n" = 0 ] || fail "the grid slot $slot holds $n $item, not one"
            ctl click-slot "$slot" right >/dev/null
            ctl wait 5 >/dev/null
        done
        [ "$n" = 1 ] || fail "the grid slot $slot never held one $item"
    done
}
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed vertical stairs recipe"
vs_cubes_before=$(count_item framedblocks:framed_cube)
vs_stairs_before=$(count_item framedblocks:framed_vertical_stairs)
ctl give framedblocks:framed_cube 6 >/dev/null
ctl wait 10 >/dev/null
vs_cubes_given=$(wait_item framedblocks:framed_cube 6)
echo "  framed cubes: before=$vs_cubes_before after the give=$vs_cubes_given"
fill_grid_checked framedblocks:framed_cube 100 101 102 103 104 106
return_cursor
vs_grid_before=$(ctl screen | jq -r '[.slots[] | select(.slot >= 100 and .slot <= 108 and .item == "framedblocks:framed_cube")] | length')
echo "  framed vertical stairs grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_vertical_stairs 4" ] || fail "the framed vertical stairs recipe (FFF/FF /F) did not give 4 framed_vertical_stairs"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
vs_grid_left=$(ctl screen | jq -r '[.slots[] | select(.slot >= 100 and .slot <= 108 and .item != null)] | length')
vs_cubes_after=$(count_item framedblocks:framed_cube)
vs_stairs_after=$(count_item framedblocks:framed_vertical_stairs)
echo "  grid slots filled after the craft: $vs_grid_left; framed cubes after: $vs_cubes_after (before $vs_cubes_before); framed vertical stairs: $vs_stairs_before -> $vs_stairs_after"
[ "$vs_grid_before" = 6 ] || fail "the crafting grid held $vs_grid_before framed cubes, not 6"
[ "$vs_grid_left" = 0 ] || fail "the framed vertical stairs craft left $vs_grid_left grid slot(s) filled"
[ "$vs_stairs_after" -eq $((vs_stairs_before + 4)) ] || fail "the crafted framed vertical stairs never reached the inventory ($vs_stairs_before -> $vs_stairs_after)"
ctl close >/dev/null
ctl wait 5 >/dev/null
# Place by exact state, prove the block entity exists, then apply gold by a
# survival right click on the solid north face (the top_ccw wedge's north
# half is full height there, so the ray cannot graze an edge).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $VS_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
VS_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed vertical stairs state: $VS_STATE"
frame_is "$VS_STATE_STR" || fail "the placed framed vertical stairs is not the north top_ccw state (state: $VS_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed vertical stairs has no block entity"
ctl give "$CAMO" 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
ctl command "teleport @s 100.5 200 98" >/dev/null
ctl wait 20 >/dev/null
VS_NORTH_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  north viewpoint player: $VS_NORTH_POS"
[ "$VS_NORTH_POS" = "[100,200,98]" ] || fail "the north viewpoint teleport never verified (pos $VS_NORTH_POS)"
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
vs_gold_before=$(count_item "$CAMO")
vs_click=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  vertical stairs interact: $vs_click"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((vs_gold_before - 1)) ] || fail "applying the camo to the framed vertical stairs did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the framed vertical stairs did not store the applied camo"
# Wrench: the facing turn in both spins (BlockUtils.rotate), the camo kept.
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
ctl wait 5 >/dev/null
vs_wrench1=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  vertical stairs wrench click 1: $vs_wrench1"
ctl wait 20 >/dev/null
VS_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after wrench click 1: $VS_WRENCH1"
frame_is 'framedblocks:framed_vertical_stairs[facing=east,stairs_type=top_ccw]' || fail "the wrench did not turn the vertical stairs north -> east (state: $VS_WRENCH1)"
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
vs_wrench2=$(ctl interact "$FX" "$FY" "$FZ" north)
echo "  vertical stairs wrench click 2 (sneaking): $vs_wrench2"
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
VS_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after wrench click 2: $VS_WRENCH2"
frame_is 'framedblocks:framed_vertical_stairs[facing=north,stairs_type=top_ccw]' || fail "the sneaking wrench did not turn the vertical stairs east -> north (state: $VS_WRENCH2)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the wrench legs changed the vertical stairs' camo"
# The neighbour-derived type, read back parsed after each block update: a
# vanilla stairs in front (north) facing west (north's counter-clockwise)
# with its bottom half raises the top corner (TOP_FWD); clearing it returns
# VERTICAL; a left (west) stairs facing north raises the counter-clockwise
# corner (TOP_CCW); and a framed vertical stairs above suppresses the top
# corner.
ctl command "setblock $FX $FY $FZ framedblocks:framed_vertical_stairs[facing=north,stairs_type=vertical]" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $((FZ - 1)) minecraft:oak_stairs[facing=west,half=bottom]" >/dev/null
ctl wait 20 >/dev/null
VS_CTX_FRONT=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after a front west-facing bottom stairs: $VS_CTX_FRONT"
frame_is 'framedblocks:framed_vertical_stairs[facing=north,stairs_type=top_fwd]' || fail "the front stairs did not derive top_fwd (state: $VS_CTX_FRONT)"
ctl command "setblock $FX $FY $((FZ - 1)) air" >/dev/null
ctl wait 20 >/dev/null
VS_CTX_CLEAR=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after clearing the front: $VS_CTX_CLEAR"
frame_is 'framedblocks:framed_vertical_stairs[facing=north,stairs_type=vertical]' || fail "the cleared front did not return to vertical (state: $VS_CTX_CLEAR)"
ctl command "setblock $((FX - 1)) $FY $FZ minecraft:oak_stairs[facing=north,half=bottom]" >/dev/null
ctl wait 20 >/dev/null
VS_CTX_LEFT=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after a left north-facing bottom stairs: $VS_CTX_LEFT"
frame_is 'framedblocks:framed_vertical_stairs[facing=north,stairs_type=top_ccw]' || fail "the left stairs did not derive top_ccw (state: $VS_CTX_LEFT)"
ctl command "setblock $FX $((FY + 1)) $FZ framedblocks:framed_vertical_stairs[facing=south]" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $((FX - 1)) $FY $FZ minecraft:oak_stairs[facing=north,half=bottom]" >/dev/null
ctl wait 20 >/dev/null
VS_CTX_ABOVE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after a vertical stairs above (left re-triggered): $VS_CTX_ABOVE"
frame_is 'framedblocks:framed_vertical_stairs[facing=north,stairs_type=vertical]' || fail "a vertical stairs above did not suppress the top corner (state: $VS_CTX_ABOVE)"
ctl command "setblock $FX $((FY + 1)) $FZ air" >/dev/null
ctl command "setblock $((FX - 1)) $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
# The bands from the east: top_ccw north is the full north half (image right,
# looking west: right is north) and only the low south half (image left) -
# so the upper-south band must stay mostly empty while the upper-north band is
# drawn. The plain gold cube from the same viewpoint is the control that the
# bands themselves are real. The lower boxes are not asserted: from this
# eye-height view the whole block projects into the upper half (measured
# lower-band south/north = 0/0 on run 50418011711), so a lower-band count
# cannot discriminate and an assertion on it could never fail.
ctl command "setblock $FX $FY $FZ $VS_STATE_STR" >/dev/null
ctl wait 10 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the band-leg vertical stairs did not store the camo"
ds_view
ds_counts "$SCRATCH/vstairs-bands.png"
VS_GOLD=$DS_GOLD
[ "$VS_GOLD" -ge 200 ] || fail "the framed vertical stairs' camo drew almost no gold from the east ($VS_GOLD)"
VS_UP_LEFT=$(count_in_box "$SCRATCH/vstairs-bands.png" gold 0.42 0.30 0.50 0.50)
VS_UP_RIGHT=$(count_in_box "$SCRATCH/vstairs-bands.png" gold 0.50 0.30 0.58 0.50)
echo "  upper band: south=$VS_UP_LEFT north=$VS_UP_RIGHT"
[ "$VS_UP_RIGHT" -ge 200 ] || fail "the upper-north band drew almost no gold ($VS_UP_RIGHT)"
[ $((VS_UP_LEFT * 2)) -le "$VS_UP_RIGHT" ] || fail "the upper-south band drew gold ($VS_UP_LEFT vs upper-north $VS_UP_RIGHT), so the camo is not cut to the top_ccw wedge"
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the cube control did not store the camo"
ds_view
ds_counts "$SCRATCH/vstairs-cube.png"
VS_CUBE_GOLD=$DS_GOLD
VS_CUBE_UP_LEFT=$(count_in_box "$SCRATCH/vstairs-cube.png" gold 0.42 0.30 0.50 0.50)
VS_CUBE_UP_RIGHT=$(count_in_box "$SCRATCH/vstairs-cube.png" gold 0.50 0.30 0.58 0.50)
echo "  cube control: gold=$VS_CUBE_GOLD upper-south=$VS_CUBE_UP_LEFT upper-north=$VS_CUBE_UP_RIGHT"
[ "$VS_CUBE_UP_LEFT" -ge $((VS_UP_LEFT * 2 + 100)) ] || fail "the cube control's upper-south band ($VS_CUBE_UP_LEFT) is not well above the wedge's ($VS_UP_LEFT)"
[ "$VS_GOLD" -lt "$VS_CUBE_GOLD" ] || fail "the vertical stairs' gold ($VS_GOLD) is not below the cube's ($VS_CUBE_GOLD), so its camo is not cut"
if [ "${SELFTEST_VERTICALSTAIRS:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_VERTICALSTAIRS ]; then
    echo "== SELFTEST_VERTICALSTAIRS: the upper-south band was asserted to reach half the upper-north band's gold (it does not: the top_ccw cut leaves it empty) =="
    [ $((VS_UP_LEFT * 2)) -ge "$VS_UP_RIGHT" ] || fail "selftest: the upper-south band $VS_UP_LEFT did not reach half the upper-north band $VS_UP_RIGHT as asserted (selftest: must fail)"
fi
# Break: the frame and the stored camo return together.
ctl command "setblock $FX $FY $FZ $VS_STATE_STR" >/dev/null
ctl wait 10 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg vertical stairs did not store the camo"
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
VS_BREAK_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg viewpoint player: $VS_BREAK_POS"
[ "$VS_BREAK_POS" = "[100,200,102]" ] || fail "the break-leg viewpoint teleport never verified (pos $VS_BREAK_POS)"
aim
vs_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $vs_break"
vs_frame_drop=$(echo "$vs_break" | jq -r '.drops["framedblocks:framed_vertical_stairs"] // 0')
vs_camo_drop=$(echo "$vs_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$vs_frame_drop" -ge 1 ] || fail "breaking the camo'd framed vertical stairs dropped no framed_vertical_stairs"
[ "$vs_camo_drop" -ge 1 ] || fail "breaking the framed vertical stairs dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 44. the framed centered panel wears its gold camo as a centred band, and panel plus hammer craft it (and back) =="
# `FramedCenteredPanelBlock` (FBContent): the 8-texel panel centred in the
# block (CenteredPanelShapes.java:19-21: Block.box(0,0,4,16,16,12) for NORTH,
# Block.box(4,0,0,12,16,16) for EAST) on the two-value FACING_NE property
# (FramedProperties.java:13), placed facing the placer's horizontal direction
# with SOUTH/WEST flipped to their opposite. Wrench = state.cycle(FACING_NE),
# the camo carrier notified (the mode default); camo getter = IFramedBlock's
# default per side, replaced by the port's per-box cut draw as on every frame.
CP_STATE_STR='framedblocks:framed_centered_panel[facing=north]'
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the centered panel recipes"
# Forward: framed panel + framed hammer -> framed centered panel (1), both
# ingredients consumed (the jar's shapeless recipe, 10.6.3).
ctl give framedblocks:framed_panel 1 >/dev/null
ctl give framedblocks:framed_hammer 1 >/dev/null
ctl wait 10 >/dev/null
cp_panels_before=$(count_item framedblocks:framed_panel)
cp_centered_before=$(count_item framedblocks:framed_centered_panel)
fill_grid_checked framedblocks:framed_panel 100
fill_grid_checked framedblocks:framed_hammer 101
return_cursor
echo "  centered panel grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_centered_panel 1" ] || fail "the centered panel recipe (framed panel + framed hammer) did not give 1 framed_centered_panel"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
cp_panels_after=$(count_item framedblocks:framed_panel)
cp_hammer_after=$(count_item framedblocks:framed_hammer)
cp_centered_after=$(count_item framedblocks:framed_centered_panel)
echo "  framed panel $cp_panels_before -> $cp_panels_after; hammer left: $cp_hammer_after; centered panel $cp_centered_before -> $cp_centered_after"
[ "$cp_panels_after" = 0 ] || fail "the centered panel recipe did not consume its framed panel"
[ "$cp_hammer_after" = 0 ] || fail "the centered panel recipe did not consume its framed hammer"
[ "$cp_centered_after" -eq $((cp_centered_before + 1)) ] || fail "the crafted centered panel never reached the inventory ($cp_centered_before -> $cp_centered_after)"
# Back: framed centered panel + framed hammer -> framed panel (1), both
# consumed (the jar's reverse shapeless recipe).
ctl give framedblocks:framed_hammer 1 >/dev/null
ctl wait 10 >/dev/null
fill_grid_checked framedblocks:framed_centered_panel 100
fill_grid_checked framedblocks:framed_hammer 101
return_cursor
echo "  framed panel back grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_panel 1" ] || fail "the centered panel reverse recipe (centered panel + hammer) did not give 1 framed_panel"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
cp_centered_back=$(count_item framedblocks:framed_centered_panel)
cp_hammer_back=$(count_item framedblocks:framed_hammer)
cp_panels_back=$(count_item framedblocks:framed_panel)
echo "  after the reverse craft: centered panel=$cp_centered_back hammer=$cp_hammer_back framed panel=$cp_panels_back"
[ "$cp_centered_back" = 0 ] || fail "the reverse recipe did not consume the centered panel"
[ "$cp_hammer_back" = 0 ] || fail "the reverse recipe did not consume its framed hammer"
[ "$cp_panels_back" = 1 ] || fail "the reverse recipe did not give back the framed panel"
ctl close >/dev/null
ctl wait 5 >/dev/null
# Place by exact state, prove the block entity exists, then apply gold by a
# survival right click on the south face (the centred band's south face spans
# the full width and height there, so the ray cannot graze an edge).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $CP_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
CP_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed centered panel state: $CP_STATE"
frame_is "$CP_STATE_STR" || fail "the placed framed centered panel is not the north state (state: $CP_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed centered panel has no block entity"
ctl give "$CAMO" 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
cp_gold_before=$(count_item "$CAMO")
cp_click=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  centered panel interact: $cp_click"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((cp_gold_before - 1)) ] || fail "applying the camo to the framed centered panel did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the framed centered panel did not store the applied camo"
# Wrench: FACING_NE cycles north <-> east in both spins (state.cycle), the
# camo kept (shouldNotifyBlockEntityOfWrenchRotation is the mode default).
ctl give framedblocks:framed_wrench 1 >/dev/null
ctl wait 10 >/dev/null
wait_item framedblocks:framed_wrench 1 >/dev/null
select_item framedblocks:framed_wrench
ctl wait 5 >/dev/null
cp_wrench1=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  centered panel wrench click 1: $cp_wrench1"
ctl wait 20 >/dev/null
CP_WRENCH1=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after wrench click 1: $CP_WRENCH1"
frame_is 'framedblocks:framed_centered_panel[facing=east]' || fail "the wrench did not turn the centered panel north -> east (state: $CP_WRENCH1)"
ctl key shift down >/dev/null
ctl wait 10 >/dev/null
cp_wrench2=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  centered panel wrench click 2 (sneaking): $cp_wrench2"
ctl wait 20 >/dev/null
ctl key shift up >/dev/null
ctl wait 5 >/dev/null
CP_WRENCH2=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  after wrench click 2: $CP_WRENCH2"
frame_is 'framedblocks:framed_centered_panel[facing=north]' || fail "the sneaking wrench did not turn the centered panel east -> north (state: $CP_WRENCH2)"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the wrench legs changed the centered panel's camo"
# From the east (looking west: image right is north) the centred band (z 4..12)
# must fill both image halves, while the framed panel's north-half band
# (z 0..8) fills only the north half; the plain cube is the un-cut reference.
ctl command "setblock $FX $FY $FZ $CP_STATE_STR" >/dev/null
ctl wait 10 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the band-leg centered panel did not store the camo"
ds_view
ds_counts "$SCRATCH/centered-band.png"
CP_GOLD=$DS_GOLD
CP_LEFT=$(count_in_box "$SCRATCH/centered-band.png" gold 0.42 0.30 0.50 0.70)
CP_RIGHT=$(count_in_box "$SCRATCH/centered-band.png" gold 0.50 0.30 0.58 0.70)
echo "  centered band from the east: gold=$CP_GOLD south-half=$CP_LEFT north-half=$CP_RIGHT"
[ "$CP_GOLD" -ge 200 ] || fail "the framed centered panel's camo drew almost no gold from the east ($CP_GOLD)"
[ $((CP_LEFT * 2)) -ge "$CP_RIGHT" ] || fail "the centered panel's south half ($CP_LEFT) is far below its north half ($CP_RIGHT), so the band is not centred"
[ $((CP_RIGHT * 2)) -ge "$CP_LEFT" ] || fail "the centered panel's north half ($CP_RIGHT) is far below its south half ($CP_LEFT), so the band is not centred"
ctl command "setblock $FX $FY $FZ framedblocks:framed_panel[facing=north]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the framed panel control did not store the camo"
ds_view
ds_counts "$SCRATCH/centered-panel-control.png"
P_GOLD=$DS_GOLD
P_LEFT=$(count_in_box "$SCRATCH/centered-panel-control.png" gold 0.42 0.30 0.50 0.70)
P_RIGHT=$(count_in_box "$SCRATCH/centered-panel-control.png" gold 0.50 0.30 0.58 0.70)
echo "  framed panel control from the east: gold=$P_GOLD south-half=$P_LEFT north-half=$P_RIGHT"
[ "$P_RIGHT" -ge 200 ] || fail "the framed panel control drew almost no gold in its north half ($P_RIGHT)"
[ $((P_LEFT * 4)) -le "$P_RIGHT" ] || fail "the framed panel control's south half ($P_LEFT) is not far below its north half ($P_RIGHT), so it is not the north-half reference"
ctl command "setblock $FX $FY $FZ framedblocks:framed_cube" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
ds_view
ds_counts "$SCRATCH/centered-cube.png"
CUBE_GOLD=$DS_GOLD
echo "  cube control from the east: gold=$CUBE_GOLD"
[ "$CP_GOLD" -lt "$CUBE_GOLD" ] || fail "the centered panel's gold ($CP_GOLD) is not below the cube's ($CUBE_GOLD), so its camo is not cut"
[ "$P_GOLD" -lt "$CUBE_GOLD" ] || fail "the framed panel's gold ($P_GOLD) is not below the cube's ($CUBE_GOLD)"
if [ "${SELFTEST_CENTEREDPANEL:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_CENTEREDPANEL ]; then
    echo "== SELFTEST_CENTEREDPANEL: the centered panel's south half was asserted to fall below half its north half (it does not: the band is centred) =="
    [ $((CP_LEFT * 2)) -lt "$CP_RIGHT" ] || fail "selftest: the centered panel's south half $CP_LEFT did not fall below half its north half $CP_RIGHT as asserted (selftest: must fail)"
fi
# Break: the frame and the stored camo return together.
ctl command "setblock $FX $FY $FZ $CP_STATE_STR" >/dev/null
ctl wait 10 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg centered panel did not store the camo"
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
CP_BREAK_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg viewpoint player: $CP_BREAK_POS"
[ "$CP_BREAK_POS" = "[100,200,102]" ] || fail "the break-leg viewpoint teleport never verified (pos $CP_BREAK_POS)"
aim
cp_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $cp_break"
cp_frame_drop=$(echo "$cp_break" | jq -r '.drops["framedblocks:framed_centered_panel"] // 0')
cp_camo_drop=$(echo "$cp_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$cp_frame_drop" -ge 1 ] || fail "breaking the camo'd framed centered panel dropped no framed_centered_panel"
[ "$cp_camo_drop" -ge 1 ] || fail "breaking the framed centered panel dropped no $CAMO"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 45. the framed centered slab wears its gold camo as a vertically centred band, and slab plus hammer craft it (and back) =="
# `FramedCenteredSlabBlock` (FBContent): the horizontal slab centred
# vertically (BlockType.java:274: Block.box(0, 4, 0, 16, 12, 16)), no state
# properties at all (so the wrench has nothing to cycle), camo getter =
# IFramedBlock's default per side, replaced by the port's per-box cut draw as
# on every frame.
CS_STATE_STR='framedblocks:framed_centered_slab'
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the centered slab recipes"
# Forward: framed slab + framed hammer -> framed centered slab (1), both
# ingredients consumed (the jar's shapeless recipe, 10.6.3).
ctl give framedblocks:framed_slab 1 >/dev/null
ctl give framedblocks:framed_hammer 1 >/dev/null
ctl wait 10 >/dev/null
cs_slabs_before=$(count_item framedblocks:framed_slab)
cs_centered_before=$(count_item framedblocks:framed_centered_slab)
fill_grid_checked framedblocks:framed_slab 100
fill_grid_checked framedblocks:framed_hammer 101
return_cursor
echo "  centered slab grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_centered_slab 1" ] || fail "the centered slab recipe (framed slab + framed hammer) did not give 1 framed_centered_slab"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
cs_slabs_after=$(count_item framedblocks:framed_slab)
cs_hammer_after=$(count_item framedblocks:framed_hammer)
cs_centered_after=$(count_item framedblocks:framed_centered_slab)
echo "  framed slab $cs_slabs_before -> $cs_slabs_after; hammer left: $cs_hammer_after; centered slab $cs_centered_before -> $cs_centered_after"
[ "$cs_slabs_after" = 0 ] || fail "the centered slab recipe did not consume its framed slab"
[ "$cs_hammer_after" = 0 ] || fail "the centered slab recipe did not consume its framed hammer"
[ "$cs_centered_after" -eq $((cs_centered_before + 1)) ] || fail "the crafted centered slab never reached the inventory ($cs_centered_before -> $cs_centered_after)"
# Back: framed centered slab + framed hammer -> framed slab (1), both
# consumed (the jar's reverse shapeless recipe).
ctl give framedblocks:framed_hammer 1 >/dev/null
ctl wait 10 >/dev/null
fill_grid_checked framedblocks:framed_centered_slab 100
fill_grid_checked framedblocks:framed_hammer 101
return_cursor
echo "  framed slab back grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_slab 1" ] || fail "the centered slab reverse recipe (centered slab + hammer) did not give 1 framed_slab"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
cs_centered_back=$(count_item framedblocks:framed_centered_slab)
cs_hammer_back=$(count_item framedblocks:framed_hammer)
cs_slabs_back=$(count_item framedblocks:framed_slab)
echo "  after the reverse craft: centered slab=$cs_centered_back hammer=$cs_hammer_back framed slab=$cs_slabs_back"
[ "$cs_centered_back" = 0 ] || fail "the reverse recipe did not consume the centered slab"
[ "$cs_hammer_back" = 0 ] || fail "the reverse recipe did not consume its framed hammer"
[ "$cs_slabs_back" = 1 ] || fail "the reverse recipe did not give back the framed slab"
ctl close >/dev/null
ctl wait 5 >/dev/null
# Place by exact state (it has no properties), prove the block entity exists,
# then apply gold by a survival right click on the south face.
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $CS_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
CS_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed centered slab state: $CS_STATE"
frame_is "$CS_STATE_STR" || fail "the placed framed centered slab is not the property-less state (state: $CS_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none" "the framed centered slab has no block entity"
ctl give "$CAMO" 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
aim
select_item "$CAMO"
ctl wait 5 >/dev/null
cs_gold_before=$(count_item "$CAMO")
cs_click=$(ctl interact "$FX" "$FY" "$FZ" south)
echo "  centered slab interact: $cs_click"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((cs_gold_before - 1)) ] || fail "applying the camo to the framed centered slab did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO)" "the framed centered slab did not store the applied camo"
# From the east, ds_view aims at the block centre, so image y 0.50 is the
# block's own centre plane. Visible from above, only the TOP face of a camo
# matches `gold` (the side faces are shaded to ~0.25-0.42 and read dark), so
# what is measured is where each shape's top face projects: the centred slab's
# top plane (y=12) sits a quarter block ABOVE the centre plane - wholly above
# the image middle - while the bottom slab's top plane IS the centre plane, so
# its face spans across the middle and reaches well below it. The below box
# starts at 0.55 (row 396), clear of the centred band's near edge and inside
# the bottom slab's face.
ctl command "setblock $FX $FY $FZ $CS_STATE_STR" >/dev/null
ctl wait 10 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the band-leg centered slab did not store the camo"
ds_view
ds_counts "$SCRATCH/centered-slab-band.png"
CS_GOLD=$DS_GOLD
CS_ABOVE=$(count_in_box "$SCRATCH/centered-slab-band.png" gold 0.42 0.30 0.58 0.50)
CS_BELOW=$(count_in_box "$SCRATCH/centered-slab-band.png" gold 0.42 0.55 0.58 0.70)
echo "  centered slab from the east: gold=$CS_GOLD above=$CS_ABOVE below=$CS_BELOW"
[ "$CS_GOLD" -ge 200 ] || fail "the framed centered slab's camo drew almost no gold from the east ($CS_GOLD)"
[ "$CS_ABOVE" -gt 200 ] || fail "the centered slab drew almost no gold above the image middle ($CS_ABOVE)"
# Its top plane is above the centre plane, so the band never reaches below.
[ "$CS_BELOW" = 0 ] || fail "the centered slab drew gold below the image middle ($CS_BELOW), so its band is not confined above the centre plane"
ctl command "setblock $FX $FY $FZ framedblocks:framed_slab[type=bottom]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the bottom-slab control did not store the camo"
ds_view
ds_counts "$SCRATCH/centered-slab-control.png"
SB_GOLD=$DS_GOLD
SB_ABOVE=$(count_in_box "$SCRATCH/centered-slab-control.png" gold 0.42 0.30 0.58 0.50)
SB_BELOW=$(count_in_box "$SCRATCH/centered-slab-control.png" gold 0.42 0.55 0.58 0.70)
echo "  bottom slab control from the east: gold=$SB_GOLD above=$SB_ABOVE below=$SB_BELOW"
[ "$SB_GOLD" -ge 200 ] || fail "the bottom-slab control's camo drew almost no gold from the east ($SB_GOLD)"
# The control's top face is the centre plane itself: it must reach both boxes,
# which is what makes the centred slab's empty below box meaningful.
[ "$SB_ABOVE" -gt 0 ] || fail "the bottom slab drew nothing above the image middle ($SB_ABOVE), so the above box does not separate the shapes"
[ "$SB_BELOW" -gt 200 ] || fail "the bottom slab drew almost no gold below the image middle ($SB_BELOW)"
if [ "${SELFTEST_CENTEREDSLAB:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_CENTEREDSLAB ]; then
    echo "== SELFTEST_CENTEREDSLAB: the centered slab's below count was asserted to reach 200 (it is 0: the band stays above the centre plane) =="
    [ "$CS_BELOW" -gt 200 ] || fail "selftest: the centered slab's below count $CS_BELOW did not reach 200 as asserted (selftest: must fail)"
fi
# Break: the frame and the stored camo return together.
ctl command "setblock $FX $FY $FZ $CS_STATE_STR" >/dev/null
ctl wait 10 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the break-leg centered slab did not store the camo"
ctl command "teleport @s 100.8 200 102" >/dev/null
ctl wait 20 >/dev/null
CS_BREAK_POS=$(ctl state 2>/dev/null | jq -c 'try (.player.block_pos | map(floor)) catch []' 2>/dev/null || echo '[]')
echo "  break-leg viewpoint player: $CS_BREAK_POS"
[ "$CS_BREAK_POS" = "[100,200,102]" ] || fail "the break-leg viewpoint teleport never verified (pos $CS_BREAK_POS)"
aim
cs_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $cs_break"
cs_frame_drop=$(echo "$cs_break" | jq -r '.drops["framedblocks:framed_centered_slab"] // 0')
cs_camo_drop=$(echo "$cs_break" | jq -r --arg i "$CAMO" '.drops[$i] // 0')
[ "$cs_frame_drop" = 1 ] || fail "breaking the camo'd framed centered slab dropped $cs_frame_drop framed_centered_slab, not 1"
[ "$cs_camo_drop" = 1 ] || fail "breaking the framed centered slab dropped $cs_camo_drop $CAMO, not 1"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

echo "== 46. from below, the centered slab's bottom face reaches higher than a top slab's, whose bottom face is the centre plane =="
# `FramedCenteredSlabBlock`'s band is y=4..12 texels about the block's centre
# plane (y=8); `framed_slab[type=top]`'s is y=8..16, so its bottom face IS the
# centre plane. Seen from under the block, the centred slab's bottom face
# (y=4) is nearer the eye and projects a larger square than the top slab's
# (y=8). Corrected premise (recorded, like phase 45's): the bottom face is
# shaded at ~0.3-0.4 brightness (`minecraft_mix_light` has no +Y component
# for a -Y normal), so it can NEVER match the `gold` predicate (r>150 at
# most 255*0.4=102) - no camo's bottom face can, and a gold-camo'd centred
# slab measured gold=0. The discriminator is the square's extent: measured
# on run 50550191669's frame (below-centered.png), its top edge is at 18% of
# the image height and its bottom edge at 83% (the square is symmetric about
# the crosshair at 50%; the bottom edge is overlaid by chat text, so the top
# edge is measured). With the verified eye at 197.5+1.62=199.12, the faces
# at 200.25 and 200.5 project top edges at 0.18 and 0.23: the 5-point gap is
# the mirror of phase 45. The shade predicate is the gold hue at any
# brightness (r>=g>=b, r-b>25, g-b>8, b<=60), which the hotbar's bright icons
# and the grey stone cannot match.
below_top_edge() { # file -- the camo's highest row as an integer percent of the image height
    "$PIL_PYTHON" - "$1" <<'PY'
import sys
from PIL import Image
image = Image.open(sys.argv[1]).convert("RGB")
w, h = image.size
xs = range(int(w * 0.35), int(w * 0.65), 8)

def shaded(r, g, b):
    return 30 <= r <= 170 and 20 <= g <= 140 and b <= 60 and r >= g >= b and r - b > 25 and g - b > 8

edge = h // 2
for y in range(h // 2, int(h * 0.10), -1):
    if sum(1 for x in xs if shaded(*image.getpixel((x, y)))) < 12:
        break
    edge = y
print(edge * 100 // h)
PY
}
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "setblock $FX 199 $FZ air" >/dev/null
ctl command "setblock $FX 197 $FZ minecraft:smooth_stone_slab[type=bottom]" >/dev/null
ctl command "setblock $FX $FY $FZ framedblocks:framed_centered_slab" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the below-view centered slab did not store the camo"
below_view
ds_counts "$SCRATCH/below-centered.png"
BC_TOP=$(below_top_edge "$SCRATCH/below-centered.png")
echo "  centered slab from below: camo top edge=$BC_TOP% (crosshair 50%)"
[ "$BC_TOP" -le 22 ] || fail "the centered slab's bottom face only reached $BC_TOP% from below (row percent), not well above the middle"
ctl command "setblock $FX $FY $FZ framedblocks:framed_slab[type=top]" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "$CAMO (item $CAMO)" "the top-slab control did not store the camo"
below_view
ds_counts "$SCRATCH/below-topslab.png"
TS_TOP=$(below_top_edge "$SCRATCH/below-topslab.png")
echo "  top slab control from below: camo top edge=$TS_TOP% (crosshair 50%)"
# Guard against a vacuous margin: a face that never drew reads 50%.
[ "$TS_TOP" -le 30 ] || fail "the top slab's camo drew nothing from below ($TS_TOP%), so the mirror has no reference"
[ $((TS_TOP - BC_TOP)) -ge 3 ] || fail "the centered slab's below view ($BC_TOP%) is not measurably taller than the top slab's ($TS_TOP%), so their bottom faces do not sit on different planes"
if [ "${SELFTEST_TOPSLABMIRROR:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_TOPSLABMIRROR ]; then
    echo "== SELFTEST_TOPSLABMIRROR: the centered slab's below view was asserted to be shorter than the top slab's (it is taller by $((TS_TOP - BC_TOP)) points) =="
    [ $((BC_TOP - TS_TOP)) -ge 3 ] || fail "selftest: the centered slab's below view $BC_TOP% did not fall short of the top slab's $TS_TOP% as asserted (selftest: must fail)"
fi
ctl command "teleport @s $PX $PY $PZ" >/dev/null
ctl wait 20 >/dev/null
ctl command "setblock $FX 199 $FZ stone" >/dev/null
ctl command "setblock $FX 197 $FZ air" >/dev/null

echo "== 47. a frame placed into water holds it (waterlogged), gives it back, and the double stairs never holds it =="
# The five frame templates that declare `waterlogged` are the slab, stairs,
# fence, fence gate and double stairs (`minecraft:oak_slab`, `oak_stairs`,
# `oak_fence`, `oak_fence_gate`, `oak_stairs`); every other frame's template
# has no such property, and declaring one cannot make a block hold water (the
# `SimpleWaterloggedBlock` interface is the block class's).
# Upstream's shapes call `PlacementStateBuilder.withWater()`
# (`FramedSlabBlock.getStateForPlacement`), which vanilla's slab placement
# already does for this template: a framed slab placed into a water source is
# waterlogged, and one placed in air is not. The double stairs is the one
# divergence: upstream removes WATERLOGGED (`FramedDoubleStairsBlock.java:41-44`)
# while this port's template keeps it, so the port clears it after placement.
ctl command "clear @s" >/dev/null
ctl command "setblock $FX $FY $FZ water" >/dev/null
ctl wait 10 >/dev/null
place_frame framedblocks:framed_slab
SLAB_WET=$(frame_state)
echo "  framed slab placed into water: $SLAB_WET"
[ "$SLAB_WET" = "framedblocks:framed_slab[type=bottom,waterlogged=true]" ] || \
    fail "a framed slab placed into water did not hold it (state: $SLAB_WET)"
ctl give "$CAMO" 4 >/dev/null
wait_item "$CAMO" 1 >/dev/null
apply_camo "$CAMO"
aim
WET_CAMO=$SCRATCH/waterlogged-camo.png
shot "$WET_CAMO"
expect_colour "$WET_CAMO" "$PRESENT" 1500 "the camo was not drawn on the waterlogged frame"
ctl give framedblocks:framed_hammer 1 >/dev/null
wait_item framedblocks:framed_hammer 1 >/dev/null
select_item framedblocks:framed_hammer
ctl wait 5 >/dev/null
aim
ctl interact "$FX" "$FY" "$FZ" >/dev/null
ctl wait 20 >/dev/null
expect_removed "the hammer did not clear a waterlogged frame's camo"
aim
wet_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
wet_frame=$(echo "$wet_break" | jq -r '.drops["framedblocks:framed_slab"] // 0')
echo "  waterlogged break: $wet_break"
[ "$wet_frame" -ge 1 ] || fail "breaking the waterlogged frame dropped no framed_slab"
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
place_frame framedblocks:framed_slab
SLAB_DRY=$(frame_state)
echo "  framed slab placed into air: $SLAB_DRY"
[ "$SLAB_DRY" = "framedblocks:framed_slab[type=bottom,waterlogged=false]" ] || \
    fail "a framed slab placed into air read waterlogged (state: $SLAB_DRY)"
if [ "${SELFTEST_WATERLOG:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_WATERLOG ]; then
    echo "== SELFTEST_WATERLOG: the water-placed slab was asserted to read waterlogged=false (it reads true) =="
    case "$SLAB_WET" in
        *waterlogged=false*) ;;
        *) fail "selftest: the water-placed slab was asserted to read waterlogged=false (selftest: must fail)" ;;
    esac
fi
ctl command "setblock $FX $FY $FZ water" >/dev/null
ctl wait 10 >/dev/null
place_frame framedblocks:framed_double_stairs
DS_WET=$(frame_state)
echo "  framed double stairs placed into water: $DS_WET"
case "$DS_WET" in
    *waterlogged=false*) ;;
    *) fail "the framed double stairs held water (state: $DS_WET), which upstream's removed WATERLOGGED cannot" ;;
esac
ctl command "clear @s" >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null

echo "== 48. the framed double slab wears one camo per half, crafts from two slabs, and drops two slabs plus both camos on a break =="
# `FramedDoubleSlabBlock` (FBContent): the two framed slabs back to back,
# `BlockType.FRAMED_DOUBLE_SLAB` = Shapes.block() (`BlockType.java:78`), no
# state properties (so the wrench has nothing to cycle), `calculateParts` =
# the bottom slab and the top slab (`FramedDoubleSlabBlock.java:35-43`), one
# camo per part, addressed by the half the click hits (`hitSecondary`,
# `FramedDoubleBlockEntity.java:249-275`).
DSL_STATE_STR='framedblocks:framed_double_slab'
ctl command "clear @s" >/dev/null
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
ctl interact 101 200 102 >/dev/null
ctl wait 10 >/dev/null
[ "$(ctl screen | jq -r .craft_size)" = 3 ] || fail "the crafting table did not reopen for the framed double slab recipe"
# Recipe: the jar's shaped framed_double_slab.json, two framed slabs in a column.
ctl give framedblocks:framed_slab 2 >/dev/null
ctl wait 10 >/dev/null
dsl_double_before=$(count_item framedblocks:framed_double_slab)
fill_grid framedblocks:framed_slab 100 103
echo "  framed double slab grid result: $(result_stack)"
[ "$(result_stack)" = "framedblocks:framed_double_slab 1" ] || fail "the framed double slab recipe (two slabs in a column) did not give 1 framed_double_slab"
ctl click-slot 200 shift >/dev/null
ctl wait 10 >/dev/null
dsl_slabs_after=$(count_item framedblocks:framed_slab)
dsl_double_after=$(count_item framedblocks:framed_double_slab)
echo "  framed slabs left after the craft: $dsl_slabs_after; double slabs $dsl_double_before -> $dsl_double_after"
[ "$dsl_slabs_after" = 0 ] || fail "the framed double slab recipe did not consume its 2 framed slabs"
[ "$dsl_double_after" -eq $((dsl_double_before + 1)) ] || fail "the framed double slab recipe did not give exactly 1 double slab"
ctl close >/dev/null
ctl wait 5 >/dev/null
# Place the crafted item, prove the block entity exists (both halves `none`),
# then apply gold to the DOWN face (the bottom slab) from a viewpoint under
# the frame and diamond to the UP face (the top slab) from the platform.
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
place_frame framedblocks:framed_double_slab
DSL_STATE=$(ctl block "$FX" "$FY" "$FZ" | jq -r .state)
echo "  framed double slab state: $DSL_STATE"
frame_is "$DSL_STATE_STR" || fail "the placed framed double slab is not the property-less state (state: $DSL_STATE)"
expect_camo "$FX" "$FY" "$FZ" "= none / none" "the framed double slab has no block entity on its template"
ctl give "$CAMO" 2 >/dev/null
ctl give minecraft:diamond_block 2 >/dev/null
ctl wait 10 >/dev/null
wait_item "$CAMO" 1 >/dev/null
wait_item minecraft:diamond_block 1 >/dev/null
# A floor opening and a viewpoint under the frame (phase 46's), so the click
# ray reaches the DOWN face: its hit point is at local y=0, the first part.
ctl command "setblock $FX 199 $FZ air" >/dev/null
ctl command "setblock $FX 197 $FZ minecraft:smooth_stone_slab[type=bottom]" >/dev/null
below_view
select_item "$CAMO"
ctl wait 5 >/dev/null
dsl_gold_before=$(count_item "$CAMO")
dsl_below=$(ctl interact "$FX" "$FY" "$FZ" down)
echo "  bottom-face interact from below: $dsl_below"
ctl wait 10 >/dev/null
[ "$(count_item "$CAMO")" -eq $((dsl_gold_before - 1)) ] || fail "applying the camo to the double slab's bottom half did not consume one $CAMO"
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / none" "the down-face click did not store the gold camo on the first half"
ctl command "teleport @s $PX $PY $PZ" >/dev/null
ctl wait 20 >/dev/null
ctl command "setblock $FX 199 $FZ stone" >/dev/null
ctl command "setblock $FX 197 $FZ air" >/dev/null
aim
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
dsl_diamond_before=$(count_item minecraft:diamond_block)
dsl_up=$(ctl interact "$FX" "$FY" "$FZ" up)
echo "  top-face interact: $dsl_up"
ctl wait 10 >/dev/null
[ "$(count_item minecraft:diamond_block)" -eq $((dsl_diamond_before - 1)) ] || fail "applying the camo to the double slab's top half did not consume one diamond block"
expect_camo "$FX" "$FY" "$FZ" "/ minecraft:diamond_block (item minecraft:diamond_block)" "the up-face click did not store the diamond camo on the second half"
# From the east (ds_view aims at the block centre), the cube's east face spans
# the image middle: the bottom slab's camo is below it, the top slab's above
# (the boundary plane projects a little below the middle because the eye is
# above the block). The east face is lit at ~0.5 by the pin's diffuse
# constants, under the bright gold/cyan predicates, so the hue counts
# (`goldshade`/`cyanshade`) are the measure: shading scales the channels
# alike and the two camos differ in hue.
ds_view
dsl_shot=$SCRATCH/double-slab-east.png
shot "$dsl_shot"
DSL_UP_GOLD=$(count_in_box "$dsl_shot" goldshade 0.42 0.44 0.58 0.56)
DSL_UP_CYAN=$(count_in_box "$dsl_shot" cyanshade 0.42 0.44 0.58 0.56)
DSL_LO_GOLD=$(count_in_box "$dsl_shot" goldshade 0.42 0.62 0.58 0.72)
DSL_LO_CYAN=$(count_in_box "$dsl_shot" cyanshade 0.42 0.62 0.58 0.72)
echo "  double slab from the east: upper box gold=$DSL_UP_GOLD cyan=$DSL_UP_CYAN; lower box gold=$DSL_LO_GOLD cyan=$DSL_LO_CYAN"
[ "$DSL_LO_GOLD" -ge 300 ] || fail "the double slab's bottom half drew almost no gold in the lower image half ($DSL_LO_GOLD)"
[ "$DSL_UP_CYAN" -ge 300 ] || fail "the double slab's top half drew almost no diamond cyan in the upper image half ($DSL_UP_CYAN)"
[ $((DSL_UP_GOLD * 20)) -le "$DSL_LO_GOLD" ] || fail "gold drew in the upper half too ($DSL_UP_GOLD against $DSL_LO_GOLD below), so the first camo is not cut to the bottom slab"
[ $((DSL_LO_CYAN * 20)) -le "$DSL_UP_CYAN" ] || fail "diamond drew in the lower half too ($DSL_LO_CYAN against $DSL_UP_CYAN above), so the second camo is not cut to the top slab"
if [ "${SELFTEST_DOUBLESLAB:-0}" = 1 ] || [ "${SELFTEST:-0}" = SELFTEST_DOUBLESLAB ]; then
    echo "== SELFTEST_DOUBLESLAB: the upper half was asserted to read gold after the diamond click (it reads diamond) =="
    [ "$DSL_UP_GOLD" -ge 300 ] || fail "selftest: the upper half's gold $DSL_UP_GOLD did not reach 300 as asserted (selftest: must fail)"
fi
# Break: upstream's loot is two framed slabs (one per half, each carrying its
# half's camo through split_camo), plus each half's camo item from the port's
# camo drop (it returns the camo items instead of attaching them to the slabs).
ctl command "kill @e[type=minecraft:item]" >/dev/null || true
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ air" >/dev/null
ctl wait 10 >/dev/null
ctl command "setblock $FX $FY $FZ $DSL_STATE_STR" >/dev/null
ctl wait 20 >/dev/null
ctl chat "/framedblocks camo $FX $FY $FZ $CAMO" >/dev/null
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "= $CAMO (item $CAMO) / none" "the break-leg double slab's first half did not store the camo"
ctl give minecraft:diamond_block 1 >/dev/null
ctl wait 10 >/dev/null
wait_item minecraft:diamond_block 1 >/dev/null
aim
select_item minecraft:diamond_block
ctl wait 5 >/dev/null
dsl_break_up=$(ctl interact "$FX" "$FY" "$FZ" up)
echo "  break-leg top-face interact: $dsl_break_up"
ctl wait 10 >/dev/null
expect_camo "$FX" "$FY" "$FZ" "/ minecraft:diamond_block (item minecraft:diamond_block)" "the break-leg double slab's second half did not store the diamond camo"
ctl tp "$PX" "$PY" "$PZ" >/dev/null
ctl wait 10 >/dev/null
aim
dsl_break=$(ctl break "$FX" "$FY" "$FZ" --timeout 30)
echo "  break: $dsl_break"
# The reply's drops map counts item entities as first seen, so merged ground
# stacks double-count (phase 29 measured it): the exact total is what landed
# on the ground plus what was picked up.
dsl_frame_drop=$(echo "$dsl_break" | jq -r '[.on_ground[] | select(.item == "framedblocks:framed_slab") | .count] | add // 0')
dsl_frame_picked=$(echo "$dsl_break" | jq -r '.picked_up["framedblocks:framed_slab"] // 0')
dsl_gold_drop=$(echo "$dsl_break" | jq -r --arg i "$CAMO" '[.on_ground[] | select(.item == $i) | .count] | add // 0')
dsl_gold_picked=$(echo "$dsl_break" | jq -r --arg i "$CAMO" '.picked_up[$i] // 0')
dsl_diamond_drop=$(echo "$dsl_break" | jq -r '[.on_ground[] | select(.item == "minecraft:diamond_block") | .count] | add // 0')
dsl_diamond_picked=$(echo "$dsl_break" | jq -r '.picked_up["minecraft:diamond_block"] // 0')
[ $((dsl_frame_drop + dsl_frame_picked)) -eq 2 ] || fail "breaking the camo'd framed double slab did not drop exactly 2 framed_slab (ground $dsl_frame_drop, picked up $dsl_frame_picked)"
[ $((dsl_gold_drop + dsl_gold_picked)) -eq 1 ] || fail "breaking the framed double slab did not drop exactly 1 $CAMO (ground $dsl_gold_drop, picked up $dsl_gold_picked)"
[ $((dsl_diamond_drop + dsl_diamond_picked)) -eq 1 ] || fail "breaking the framed double slab did not drop exactly 1 minecraft:diamond_block (ground $dsl_diamond_drop, picked up $dsl_diamond_picked)"
ctl command "clear @s" >/dev/null
ctl wait 10 >/dev/null

adj_double_slab_phase

collapsible_phase

adj_double_panel_phase

divided_panel_phase

divided_vertical_phase

divided_slab_phase

divided_slope_phase

half_slope_phase

ctl quit >/dev/null 2>&1 || true
trap - EXIT
sleep 1
if [ "$KEEP" = 1 ]; then
    echo "  kept: $SCRATCH"
else
    rm -rf "$SCRATCH" || true
fi
if [ "$COUNTERFACTUAL" = 1 ]; then
    echo "COUNTERFACTUAL PASS: the same clicks with a diamond block read and drew diamond, not gold, and the camo applicator stamped diamond the same way, and the slope panel drew its half-depth profile in diamond, and the extended slope panel drew its three-band profile in diamond"
elif [ "$SKIP_RELOAD" = 1 ]; then
    echo "PASS (reload leg skipped): the frame drew its texture, the block entity stored the gold camo, the client drew it, the break returned frame + camo, the hammer removed and returned it, an uncamo'd frame returned no camo, a command state (snowy=true) read and drew snow that snowy=false did not, both carried recipes crafted, the four new shapes drew their camo cut to shape (a double slab dropped two), a chest camo fell back to the frame texture, the four new recipes crafted with their ingredients consumed, the connected fence bars and corner stair steps drew where their states name, the inner-corner and top-half stairs and south/west fence bars drew where their states name, and the inner_right SW quarter and the fence gate open/in-wall states drew where their states name, an explosion returned the camo beside the frame (an uncamo'd frame only the frame), a setblock destroy returned the camo beside the frame (an uncamo'd frame only the frame), a wither's block break returned the camo beside the frame (an uncamo'd frame only the frame), the marked bouncy/redstone cubes wore their corner-tick overlay over a gold camo while plain-cube and slab controls wore none, both marked recipes crafted with their ingredients consumed, a camo'd framed item previewed its camo in the hotbar (the bouncy cube under its slime ticks, an uncamo'd item drawing the frame) and placed its camo on the frame, the framed wrench turned a camo'd stairs frame (sneaking turned it back) and carrier-rotated its camo with it, the framed screwdriver cycled a log camo's axis and a stairs camo's facing, both tool recipes crafted with their ingredients consumed, and an uncamo'd frame and a camo with nothing to cycle were untouched, the framed blueprint crafted, left a frame untouched while blank, copied a gold stairs camo on a sneak click and stamped it on an empty cube, cleared in the air, and a copied-empty blueprint cleared a camo, the camo write refused a level-0 LAN guest while its readout stayed open and the owner's write stored unchanged, and a camo patch onto a chest block entity was refused by kind with no Camo tag written, and the camo applicator crafted with its ingredients consumed, left an empty frame untouched while blank, loaded 3 camo blocks through its sneak-opened menu, stamped one on an empty cube taking exactly 1 from inside, and withdrew the exact remainder, and the framed slope crafted with its ingredients consumed, stored a gold camo by right click and wore it cut to the wedge profile from the east against the plain-cube control, and dropped slope plus camo on a break, and the framed slope panel crafted with its ingredients consumed, stored a gold camo by right click and wore it cut to half the slope's depth from the east against the full-slope control, and dropped panel plus camo on a break, and the framed extended slope panel stored a gold camo by right click and wore it cut to its three bands from the east against the plain slope-panel control, and dropped extended panel plus camo on a break, and the framed panel crafted with its ingredients consumed (3 framed cubes into 6 panels), stored a gold camo by right click and wore it cut to its half-depth panel from the east against the plain-cube control, dropped panel plus camo on a break, and a framed panel plus a framed slope panel crafted the framed extended slope panel (PS into 1), and the framed double panel crafted with its ingredients consumed (2 framed panels into 1), stored a gold camo on each half by right clicks on both faces and wore both halves cut to their panels from the east against the single-panel control, dropped two framed panels plus both camos on a break, and a panel placed into a panel inner face replaced it with the double panel keeping the first camo, and the framed corner pillar crafted with its ingredients consumed (2 framed cubes into 4 corner pillars), stored a gold camo by right click and wore it cut to its quarter from the east against the single-panel control, and dropped corner pillar plus camo on a break, and the framed pillar crafted shapelessly from a framed corner pillar with its ingredient consumed (and back), took its axis from the clicked face on placement, stored a gold camo by right click, cycled its axis with the wrench in both spins without touching its camo, and wore its gold camo cut to its central column from the east against the corner-pillar control, and dropped pillar plus camo on a break, and the blueprint stamp consumed exactly one matching camo item in survival, refused a stamp with none held, and consumed nothing in creative, and the framed post crafted shapelessly from a framed fence with its ingredient consumed (and back), took its axis from the clicked face on placement, stored a gold camo by right click, cycled its axis with the wrench in both spins without touching its camo, and wore its gold camo cut to its narrow column from the east, narrower than the framed-pillar control from the same viewpoint, and dropped post plus camo on a break, and the framed slab corner crafted with its ingredients consumed (4 framed slabs into 8 corners), stored a gold camo by right click and wore it cut to its SE upper quarter from the east against the framed-slab control, took its facing and half from the clicked quarter on placement (up face and east face legs), turned its facing with the wrench, and dropped corner plus camo on a break, and the framed half pillar crafted shapelessly from a framed slab corner with its ingredient consumed (and back), stored a gold camo by right click, cycled its facing with the wrench without touching its camo, took the opposite of the clicked face on placement (east face and up face legs), wore its gold camo cut to its east half from the east against the corner-pillar control, and dropped half pillar plus camo on a break, and the framed slab edge crafted with its ingredients consumed (3 framed slabs into 6 edges), stored a gold camo by right click, wore its gold camo cut to its south half band from the east against the slab-corner control, took the placer facing and clicked half on placement (up face and east face legs), turned its facing with the wrench, and dropped edge plus camo on a break, and the framed threeway corner pillar crafted with its ingredients consumed (one framed corner pillar over one framed slab edge into 1), stored a gold camo by right click, wore its gold camo cut to its three quadrants from the east against the corner-pillar control, took its facing and half from the placer and click on placement (up face and east face legs), turned its facing with the wrench, and dropped threeway corner pillar plus camo on a break, and the framed pillar socket crafted with its ingredients consumed (one framed half pillar over one framed slab into 1), stored a gold camo by right click, wore its gold camo cut to plate and seated column from the east against the framed-slab control, took the opposite of the clicked face on placement (up face and east face legs), cycled its facing with the wrench, and dropped socket plus camo on a break, and the framed split pillar socket crafted from and back to the pillar socket with its ingredients consumed, stored a gold camo on its plate part and a diamond on its column part by right clicks on both faces, cycled its facing with the wrench without touching either camo, took the opposite of the clicked face on placement (up face and east face legs), wore its two camos cut to plate and column from the east (gold low, diamond up) against the framed-slab control, and dropped split socket plus both camos on a break, and the framed double slope crafted from two slopes with both ingredients consumed, stored a gold camo on its first half and a diamond on its second by clicks on a facing face and the up face, turned its facing with the wrench in both spins without touching either camo, wore its two camos cut to their own slope halves from the east against the plain-cube control, and dropped double slope plus both camos on a break, and the framed double stairs crafted from a framed stairs over a framed slab edge with both ingredients consumed, stored a gold camo on its first part and a diamond on its second by clicks on a facing face and the up face, turned its facing with the wrench in both spins without touching either camo, wore its two camos cut to their own parts from the east (the second against its single-shape control, the union against the cube), and dropped double stairs plus both camos on a break, and the framed vertical double stairs stored a gold camo on its first part and a diamond on its second by clicks on a facing face and the up face over the upper half, turned its facing with the wrench in both spins without touching either camo, wore its two camos cut to their own parts from the east (the second's band confined to the upper half, the union against the cube), and dropped vertical double stairs plus both camos on a break, and the framed vertical stairs crafted from six framed cubes with its ingredients consumed, stored a gold camo by right click and read it back, turned with the wrench in both spins without touching its camo, derived its stairs type from a neighbouring stairs (front top_fwd, left top_ccw, cleared back to vertical, suppressed by a vertical stairs above), wore its camo cut to its bands from the east against the plain-cube control, and dropped vertical stairs plus camo on a break, and the framed centered panel crafted from a framed panel and a hammer with both ingredients consumed (and back), stored a gold camo by right click, turned with the wrench in both spins without touching its camo, wore its camo as a centred band from the east against the framed-panel control's north-half band, and dropped centered panel plus camo on a break, and the framed centered slab crafted from a framed slab and a hammer with both ingredients consumed (and back), stored a gold camo by right click, wore its camo as a vertically centred band from the east against the bottom-slab control, and dropped centered slab plus camo on a break, and from below the centered slab's bottom face reached higher than a top slab's, whose bottom face is the centre plane, and a framed slab placed into water read waterlogged=true (false in air) with its camo applied and hammered back while waterlogged, and the double stairs never held water, and the framed double slab crafted from two framed slabs with both consumed, stored a gold camo on its lower half and a diamond on its upper by clicks on the bottom and top faces, wore gold only below the image middle and diamond only above from the east, and dropped two framed slabs plus both camos on a break, and the framed adjustable double slab stored a gold camo on its lower part and a diamond on its upper by clicks on the bottom and top faces, moved its split one texel up with a hammer left click on the bottom face (the readout kept both camos and the stored height read 9), its camo boundary moved up after the move, and dropped the adjustable double slab plus both camos on a break, and the framed collapsible block stored a gold camo, hammer-deformed its east face eight texels deep (the packed offsets read 270,600, the east extent receded while the west face stayed), flipped its split line with the wrench, and dropped the block plus the camo on a break, and nine framed cubes crafted four collapsible blocks, and the framed adjustable double panel stored a gold camo on its first part and a diamond on its second by clicks on both faces, moved its split with a hammer left click on the facing axis (the stored height read 9, both camos kept), its camo boundary moved toward its facing side, dropped the adjustable double panel plus both camos on a break, and two collapsible blocks crafted two adjustable double panels, and the framed divided panel stored a gold camo on its lower part and a diamond on its upper by clicks on the bottom and top faces, read the boundary between them at the panel's centre from the east, dropped the divided panel plus both camos on a break, and two framed slab edges crafted one divided panel, and the framed divided panel (vertical) stored a gold camo on its first part and a diamond on its second by clicks on the two edge faces (north and south), read each part's camo in its own screen region from the east, dropped the divided panel (vertical) plus both camos on a break, and two framed corner pillars crafted one divided panel (vertical), and the framed divided slab stored a gold camo on its first part and a diamond on its second by clicks on the two side faces (south and north), read each part's camo in its own screen region from the east, dropped the divided slab plus both camos on a break, and two framed slab edges crafted one divided slab, and the framed divided slope stored a gold camo on its first part and a diamond on its second by clicks on the two half faces (west and east), read each part's camo in its own screen region from the south, and dropped the divided slope plus both camos on a break, and the framed half slope crafted from one framed slope and a hammer with both consumed, crafted two half slopes into one divided slope with both consumed, stored a gold camo and wore it cut to its south half from the east against the full-slope control, turned its facing with the wrench in both spins without touching its camo, took its facing and clicked half/side on placement (up face and east face legs), and dropped half slope plus camo on a break, and the collapsible's published shape followed its stored offsets (the receded east face stopped colliding while a cube control stayed solid)"
else
    echo "PASS: the frame drew its texture, the block entity stored the gold camo, the client drew it, the break returned frame + camo, the hammer removed and returned it, an uncamo'd frame returned no camo, a command state (snowy=true) read and drew snow that snowy=false did not, both carried recipes crafted with their ingredients consumed, the four new shapes drew their camo cut to shape (a double slab dropped two), a chest camo fell back to the frame texture, the four new recipes crafted with their ingredients consumed, the connected fence bars and corner stair steps drew where their states name, the inner-corner and top-half stairs and south/west fence bars drew where their states name, the inner_right SW quarter and the fence gate open/in-wall states drew where their states name, an explosion returned the camo beside the frame (an uncamo'd frame only the frame), a setblock destroy returned the camo beside the frame (an uncamo'd frame only the frame), a wither's block break returned the camo beside the frame (an uncamo'd frame only the frame), the marked bouncy/redstone cubes wore their corner-tick overlay over a gold camo while plain-cube and slab controls wore none both marked recipes crafted with their ingredients consumed, a camo'd framed item previewed its camo in the hotbar (the bouncy cube under its slime ticks, an uncamo'd item drawing the frame) and placed its camo on the frame, the framed wrench turned a camo'd stairs frame (sneaking turned it back) and carrier-rotated its camo with it, the framed screwdriver cycled a log camo's axis and a stairs camo's facing, both tool recipes crafted with their ingredients consumed, and an uncamo'd frame and a camo with nothing to cycle were untouched, the framed blueprint crafted, left a frame untouched while blank, copied a gold stairs camo on a sneak click and stamped it on an empty cube, cleared in the air, a copied-empty blueprint cleared a camo, and the camo survived save/reopen, the camo write refused a level-0 LAN guest while its readout stayed open and the owner's write stored unchanged, and a camo patch onto a chest block entity was refused by kind with no Camo tag written, and the camo applicator crafted with its ingredients consumed, left an empty frame untouched while blank, loaded 3 camo blocks through its sneak-opened menu, stamped one on an empty cube taking exactly 1 from inside, and withdrew the exact remainder, and the framed slope crafted with its ingredients consumed, stored a gold camo by right click and wore it cut to the wedge profile from the east against the plain-cube control, and dropped slope plus camo on a break, and the framed slope panel crafted with its ingredients consumed, stored a gold camo by right click and wore it cut to half the slope's depth from the east against the full-slope control, and dropped panel plus camo on a break, and the framed extended slope panel stored a gold camo by right click and wore it cut to its three bands from the east against the plain slope-panel control, and dropped extended panel plus camo on a break, and the framed panel crafted with its ingredients consumed (3 framed cubes into 6 panels), stored a gold camo by right click and wore it cut to its half-depth panel from the east against the plain-cube control, dropped panel plus camo on a break, and a framed panel plus a framed slope panel crafted the framed extended slope panel (PS into 1), and the framed double panel crafted with its ingredients consumed (2 framed panels into 1), stored a gold camo on each half by right clicks on both faces and wore both halves cut to their panels from the east against the single-panel control, dropped two framed panels plus both camos on a break, and a panel placed into a panel inner face replaced it with the double panel keeping the first camo, and the framed corner pillar crafted with its ingredients consumed (2 framed cubes into 4 corner pillars), stored a gold camo by right click and wore it cut to its quarter from the east against the single-panel control, and dropped corner pillar plus camo on a break, and the framed pillar crafted shapelessly from a framed corner pillar with its ingredient consumed (and back), took its axis from the clicked face on placement, stored a gold camo by right click, cycled its axis with the wrench in both spins without touching its camo, and wore its gold camo cut to its central column from the east against the corner-pillar control, and dropped pillar plus camo on a break, and the blueprint stamp consumed exactly one matching camo item in survival, refused a stamp with none held, and consumed nothing in creative, and the framed post crafted shapelessly from a framed fence with its ingredient consumed (and back), took its axis from the clicked face on placement, stored a gold camo by right click, cycled its axis with the wrench in both spins without touching its camo, and wore its gold camo cut to its narrow column from the east, narrower than the framed-pillar control from the same viewpoint, and dropped post plus camo on a break, and the framed slab corner crafted with its ingredients consumed (4 framed slabs into 8 corners), stored a gold camo by right click and wore it cut to its SE upper quarter from the east against the framed-slab control, took its facing and half from the clicked quarter on placement (up face and east face legs), turned its facing with the wrench, and dropped corner plus camo on a break, and the framed half pillar crafted shapelessly from a framed slab corner with its ingredient consumed (and back), stored a gold camo by right click, cycled its facing with the wrench without touching its camo, took the opposite of the clicked face on placement (east face and up face legs), wore its gold camo cut to its east half from the east against the corner-pillar control, and dropped half pillar plus camo on a break, and the framed slab edge crafted with its ingredients consumed (3 framed slabs into 6 edges), stored a gold camo by right click, wore its gold camo cut to its south half band from the east against the slab-corner control, took the placer facing and clicked half on placement (up face and east face legs), turned its facing with the wrench, and dropped edge plus camo on a break, and the framed threeway corner pillar crafted with its ingredients consumed (one framed corner pillar over one framed slab edge into 1), stored a gold camo by right click, wore its gold camo cut to its three quadrants from the east against the corner-pillar control, took its facing and half from the placer and click on placement (up face and east face legs), turned its facing with the wrench, and dropped threeway corner pillar plus camo on a break, and the framed pillar socket crafted with its ingredients consumed (one framed half pillar over one framed slab into 1), stored a gold camo by right click, wore its gold camo cut to plate and seated column from the east against the framed-slab control, took the opposite of the clicked face on placement (up face and east face legs), cycled its facing with the wrench, and dropped socket plus camo on a break, and the framed split pillar socket crafted from and back to the pillar socket with its ingredients consumed, stored a gold camo on its plate part and a diamond on its column part by right clicks on both faces, cycled its facing with the wrench without touching either camo, took the opposite of the clicked face on placement (up face and east face legs), wore its two camos cut to plate and column from the east (gold low, diamond up) against the framed-slab control, and dropped split socket plus both camos on a break, and the framed double slope crafted from two slopes with both ingredients consumed, stored a gold camo on its first half and a diamond on its second by clicks on a facing face and the up face, turned its facing with the wrench in both spins without touching either camo, wore its two camos cut to their own slope halves from the east against the plain-cube control, and dropped double slope plus both camos on a break, and the framed double stairs crafted from a framed stairs over a framed slab edge with both ingredients consumed, stored a gold camo on its first part and a diamond on its second by clicks on a facing face and the up face, turned its facing with the wrench in both spins without touching either camo, wore its two camos cut to their own parts from the east (the second against its single-shape control, the union against the cube), and dropped double stairs plus both camos on a break, and the framed vertical double stairs stored a gold camo on its first part and a diamond on its second by clicks on a facing face and the up face over the upper half, turned its facing with the wrench in both spins without touching either camo, wore its two camos cut to their own parts from the east (the second's band confined to the upper half, the union against the cube), and dropped vertical double stairs plus both camos on a break, and the framed vertical stairs crafted from six framed cubes with its ingredients consumed, stored a gold camo by right click and read it back, turned with the wrench in both spins without touching its camo, derived its stairs type from a neighbouring stairs (front top_fwd, left top_ccw, cleared back to vertical, suppressed by a vertical stairs above), wore its camo cut to its bands from the east against the plain-cube control, and dropped vertical stairs plus camo on a break, and the framed centered panel crafted from a framed panel and a hammer with both ingredients consumed (and back), stored a gold camo by right click, turned with the wrench in both spins without touching its camo, wore its camo as a centred band from the east against the framed-panel control's north-half band, and dropped centered panel plus camo on a break, and the framed centered slab crafted from a framed slab and a hammer with both ingredients consumed (and back), stored a gold camo by right click, wore its camo as a vertically centred band from the east against the bottom-slab control, and dropped centered slab plus camo on a break, and from below the centered slab's bottom face reached higher than a top slab's, whose bottom face is the centre plane, and a framed slab placed into water read waterlogged=true (false in air) with its camo applied and hammered back while waterlogged, and the double stairs never held water, and the framed double slab crafted from two framed slabs with both consumed, stored a gold camo on its lower half and a diamond on its upper by clicks on the bottom and top faces, wore gold only below the image middle and diamond only above from the east, and dropped two framed slabs plus both camos on a break, and the framed adjustable double slab stored a gold camo on its lower part and a diamond on its upper by clicks on the bottom and top faces, moved its split one texel up with a hammer left click on the bottom face (the readout kept both camos and the stored height read 9), its camo boundary moved up after the move, and dropped the adjustable double slab plus both camos on a break, and the framed collapsible block stored a gold camo, hammer-deformed its east face eight texels deep (the packed offsets read 270,600, the east extent receded while the west face stayed), flipped its split line with the wrench, and dropped the block plus the camo on a break, and nine framed cubes crafted four collapsible blocks, and the framed adjustable double panel stored a gold camo on its first part and a diamond on its second by clicks on both faces, moved its split with a hammer left click on the facing axis (the stored height read 9, both camos kept), its camo boundary moved toward its facing side, dropped the adjustable double panel plus both camos on a break, and two collapsible blocks crafted two adjustable double panels, and the framed divided panel stored a gold camo on its lower part and a diamond on its upper by clicks on the bottom and top faces, read the boundary between them at the panel's centre from the east, dropped the divided panel plus both camos on a break, and two framed slab edges crafted one divided panel, and the framed divided panel (vertical) stored a gold camo on its first part and a diamond on its second by clicks on the two edge faces (north and south), read each part's camo in its own screen region from the east, dropped the divided panel (vertical) plus both camos on a break, and two framed corner pillars crafted one divided panel (vertical), and the framed divided slab stored a gold camo on its first part and a diamond on its second by clicks on the two side faces (south and north), read each part's camo in its own screen region from the east, dropped the divided slab plus both camos on a break, and two framed slab edges crafted one divided slab, and the framed divided slope stored a gold camo on its first part and a diamond on its second by clicks on the two half faces (west and east), read each part's camo in its own screen region from the south, and dropped the divided slope plus both camos on a break, and the framed half slope crafted from one framed slope and a hammer with both consumed, crafted two half slopes into one divided slope with both consumed, stored a gold camo and wore it cut to its south half from the east against the full-slope control, turned its facing with the wrench in both spins without touching its camo, took its facing and clicked half/side on placement (up face and east face legs), and dropped half slope plus camo on a break, and the collapsible's published shape followed its stored offsets (the receded east face stopped colliding while a cube control stayed solid)"
fi
echo "EXIT:0"
