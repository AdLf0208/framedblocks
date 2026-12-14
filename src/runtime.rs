// FramedBlocks for Horizon — the camo decision model (pure).
//
// Ported from FramedBlocks 11.4.0 (XFactHD/FramedBlocks, LGPL-3.0-only) for
// Minecraft Java 26.1.2 NeoForge; the ATM10 pack ships 10.6.1 for 1.21.1.
// Upstream source was read for behaviour only; this is a clean-room Rust
// rewrite. LOCAL-ONLY until the maintainer approves publishing.
//
// A framed block stores a camo: another block's state, whose model the client
// draws in the frame's place (`FramedBlockEntity.camoContainer`,
// `AbstractFramedBlock.getAppearance`). This port ships eighteen frames
// (`framedblocks:framed_{cube,slab,stairs,fence,fence_gate,bouncy_cube,redstone_block,slope,slope_panel,extended_slope_panel,panel,double_panel,corner_pillar,pillar,post,slab_edge,slab_corner,half_pillar}`),
// each of which wears the camo cut to its own shape (see [`frame_boxes`]), and block camos:
//
// - a right click with a block item on an empty frame takes the item's block
//   and consumes one in survival (`FramedBlockEntity.handleInteraction` ->
//   `AbstractBlockCamoContainerFactory.applyCamo`; the state is
//   `BlockItem.getBlock().defaultBlockState()`, so a plain block item is a
//   default-state camo);
// - a right click with the framed hammer on a set camo removes it and gives
//   the camo item back (`CamoContainerFactories.isValidRemovalTool` ->
//   `removeCamo`);
// - a framed block is never a camo (`findCamoFactory` returns null for an
//   `IFramedBlock` item), and a block item on an occupied frame does nothing;
// - a break drops the camo item beside the frame (`getCamoDrops` ->
//   `addAdditionalDrops`).
//
// The frame's own model is empty: the client draws the camo block's model, or
// the frame's texture when no camo is set (`native_block_entity_submit`).

/// The full-cube frame (`FBContent.BLOCK_FRAMED_CUBE`).
pub const FRAMED_CUBE: &str = "framedblocks:framed_cube";
/// The slab frame (`FBContent.BLOCK_FRAMED_SLAB`).
pub const FRAMED_SLAB: &str = "framedblocks:framed_slab";
/// The stairs frame (`FBContent.BLOCK_FRAMED_STAIRS`).
pub const FRAMED_STAIRS: &str = "framedblocks:framed_stairs";
/// The fence frame (`FBContent.BLOCK_FRAMED_FENCE`).
pub const FRAMED_FENCE: &str = "framedblocks:framed_fence";
/// The fence gate frame (`FBContent.BLOCK_FRAMED_FENCE_GATE`).
pub const FRAMED_FENCE_GATE: &str = "framedblocks:framed_fence_gate";
/// The bouncy special cube (`FBContent.BLOCK_FRAMED_BOUNCY_CUBE`, a slime block).
pub const FRAMED_BOUNCY_CUBE: &str = "framedblocks:framed_bouncy_cube";
/// The redstone special cube (`FBContent.BLOCK_FRAMED_REDSTONE_BLOCK`, powered).
pub const FRAMED_REDSTONE_BLOCK: &str = "framedblocks:framed_redstone_block";
/// The slope frame (`FBContent.BLOCK_FRAMED_SLOPE`): a wedge whose state
/// carries `facing` and `slope_type` (bottom/top/horizontal).
pub const FRAMED_SLOPE: &str = "framedblocks:framed_slope";
/// The slope panel frame (`FBContent.BLOCK_FRAMED_SLOPE_PANEL`): half a
/// slope in depth, whose state carries `facing`, `rotation`
/// (up/down/right/left) and `front`.
pub const FRAMED_SLOPE_PANEL: &str = "framedblocks:framed_slope_panel";
/// The extended slope panel frame (`FBContent.BLOCK_FRAMED_EXTENDED_SLOPE_PANEL`):
/// a slope panel unioned with the fixed north panel, whose state carries
/// `facing`, `rotation` (up/down/right/left) and `alt_slope` — no `front`.
pub const FRAMED_EXTENDED_SLOPE_PANEL: &str = "framedblocks:framed_extended_slope_panel";
/// The panel frame (`FBContent.BLOCK_FRAMED_PANEL`): the fixed half-depth
/// panel, whose state carries `facing` only.
pub const FRAMED_PANEL: &str = "framedblocks:framed_panel";
/// The double panel frame (`FBContent.BLOCK_FRAMED_DOUBLE_PANEL`): two panels
/// back to back, a full cube carrying two camos, whose state carries
/// `facing` only.
pub const FRAMED_DOUBLE_PANEL: &str = "framedblocks:framed_double_panel";
/// The corner pillar frame (`FBContent.BLOCK_FRAMED_CORNER_PILLAR`): the
/// quarter box turned by facing, whose state carries `facing` only.
pub const FRAMED_CORNER_PILLAR: &str = "framedblocks:framed_corner_pillar";
/// The pillar frame (`FBContent.BLOCK_FRAMED_PILLAR`): the central column
/// along its axis, whose state carries `axis` only.
pub const FRAMED_PILLAR: &str = "framedblocks:framed_pillar";
/// The post frame (`FBContent.BLOCK_FRAMED_POST`): the narrow central
/// column along its axis (the same `FramedPillarBlock` class as the
/// pillar), whose state carries `axis` only.
pub const FRAMED_POST: &str = "framedblocks:framed_post";
/// The slab edge frame (`FBContent.BLOCK_FRAMED_SLAB_EDGE`): the
/// half-depth band of its facing and half, whose state carries
/// `facing` and `top`.
pub const FRAMED_SLAB_EDGE: &str = "framedblocks:framed_slab_edge";
/// The slab corner frame (`FBContent.BLOCK_FRAMED_SLAB_CORNER`): the
/// quarter slab of its facing and half, whose state carries `facing`
/// and `top`.
pub const FRAMED_SLAB_CORNER: &str = "framedblocks:framed_slab_corner";
/// The half pillar frame (`FBContent.BLOCK_FRAMED_HALF_PILLAR`): the
/// pillar's cross-section over the half toward its facing, whose state
/// carries the six-direction `facing` only.
pub const FRAMED_HALF_PILLAR: &str = "framedblocks:framed_half_pillar";
/// Every frame this port ships; each one carries a block entity for its camo.
pub const FRAMES: [&str; 18] = [
    FRAMED_CUBE,
    FRAMED_SLAB,
    FRAMED_STAIRS,
    FRAMED_FENCE,
    FRAMED_FENCE_GATE,
    FRAMED_BOUNCY_CUBE,
    FRAMED_REDSTONE_BLOCK,
    FRAMED_SLOPE,
    FRAMED_SLOPE_PANEL,
    FRAMED_EXTENDED_SLOPE_PANEL,
    FRAMED_PANEL,
    FRAMED_DOUBLE_PANEL,
    FRAMED_CORNER_PILLAR,
    FRAMED_PILLAR,
    FRAMED_POST,
    FRAMED_SLAB_CORNER,
    FRAMED_HALF_PILLAR,
    FRAMED_SLAB_EDGE,
];
/// The marked special cubes: the only shapes upstream registers with
/// `FramedMarkedCubeGeometry` (`FBClient.java:390-391`).
pub const MARKED_CUBES: [&str; 2] = [FRAMED_BOUNCY_CUBE, FRAMED_REDSTONE_BLOCK];
/// The aux frame texture drawn over a camo'd bouncy cube
/// (`FramedMarkedCubeGeometry.SLIME_FRAME_LOCATION`).
pub const SLIME_FRAME_SPRITE: &str = "framedblocks:block/slime_frame";
/// The aux frame texture drawn over a camo'd redstone cube
/// (`FramedMarkedCubeGeometry.REDSTONE_FRAME_LOCATION`).
pub const REDSTONE_FRAME_SPRITE: &str = "framedblocks:block/redstone_frame";
/// The client setting key for the special-cube overlay (upstream's
/// `showSpecialCubeTypeOverlay`, spec default `true`).
pub const SHOW_SPECIAL_CUBE_OVERLAY_SETTING: &str = "show_special_cube_overlay";
/// The client setting key for the item-model camo preview (upstream's
/// `renderItemModelsWithCamo`, spec default `true`).
pub const ITEM_CAMO_SETTING: &str = "render_item_models_with_camo";
/// The special item model type this port registers
/// (`RegisterSpecialModelRendererEvent`): every framed item model names it,
/// and the renderer answers from the stack's carried camo.
pub const ITEM_CAMO_TYPE: &str = "framedblocks:camo";
/// The vanilla component that carries the camo on an item stack: the patch
/// every client syncs, holding `{framedblocks: {camo: "<state>"}}` —
/// upstream's `DC_TYPE_CAMO_LIST` data component in Horizon form.
pub const CUSTOM_DATA_COMPONENT: &str = "minecraft:custom_data";
/// The `custom_data` key under which the carried camo state sits.
pub const ITEM_CAMO_KEY: &str = "framedblocks";
/// The string entry inside [`ITEM_CAMO_KEY`] holding the camo state.
pub const ITEM_CAMO_TAG: &str = "camo";
/// The marked aux model's item-part transform: the aux cube_all scaled
/// 1.002 about the centre, in model space (blocks, origin at the corner) —
/// the item form of [`MARKED_OVERLAY_BOX`].
pub const MARKED_ITEM_AUX_TRANSFORM: [f32; 12] = [
    1.002, 0.0, 0.0, -0.001, 0.0, 1.002, 0.0, -0.001, 0.0, 0.0, 1.002, -0.001,
];
/// The hammer that removes a camo (`FBContent.ITEM_FRAMED_HAMMER`).
pub const FRAMED_HAMMER: &str = "framedblocks:framed_hammer";
/// The wrench that rotates a frame (`FBContent.ITEM_FRAMED_WRENCH`).
pub const FRAMED_WRENCH: &str = "framedblocks:framed_wrench";
/// The screwdriver that rotates a camo (`FBContent.ITEM_FRAMED_SCREWDRIVER`).
pub const FRAMED_SCREWDRIVER: &str = "framedblocks:framed_screwdriver";
/// The blueprint that copies a frame (`FBContent.ITEM_FRAMED_BLUEPRINT`).
pub const FRAMED_BLUEPRINT: &str = "framedblocks:framed_blueprint";
/// The special item model type the blueprint item names: the renderer answers
/// the blank or the written model from the stack's carried copy (upstream's
/// `framedblocks:blueprint_has_data` item property).
pub const BLUEPRINT_TYPE: &str = "framedblocks:blueprint";
/// The `custom_data` entry holding the carried copy, inside [`ITEM_CAMO_KEY`]:
/// `{framedblocks: {blueprint: {block, camo, item}}}` — upstream's
/// `DC_TYPE_BLUEPRINT_DATA` component in Horizon carrier form.
pub const BLUEPRINT_KEY: &str = "blueprint";
/// The copied frame block's id entry inside [`BLUEPRINT_KEY`].
pub const BLUEPRINT_BLOCK_TAG: &str = "block";
/// The copied camo state entry inside [`BLUEPRINT_KEY`] (absent when the
/// copied frame had no camo).
pub const BLUEPRINT_CAMO_TAG: &str = "camo";
/// The copied camo's drop item entry inside [`BLUEPRINT_KEY`] (absent with it).
pub const BLUEPRINT_ITEM_TAG: &str = "item";
/// Air is never a camo (`AbstractBlockCamoContainerFactory.validateCamo`).
pub const AIR: &str = "minecraft:air";
/// The frame texture the client draws when no camo is set
/// (`textures/block/framed_block.png`).
pub const FRAME_SPRITE: &str = "framedblocks:block/framed_block";
/// The block entity compound entry holding the camo block's id.
pub const CAMO_TAG: &str = "Camo";
/// The block entity compound entry holding the item a break gives back.
pub const CAMO_ITEM_TAG: &str = "CamoItem";
/// The double panel's second camo block's id entry (upstream's second
/// `CamoContainer`, `FramedDoubleBlockEntity.CAMO_TWO_NBT_KEY`).
pub const CAMO_TWO_TAG: &str = "CamoTwo";
/// The double panel's second camo item entry.
pub const CAMO_ITEM_TWO_TAG: &str = "CamoItemTwo";

/// What a player holds when right-clicking a framed block.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Held<'a> {
    /// A block item: the block it places and its own item id.
    BlockItem { block: &'a str, item: &'a str },
    /// The framed hammer (`FramedConstants.Objects.FRAMED_HAMMER`).
    Hammer,
    /// Anything else, an empty hand included.
    Other,
}

/// What the right click does.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CamoAction<'a> {
    /// Put `block` on the frame and remember `item` for the drop.
    Apply { block: &'a str, item: &'a str },
    /// Take the camo off and give its item back.
    Remove,
    /// Leave the click to the game (it places the item, or does nothing).
    None,
}

/// Whether `block` is one of this port's frames.
pub fn is_frame_block(block: &str) -> bool {
    FRAMES.contains(&block)
}

/// Whether `block` is a marked special cube (bouncy or redstone): the only
/// shapes whose camo carries the aux frame overlay.
pub fn is_marked_cube(block: &str) -> bool {
    MARKED_CUBES.contains(&block)
}

/// The aux frame sprite a block wears over its camo, if any: a marked cube
/// with a camo set while the client setting is on
/// (`FramedMarkedCubeGeometry.java:40-57` — drawn only when the camo is
/// non-empty, and the marked geometry only exists when the setting is on).
/// The sprite is the aux model's whole texture: twelve corner texels at the
/// face edges and a transparent centre, so the camo shows through the middle
/// and only the border corners carry the slime/redstone mark.
pub fn marked_overlay(block: &str, has_camo: bool, enabled: bool) -> Option<&'static str> {
    if !has_camo || !enabled {
        return None;
    }
    match block {
        FRAMED_BOUNCY_CUBE => Some(SLIME_FRAME_SPRITE),
        FRAMED_REDSTONE_BLOCK => Some(REDSTONE_FRAME_SPRITE),
        _ => None,
    }
}

/// The aux model's box: a full cube scaled 1.002 about its centre (the aux
/// models' `transform`), in texels — half extent `8 x 1.002 = 8.016` about 8,
/// strictly outside the camo cube so its corner ticks sit over the camo.
pub const MARKED_OVERLAY_BOX: Cuboid = ([-0.016; 3], [16.016; 3]);

/// Whether `block` can be a camo: a block item's block, never air and never
/// another framed block (`findCamoFactory` returns null for an `IFramedBlock`
/// item). Every frame this port ships is a framed block.
pub fn is_camo_block(block: &str) -> bool {
    !block.is_empty() && block != AIR && !is_frame_block(block)
}

/// Whether a held stack may become a frame's camo. The frame's saved compound
/// keeps only the camo block's and item's ids (`Camo`/`CamoItem`), so a stack
/// whose components or damage carry data — a filled shulker box, a written
/// book's block form, a worn item — would come back as a plain stack when the
/// camo is removed or the frame broken. Such a stack is refused instead of
/// being stored lossily.
pub fn may_be_camo(components: bool, damage: u32) -> bool {
    !components && damage == 0
}

/// What a right click on a framed block does, from the held item and the camo
/// already set on the frame.
pub fn camo_action<'a>(held: Held<'a>, camo: Option<&str>) -> CamoAction<'a> {
    match (held, camo.filter(|block| is_camo_block(block))) {
        (Held::BlockItem { block, item }, None) if is_camo_block(block) => {
            CamoAction::Apply { block, item }
        }
        (Held::Hammer, Some(_)) => CamoAction::Remove,
        _ => CamoAction::None,
    }
}

/// Which way a wrench turns (upstream's `RotationDirection`): clockwise is
/// the plain click, counterclockwise the sneaking click.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Spin {
    /// `Rotation.CLOCKWISE_90`: north -> east -> south -> west.
    Clockwise,
    /// `Rotation.COUNTERCLOCKWISE_90`: north -> west -> south -> east.
    Counterclockwise,
}

/// What a wrench click does to a frame: the frame-state `writes` to apply,
/// and whether the block entity is notified, which carrier-rotates the camo
/// the same way (`applyWrenchRotation`).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct FrameSpin {
    pub writes: Vec<(String, String)>,
    pub carrier: Option<Spin>,
}

/// The value a horizontal facing takes after a quarter turn (`Direction.rotateY`).
fn turn_horizontal(value: &str, spin: Spin) -> &'static str {
    match (value, spin) {
        ("north", Spin::Clockwise) | ("south", Spin::Counterclockwise) => "east",
        ("east", Spin::Clockwise) | ("west", Spin::Counterclockwise) => "south",
        ("south", Spin::Clockwise) | ("north", Spin::Counterclockwise) => "west",
        ("west", Spin::Clockwise) | ("east", Spin::Counterclockwise) => "north",
        _ => "",
    }
}

fn prop_value<'a>(props: &'a [(String, String)], name: &str) -> Option<&'a str> {
    props
        .iter()
        .find(|(key, _)| key == name)
        .map(|(_, value)| value.as_str())
}

/// The framed wrench on a frame (PRIMARY mode, upstream's default:
/// `IFramedBlock.handleUse` checks `isWrenchRotationTool` before the block
/// entity ever sees the click). Per shape, from the upstream overrides:
/// stairs, the fence gate, the slope, the slope panel and the extended
/// slope panel Y-rotate their `facing` and notify
/// the block entity, so their camo carrier-rotates with them
/// (`FramedSlopeBlock.rotate` PRIMARY, `shouldNotifyBlockEntityOfWrenchRotation`
/// = the mode default); the pillar and the post (the same
/// `FramedPillarBlock` class, `FBContent.java:278,282`) cycle their axis
/// in both modes and directions (`FramedPillarBlock.rotate:52-55`,
/// `state.cycle(AXIS)`) and
/// never notifies (the default `TriState.FALSE`, `IFramedBlock.java:568-570`),
/// so its carrier is `None`; the slab cycles its
/// half property in both modes and directions (`FramedSlabBlock.rotate`),
/// which on this port's slab template is `type` bottom<->top (a double slab
/// has no half to cycle) and never notifies; the cube, the marked cubes and
/// the fence do not turn at all (the fence's `rotate` returns the state
/// itself) — `None`, the click upstream answers FAIL. The slab corner's
/// PRIMARY is the same facing turn with the carrier notified
/// (`FramedSlabCornerBlock.rotate:51-56` delegates PRIMARY to the default
/// rotation and `shouldNotifyBlockEntityOfWrenchRotation:69-71` returns
/// the mode default, TriState.DEFAULT for PRIMARY); its SECONDARY TOP
/// cycle is [`slab_corner_wrench_secondary`], unreachable in game until
/// the wrench-mode toggle this port has deferred globally is ported. The
/// slab edge's PRIMARY/SECONDARY pair is identical
/// (`FramedSlabEdgeBlock.rotate:53-58`, notify `:71-73` the mode
/// default), its SECONDARY cycle being [`slab_edge_wrench_secondary`].
/// The
/// half pillar (`FramedHalfPillarBlock.rotate:51-53`) cycles its
/// six-direction `facing` in both modes (`RotationDirection.cycle`, the
/// DOWN, UP, NORTH, SOUTH, WEST, EAST order) and never notifies (no
/// override of the `TriState.FALSE` default), so its carrier is `None`
/// too — unlike the corner pillar's horizontal turn with a carrier.
pub fn frame_wrench(block: &str, props: &[(String, String)], spin: Spin) -> Option<FrameSpin> {
    match block {
        FRAMED_STAIRS
        | FRAMED_FENCE_GATE
        | FRAMED_SLOPE
        | FRAMED_SLOPE_PANEL
        | FRAMED_EXTENDED_SLOPE_PANEL
        | FRAMED_PANEL
        | FRAMED_DOUBLE_PANEL
        | FRAMED_CORNER_PILLAR
        | FRAMED_SLAB_EDGE
        | FRAMED_SLAB_CORNER => {
            let turned = turn_horizontal(prop_value(props, "facing")?, spin);
            if turned.is_empty() {
                return None;
            }
            Some(FrameSpin {
                writes: vec![("facing".to_owned(), turned.to_owned())],
                carrier: Some(spin),
            })
        }
        FRAMED_PILLAR | FRAMED_POST => {
            let next = match prop_value(props, "axis") {
                Some("x") => "y",
                Some("y") => "z",
                Some("z") => "x",
                _ => return None,
            };
            Some(FrameSpin {
                writes: vec![("axis".to_owned(), next.to_owned())],
                carrier: None,
            })
        }
        FRAMED_HALF_PILLAR => {
            const ORDER: [&str; 6] = ["down", "up", "north", "south", "west", "east"];
            let at = ORDER
                .iter()
                .position(|dir| Some(*dir) == prop_value(props, "facing"))?;
            let next = match spin {
                Spin::Clockwise => ORDER[(at + 1) % ORDER.len()],
                Spin::Counterclockwise => ORDER[(at + ORDER.len() - 1) % ORDER.len()],
            };
            Some(FrameSpin {
                writes: vec![("facing".to_owned(), next.to_owned())],
                carrier: None,
            })
        }
        FRAMED_SLAB => {
            let flipped = match prop_value(props, "type") {
                Some("bottom") => "top",
                Some("top") => "bottom",
                _ => return None,
            };
            Some(FrameSpin {
                writes: vec![("type".to_owned(), flipped.to_owned())],
                carrier: None,
            })
        }
        _ => None,
    }
}

/// The framed wrench's SECONDARY mode on a framed slab corner
/// (`FramedSlabCornerBlock.java:51-56`): cycle `TOP`, and never notify
/// the block entity (the mode default is TriState.FALSE for SECONDARY,
/// `WrenchRotationMode.java:50-55`, returned at `:69-71`), so the camo
/// carrier stays put. The mode toggle itself (sneak-use the wrench in
/// the air) is the standing global deviation: this port's wrench has
/// no mode component, so PRIMARY is the only reachable mode in game.
pub fn slab_corner_wrench_secondary(top: bool) -> FrameSpin {
    FrameSpin {
        writes: vec![(
            "top".to_owned(),
            if top { "false" } else { "true" }.to_owned(),
        )],
        carrier: None,
    }
}

/// The framed wrench's SECONDARY mode on a framed slab edge
/// (`FramedSlabEdgeBlock.java:53-58`): cycle `TOP`, and never notify
/// the block entity (the mode default is TriState.FALSE for SECONDARY,
/// `WrenchRotationMode.java:50-55`, returned at `:71-73`), so the camo
/// carrier stays put. The mode toggle itself (sneak-use the wrench in
/// the air) is the standing global deviation: this port's wrench has
/// no mode component, so PRIMARY is the only reachable mode in game.
pub fn slab_edge_wrench_secondary(top: bool) -> FrameSpin {
    FrameSpin {
        writes: vec![(
            "top".to_owned(),
            if top { "false" } else { "true" }.to_owned(),
        )],
        carrier: None,
    }
}

/// The fraction of a block cell a click coordinate falls in along an
/// axis, inverted for a negative direction (`MathUtils.fractionInDir`,
/// `api/util/MathUtils.java:25-33`).
fn fraction_in_dir(coord: f64, positive: bool) -> f64 {
    let frac = coord - coord.floor();
    if positive { frac } else { 1.0 - frac }
}

/// The facing and half a placed framed slab corner takes from the
/// clicked face and the absolute click point
/// (`FramedSlabCornerBlock.getStateForPlacement:37-43`:
/// `withHalfOrQuarterFacing()` then `withTop()`,
/// `PlacementStateBuilder.java:183-221,262-287`). On a vertical face
/// the clicked XZ quarter picks the facing and the face itself picks
/// the half (UP is the bottom half, DOWN the top); on a horizontal
/// face the clicked half against the counter-clockwise neighbour
/// picks the facing and the clicked vertical half picks TOP. `None`
/// for a face that is neither.
pub fn slab_corner_placement(face: &str, click: [f64; 3]) -> Option<(&'static str, bool)> {
    let clockwise = |dir: &str| match dir {
        "north" => "east",
        "east" => "south",
        "south" => "west",
        _ => "north",
    };
    let opposite = |dir: &str| match dir {
        "north" => "south",
        "south" => "north",
        "east" => "west",
        _ => "east",
    };
    match face {
        "up" | "down" => {
            let x = fraction_in_dir(click[0], true);
            let z = fraction_in_dir(click[2], true);
            let mut dir = if z > 0.5 { "south" } else { "north" };
            if (x > 0.5) != (dir == "south") {
                dir = clockwise(dir);
            }
            Some((dir, face == "down"))
        }
        "north" | "south" | "east" | "west" => {
            let counter_clockwise = match face {
                "north" => "west",
                "west" => "south",
                "south" => "east",
                _ => "north",
            };
            let (coord, positive) = match counter_clockwise {
                "north" => (click[2], false),
                "south" => (click[2], true),
                "west" => (click[0], false),
                _ => (click[0], true),
            };
            let facing = if fraction_in_dir(coord, positive) > 0.5 {
                clockwise(opposite(face))
            } else {
                opposite(face)
            };
            Some((facing, fraction_in_dir(click[1], true) >= 0.5))
        }
        _ => None,
    }
}

/// The facing and half a placed framed slab edge takes from the
/// placer's horizontal direction, the clicked face and the absolute
/// click point (`FramedSlabEdgeBlock.getStateForPlacement:39-45`:
/// `withHorizontalFacing()` then `withTop()`,
/// `PlacementStateBuilder.java:70-88,262-287`). The facing is the
/// placer's looking direction on every face — unlike the slab corner,
/// it never comes from the click point; the half follows `withTop`
/// (DOWN is the top half, UP the bottom, a vertical face reads the
/// clicked vertical half). `None` for a placer direction or face that
/// is neither — the glue then writes nothing and the north/false
/// default stands.
pub fn slab_edge_placement(
    player_facing: &str,
    face: &str,
    click: [f64; 3],
) -> Option<(&'static str, bool)> {
    let facing = match player_facing {
        "north" => "north",
        "south" => "south",
        "east" => "east",
        "west" => "west",
        _ => return None,
    };
    let top = match face {
        "down" => true,
        "up" => false,
        "north" | "south" | "east" | "west" => fraction_in_dir(click[1], true) >= 0.5,
        _ => return None,
    };
    Some((facing, top))
}

/// Whether a property's legal values are exactly an axis's (`x`, `y`, `z`):
/// the value-class test upstream's default rotator makes, read from the
/// registry definition's values instead of the Java type.
fn is_axis_values(values: &[String]) -> bool {
    values.len() == 3
        && ["x", "y", "z"]
            .iter()
            .all(|axis| values.iter().any(|v| v == axis))
}

/// Whether a property's legal values are all directions.
fn is_direction_values(values: &[String]) -> bool {
    values.len() >= 2
        && values
            .iter()
            .all(|v| ["down", "up", "north", "south", "west", "east"].contains(&v.as_str()))
}

/// The camo writes of a carrier rotation (`adjustForCarrierRotation`: the
/// camo state rotates with its frame) — horizontal facings turn with the
/// frame, an axis swaps x/z under a quarter turn about Y, and up/down and
/// every other property stay. Only properties that change are returned.
pub fn carrier_rotate(
    props: &[(String, String)],
    defs: &[(String, Vec<String>)],
    spin: Spin,
) -> Vec<(String, String)> {
    let mut writes = Vec::new();
    for (name, value) in props {
        let Some((_, values)) = defs.iter().find(|(def_name, _)| def_name == name) else {
            continue;
        };
        let turned = if is_axis_values(values) {
            match value.as_str() {
                "x" => "z",
                "z" => "x",
                _ => "",
            }
        } else if is_direction_values(values) {
            turn_horizontal(value, spin)
        } else {
            ""
        };
        if !turned.is_empty() && turned != value {
            writes.push((name.clone(), turned.to_owned()));
        }
    }
    writes
}

/// The screwdriver on a camo (upstream's configuration tool): cycle the
/// first axis-or-direction property of the camo block's definition, in
/// definition (declaration) order — `DefaultBlockCamoRotator` — with the
/// registered single-property rotators upstream keeps for pillar blocks'
/// `axis` (the default finds it first on a log anyway), directional blocks'
/// `facing` (likewise), and the redstone lamp's `lit`. `defs` is the camo
/// block's registry definition (name, legal values) in declaration order.
/// `None` when the camo has no rotatable property — upstream's
/// `canRotateCamo() == false`, answered FAIL.
pub fn camo_cycle(
    block: &str,
    props: &[(String, String)],
    defs: &[(String, Vec<String>)],
) -> Option<Vec<(String, String)>> {
    let next_in = |values: &[String], current: &str| {
        let at = values.iter().position(|v| v == current)?;
        Some(values[(at + 1) % values.len()].clone())
    };
    if block == "minecraft:redstone_lamp"
        && let Some(lit) = prop_value(props, "lit")
        && let Some((_, values)) = defs.iter().find(|(name, _)| name == "lit")
        && let Some(next) = next_in(values, lit)
    {
        return Some(vec![("lit".to_owned(), next)]);
    }
    for (name, values) in defs {
        if !is_axis_values(values) && !is_direction_values(values) {
            continue;
        }
        let Some(current) = prop_value(props, name) else {
            continue;
        };
        if let Some(next) = next_in(values, current) {
            return Some(vec![(name.clone(), next)]);
        }
    }
    None
}

/// What a blueprint stack carries: the copied frame's block, its camo state
/// and the item a break gives that camo back — upstream's `BlueprintData`
/// (`block` + the one camo), without the modifier flags and overlay this
/// port has no state for.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct BlueprintCopy {
    /// The frame block that was copied.
    pub block: String,
    /// The camo state on it, or none when it was uncamo'd.
    pub camo: Option<String>,
    /// The item its camo drops as, or none with no camo (or a camo whose
    /// block has no item).
    pub camo_item: Option<String>,
}

/// The copy a sneak click on `frame_block` writes
/// (`FramedBlueprintItem.writeBlueprint`): the block and whatever camo it
/// wears. `None` off a shipped frame — upstream refuses off a framed block
/// entity.
pub fn blueprint_copy(
    frame_block: &str,
    camo: Option<&str>,
    camo_item: Option<&str>,
) -> Option<BlueprintCopy> {
    if !is_frame_block(frame_block) {
        return None;
    }
    let camo = camo.filter(|state| !state.is_empty());
    Some(BlueprintCopy {
        block: frame_block.to_owned(),
        camo: camo.map(ToOwned::to_owned),
        camo_item: camo.and_then(|_| {
            camo_item
                .filter(|item| !item.is_empty())
                .map(ToOwned::to_owned)
        }),
    })
}

/// What a click with the blueprint in hand does
/// (`FramedBlueprintItem.useOn`/`use`): sneaking copies on a frame and
/// clears anywhere else (the air use), a plain click applies a written
/// blueprint, and everything else falls through untouched.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum BlueprintGesture {
    /// Write the clicked frame's copy onto the held stack.
    Copy,
    /// Stamp the carried copy onto the clicked frame.
    Apply,
    /// Erase the carried copy (sneak-use in air).
    Clear,
    /// Leave the click to the game.
    Pass,
}

/// The click rule: `written` says the held blueprint carries a copy,
/// `on_frame` that the click landed on a frame.
pub fn blueprint_click(written: bool, sneaking: bool, on_frame: bool) -> BlueprintGesture {
    if sneaking {
        if on_frame {
            BlueprintGesture::Copy
        } else {
            BlueprintGesture::Clear
        }
    } else if written && on_frame {
        BlueprintGesture::Apply
    } else {
        BlueprintGesture::Pass
    }
}

/// What applying a carried copy puts on a frame
/// (`FramedBlockEntity.applyBlueprintData`): its camo, or nothing when the
/// copied frame wore none — upstream sets the empty camo, clearing the
/// target's.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum BlueprintStamp<'a> {
    /// Put `state` on the frame; `item` is what a break gives back (empty
    /// when the camo's block has no item).
    Camo { state: &'a str, item: &'a str },
    /// Clear the frame's camo.
    Clear,
}

/// The stamp `data` applies.
pub fn blueprint_stamp(data: &BlueprintCopy) -> BlueprintStamp<'_> {
    match data.camo.as_deref() {
        Some(state) => BlueprintStamp::Camo {
            state,
            item: data.camo_item.as_deref().unwrap_or(""),
        },
        None => BlueprintStamp::Clear,
    }
}

/// What stamping a camo costs the player (`FramedBlueprintItem`): upstream
/// refuses a survival apply whose materials are missing
/// (`checkMissingMaterials`, `:137-184`) and consumes them from the
/// inventory only after a successful place in survival
/// (`consumeItems`, `:195-236`); creative (`instabuild`) always builds.
/// This port stamps the clicked existing frame instead of placing a new
/// block (0.2.10 deviation 1), so the frame item is not a material here —
/// the camo item (the stack a break returns, `:275-281`) is: exactly one,
/// or no stamp. A camo with no item costs nothing, as upstream skips its
/// empty drop stack.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum BlueprintConsume {
    /// Stamp without taking anything (creative, or a camo with no item).
    StampFree,
    /// Stamp, then take exactly one matching camo item from the inventory.
    ConsumeOne,
    /// Do not stamp: survival holds no matching camo item.
    Refuse,
}

/// The cost of stamping a camo whose item is `item` when the player's
/// inventory holds `held` of it: creative is exempt, a missing item id
/// (a camo whose block has no item) is free, survival with none held
/// refuses, and survival with at least one held consumes exactly one.
#[must_use]
pub fn blueprint_consume(creative: bool, item: Option<&str>, held: u32) -> BlueprintConsume {
    let item = item.filter(|item| !item.is_empty());
    if creative || item.is_none() {
        BlueprintConsume::StampFree
    } else if held >= 1 {
        BlueprintConsume::ConsumeOne
    } else {
        BlueprintConsume::Refuse
    }
}

/// The blueprint item's model: the written sheet when the stack carries a
/// copy, the blank sheet otherwise (upstream's condition item model).
pub fn blueprint_model(written: bool) -> &'static str {
    if written {
        "framedblocks:item/framed_blueprint_written"
    } else {
        "framedblocks:item/framed_blueprint"
    }
}

/// The camo applicator (`FBContent.ITEM_CAMO_APPLICATOR`): a tool that holds
/// camo stacks inside itself and stamps them on frames.
pub const FRAMED_APPLICATOR: &str = "framedblocks:camo_applicator";
/// How many camo stacks the applicator holds (`CamoApplicatorContent.CAMO_COUNT`).
pub const APPLICATOR_SLOTS: usize = 16;
/// The `custom_data` entry holding the applicator's content and config,
/// inside [`ITEM_CAMO_KEY`]:
/// `{framedblocks: {applicator: {selected, slot0..slot15: {item, count}}}}`
/// — upstream's `DC_TYPE_APPLICATOR_CONTENT` + `_CONFIG` in Horizon carrier
/// form. Only plain block-item stacks are stored (item id + count), like the
/// frame's own `{Camo, CamoItem}` store.
pub const APPLICATOR_KEY: &str = "applicator";
/// The selected-slot entry inside [`APPLICATOR_KEY`] (upstream's
/// `selected_slot`; the mode itself is not carried — see [`applicator_apply`]).
pub const APPLICATOR_SELECTED_TAG: &str = "selected";
/// A stored slot's item entry inside its `{item, count}` compound.
pub const APPLICATOR_ITEM_TAG: &str = "item";
/// A stored slot's count entry inside its `{item, count}` compound.
pub const APPLICATOR_COUNT_TAG: &str = "count";

/// The `custom_data` key of applicator slot `slot` (`slot0`..`slot15`).
pub fn applicator_slot_key(slot: usize) -> String {
    format!("slot{slot}")
}

/// What an applicator stack carries: its 16 internal camo stacks (item id +
/// count each) and the selected slot — upstream's `CamoApplicatorContent`
/// plus the `selectedSlot` of its config, without the modifier stacks and
/// mode this port does not carry (the gate's blocked parts).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ApplicatorContent {
    /// One entry per internal slot, always [`APPLICATOR_SLOTS`] long.
    pub slots: Vec<Option<(String, u32)>>,
    /// The slot an apply draws from (upstream's default slot 0).
    pub selected: usize,
}

impl ApplicatorContent {
    /// The empty applicator: every slot empty, slot 0 selected (upstream's
    /// `CamoApplicatorContent.EMPTY` + `CamoApplicatorConfig.DEFAULT`).
    pub fn blank() -> Self {
        ApplicatorContent {
            slots: vec![None; APPLICATOR_SLOTS],
            selected: 0,
        }
    }

    /// Whether no slot holds a stack.
    pub fn is_blank(&self) -> bool {
        self.slots.iter().all(Option::is_none)
    }

    /// The selected slot's stack, when it holds one (upstream's
    /// `getCamoStack(selectedSlot)`).
    pub fn selected_stack(&self) -> Option<(usize, &str, u32)> {
        let slot = self.selected.min(APPLICATOR_SLOTS - 1);
        self.slots
            .get(slot)
            .and_then(|entry| entry.as_ref())
            .map(|(item, count)| (slot, item.as_str(), *count))
    }
}

/// Deposits `count` of `item` into the applicator (the GUI slot write,
/// `CamoApplicatorUtils.setCamoInContent`): a matching slot is topped up to
/// `max_stack` first, then the first empty slot takes the rest. Answers the
/// leftover that stayed with the player because every slot was full.
pub fn applicator_deposit(
    content: &mut ApplicatorContent,
    item: &str,
    mut count: u32,
    max_stack: u32,
) -> u32 {
    if content.slots.len() != APPLICATOR_SLOTS {
        content.slots.resize(APPLICATOR_SLOTS, None);
    }
    if count == 0 || item.is_empty() || max_stack == 0 {
        return count;
    }
    for entry in content.slots.iter_mut() {
        if count == 0 {
            break;
        }
        if let Some((held, held_count)) = entry.as_mut()
            && held == item
        {
            let room = max_stack.saturating_sub(*held_count);
            let taken = room.min(count);
            *held_count += taken;
            count -= taken;
        }
    }
    for entry in content.slots.iter_mut() {
        if count == 0 {
            break;
        }
        if entry.is_none() {
            let taken = max_stack.min(count);
            *entry = Some((item.to_owned(), taken));
            count -= taken;
        }
    }
    count
}

/// Withdraws up to `amount` of slot `slot`'s stack from the applicator (the
/// GUI take-back): answers what was taken, or `None` for an empty or
/// out-of-range slot. An emptied slot becomes empty; the selection is not
/// moved (upstream advances it only after an application).
pub fn applicator_withdraw(
    content: &mut ApplicatorContent,
    slot: usize,
    amount: u32,
) -> Option<(String, u32)> {
    let entry = content.slots.get_mut(slot)?;
    let (item, held) = entry.as_ref()?;
    let taken = (*held).min(amount);
    if taken == 0 {
        return None;
    }
    let item = item.clone();
    if taken == *held {
        *entry = None;
    } else if let Some((_, left)) = entry.as_mut() {
        *left -= taken;
    }
    Some((item, taken))
}

/// What a click with the applicator in hand does on a frame
/// (`FramedBlockEntity.handleInteraction`): the applicator branch runs only
/// on an empty camo — applying there, or FAILing the click when the selected
/// slot is blank — and everywhere else the click falls through.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ApplicatorGesture {
    /// Stamp the selected slot's camo on the empty frame.
    Apply,
    /// Consume the click without writing (a blank applicator on an empty
    /// frame: upstream's `FAIL`, which stops any UI from opening).
    Fail,
    /// Leave the click to the game.
    Pass,
}

/// The click rule: `frame_has_camo` is the clicked frame's camo state,
/// `loaded` whether the applicator's selected slot holds a stack.
pub fn applicator_click(frame_has_camo: bool, loaded: bool) -> ApplicatorGesture {
    if frame_has_camo {
        ApplicatorGesture::Pass
    } else if loaded {
        ApplicatorGesture::Apply
    } else {
        ApplicatorGesture::Fail
    }
}

/// What one application took from the applicator: the slot it drew from and
/// the item it stamped.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ApplicatorUse {
    pub slot: usize,
    pub item: String,
}

/// Applies the selected slot once (`CamoApplicatorImpl.apply`): in survival
/// the internal stack shrinks by exactly one (creative extracts nothing),
/// and in upstream's default AUTO_INCREMENT mode a slot emptied by the
/// application advances the selection to the first non-empty slot after it,
/// wrapping — or stays when none is filled. `None` when the selected slot
/// is blank, which is upstream's `canApplyCamo() == false`.
pub fn applicator_apply(content: &mut ApplicatorContent, creative: bool) -> Option<ApplicatorUse> {
    let (slot, item, count) = content.selected_stack()?;
    let item = item.to_owned();
    if creative {
        return Some(ApplicatorUse { slot, item });
    }
    if let Some(entry) = content.slots.get_mut(slot) {
        if count <= 1 {
            *entry = None;
        } else if let Some((_, left)) = entry.as_mut() {
            *left -= 1;
        }
    }
    if content.slots[slot].is_none() {
        // `findFirstNonEmptyCamoSlotAfter`: the next filled slot, wrapping,
        // or the same slot when none is filled.
        let mut next = (slot + 1) % APPLICATOR_SLOTS;
        while next != slot && content.slots[next].is_none() {
            next = (next + 1) % APPLICATOR_SLOTS;
        }
        content.selected = next;
    }
    Some(ApplicatorUse { slot, item })
}

/// One box of a frame's shape: its `from` and `to` corners in texels, 16 to a
/// block, as a block model's element (`BlockEntityDrawContext::cube` takes them
/// as they are; `FaceSprite::quad_on` takes them in blocks, divided by 16).
pub type Cuboid = ([f32; 3], [f32; 3]);

/// A whole block's box.
const FULL: Cuboid = ([0.0; 3], [16.0; 3]);

/// The boxes a frame is drawn as, from its own block state's properties
/// (`prop` gives a property's value by name, none when the state has none). The
/// frame's own model is empty, so this is the shape the client draws it and
/// wears the camo on. Upstream builds each shape from the vanilla block it
/// copies (`SlabBlock`, `StairBlock`, `FenceBlock`, `FenceGateBlock`), except
/// the slope, whose bands are upstream's own shape (`SlopeShapes`), the
/// slope panel (`SlopePanelShapes`) and the extended slope panel
/// (`ExtendedSlopePanelShapes`); the cube
/// is the whole block whatever its state.
pub fn frame_boxes(block: &str, prop: &dyn Fn(&str) -> Option<String>) -> Vec<Cuboid> {
    let get = |key: &str| prop(key).unwrap_or_default();
    let flag = |key: &str| get(key) == "true";
    match block {
        FRAMED_SLAB => match get("type").as_str() {
            "top" => vec![([0.0, 8.0, 0.0], [16.0, 16.0, 16.0])],
            "double" => vec![FULL],
            _ => vec![([0.0, 0.0, 0.0], [16.0, 8.0, 16.0])],
        },
        FRAMED_STAIRS => stairs(&get("facing"), get("half") == "top", &get("shape")),
        FRAMED_FENCE => fence([flag("north"), flag("east"), flag("south"), flag("west")]),
        FRAMED_FENCE_GATE => gate(&get("facing"), flag("open"), flag("in_wall")),
        FRAMED_SLOPE => slope(&get("facing"), &get("slope_type")),
        FRAMED_SLOPE_PANEL => slope_panel(&get("facing"), &get("rotation"), flag("front")),
        FRAMED_EXTENDED_SLOPE_PANEL => extended_slope_panel(&get("facing"), &get("rotation")),
        FRAMED_PANEL => panel(&get("facing")),
        FRAMED_CORNER_PILLAR => corner_pillar(&get("facing")),
        FRAMED_SLAB_EDGE => slab_edge(&get("facing"), flag("top")),
        FRAMED_SLAB_CORNER => slab_corner(&get("facing"), flag("top")),
        FRAMED_PILLAR => pillar(&get("axis")),
        FRAMED_POST => post(&get("axis")),
        FRAMED_HALF_PILLAR => half_pillar(&get("facing")),
        // The double panel's own shape is the full cube (`Shapes.block()`,
        // `BlockType.java:85`); its two camos are cut to the two half panels
        // by [`double_panel_halves`].
        FRAMED_DOUBLE_PANEL => vec![FULL],
        _ => vec![FULL],
    }
}

/// `cuboid` turned `quarter_turns` clockwise seen from above, about the block's
/// centre (a model's `y` rotation of 90 degrees each).
fn turn(cuboid: Cuboid, quarter_turns: u32) -> Cuboid {
    let (mut from, mut to) = cuboid;
    for _ in 0..quarter_turns % 4 {
        (from, to) = (
            [16.0 - to[2], from[1], from[0]],
            [16.0 - from[2], to[1], to[0]],
        );
    }
    (from, to)
}

/// The part of a stair's upper (or, upside down, lower) layer on the side `dx`,
/// `dz` of the block (east is +x, south is +z; 0 is both halves).
fn step_box(dx: i32, dz: i32, y: (f32, f32)) -> Cuboid {
    let span = |d: i32| match d {
        1 => (8.0, 16.0),
        -1 => (0.0, 8.0),
        _ => (0.0, 16.0),
    };
    let (x0, x1) = span(dx);
    let (z0, z1) = span(dz);
    ([x0, y.0, z0], [x1, y.1, z1])
}

/// `StairBlock`'s shape: a slab, and on it the step. A stair's `facing` is the
/// side its tall part is on; `left` and `right` are as seen facing that way.
fn stairs(facing: &str, top: bool, shape: &str) -> Vec<Cuboid> {
    let (base_y, step_y) = if top {
        ((8.0, 16.0), (0.0, 8.0))
    } else {
        ((0.0, 8.0), (8.0, 16.0))
    };
    let mut boxes = vec![([0.0, base_y.0, 0.0], [16.0, base_y.1, 16.0])];
    let back = match facing {
        "east" => (1, 0),
        "west" => (-1, 0),
        "south" => (0, 1),
        _ => (0, -1),
    };
    // Left is a quarter turn counterclockwise from above: (x, z) -> (z, -x).
    let left = (back.1, -back.0);
    let right = (-left.0, -left.1);
    let front = (-back.0, -back.1);
    let sum = |a: (i32, i32), b: (i32, i32)| (a.0 + b.0, a.1 + b.1);
    match shape {
        "outer_left" | "outer_right" => {
            let side = if shape == "outer_left" { left } else { right };
            let corner = sum(back, side);
            boxes.push(step_box(corner.0, corner.1, step_y));
        }
        "inner_left" | "inner_right" => {
            let side = if shape == "inner_left" { left } else { right };
            let corner = sum(front, side);
            boxes.push(step_box(back.0, back.1, step_y));
            boxes.push(step_box(corner.0, corner.1, step_y));
        }
        _ => boxes.push(step_box(back.0, back.1, step_y)),
    }
    boxes
}

/// `FenceBlock`'s look: the post, and two bars towards each connected side
/// (`connected` is north, east, south, west).
fn fence(connected: [bool; 4]) -> Vec<Cuboid> {
    let mut boxes = vec![([6.0, 0.0, 6.0], [10.0, 16.0, 10.0])];
    for (turns, on) in connected.into_iter().enumerate() {
        if !on {
            continue;
        }
        for (low, high) in [(6.0, 9.0), (12.0, 15.0)] {
            boxes.push(turn(([7.0, low, 0.0], [9.0, high, 6.0]), turns as u32));
        }
    }
    boxes
}

/// `FenceGateBlock`'s look, built for a gate facing south and turned to
/// `facing`: two posts and either the closed bars or the two open leaves, all
/// three texels lower in a wall.
fn gate(facing: &str, open: bool, in_wall: bool) -> Vec<Cuboid> {
    let mut boxes: Vec<Cuboid> = vec![
        ([0.0, 5.0, 7.0], [2.0, 16.0, 9.0]),
        ([14.0, 5.0, 7.0], [16.0, 16.0, 9.0]),
    ];
    if open {
        for (x0, x1) in [(0.0, 2.0), (14.0, 16.0)] {
            boxes.push(([x0, 6.0, 9.0], [x1, 9.0, 13.0]));
            boxes.push(([x0, 12.0, 9.0], [x1, 15.0, 13.0]));
            boxes.push(([x0, 6.0, 13.0], [x1, 15.0, 15.0]));
        }
    } else {
        boxes.push(([2.0, 6.0, 7.0], [14.0, 9.0, 9.0]));
        boxes.push(([2.0, 12.0, 7.0], [14.0, 15.0, 9.0]));
        boxes.push(([6.0, 9.0, 7.0], [10.0, 12.0, 9.0]));
    }
    let drop = if in_wall { 3.0 } else { 0.0 };
    let turns = match facing {
        "south" => 0,
        "west" => 1,
        "north" => 2,
        _ => 3,
    };
    boxes
        .into_iter()
        .map(|(mut from, mut to)| {
            from[1] -= drop;
            to[1] -= drop;
            turn((from, to), turns)
        })
        .collect()
}

/// A slope's wedge as four bands (`SlopeShapes`: upstream's voxel shape for
/// the slope is exactly these bands — a stepped wedge, rendered stepped here
/// where upstream cuts a smooth diagonal into the camo's quads). Built for a
/// north-facing slope and turned to `facing`: `bottom` rises toward the
/// facing (full depth at the bottom band, shrinking northward as it rises);
/// `top` is the same bands flipped in Y (upstream's 180-degree rotation
/// about Z, which is a Y-flip on these full-width bands); `horizontal` runs
/// the bands along X instead, full height, so its facing and
/// counter-clockwise faces are whole (upstream's full-face predicate). An
/// unrecognised type reads as `bottom`, the placed default. `alt_slope` does
/// not change the shape upstream (`SlopeShapes` keys on dir+type only), so
/// it is not read here.
fn slope(facing: &str, slope_type: &str) -> Vec<Cuboid> {
    let band = |i: usize| 4.0 * i as f32;
    let bands: Vec<Cuboid> = match slope_type {
        "top" => (0..4)
            .map(|i| {
                (
                    [0.0, 12.0 - band(i), 0.0],
                    [16.0, 16.0 - band(i), 16.0 - band(i)],
                )
            })
            .collect(),
        "horizontal" => (0..4)
            .map(|i| ([band(i), 0.0, 0.0], [band(i) + 4.0, 16.0, 16.0 - band(i)]))
            .collect(),
        _ => (0..4)
            .map(|i| ([0.0, band(i), 0.0], [16.0, band(i) + 4.0, 16.0 - band(i)]))
            .collect(),
    };
    let turns = match facing {
        "east" => 1,
        "south" => 2,
        "west" => 3,
        _ => 0,
    };
    bands
        .into_iter()
        .map(|cuboid| turn(cuboid, turns))
        .collect()
}

/// A slope panel's wedge (`SlopePanelShapes`: upstream's voxel shape is two
/// overlapping boxes — a full-height band a quarter deep, and a bottom-half
/// band a half deep — returned here disjoint, as the bottom band plus the
/// top band above the quarter-depth part, so no face is drawn twice; the
/// union is the same). Built for a north-facing `up` panel and turned:
/// `down` is the same boxes flipped in Y (upstream's 180-degree rotation
/// about Z, `SlopePanelShapes.java:76`); `right`/`left` turn the half band
/// to a side full-height (`:72,80`, the Z rotations UP->EAST/WEST applied
/// to the disjoint boxes); `front` shifts both bands half a block toward
/// the south in the base frame (`:70,74,78,82`, the `(0,0,.5)` move, made
/// before the facing turn at `:51-52`); an unrecognised rotation reads as
/// `up`, the placed default. `alt_slope` does not change the shape upstream
/// (the shape index keys on facing+rotation+front only, `:55-61`), so it is
/// not read here.
fn slope_panel(facing: &str, rotation: &str, front: bool) -> Vec<Cuboid> {
    let base: Vec<Cuboid> = vec![
        ([0.0, 0.0, 0.0], [16.0, 8.0, 8.0]),
        ([0.0, 8.0, 0.0], [16.0, 16.0, 4.0]),
    ];
    let turned: Vec<Cuboid> = base
        .into_iter()
        .map(|(from, to)| match rotation {
            "down" => (
                [16.0 - to[0], 16.0 - to[1], from[2]],
                [16.0 - from[0], 16.0 - from[1], to[2]],
            ),
            "right" => (
                [from[1], 16.0 - to[0], from[2]],
                [to[1], 16.0 - from[0], to[2]],
            ),
            "left" => (
                [16.0 - to[1], from[0], from[2]],
                [16.0 - from[1], to[0], to[2]],
            ),
            _ => (from, to),
        })
        .collect();
    let shifted: Vec<Cuboid> = if front {
        turned
            .into_iter()
            .map(|(from, to)| {
                (
                    [from[0], from[1], from[2] + 8.0],
                    [to[0], to[1], to[2] + 8.0],
                )
            })
            .collect()
    } else {
        turned
    };
    let turns = match facing {
        "east" => 1,
        "south" => 2,
        "west" => 3,
        _ => 0,
    };
    shifted
        .into_iter()
        .map(|cuboid| turn(cuboid, turns))
        .collect()
}

/// An extended slope panel's wedge (`ExtendedSlopePanelShapes.java:51-58`:
/// the fixed NORTH panel — `CommonShapes.PANEL`, a full-height band a half
/// deep at the north edge — unioned with the plain slope panel's FRONT
/// bands for the rotation). The front bands lie at z 8..16 in the base
/// frame (the `(0,0,.5)` move after the Z-rotations, which do not change
/// z), so the panel and the two front bands are already disjoint and no
/// face is drawn twice. `rotation` turns only the front bands (up/down
/// flip them in Y, right/left turn them to a side — the [`slope_panel`]
/// transforms at front=true); the panel itself is turned only by
/// `facing`, here and upstream (`:61-67`, base NORTH). There is no
/// `front` property on this block (`FramedExtendedSlopePanelBlock.java:33`
/// adds facing + rotation only; `alt_slope` comes from `SlopeToggleBlock`
/// and does not change the shape, `:42-46`), so it is not read here.
fn extended_slope_panel(facing: &str, rotation: &str) -> Vec<Cuboid> {
    let mut boxes: Vec<Cuboid> = vec![([0.0, 0.0, 0.0], [16.0, 16.0, 8.0])];
    boxes.extend(slope_panel("north", rotation, true));
    let turns = match facing {
        "east" => 1,
        "south" => 2,
        "west" => 3,
        _ => 0,
    };
    boxes
        .into_iter()
        .map(|cuboid| turn(cuboid, turns))
        .collect()
}

/// A framed panel (`CommonShapes.PANEL`, `api/shapes/CommonShapes.java:25-28`:
/// `Block.box(0,0,0,16,16,8)` for NORTH, "indexed by the direction towards
/// the outer face", turned by facing only — `PANEL_GENERATOR` keys states on
/// `FACING_HOR` alone, `:89-95`). The camo is cut to this same box upstream
/// (`TemplateSpecs.panel()`, `TemplateSpecs.java:89-95`: the slab model
/// rotated X R270 and horizontally rotated by facing). An unrecognised
/// facing reads as north, the placed default.
fn panel(facing: &str) -> Vec<Cuboid> {
    let turns = match facing {
        "east" => 1,
        "south" => 2,
        "west" => 3,
        _ => 0,
    };
    vec![turn(([0.0, 0.0, 0.0], [16.0, 16.0, 8.0]), turns)]
}

/// A framed corner pillar (`CommonShapes.CORNER_PILLAR`,
/// `api/shapes/CommonShapes.java:36-39`: `Block.box(0,0,0,8,16,8)` for
/// NORTH — the northwest quarter, its first outer face north and the
/// counter-clockwise neighbour west — turned by `facing` only
/// (`CornerPillarShapes.java:19-20`). The camo is cut to this same quarter
/// upstream (`TemplateSpecs.cornerPillar()`, `TemplateSpecs.java:97-102`:
/// the slab-edge template rotated Z R90, horizontally rotated by facing).
/// An unrecognised facing reads as north, the placed default.
fn corner_pillar(facing: &str) -> Vec<Cuboid> {
    let turns = match facing {
        "east" => 1,
        "south" => 2,
        "west" => 3,
        _ => 0,
    };
    vec![turn(([0.0, 0.0, 0.0], [8.0, 16.0, 8.0]), turns)]
}

/// A framed slab corner (`SlabCornerShapes.java:19-21`: the quarter
/// boxes `(0,0,0,8,8,8)` bottom and `(0,8,0,8,16,8)` top, both for
/// NORTH — the northwest quarter — turned by `facing` with the same
/// horizontal rotations as the corner pillar, `TOP` selecting the
/// half, `SlabCornerShapes.java:24-27`). The camo is cut to this same
/// box upstream (`TemplateSpecs.java:36`, the top/bottom horizontal
/// facing spec). An unrecognised facing reads as north and an absent
/// `top` as the bottom half, the placed defaults
/// (`FramedSlabCornerBlock.java:27`).
fn slab_corner(facing: &str, top: bool) -> Vec<Cuboid> {
    let turns = match facing {
        "east" => 1,
        "south" => 2,
        "west" => 3,
        _ => 0,
    };
    let (y0, y1) = if top { (8.0, 16.0) } else { (0.0, 8.0) };
    vec![turn(([0.0, y0, 0.0], [8.0, y1, 8.0]), turns)]
}

/// A framed slab edge (`CommonShapes.SLAB_EDGE`,
/// `api/shapes/CommonShapes.java:30-34`: `Block.box(0,0,0,16,8,8)`
/// bottom and `(0,8,0,16,16,8)` top, both for NORTH — the north
/// half-depth band — turned by `facing` with the same horizontal
/// rotations as the slab corner, `TOP` selecting the half,
/// `SlabEdgeShapes.java:19-21`). The camo is cut to this same box
/// upstream (`TemplateSpecs.java:35`, the top/bottom horizontal
/// facing spec). An unrecognised facing reads as north and an absent
/// `top` as the bottom half, the placed defaults
/// (`FramedSlabEdgeBlock.java:29`).
fn slab_edge(facing: &str, top: bool) -> Vec<Cuboid> {
    let turns = match facing {
        "east" => 1,
        "south" => 2,
        "west" => 3,
        _ => 0,
    };
    let (y0, y1) = if top { (8.0, 16.0) } else { (0.0, 8.0) };
    vec![turn(([0.0, y0, 0.0], [16.0, y1, 8.0]), turns)]
}

/// A framed pillar (`PillarShapes.PILLAR`, `common/data/shapes/pillar/
/// PillarShapes.java:15,21-39`: thickness 8 gives min 4, max 12, so the
/// central 8x8 column `Block.box(0,4,4,16,12,12)` for X,
/// `(4,0,4,12,16,12)` for Y and `(4,4,0,12,12,16)` for Z, keyed on `AXIS`
/// alone). The camo is cut to this same box upstream
/// (`TemplateSpecs.PILLAR`, `TemplateSpecs.java:68`, `createAxisSpec`).
/// An unrecognised axis reads as y, the placed/item-model default
/// (`FramedPillarBlock.java:68-70`).
fn pillar(axis: &str) -> Vec<Cuboid> {
    vec![match axis {
        "x" => ([0.0, 4.0, 4.0], [16.0, 12.0, 12.0]),
        "z" => ([4.0, 4.0, 0.0], [12.0, 12.0, 16.0]),
        _ => ([4.0, 0.0, 4.0], [12.0, 16.0, 12.0]),
    }]
}

/// A framed post (`PillarShapes.POST`, `common/data/shapes/pillar/
/// PillarShapes.java:16,21-39`: thickness 4 gives min 6, max 10, so the
/// narrow central column `Block.box(0,6,6,16,10,10)` for X,
/// `(6,0,6,10,16,10)` for Y and `(6,6,0,10,10,16)` for Z, keyed on `AXIS`
/// alone; `BlockType.java:181` gives the post this generator where the
/// pillar has thickness 8). The camo is cut to this same box upstream
/// (`TemplateSpecs.post()`, `TemplateSpecs.java:380-384`, the POST
/// template turned by the axis). An unrecognised axis reads as y, the
/// placed/item-model default (`FramedPillarBlock.java:68-70`, shared).
fn post(axis: &str) -> Vec<Cuboid> {
    vec![match axis {
        "x" => ([0.0, 6.0, 6.0], [16.0, 10.0, 10.0]),
        "z" => ([6.0, 6.0, 0.0], [10.0, 10.0, 16.0]),
        _ => ([6.0, 0.0, 6.0], [10.0, 16.0, 10.0]),
    }]
}

/// A framed half pillar (`HalfPillarShapes.java:17-22`: the pillar's
/// 8x8 cross-section — 4..12 on both perpendicular axes — extruded over
/// the half toward `facing`: north `(4,4,0,12,12,8)`, south
/// `(4,4,8,12,12,16)`, east `(8,4,4,16,12,12)`, west `(0,4,4,8,12,12)`,
/// up `(4,8,4,12,16,12)`, down `(4,0,4,12,8,12)`, keyed on the
/// six-direction `FACING` alone). The camo is cut to this same box
/// upstream (`TemplateSpecs.java:69`, the facing spec). An unrecognised
/// facing reads as north, the placed default (`FramedHalfPillarBlock`
/// carries the vanilla FACING default north).
fn half_pillar(facing: &str) -> Vec<Cuboid> {
    vec![match facing {
        "south" => ([4.0, 4.0, 8.0], [12.0, 12.0, 16.0]),
        "east" => ([8.0, 4.0, 4.0], [16.0, 12.0, 12.0]),
        "west" => ([0.0, 4.0, 4.0], [8.0, 12.0, 12.0]),
        "up" => ([4.0, 8.0, 4.0], [12.0, 16.0, 12.0]),
        "down" => ([4.0, 0.0, 4.0], [12.0, 8.0, 12.0]),
        _ => ([4.0, 4.0, 0.0], [12.0, 12.0, 8.0]),
    }]
}

/// The facing a placed framed half pillar takes from the face it was
/// clicked on (`FramedHalfPillarBlock.getStateForPlacement`, `:43-48`:
/// `withTargetFacing()` — the opposite of the clicked face,
/// `PlacementStateBuilder.java:164-175`). `""` for no such face, when
/// the placement writes nothing.
#[must_use]
pub fn half_pillar_facing_for_face(face: &str) -> &'static str {
    match face {
        "down" => "up",
        "up" => "down",
        "north" => "south",
        "south" => "north",
        "east" => "west",
        "west" => "east",
        _ => "",
    }
}

/// The axis a placed framed pillar or post takes from the face it was
/// clicked on (`FramedPillarBlock.getStateForPlacement`, `:43-49`, one
/// class for both, `FBContent.java:278,282`:
/// `getClickedFace().getAxis()` — down/up are y, north/south z, east/west
/// x). `""` for no such face, when the placement writes nothing.
#[must_use]
pub fn pillar_axis_for_face(face: &str) -> &'static str {
    match face {
        "down" | "up" => "y",
        "north" | "south" => "z",
        "east" | "west" => "x",
        _ => "",
    }
}

/// Which half of a double panel a click landed on: the first half is the
/// panel turned by the block's `facing`, the second the panel turned by its
/// opposite (`DoubleBlockParts.stateOne/stateTwo`,
/// `FramedDoublePanelBlock.java:70-80`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum DoubleHalf {
    /// The half towards `facing` (upstream's first camo).
    First,
    /// The half towards the opposite of `facing` (upstream's second camo).
    Second,
}

/// The horizontal direction opposite `facing`, or `""` for none of the four.
fn opposite_horizontal(facing: &str) -> &'static str {
    match facing {
        "north" => "south",
        "south" => "north",
        "east" => "west",
        "west" => "east",
        _ => "",
    }
}

/// The two camo cuts of a double panel facing `facing`: the first camo wears
/// the panel box turned by `facing`, the second the panel box turned by its
/// opposite (`calculateParts`, `FramedDoublePanelBlock.java:70-80`, drawn by
/// the merged double model at `FBClient.java:291`).
#[must_use]
pub fn double_panel_halves(facing: &str) -> (Vec<Cuboid>, Vec<Cuboid>) {
    (panel(facing), panel(opposite_horizontal(facing)))
}

/// How far into the block the local fraction `local` (0 to 1 along each axis)
/// points along `dir` (`MathUtils.fractionInDir`, `MathUtils.java:25-33` for
/// a point already inside the block).
fn fraction_towards(local: [f64; 3], dir: [i32; 3]) -> f64 {
    match dir {
        [1, 0, 0] => local[0],
        [-1, 0, 0] => 1.0 - local[0],
        [0, 1, 0] => local[1],
        [0, -1, 0] => 1.0 - local[1],
        [0, 0, 1] => local[2],
        [0, 0, -1] => 1.0 - local[2],
        _ => 0.0,
    }
}

/// The direction vector of a horizontal facing, or `[0, 0, 0]` for none.
fn horizontal_vector(facing: &str) -> [i32; 3] {
    match facing {
        "north" => [0, 0, -1],
        "south" => [0, 0, 1],
        "east" => [1, 0, 0],
        "west" => [-1, 0, 0],
        _ => [0, 0, 0],
    }
}

/// Which half of a double panel facing `facing` the click on `face` at the
/// local point `local` (fractions of the block) touched. Upstream decides by
/// clipping the click ray against both half shapes and taking the nearer
/// (`hitSecondary`, `FramedDoubleBlockEntity.java:249-275`): on a face along
/// the facing axis that is the half that face belongs to; on a side face it
/// is the half the hit point lies in. The pin's click carries the face and
/// the hit point but no ray, so the point's half stands in for the clip —
/// they differ only within a look-vector's sixteenth of the centre plane.
#[must_use]
pub fn double_panel_half(facing: &str, face: [i32; 3], local: [f64; 3]) -> DoubleHalf {
    let towards = horizontal_vector(facing);
    if towards == [0, 0, 0] {
        return DoubleHalf::First;
    }
    if face == towards {
        return DoubleHalf::First;
    }
    if face == [-towards[0], -towards[1], -towards[2]] && towards != [0, 0, 0] {
        return DoubleHalf::Second;
    }
    // A side face (or an unrecognised facing/face): the half the point is in,
    // along the facing axis.
    let along = fraction_towards(local, towards);
    if along >= 0.5 {
        DoubleHalf::First
    } else {
        DoubleHalf::Second
    }
}

/// Whether placing a panel with this click replaces the clicked panel with
/// the double panel: `FramedPanelBlock.canBeReplaced`
/// (`FramedPanelBlock.java:60-61`) — the clicked face is the panel's inner
/// face (the opposite of its `facing`), or the click lies past the block's
/// centre towards that inner face. The sneaking, blueprint-context and
/// state-cycling conditions upstream adds are the caller's; the replaced
/// state keeps the panel's facing (`getReplacementState`, `:70-75`).
#[must_use]
pub fn double_panel_replacement(facing: &str, face: [i32; 3], local: [f64; 3]) -> bool {
    let inner = horizontal_vector(opposite_horizontal(facing));
    if inner == [0, 0, 0] {
        return false;
    }
    face == inner || fraction_towards(local, inner) > 0.5
}

/// What the client draws in the frame's place.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Render<'a> {
    /// The camo block's default-state model (`native_draw_block`).
    Camo(&'a str),
    /// The frame's own texture (`native_draw_cube`).
    Frame,
}

/// The model the client draws for `camo`.
pub fn render(camo: Option<&str>) -> Render<'_> {
    match camo.filter(|block| is_camo_block(block)) {
        Some(block) => Render::Camo(block),
        None => Render::Frame,
    }
}

/// What a framed item's model previews: upstream's `FramedBlockItemModel`
/// draws the camo stored on the stack when the client setting is on
/// (`FramedBlockItemModel.java:123-124`), the frame otherwise.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ItemPreview<'a> {
    /// The frame's own item model: no camo carried, the setting off, a camo
    /// that can never be one, or a shaped frame (a special-model part is one
    /// whole resource model, so a camo cannot be cut to the shape for an
    /// item — the block entity cuts with `FaceSprite::quad_on` instead).
    Frame,
    /// The camo block's own item model (a cube-family frame).
    Camo(&'a str),
    /// The camo block's model with the marked cube's aux frame model over
    /// it (a marked cube with the overlay setting on).
    CamoOverMarked(&'a str),
}

/// The preview `frame`'s item model draws for a stack carrying the camo
/// block `camo` (the block part of its stored state). Only the cube-family
/// frames preview: the plain cube and the two marked cubes are full cubes,
/// so the camo block's whole model is the right geometry; a shaped frame
/// keeps its frame model (see [`ItemPreview::Frame`]).
pub fn item_preview<'a>(
    frame: &str,
    camo: Option<&'a str>,
    render_camo: bool,
    marked_on: bool,
) -> ItemPreview<'a> {
    if !render_camo || !is_frame_block(frame) {
        return ItemPreview::Frame;
    }
    let Some(block) = camo.filter(|block| is_camo_block(block)) else {
        return ItemPreview::Frame;
    };
    if is_marked_cube(frame) {
        if marked_on {
            ItemPreview::CamoOverMarked(block)
        } else {
            ItemPreview::Camo(block)
        }
    } else if frame == FRAMED_CUBE {
        ItemPreview::Camo(block)
    } else {
        ItemPreview::Frame
    }
}

/// The resource model a camo block previews as an item part: the block's
/// conventional default-variant model file (`minecraft:block/gold_block`).
/// A special-model part names one model file, so the preview draws the
/// block's default model whatever state the stack carries (the placed
/// frame still draws the full state).
pub fn camo_item_model(block: &str) -> Option<String> {
    let (ns, path) = block.split_once(':')?;
    if !is_camo_block(block) || ns.is_empty() || path.is_empty() {
        return None;
    }
    Some(format!("{ns}:block/{path}"))
}

/// The resource model a frame item draws uncamo'd (its own item model,
/// which the special model names as its base).
pub fn frame_item_model(frame: &str) -> Option<String> {
    let (ns, path) = frame.split_once(':')?;
    if !is_frame_block(frame) || ns.is_empty() || path.is_empty() {
        return None;
    }
    Some(format!("{ns}:item/{path}"))
}

/// The item a break drops for the camo on the frame: the item that applied
/// it (`FramedBlockEntity.addCamoDrops` -> `CamoContainerHelper.dropCamo`).
pub fn camo_drop(camo_item: Option<&str>) -> Option<&str> {
    camo_item.filter(|item| !item.is_empty())
}

/// How a frame broke, for the camo item its break returns. Upstream appends
/// the camo as a loot dynamic drop whenever the broken block's block entity
/// is in the loot context (`IFramedBlock.getCamoDrops`), so every break that
/// rolls the frame's loot — a player's hand, a blast, a mob, or the level
/// itself (`/setblock … destroy`, a removed support) — returns it; a frame
/// with no camo returns nothing either way.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum BreakSource {
    /// Broken by a player (`destroy_block`).
    Player,
    /// Broken by an explosion (the `explosion_detonate` pre-capture).
    Explosion,
    /// Broken level-side, with no breaker: the `block_drops` event, which a
    /// level-side break reaches without ever being asked `loot_drops`.
    LevelSide,
    /// Broken by a mob whose break drops loot (a wither's block break): the
    /// `block_drops` event, after a `loot_drops` no stash was filled for.
    Mob,
}

/// The camo item a break of a kind returns: the stored item, only when one
/// was applied. The frame's own loot is unchanged by the source.
pub fn break_camo_drop(source: BreakSource, camo_item: Option<&str>) -> Option<&str> {
    match source {
        BreakSource::Player
        | BreakSource::Explosion
        | BreakSource::LevelSide
        | BreakSource::Mob => camo_drop(camo_item),
    }
}

/// Whether a `block_drops` event is a level-side break whose camo return this
/// path owns: the block entity is present (an explosion's blocks are already
/// gone, so its event carries none), and neither breaker is named — a player
/// break names its breaker, a mob's break names the mob entity, and both of
/// those pass through `loot_drops` first, which owns the camo there (the
/// one-tick stash). A level-side break names neither and is never asked
/// `loot_drops`, so nothing else can return its camo.
pub fn level_side_break(breaker: bool, breaker_entity: bool, block_entity: bool) -> bool {
    !breaker && !breaker_entity && block_entity
}

/// Whether a `block_drops` event is a mob break whose camo return this path
/// owns: no player breaker, the mob named as breaker entity, and the block
/// entity present. A mob's loot break passes through `loot_drops` first, but
/// no pre-capture fills the one-tick stash for it (the `living_destroy_block`
/// hook is never asked for the `by: None` mob loot breaks), so `loot_drops`
/// adds nothing and this is the only place the camo can return — exactly
/// once. A player's break names its breaker, an explosion's blocks are gone
/// before `block_drops` (no block entity), and a level-side break names no
/// breaker entity, so each of those stays with its own path.
pub fn mob_break(breaker: bool, breaker_entity: bool, block_entity: bool) -> bool {
    !breaker && breaker_entity && block_entity
}

/// Whether applying or removing a camo takes one from the player: upstream
/// does in survival and not in creative (`applyCamo`/`removeCamo`).
pub fn consumes(creative: bool) -> bool {
    !creative
}

/// The readout usage of `/framedblocks camo`: it mutates nothing, so every
/// player may run it (level 0).
pub const CAMO_READ_USAGE: &str = "framedblocks camo <x:integer> <y:integer> <z:integer>";
/// The write usage of `/framedblocks camo`: it stores a camo state without
/// consuming an item, so it is an operator usage (see [`CAMO_WRITE_LEVEL`]).
/// Usages of one command merge into one tree and each keeps its own level,
/// so the level-0 readout does not make this form executable.
pub const CAMO_WRITE_USAGE: &str =
    "framedblocks camo <x:integer> <y:integer> <z:integer> <state:text>";
/// The permission level the camo write form needs (`Command::op`): game
/// masters and above. Without it any survival player could write a camo for
/// free and break or hammer it back into an item — item duplication.
pub const CAMO_WRITE_LEVEL: u8 = 2;

/// Whether a command source at `permission_level` may write a camo through
/// `/framedblocks camo <x> <y> <z> <state>`. The readout needs no level;
/// the item routes (right click, off hand, blueprint) are untouched — they
/// consume the item they store (the held item for a right click or an
/// off-hand application, one matching camo item from the inventory for a
/// blueprint stamp; see [`blueprint_consume`]).
pub fn may_write_camo_by_command(permission_level: u8) -> bool {
    permission_level >= CAMO_WRITE_LEVEL
}

/// Whether a block entity kind id is this port's frame block entity type
/// (the one type every frame shape carries). A camo patch must never land
/// on another block's block entity (a chest, a spawner), whatever block
/// happens to sit at the position.
pub fn is_frame_block_entity(kind: Option<&str>) -> bool {
    kind == Some(FRAMED_CUBE)
}

/// What `/framedblocks camo <x> <y> <z>` asks for: the block position whose
/// camo to report (`native_feedback`), for the e2e and for a player.
pub fn parse_camo_command(line: &str) -> Option<[i32; 3]> {
    let words: Vec<&str> = line.split_whitespace().collect();
    match words.as_slice() {
        ["framedblocks", "camo", x, y, z] => {
            Some([x.parse().ok()?, y.parse().ok()?, z.parse().ok()?])
        }
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const STONE: Held<'static> = Held::BlockItem {
        block: "minecraft:stone",
        item: "minecraft:stone",
    };

    #[test]
    fn a_camo_item_that_carries_data_is_refused_rather_than_come_back_plain() {
        // A filled shulker box is a block item whose contents live in its component
        // patch; the frame stores only `{Camo, CamoItem}` ids, so it would hand back an
        // empty box. A damaged stack has the same problem. A plain stack is stored.
        assert!(!may_be_camo(true, 0), "components would be lost");
        assert!(!may_be_camo(false, 1), "damage would be lost");
        assert!(
            may_be_camo(false, 0),
            "a plain block item is what the frame holds"
        );
    }

    #[test]
    fn a_block_item_on_an_empty_frame_applies_its_block() {
        assert_eq!(
            camo_action(STONE, None),
            CamoAction::Apply {
                block: "minecraft:stone",
                item: "minecraft:stone"
            }
        );
    }

    #[test]
    fn a_framed_block_is_never_a_camo() {
        let frame = Held::BlockItem {
            block: FRAMED_CUBE,
            item: FRAMED_CUBE,
        };
        assert_eq!(camo_action(frame, None), CamoAction::None);
        assert!(!is_camo_block(FRAMED_CUBE));
    }

    #[test]
    fn air_is_never_a_camo() {
        let air = Held::BlockItem {
            block: AIR,
            item: AIR,
        };
        assert_eq!(camo_action(air, None), CamoAction::None);
        assert!(!is_camo_block(AIR));
    }

    #[test]
    fn a_block_item_does_not_replace_a_set_camo() {
        assert_eq!(
            camo_action(STONE, Some("minecraft:gold_block")),
            CamoAction::None
        );
    }

    #[test]
    fn the_hammer_removes_a_set_camo() {
        assert_eq!(
            camo_action(Held::Hammer, Some("minecraft:gold_block")),
            CamoAction::Remove
        );
    }

    #[test]
    fn the_hammer_on_an_empty_frame_does_nothing() {
        assert_eq!(camo_action(Held::Hammer, None), CamoAction::None);
    }

    #[test]
    fn an_other_item_does_nothing() {
        assert_eq!(camo_action(Held::Other, None), CamoAction::None);
        assert_eq!(
            camo_action(Held::Other, Some("minecraft:stone")),
            CamoAction::None
        );
    }

    #[test]
    fn the_client_draws_the_camo_block_or_the_frame() {
        assert_eq!(
            render(Some("minecraft:gold_block")),
            Render::Camo("minecraft:gold_block")
        );
        assert_eq!(render(None), Render::Frame);
        assert_eq!(render(Some("")), Render::Frame);
    }

    #[test]
    fn a_break_drops_the_camo_item_only_when_one_was_applied() {
        assert_eq!(
            camo_drop(Some("minecraft:gold_block")),
            Some("minecraft:gold_block")
        );
        assert_eq!(camo_drop(Some("")), None);
        assert_eq!(camo_drop(None), None);
    }

    #[test]
    fn an_explosion_break_gains_the_camo_item_only_when_the_frame_is_camoed() {
        assert_eq!(
            break_camo_drop(BreakSource::Explosion, Some("minecraft:gold_block")),
            Some("minecraft:gold_block")
        );
        assert_eq!(break_camo_drop(BreakSource::Explosion, Some("")), None);
        assert_eq!(break_camo_drop(BreakSource::Explosion, None), None);
    }

    #[test]
    fn a_level_side_break_returns_the_camo_item_only_when_camoed() {
        assert_eq!(
            break_camo_drop(BreakSource::LevelSide, Some("minecraft:gold_block")),
            Some("minecraft:gold_block")
        );
        assert_eq!(break_camo_drop(BreakSource::LevelSide, Some("")), None);
        assert_eq!(break_camo_drop(BreakSource::LevelSide, None), None);
    }

    #[test]
    fn only_a_breakerless_break_with_a_block_entity_is_level_side() {
        // /setblock destroy: no breaker, no breaker entity, block entity live.
        assert!(level_side_break(false, false, true));
        // A player's break names its breaker (loot_drops owns the camo there).
        assert!(!level_side_break(true, true, true));
        // A mob's break names the mob entity (loot_drops hears it, without a stash).
        assert!(!level_side_break(false, true, true));
        // An explosion's blocks are gone before block_drops (explosion_detonate owns it).
        assert!(!level_side_break(false, false, false));
    }

    #[test]
    fn a_player_break_still_returns_the_camo_item_only_when_camoed() {
        assert_eq!(
            break_camo_drop(BreakSource::Player, Some("minecraft:gold_block")),
            Some("minecraft:gold_block")
        );
        assert_eq!(break_camo_drop(BreakSource::Player, Some("")), None);
        assert_eq!(break_camo_drop(BreakSource::Player, None), None);
    }

    #[test]
    fn a_mob_break_returns_the_camo_item_only_when_camoed() {
        assert_eq!(
            break_camo_drop(BreakSource::Mob, Some("minecraft:gold_block")),
            Some("minecraft:gold_block")
        );
        assert_eq!(break_camo_drop(BreakSource::Mob, Some("")), None);
        assert_eq!(break_camo_drop(BreakSource::Mob, None), None);
    }

    #[test]
    fn only_a_mob_break_with_a_block_entity_is_a_mob_break() {
        // A mob's loot break: no player breaker, the mob named as breaker entity, block entity live.
        assert!(mob_break(false, true, true));
        // A player's break names its breaker (loot_drops/stash owns the camo there).
        assert!(!mob_break(true, true, true));
        // An explosion names neither and its blocks are gone (explosion_detonate owns it).
        assert!(!mob_break(false, false, false));
        // A mob entity with no block entity: nothing to return the camo from.
        assert!(!mob_break(false, true, false));
        // A level-side break names neither (the level-side rule owns it, never loot_drops).
        assert!(!mob_break(false, false, true));
    }

    #[test]
    fn only_survival_consumes_the_camo_item() {
        assert!(consumes(false));
        assert!(!consumes(true));
    }

    #[test]
    fn the_camo_command_takes_three_integers() {
        assert_eq!(
            parse_camo_command("framedblocks camo 100 200 -3"),
            Some([100, 200, -3])
        );
        assert_eq!(
            parse_camo_command("  framedblocks   camo  0 64 0 "),
            Some([0, 64, 0])
        );
    }

    #[test]
    fn other_command_lines_are_not_the_camo_command() {
        assert_eq!(parse_camo_command("framedblocks camo 1 2"), None);
        assert_eq!(parse_camo_command("framedblocks camo 1 2 3 4"), None);
        assert_eq!(parse_camo_command("framedblocks camo a b c"), None);
        assert_eq!(parse_camo_command("framedblocks other 1 2 3"), None);
        assert_eq!(parse_camo_command("camo 1 2 3"), None);
    }

    #[test]
    fn only_an_operator_may_write_a_camo_by_command() {
        // PR #1946 review item 5: the write form stores a camo without
        // consuming an item, so a level-0 player could conjure free block
        // items (set a camo, break/hammer it back, repeat). The readout
        // mutates nothing and stays open to every player.
        assert!(!may_write_camo_by_command(0));
        assert!(!may_write_camo_by_command(1));
        assert!(may_write_camo_by_command(2));
        assert!(may_write_camo_by_command(4));
        assert_eq!(CAMO_WRITE_LEVEL, 2);
    }

    #[test]
    fn the_readout_usage_carries_no_state_and_the_write_usage_does() {
        assert_eq!(
            CAMO_READ_USAGE,
            "framedblocks camo <x:integer> <y:integer> <z:integer>"
        );
        assert_eq!(
            CAMO_WRITE_USAGE,
            "framedblocks camo <x:integer> <y:integer> <z:integer> <state:text>"
        );
    }

    #[test]
    fn only_the_frame_block_entity_may_be_patched_with_a_camo() {
        assert!(is_frame_block_entity(Some(FRAMED_CUBE)));
        assert!(!is_frame_block_entity(Some("minecraft:chest")));
        assert!(!is_frame_block_entity(Some("minecraft:spawner")));
        assert!(!is_frame_block_entity(None));
    }

    /// A stand-in for the game's state-property reader: the pairs by name.
    fn props(pairs: &'static [(&'static str, &'static str)]) -> impl Fn(&str) -> Option<String> {
        move |key| {
            pairs
                .iter()
                .find(|(k, _)| *k == key)
                .map(|(_, v)| (*v).to_owned())
        }
    }

    /// The total volume of a shape's boxes, in texels cubed.
    fn volume(boxes: &[Cuboid]) -> f32 {
        boxes
            .iter()
            .map(|(f, t)| (t[0] - f[0]) * (t[1] - f[1]) * (t[2] - f[2]))
            .sum()
    }

    #[test]
    fn no_frame_is_a_camo() {
        for frame in FRAMES {
            assert!(!is_camo_block(frame), "{frame}");
            assert!(is_frame_block(frame), "{frame}");
        }
        assert!(is_camo_block("minecraft:stone"));
        assert!(!is_frame_block("minecraft:stone"));
    }

    #[test]
    fn a_cube_is_the_full_block_whatever_its_state() {
        assert_eq!(frame_boxes(FRAMED_CUBE, &props(&[])), vec![FULL]);
    }

    #[test]
    fn a_slab_is_half_a_block_and_a_double_one_is_whole() {
        let bottom = frame_boxes(FRAMED_SLAB, &props(&[("type", "bottom")]));
        let top = frame_boxes(FRAMED_SLAB, &props(&[("type", "top")]));
        let double = frame_boxes(FRAMED_SLAB, &props(&[("type", "double")]));
        assert_eq!(bottom, vec![([0.0, 0.0, 0.0], [16.0, 8.0, 16.0])]);
        assert_eq!(top, vec![([0.0, 8.0, 0.0], [16.0, 16.0, 16.0])]);
        assert_eq!(volume(&double), 4096.0);
    }

    #[test]
    fn stairs_fill_the_right_number_of_eighths() {
        let eighth = 512.0;
        let vol = |shape| {
            let p: &'static [(&str, &str)] = match shape {
                "straight" => &[
                    ("facing", "east"),
                    ("half", "bottom"),
                    ("shape", "straight"),
                ],
                "outer_left" => &[
                    ("facing", "east"),
                    ("half", "bottom"),
                    ("shape", "outer_left"),
                ],
                "inner_left" => &[
                    ("facing", "east"),
                    ("half", "bottom"),
                    ("shape", "inner_left"),
                ],
                _ => unreachable!(),
            };
            volume(&frame_boxes(FRAMED_STAIRS, &props(p)))
        };
        assert_eq!(vol("straight"), 6.0 * eighth);
        assert_eq!(vol("outer_left"), 5.0 * eighth);
        assert_eq!(vol("inner_left"), 7.0 * eighth);
    }

    #[test]
    fn a_stair_facing_east_has_its_step_on_the_east() {
        let boxes = frame_boxes(
            FRAMED_STAIRS,
            &props(&[
                ("facing", "east"),
                ("half", "bottom"),
                ("shape", "straight"),
            ]),
        );
        assert_eq!(boxes[1], ([8.0, 8.0, 0.0], [16.0, 16.0, 16.0]));
    }

    #[test]
    fn an_upside_down_stair_has_its_step_below() {
        let boxes = frame_boxes(
            FRAMED_STAIRS,
            &props(&[("facing", "north"), ("half", "top"), ("shape", "straight")]),
        );
        assert_eq!(boxes[0], ([0.0, 8.0, 0.0], [16.0, 16.0, 16.0]));
        assert_eq!(boxes[1], ([0.0, 0.0, 0.0], [16.0, 8.0, 8.0]));
    }

    #[test]
    fn stair_corners_lie_on_the_sides_the_blockstate_turns_them_to() {
        // facing east: outer_left is the north-east corner, outer_right the
        // south-east one; inner_left adds the north-west, inner_right the
        // south-west (vanilla's `y` 270 and 0 for the east stairs).
        let corner = |shape: &'static str| {
            let p: &'static [(&str, &str)] = match shape {
                "outer_left" => &[
                    ("facing", "east"),
                    ("half", "bottom"),
                    ("shape", "outer_left"),
                ],
                "outer_right" => &[
                    ("facing", "east"),
                    ("half", "bottom"),
                    ("shape", "outer_right"),
                ],
                "inner_left" => &[
                    ("facing", "east"),
                    ("half", "bottom"),
                    ("shape", "inner_left"),
                ],
                "inner_right" => &[
                    ("facing", "east"),
                    ("half", "bottom"),
                    ("shape", "inner_right"),
                ],
                _ => unreachable!(),
            };
            frame_boxes(FRAMED_STAIRS, &props(p))[2 - usize::from(shape.starts_with("outer"))]
        };
        assert_eq!(corner("outer_left"), ([8.0, 8.0, 0.0], [16.0, 16.0, 8.0]));
        assert_eq!(corner("outer_right"), ([8.0, 8.0, 8.0], [16.0, 16.0, 16.0]));
        assert_eq!(corner("inner_left"), ([0.0, 8.0, 0.0], [8.0, 16.0, 8.0]));
        assert_eq!(corner("inner_right"), ([0.0, 8.0, 8.0], [8.0, 16.0, 16.0]));
    }

    #[test]
    fn a_fence_has_a_post_and_two_bars_per_connection() {
        let none = frame_boxes(FRAMED_FENCE, &props(&[]));
        assert_eq!(none.len(), 1);
        let two = frame_boxes(FRAMED_FENCE, &props(&[("north", "true"), ("east", "true")]));
        assert_eq!(two.len(), 5);
        // north bar reaches the north face, east bar the east face
        assert_eq!(two[1], ([7.0, 6.0, 0.0], [9.0, 9.0, 6.0]));
        assert_eq!(two[3], ([10.0, 6.0, 7.0], [16.0, 9.0, 9.0]));
    }

    #[test]
    fn a_gate_turns_with_its_facing_and_sinks_in_a_wall() {
        let south = frame_boxes(FRAMED_FENCE_GATE, &props(&[("facing", "south")]));
        let east = frame_boxes(FRAMED_FENCE_GATE, &props(&[("facing", "east")]));
        assert_eq!(south[0], ([0.0, 5.0, 7.0], [2.0, 16.0, 9.0]));
        assert_eq!(east[0], ([7.0, 5.0, 14.0], [9.0, 16.0, 16.0]));
        let wall = frame_boxes(
            FRAMED_FENCE_GATE,
            &props(&[("facing", "south"), ("in_wall", "true")]),
        );
        assert_eq!(wall[0], ([0.0, 2.0, 7.0], [2.0, 13.0, 9.0]));
        let open = frame_boxes(
            FRAMED_FENCE_GATE,
            &props(&[("facing", "south"), ("open", "true")]),
        );
        assert_eq!(open.len(), 8);
    }

    #[test]
    fn a_bottom_slope_facing_north_rises_to_the_north_in_four_bands() {
        // Upstream's collision bands (`SlopeShapes.java:21-26`): full depth at
        // the bottom, shrinking toward the north as the bands rise.
        let boxes = frame_boxes(
            FRAMED_SLOPE,
            &props(&[("facing", "north"), ("slope_type", "bottom")]),
        );
        assert_eq!(
            boxes,
            vec![
                ([0.0, 0.0, 0.0], [16.0, 4.0, 16.0]),
                ([0.0, 4.0, 0.0], [16.0, 8.0, 12.0]),
                ([0.0, 8.0, 0.0], [16.0, 12.0, 8.0]),
                ([0.0, 12.0, 0.0], [16.0, 16.0, 4.0]),
            ]
        );
        assert_eq!(volume(&boxes), 2560.0);
    }

    #[test]
    fn a_slope_turns_with_its_facing() {
        // Facing south (the e2e's wedge view): the top band sits at the south.
        let south = frame_boxes(
            FRAMED_SLOPE,
            &props(&[("facing", "south"), ("slope_type", "bottom")]),
        );
        assert_eq!(south[3], ([0.0, 12.0, 12.0], [16.0, 16.0, 16.0]));
        assert_eq!(south[0], ([0.0, 0.0, 0.0], [16.0, 4.0, 16.0]));
        // Facing east: the top band sits at the east.
        let east = frame_boxes(
            FRAMED_SLOPE,
            &props(&[("facing", "east"), ("slope_type", "bottom")]),
        );
        assert_eq!(east[3], ([12.0, 12.0, 0.0], [16.0, 16.0, 16.0]));
    }

    #[test]
    fn a_top_slope_is_the_bottom_slope_flipped_in_y() {
        // `SlopeShapes.java:73`: TOP is BOTTOM rotated 180deg about Z; the
        // bands span the full width, so the flip is against Y alone.
        let boxes = frame_boxes(
            FRAMED_SLOPE,
            &props(&[("facing", "north"), ("slope_type", "top")]),
        );
        assert_eq!(
            boxes,
            vec![
                ([0.0, 12.0, 0.0], [16.0, 16.0, 16.0]),
                ([0.0, 8.0, 0.0], [16.0, 12.0, 12.0]),
                ([0.0, 4.0, 0.0], [16.0, 8.0, 8.0]),
                ([0.0, 0.0, 0.0], [16.0, 4.0, 4.0]),
            ]
        );
    }

    #[test]
    fn a_horizontal_slope_fills_its_facing_and_left_faces() {
        // `SlopeFullFacePredicate.java:17-20`: a horizontal slope's full faces
        // are its facing and that facing's counter-clockwise neighbour — for
        // north, the north and west faces are covered at every height/depth.
        let boxes = frame_boxes(
            FRAMED_SLOPE,
            &props(&[("facing", "north"), ("slope_type", "horizontal")]),
        );
        assert_eq!(
            boxes,
            vec![
                ([0.0, 0.0, 0.0], [4.0, 16.0, 16.0]),
                ([4.0, 0.0, 0.0], [8.0, 16.0, 12.0]),
                ([8.0, 0.0, 0.0], [12.0, 16.0, 8.0]),
                ([12.0, 0.0, 0.0], [16.0, 16.0, 4.0]),
            ]
        );
        assert_eq!(volume(&boxes), 2560.0);
    }

    #[test]
    fn the_wrench_turns_the_slope_facing_and_notifies_the_camo() {
        // `FramedSlopeBlock.java:104-110,127-129`: PRIMARY Y-rotates the
        // facing and notifies the block entity (the camo carrier-rotates).
        let props = pair_props(&[
            ("facing", "south"),
            ("slope_type", "bottom"),
            ("alt_slope", "false"),
        ]);
        let spin = frame_wrench(FRAMED_SLOPE, &props, Spin::Clockwise).expect("slope turns");
        assert_eq!(spin.writes, pair_props(&[("facing", "west")]));
        assert_eq!(spin.carrier, Some(Spin::Clockwise));
        let spin = frame_wrench(FRAMED_SLOPE, &props, Spin::Counterclockwise)
            .expect("sneaking turns the other way");
        assert_eq!(spin.writes, pair_props(&[("facing", "east")]));
        assert_eq!(spin.carrier, Some(Spin::Counterclockwise));
    }

    #[test]
    fn a_slope_panel_facing_north_up_back_is_upstreams_two_boxes() {
        // `SlopePanelShapes.java:22-25`: the UP_BACK shape is a full-height
        // band a quarter deep at the north edge plus a bottom-half band a
        // half deep — the slope's north half, stepped here as upstream's own
        // voxel shape (the smooth diagonal is the geometry's cut, gate U9).
        let boxes = frame_boxes(
            FRAMED_SLOPE_PANEL,
            &props(&[("facing", "north"), ("rotation", "up"), ("front", "false")]),
        );
        // Returned disjoint (the bottom band plus the top band above the
        // quarter-depth part) so no face is drawn twice; the union is
        // upstream's two overlapping boxes.
        assert_eq!(
            boxes,
            vec![
                ([0.0, 0.0, 0.0], [16.0, 8.0, 8.0]),
                ([0.0, 8.0, 0.0], [16.0, 16.0, 4.0]),
            ]
        );
        assert_eq!(volume(&boxes), 1536.0);
    }

    #[test]
    fn a_front_slope_panel_is_the_back_panel_shifted_half_a_block() {
        // `SlopePanelShapes.java:70`: UP_FRONT is UP_BACK moved (0,0,.5) —
        // the same two bands in the south half instead of the north.
        let boxes = frame_boxes(
            FRAMED_SLOPE_PANEL,
            &props(&[("facing", "north"), ("rotation", "up"), ("front", "true")]),
        );
        assert_eq!(
            boxes,
            vec![
                ([0.0, 0.0, 8.0], [16.0, 8.0, 16.0]),
                ([0.0, 8.0, 8.0], [16.0, 16.0, 12.0]),
            ]
        );
    }

    #[test]
    fn a_slope_panel_turns_with_its_facing() {
        // Facing south (the e2e's half-width view): both bands sit in the
        // south half — the full-height band at the south edge, the
        // bottom-half band beside it — and the north half is empty.
        let south = frame_boxes(
            FRAMED_SLOPE_PANEL,
            &props(&[("facing", "south"), ("rotation", "up"), ("front", "false")]),
        );
        assert_eq!(
            south,
            vec![
                ([0.0, 0.0, 8.0], [16.0, 8.0, 16.0]),
                ([0.0, 8.0, 12.0], [16.0, 16.0, 16.0]),
            ]
        );
        // Facing east: the full-height band sits at the east edge.
        let east = frame_boxes(
            FRAMED_SLOPE_PANEL,
            &props(&[("facing", "east"), ("rotation", "up"), ("front", "false")]),
        );
        assert_eq!(east[0], ([8.0, 0.0, 0.0], [16.0, 8.0, 16.0]));
        assert_eq!(east[1], ([12.0, 8.0, 0.0], [16.0, 16.0, 16.0]));
    }

    #[test]
    fn a_down_slope_panel_is_the_up_panel_flipped_in_y() {
        // `SlopePanelShapes.java:76`: DOWN is UP rotated 180deg about Z;
        // both bands span the full width, so the half band flips to the top
        // half and the full-height band is unchanged.
        let boxes = frame_boxes(
            FRAMED_SLOPE_PANEL,
            &props(&[
                ("facing", "north"),
                ("rotation", "down"),
                ("front", "false"),
            ]),
        );
        assert_eq!(
            boxes,
            vec![
                ([0.0, 8.0, 0.0], [16.0, 16.0, 8.0]),
                ([0.0, 0.0, 0.0], [16.0, 8.0, 4.0]),
            ]
        );
    }

    #[test]
    fn a_sideways_slope_panel_turns_the_half_band_to_a_side() {
        // `SlopePanelShapes.java:72,80`: RIGHT is UP rotated about Z to
        // EAST ((x,y)->(y,16-x)), LEFT is the mirror ((x,y)->(16-y,x)),
        // applied to the disjoint bottom/top bands.
        let right = frame_boxes(
            FRAMED_SLOPE_PANEL,
            &props(&[
                ("facing", "north"),
                ("rotation", "right"),
                ("front", "false"),
            ]),
        );
        assert_eq!(
            right,
            vec![
                ([0.0, 0.0, 0.0], [8.0, 16.0, 8.0]),
                ([8.0, 0.0, 0.0], [16.0, 16.0, 4.0]),
            ]
        );
        let left = frame_boxes(
            FRAMED_SLOPE_PANEL,
            &props(&[
                ("facing", "north"),
                ("rotation", "left"),
                ("front", "false"),
            ]),
        );
        assert_eq!(
            left,
            vec![
                ([8.0, 0.0, 0.0], [16.0, 16.0, 8.0]),
                ([0.0, 0.0, 0.0], [8.0, 16.0, 4.0]),
            ]
        );
    }

    #[test]
    fn the_wrench_turns_the_slope_panel_facing_and_notifies_the_camo() {
        // `FramedSlopePanelBlock.java:52-57,81-83`: PRIMARY Y-rotates the
        // facing and notifies the block entity (the camo carrier-rotates);
        // the SECONDARY rotation cycle is the deferred global SECONDARY mode.
        let props = pair_props(&[
            ("facing", "south"),
            ("rotation", "up"),
            ("front", "false"),
            ("alt_slope", "false"),
        ]);
        let spin = frame_wrench(FRAMED_SLOPE_PANEL, &props, Spin::Clockwise).expect("panel turns");
        assert_eq!(spin.writes, pair_props(&[("facing", "west")]));
        assert_eq!(spin.carrier, Some(Spin::Clockwise));
    }

    #[test]
    fn an_extended_slope_panel_facing_north_up_is_a_panel_plus_the_front_panel() {
        // `ExtendedSlopePanelShapes.java:51-58`: per rotation the shape is
        // the fixed NORTH panel (CommonShapes.PANEL, `Block.box(0,0,0,16,16,8)`)
        // unioned with the plain slope panel's FRONT bands for that rotation.
        // The front bands sit at z 8..16 (`SlopePanelShapes` UP_FRONT, the
        // (0,0,.5) move), so the three boxes are already disjoint.
        let boxes = frame_boxes(
            FRAMED_EXTENDED_SLOPE_PANEL,
            &props(&[
                ("facing", "north"),
                ("rotation", "up"),
                ("alt_slope", "false"),
            ]),
        );
        assert_eq!(
            boxes,
            vec![
                ([0.0, 0.0, 0.0], [16.0, 16.0, 8.0]),
                ([0.0, 0.0, 8.0], [16.0, 8.0, 16.0]),
                ([0.0, 8.0, 8.0], [16.0, 16.0, 12.0]),
            ]
        );
        assert_eq!(volume(&boxes), 3584.0);
    }

    #[test]
    fn an_extended_slope_panel_turns_with_its_facing() {
        // Facing south (the e2e's view): the panel band takes the south
        // half, the front bands the north half — the bottom band spans the
        // whole depth and only the north quarter is empty at the top.
        let south = frame_boxes(
            FRAMED_EXTENDED_SLOPE_PANEL,
            &props(&[
                ("facing", "south"),
                ("rotation", "up"),
                ("alt_slope", "false"),
            ]),
        );
        assert_eq!(
            south,
            vec![
                ([0.0, 0.0, 8.0], [16.0, 16.0, 16.0]),
                ([0.0, 0.0, 0.0], [16.0, 8.0, 8.0]),
                ([0.0, 8.0, 4.0], [16.0, 16.0, 8.0]),
            ]
        );
    }

    #[test]
    fn a_down_extended_slope_panel_keeps_the_north_panel_and_flips_the_front_bands() {
        // `ExtendedSlopePanelShapes.java:53-55`: the north panel is fixed
        // whatever the rotation; only the front bands turn (DOWN = UP
        // rotated 180deg about Z, so its half band flips to the top half).
        let boxes = frame_boxes(
            FRAMED_EXTENDED_SLOPE_PANEL,
            &props(&[
                ("facing", "north"),
                ("rotation", "down"),
                ("alt_slope", "false"),
            ]),
        );
        assert_eq!(
            boxes,
            vec![
                ([0.0, 0.0, 0.0], [16.0, 16.0, 8.0]),
                ([0.0, 8.0, 8.0], [16.0, 16.0, 16.0]),
                ([0.0, 0.0, 8.0], [16.0, 8.0, 12.0]),
            ]
        );
    }

    #[test]
    fn a_sideways_extended_slope_panel_turns_only_the_front_bands() {
        // RIGHT ((x,y)->(y,16-x)) and LEFT ((x,y)->(16-y,x)) turn the
        // front bands to a side full-height; the north panel is unchanged.
        let right = frame_boxes(
            FRAMED_EXTENDED_SLOPE_PANEL,
            &props(&[
                ("facing", "north"),
                ("rotation", "right"),
                ("alt_slope", "false"),
            ]),
        );
        assert_eq!(
            right,
            vec![
                ([0.0, 0.0, 0.0], [16.0, 16.0, 8.0]),
                ([0.0, 0.0, 8.0], [8.0, 16.0, 16.0]),
                ([8.0, 0.0, 8.0], [16.0, 16.0, 12.0]),
            ]
        );
        let left = frame_boxes(
            FRAMED_EXTENDED_SLOPE_PANEL,
            &props(&[
                ("facing", "north"),
                ("rotation", "left"),
                ("alt_slope", "false"),
            ]),
        );
        assert_eq!(left[0], ([0.0, 0.0, 0.0], [16.0, 16.0, 8.0]));
        assert_eq!(left[1], ([8.0, 0.0, 8.0], [16.0, 16.0, 16.0]));
        assert_eq!(left[2], ([0.0, 0.0, 8.0], [8.0, 16.0, 12.0]));
    }

    #[test]
    fn the_wrench_turns_the_extended_slope_panel_facing_and_notifies_the_camo() {
        // `FramedExtendedSlopePanelBlock.java:46-51,64-66`: PRIMARY
        // Y-rotates the facing and notifies the block entity (the camo
        // carrier-rotates); the SECONDARY rotation cycle is the deferred
        // global SECONDARY mode.
        let props = pair_props(&[
            ("facing", "south"),
            ("rotation", "up"),
            ("alt_slope", "false"),
        ]);
        let spin = frame_wrench(FRAMED_EXTENDED_SLOPE_PANEL, &props, Spin::Clockwise)
            .expect("extended panel turns");
        assert_eq!(spin.writes, pair_props(&[("facing", "west")]));
        assert_eq!(spin.carrier, Some(Spin::Clockwise));
    }

    #[test]
    fn an_extended_slope_panel_is_a_frame_and_never_a_camo() {
        assert!(FRAMES.contains(&FRAMED_EXTENDED_SLOPE_PANEL));
        assert!(is_frame_block(FRAMED_EXTENDED_SLOPE_PANEL));
        assert!(!is_camo_block(FRAMED_EXTENDED_SLOPE_PANEL));
    }

    #[test]
    fn a_framed_panel_is_the_fixed_half_depth_box() {
        // `CommonShapes.PANEL` (`api/shapes/CommonShapes.java:25-28`):
        // `Block.box(0,0,0,16,16,8)` for NORTH, turned by facing only.
        let boxes = frame_boxes(FRAMED_PANEL, &props(&[("facing", "north")]));
        assert_eq!(boxes, vec![([0.0, 0.0, 0.0], [16.0, 16.0, 8.0])]);
        assert_eq!(volume(&boxes), 2048.0);
    }

    #[test]
    fn a_framed_panel_turns_with_its_facing() {
        let south = frame_boxes(FRAMED_PANEL, &props(&[("facing", "south")]));
        assert_eq!(south, vec![([0.0, 0.0, 8.0], [16.0, 16.0, 16.0])]);
        let east = frame_boxes(FRAMED_PANEL, &props(&[("facing", "east")]));
        assert_eq!(east, vec![([8.0, 0.0, 0.0], [16.0, 16.0, 16.0])]);
        let west = frame_boxes(FRAMED_PANEL, &props(&[("facing", "west")]));
        assert_eq!(west, vec![([0.0, 0.0, 0.0], [8.0, 16.0, 16.0])]);
    }

    #[test]
    fn the_wrench_turns_the_framed_panel_facing_and_notifies_the_camo() {
        // `FramedPanelBlock` (shouldNotify = DEFAULT) + `IFramedBlock.java:174-192`:
        // PRIMARY Y-rotates the facing and notifies the block entity.
        let panel_props = pair_props(&[("facing", "south")]);
        let spin = frame_wrench(FRAMED_PANEL, &panel_props, Spin::Clockwise).expect("panel turns");
        assert_eq!(spin.writes, pair_props(&[("facing", "west")]));
        assert_eq!(spin.carrier, Some(Spin::Clockwise));
    }

    #[test]
    fn a_framed_panel_is_a_frame_and_never_a_camo() {
        assert!(FRAMES.contains(&FRAMED_PANEL));
        assert!(is_frame_block(FRAMED_PANEL));
        assert!(!is_camo_block(FRAMED_PANEL));
    }

    #[test]
    fn a_framed_corner_pillar_is_the_northwest_quarter_box() {
        // `CommonShapes.CORNER_PILLAR` (`api/shapes/CommonShapes.java:36-39`):
        // `Block.box(0,0,0,8,16,8)` for NORTH, turned by facing only
        // (`CornerPillarShapes.java:19-20` keys the shape on FACING_HOR alone).
        let boxes = frame_boxes(FRAMED_CORNER_PILLAR, &props(&[("facing", "north")]));
        assert_eq!(boxes, vec![([0.0, 0.0, 0.0], [8.0, 16.0, 8.0])]);
        assert_eq!(volume(&boxes), 1024.0);
    }

    #[test]
    fn a_framed_corner_pillar_turns_with_its_facing() {
        // The quarter turns clockwise from above with the facing: north is
        // its northwest quarter (north + west outer faces), east its
        // northeast, south its southeast, west its southwest.
        let south = frame_boxes(FRAMED_CORNER_PILLAR, &props(&[("facing", "south")]));
        assert_eq!(south, vec![([8.0, 0.0, 8.0], [16.0, 16.0, 16.0])]);
        let east = frame_boxes(FRAMED_CORNER_PILLAR, &props(&[("facing", "east")]));
        assert_eq!(east, vec![([8.0, 0.0, 0.0], [16.0, 16.0, 8.0])]);
        let west = frame_boxes(FRAMED_CORNER_PILLAR, &props(&[("facing", "west")]));
        assert_eq!(west, vec![([0.0, 0.0, 8.0], [8.0, 16.0, 16.0])]);
    }

    #[test]
    fn the_wrench_turns_the_framed_corner_pillar_facing_and_notifies_the_camo() {
        // `FramedCornerPillarBlock` (shouldNotify = DEFAULT, `:52-54`):
        // PRIMARY Y-rotates the facing and notifies the block entity.
        let pillar_props = pair_props(&[("facing", "south")]);
        let spin = frame_wrench(FRAMED_CORNER_PILLAR, &pillar_props, Spin::Clockwise)
            .expect("pillar turns");
        assert_eq!(spin.writes, pair_props(&[("facing", "west")]));
        assert_eq!(spin.carrier, Some(Spin::Clockwise));
    }

    #[test]
    fn a_framed_corner_pillar_is_a_frame_and_never_a_camo() {
        assert!(FRAMES.contains(&FRAMED_CORNER_PILLAR));
        assert!(is_frame_block(FRAMED_CORNER_PILLAR));
        assert!(!is_camo_block(FRAMED_CORNER_PILLAR));
    }

    #[test]
    fn a_framed_slab_corner_is_the_quarter_box_of_its_half() {
        // `SlabCornerShapes.java:19-21`: `Block.box(0,0,0,8,8,8)` for the
        // bottom half and `(0,8,0,8,16,8)` for the top, both keyed
        // up by facing NORTH (the northwest quarter) with TOP selecting
        // the half (`common/data/shapes/slab/SlabCornerShapes.java:24-27`).
        let bottom = frame_boxes(
            FRAMED_SLAB_CORNER,
            &props(&[("facing", "north"), ("top", "false")]),
        );
        assert_eq!(bottom, vec![([0.0, 0.0, 0.0], [8.0, 8.0, 8.0])]);
        let top = frame_boxes(
            FRAMED_SLAB_CORNER,
            &props(&[("facing", "north"), ("top", "true")]),
        );
        assert_eq!(top, vec![([0.0, 8.0, 0.0], [8.0, 16.0, 8.0])]);
        assert_eq!(volume(&bottom), 512.0);
        assert_eq!(volume(&top), 512.0);
    }

    #[test]
    fn a_framed_slab_corner_turns_with_its_facing_in_both_halves() {
        // The same horizontal rotations as the corner pillar (the shared
        // `makeHorizontalRotations` with source NORTH), with TOP moving
        // the box between the lower and upper half.
        let south = frame_boxes(
            FRAMED_SLAB_CORNER,
            &props(&[("facing", "south"), ("top", "false")]),
        );
        assert_eq!(south, vec![([8.0, 0.0, 8.0], [16.0, 8.0, 16.0])]);
        let east_top = frame_boxes(
            FRAMED_SLAB_CORNER,
            &props(&[("facing", "east"), ("top", "true")]),
        );
        assert_eq!(east_top, vec![([8.0, 8.0, 0.0], [16.0, 16.0, 8.0])]);
        let west = frame_boxes(
            FRAMED_SLAB_CORNER,
            &props(&[("facing", "west"), ("top", "false")]),
        );
        assert_eq!(west, vec![([0.0, 0.0, 8.0], [8.0, 8.0, 16.0])]);
    }

    #[test]
    fn the_wrench_turns_the_framed_slab_corner_facing_and_cycles_its_top() {
        // `FramedSlabCornerBlock.java:51-56,69-71`: PRIMARY is the default
        // Y rotation and notifies the block entity (the mode default is
        // TriState.DEFAULT for PRIMARY), so the camo carrier-rotates;
        // SECONDARY cycles TOP and never notifies (TriState.FALSE).
        let corner_props = pair_props(&[("facing", "south"), ("top", "false")]);
        let spin = frame_wrench(FRAMED_SLAB_CORNER, &corner_props, Spin::Clockwise)
            .expect("slab corner turns");
        assert_eq!(spin.writes, pair_props(&[("facing", "west")]));
        assert_eq!(spin.carrier, Some(Spin::Clockwise));
        let second = slab_corner_wrench_secondary(false);
        assert_eq!(second.writes, pair_props(&[("top", "true")]));
        assert_eq!(second.carrier, None);
        assert_eq!(
            slab_corner_wrench_secondary(true).writes,
            pair_props(&[("top", "false")])
        );
    }

    #[test]
    fn a_placed_framed_slab_corner_takes_its_quarter_and_half_from_the_click() {
        // `PlacementStateBuilder.withHalfOrQuarterFacing` (:201-221) on a
        // vertical face: the clicked XZ quarter picks the facing, and
        // withTop (:262-287) reads UP as bottom, DOWN as top.
        assert_eq!(
            slab_corner_placement("up", [100.25, 200.0, 100.25]),
            Some(("north", false))
        );
        assert_eq!(
            slab_corner_placement("up", [100.75, 200.0, 100.25]),
            Some(("east", false))
        );
        assert_eq!(
            slab_corner_placement("up", [100.75, 200.0, 100.75]),
            Some(("south", false))
        );
        assert_eq!(
            slab_corner_placement("up", [100.25, 200.0, 100.75]),
            Some(("west", false))
        );
        assert_eq!(
            slab_corner_placement("down", [100.75, 200.0, 100.75]),
            Some(("south", true))
        );
        // A horizontal face: the clicked half along the face's
        // counter-clockwise picks the facing (`withHalfOrHorizontalFacing`,
        // :183-199) and the clicked vertical half picks TOP.
        assert_eq!(
            slab_corner_placement("east", [100.0, 200.75, 100.25]),
            Some(("north", true))
        );
        assert_eq!(
            slab_corner_placement("east", [100.0, 200.25, 100.75]),
            Some(("west", false))
        );
        assert_eq!(slab_corner_placement("sideways", [0.0, 0.0, 0.0]), None);
    }

    #[test]
    fn a_framed_slab_corner_is_a_frame_and_never_a_camo() {
        assert!(FRAMES.contains(&FRAMED_SLAB_CORNER));
        assert!(is_frame_block(FRAMED_SLAB_CORNER));
        assert!(!is_camo_block(FRAMED_SLAB_CORNER));
    }

    #[test]
    fn a_framed_slab_edge_is_the_half_band_of_its_half() {
        // `CommonShapes.java:31-32`: `Block.box(0,0,0,16,8,8)` for the
        // bottom half and `(0,8,0,16,16,8)` for the top, both keyed up
        // by facing NORTH (the north half-depth band) with TOP
        // selecting the half (`SlabEdgeShapes.java:19-21`).
        let bottom = frame_boxes(
            FRAMED_SLAB_EDGE,
            &props(&[("facing", "north"), ("top", "false")]),
        );
        assert_eq!(bottom, vec![([0.0, 0.0, 0.0], [16.0, 8.0, 8.0])]);
        let top = frame_boxes(
            FRAMED_SLAB_EDGE,
            &props(&[("facing", "north"), ("top", "true")]),
        );
        assert_eq!(top, vec![([0.0, 8.0, 0.0], [16.0, 16.0, 8.0])]);
        assert_eq!(volume(&bottom), 1024.0);
        assert_eq!(volume(&top), 1024.0);
    }

    #[test]
    fn a_framed_slab_edge_turns_with_its_facing_in_both_halves() {
        // The same horizontal rotations as the slab corner (source
        // NORTH, `CommonShapes.java:33`), with TOP moving the band
        // between the lower and upper half.
        let south = frame_boxes(
            FRAMED_SLAB_EDGE,
            &props(&[("facing", "south"), ("top", "false")]),
        );
        assert_eq!(south, vec![([0.0, 0.0, 8.0], [16.0, 8.0, 16.0])]);
        let east_top = frame_boxes(
            FRAMED_SLAB_EDGE,
            &props(&[("facing", "east"), ("top", "true")]),
        );
        assert_eq!(east_top, vec![([8.0, 8.0, 0.0], [16.0, 16.0, 16.0])]);
        let west = frame_boxes(
            FRAMED_SLAB_EDGE,
            &props(&[("facing", "west"), ("top", "false")]),
        );
        assert_eq!(west, vec![([0.0, 0.0, 0.0], [8.0, 8.0, 16.0])]);
    }

    #[test]
    fn the_wrench_turns_the_framed_slab_edge_facing_and_cycles_its_top() {
        // `FramedSlabEdgeBlock.java:53-58,71-73`: PRIMARY is the default
        // Y rotation and notifies the block entity (the mode default is
        // TriState.DEFAULT for PRIMARY), so the camo carrier-rotates;
        // SECONDARY cycles TOP and never notifies (TriState.FALSE).
        let edge_props = pair_props(&[("facing", "south"), ("top", "false")]);
        let spin =
            frame_wrench(FRAMED_SLAB_EDGE, &edge_props, Spin::Clockwise).expect("slab edge turns");
        assert_eq!(spin.writes, pair_props(&[("facing", "west")]));
        assert_eq!(spin.carrier, Some(Spin::Clockwise));
        let second = slab_edge_wrench_secondary(false);
        assert_eq!(second.writes, pair_props(&[("top", "true")]));
        assert_eq!(second.carrier, None);
        assert_eq!(
            slab_edge_wrench_secondary(true).writes,
            pair_props(&[("top", "false")])
        );
    }

    #[test]
    fn a_placed_framed_slab_edge_takes_the_players_facing_and_the_clicks_half() {
        // `FramedSlabEdgeBlock.java:39-45`: `withHorizontalFacing()`
        // (`PlacementStateBuilder.java:70-88` — FACING_HOR is the
        // placer's horizontal direction on every face) then `withTop()`
        // (`:262-287` — UP is the bottom half, DOWN the top, a vertical
        // face reads the clicked vertical half).
        assert_eq!(
            slab_edge_placement("east", "up", [100.25, 200.0, 100.25]),
            Some(("east", false))
        );
        assert_eq!(
            slab_edge_placement("west", "down", [100.25, 200.0, 100.25]),
            Some(("west", true))
        );
        assert_eq!(
            slab_edge_placement("south", "east", [100.0, 200.75, 100.25]),
            Some(("south", true))
        );
        assert_eq!(
            slab_edge_placement("north", "east", [100.0, 200.25, 100.75]),
            Some(("north", false))
        );
        assert_eq!(slab_edge_placement("sideways", "up", [0.0, 0.0, 0.0]), None);
        assert_eq!(
            slab_edge_placement("east", "sideways", [0.0, 0.0, 0.0]),
            None
        );
    }

    #[test]
    fn a_framed_slab_edge_is_a_frame_and_never_a_camo() {
        assert!(FRAMES.contains(&FRAMED_SLAB_EDGE));
        assert!(is_frame_block(FRAMED_SLAB_EDGE));
        assert!(!is_camo_block(FRAMED_SLAB_EDGE));
    }

    #[test]
    fn a_framed_pillar_is_the_central_column_box_per_axis() {
        // `PillarShapes.PILLAR` (`PillarShapes.java:15,21-32`): thickness 8,
        // so min 4 and max 12 — a central 8x8 column spanning the block
        // along its axis, keyed on AXIS alone.
        let x = frame_boxes(FRAMED_PILLAR, &props(&[("axis", "x")]));
        assert_eq!(x, vec![([0.0, 4.0, 4.0], [16.0, 12.0, 12.0])]);
        let y = frame_boxes(FRAMED_PILLAR, &props(&[("axis", "y")]));
        assert_eq!(y, vec![([4.0, 0.0, 4.0], [12.0, 16.0, 12.0])]);
        let z = frame_boxes(FRAMED_PILLAR, &props(&[("axis", "z")]));
        assert_eq!(z, vec![([4.0, 4.0, 0.0], [12.0, 12.0, 16.0])]);
        for boxes in [&x, &y, &z] {
            assert_eq!(volume(boxes), 1024.0);
        }
        // An absent axis reads as the placed default (y, upstream's
        // item-model source axis at `FramedPillarBlock.java:68-70`).
        assert_eq!(frame_boxes(FRAMED_PILLAR, &props(&[])), y);
    }

    #[test]
    fn the_wrench_cycles_the_framed_pillar_axis_in_both_directions_and_never_notifies() {
        // `FramedPillarBlock.rotate` (`:52-55`) is `state.cycle(AXIS)` —
        // direction and mode are ignored, so both spins walk x -> y -> z ->
        // x; with no notify override the block entity is not told
        // (`IFramedBlock.java:568-570` default FALSE), so no carrier.
        for spin in [Spin::Clockwise, Spin::Counterclockwise] {
            let from_y = frame_wrench(FRAMED_PILLAR, &pair_props(&[("axis", "y")]), spin)
                .expect("pillar cycles");
            assert_eq!(from_y.writes, pair_props(&[("axis", "z")]));
            assert_eq!(from_y.carrier, None);
        }
        let from_z = frame_wrench(
            FRAMED_PILLAR,
            &pair_props(&[("axis", "z")]),
            Spin::Clockwise,
        )
        .expect("pillar cycles");
        assert_eq!(from_z.writes, pair_props(&[("axis", "x")]));
        let from_x = frame_wrench(
            FRAMED_PILLAR,
            &pair_props(&[("axis", "x")]),
            Spin::Counterclockwise,
        )
        .expect("pillar cycles");
        assert_eq!(from_x.writes, pair_props(&[("axis", "y")]));
    }

    #[test]
    fn a_placed_framed_pillar_takes_its_axis_from_the_clicked_face() {
        // `FramedPillarBlock.getStateForPlacement` (`:43-49`): the axis is
        // the clicked face's axis.
        assert_eq!(pillar_axis_for_face("down"), "y");
        assert_eq!(pillar_axis_for_face("up"), "y");
        assert_eq!(pillar_axis_for_face("north"), "z");
        assert_eq!(pillar_axis_for_face("south"), "z");
        assert_eq!(pillar_axis_for_face("west"), "x");
        assert_eq!(pillar_axis_for_face("east"), "x");
        assert_eq!(pillar_axis_for_face(""), "");
    }

    #[test]
    fn a_framed_pillar_is_a_frame_and_never_a_camo() {
        assert!(FRAMES.contains(&FRAMED_PILLAR));
        assert!(is_frame_block(FRAMED_PILLAR));
        assert!(!is_camo_block(FRAMED_PILLAR));
    }

    #[test]
    fn a_framed_post_is_the_narrow_column_box_per_axis() {
        // `PillarShapes.POST` (`PillarShapes.java:16,21-32`): thickness 4,
        // so min 6 and max 10 — a central 4x4 column spanning the block
        // along its axis, keyed on AXIS alone (the post shares
        // `FramedPillarBlock` with the pillar, `FBContent.java:282`).
        let x = frame_boxes(FRAMED_POST, &props(&[("axis", "x")]));
        assert_eq!(x, vec![([0.0, 6.0, 6.0], [16.0, 10.0, 10.0])]);
        let y = frame_boxes(FRAMED_POST, &props(&[("axis", "y")]));
        assert_eq!(y, vec![([6.0, 0.0, 6.0], [10.0, 16.0, 10.0])]);
        let z = frame_boxes(FRAMED_POST, &props(&[("axis", "z")]));
        assert_eq!(z, vec![([6.0, 6.0, 0.0], [10.0, 10.0, 16.0])]);
        for boxes in [&x, &y, &z] {
            assert_eq!(volume(boxes), 256.0);
        }
        // Half the pillar's thickness per side: the post box sits strictly
        // inside the pillar box on every axis.
        let pillar_y = frame_boxes(FRAMED_PILLAR, &props(&[("axis", "y")]));
        assert_eq!(volume(&pillar_y), 1024.0);
        // An absent axis reads as the placed default (y).
        assert_eq!(frame_boxes(FRAMED_POST, &props(&[])), y);
    }

    #[test]
    fn the_wrench_cycles_the_framed_post_axis_in_both_directions_and_never_notifies() {
        // Same class as the pillar (`FramedPillarBlock.rotate`, `:52-55`):
        // `state.cycle(AXIS)` in both spins, and the block entity is never
        // notified, so the camo does not carrier-rotate.
        for spin in [Spin::Clockwise, Spin::Counterclockwise] {
            let from_y = frame_wrench(FRAMED_POST, &pair_props(&[("axis", "y")]), spin)
                .expect("post cycles");
            assert_eq!(from_y.writes, pair_props(&[("axis", "z")]));
            assert_eq!(from_y.carrier, None);
        }
        let from_z = frame_wrench(FRAMED_POST, &pair_props(&[("axis", "z")]), Spin::Clockwise)
            .expect("post cycles");
        assert_eq!(from_z.writes, pair_props(&[("axis", "x")]));
        let from_x = frame_wrench(
            FRAMED_POST,
            &pair_props(&[("axis", "x")]),
            Spin::Counterclockwise,
        )
        .expect("post cycles");
        assert_eq!(from_x.writes, pair_props(&[("axis", "y")]));
    }

    #[test]
    fn a_placed_framed_post_takes_its_axis_from_the_clicked_face() {
        // `FramedPillarBlock.getStateForPlacement` (`:43-49`), shared with
        // the pillar: the axis is the clicked face's axis.
        assert_eq!(pillar_axis_for_face("east"), "x");
        assert_eq!(pillar_axis_for_face("west"), "x");
        assert_eq!(pillar_axis_for_face("north"), "z");
        assert_eq!(pillar_axis_for_face("up"), "y");
    }

    #[test]
    fn a_framed_post_is_a_frame_and_never_a_camo() {
        assert!(FRAMES.contains(&FRAMED_POST));
        assert!(is_frame_block(FRAMED_POST));
        assert!(!is_camo_block(FRAMED_POST));
    }

    #[test]
    fn a_framed_half_pillar_is_the_half_box_per_facing() {
        // `HalfPillarShapes.java:17-22`: the pillar's 8x8 cross-section
        // (4..12 on both perpendicular axes) extruded over the half
        // toward FACING, keyed on the six-direction FACING alone
        // (`FramedHalfPillarBlock.java:37-40`).
        let north = frame_boxes(FRAMED_HALF_PILLAR, &props(&[("facing", "north")]));
        assert_eq!(north, vec![([4.0, 4.0, 0.0], [12.0, 12.0, 8.0])]);
        let south = frame_boxes(FRAMED_HALF_PILLAR, &props(&[("facing", "south")]));
        assert_eq!(south, vec![([4.0, 4.0, 8.0], [12.0, 12.0, 16.0])]);
        let east = frame_boxes(FRAMED_HALF_PILLAR, &props(&[("facing", "east")]));
        assert_eq!(east, vec![([8.0, 4.0, 4.0], [16.0, 12.0, 12.0])]);
        let west = frame_boxes(FRAMED_HALF_PILLAR, &props(&[("facing", "west")]));
        assert_eq!(west, vec![([0.0, 4.0, 4.0], [8.0, 12.0, 12.0])]);
        let up = frame_boxes(FRAMED_HALF_PILLAR, &props(&[("facing", "up")]));
        assert_eq!(up, vec![([4.0, 8.0, 4.0], [12.0, 16.0, 12.0])]);
        let down = frame_boxes(FRAMED_HALF_PILLAR, &props(&[("facing", "down")]));
        assert_eq!(down, vec![([4.0, 0.0, 4.0], [12.0, 8.0, 12.0])]);
        for boxes in [&north, &south, &east, &west, &up, &down] {
            assert_eq!(volume(boxes), 512.0);
        }
        // An absent facing reads as the placed default (north, the
        // vanilla FACING default).
        assert_eq!(frame_boxes(FRAMED_HALF_PILLAR, &props(&[])), north);
    }

    #[test]
    fn the_wrench_cycles_the_framed_half_pillar_facing_and_never_notifies() {
        // `FramedHalfPillarBlock.rotate` (`:51-53`) is
        // `direction.cycle(FACING)` in both modes: clockwise is the next
        // value, counterclockwise the previous, in the DOWN, UP, NORTH,
        // SOUTH, WEST, EAST order (`RotationDirection.java:38-49`); with
        // no notify override the block entity is not told
        // (`IFramedBlock.java:568-570` default FALSE), so the camo
        // carrier never rotates.
        let from_south = frame_wrench(
            FRAMED_HALF_PILLAR,
            &pair_props(&[("facing", "south")]),
            Spin::Clockwise,
        )
        .expect("half pillar cycles");
        assert_eq!(from_south.writes, pair_props(&[("facing", "west")]));
        assert_eq!(from_south.carrier, None);
        let back = frame_wrench(
            FRAMED_HALF_PILLAR,
            &pair_props(&[("facing", "west")]),
            Spin::Counterclockwise,
        )
        .expect("half pillar cycles back");
        assert_eq!(back.writes, pair_props(&[("facing", "south")]));
        assert_eq!(back.carrier, None);
        let wrap = frame_wrench(
            FRAMED_HALF_PILLAR,
            &pair_props(&[("facing", "east")]),
            Spin::Clockwise,
        )
        .expect("half pillar wraps");
        assert_eq!(wrap.writes, pair_props(&[("facing", "down")]));
        assert_eq!(wrap.carrier, None);
        let down = frame_wrench(
            FRAMED_HALF_PILLAR,
            &pair_props(&[("facing", "down")]),
            Spin::Clockwise,
        )
        .expect("half pillar cycles");
        assert_eq!(down.writes, pair_props(&[("facing", "up")]));
        assert_eq!(
            frame_wrench(
                FRAMED_HALF_PILLAR,
                &pair_props(&[("facing", "sideways")]),
                Spin::Clockwise,
            ),
            None
        );
    }

    #[test]
    fn a_placed_framed_half_pillar_takes_the_opposite_of_the_clicked_face() {
        // `FramedHalfPillarBlock.getStateForPlacement` (`:43-48`):
        // `withTargetFacing()` sets FACING to the opposite of the
        // clicked face (`PlacementStateBuilder.java:164-175`).
        assert_eq!(half_pillar_facing_for_face("up"), "down");
        assert_eq!(half_pillar_facing_for_face("down"), "up");
        assert_eq!(half_pillar_facing_for_face("north"), "south");
        assert_eq!(half_pillar_facing_for_face("south"), "north");
        assert_eq!(half_pillar_facing_for_face("east"), "west");
        assert_eq!(half_pillar_facing_for_face("west"), "east");
        assert_eq!(half_pillar_facing_for_face("sideways"), "");
    }

    #[test]
    fn a_framed_half_pillar_is_a_frame_and_never_a_camo() {
        assert!(FRAMES.contains(&FRAMED_HALF_PILLAR));
        assert!(is_frame_block(FRAMED_HALF_PILLAR));
        assert!(!is_camo_block(FRAMED_HALF_PILLAR));
    }

    #[test]
    fn a_framed_double_panel_is_the_full_box_whatever_its_facing() {
        // `BlockType.FRAMED_DOUBLE_PANEL` (`BlockType.java:85`): `Shapes.block()`,
        // the full cube — two panels back to back (`FramedDoublePanelBlock.java:70-80`).
        for facing in ["north", "south", "east", "west"] {
            let boxes = frame_boxes(FRAMED_DOUBLE_PANEL, &|key| {
                (key == "facing").then(|| facing.to_owned())
            });
            assert_eq!(boxes, vec![FULL], "{facing}");
            assert_eq!(volume(&boxes), 4096.0, "{facing}");
        }
    }

    #[test]
    fn a_framed_double_panel_halves_are_the_two_panels_back_to_back() {
        // `calculateParts` (`FramedDoublePanelBlock.java:70-80`): FIRST is the
        // panel turned by `facing`, SECOND the panel turned by its opposite.
        let (first, second) = double_panel_halves("south");
        assert_eq!(first, vec![([0.0, 0.0, 8.0], [16.0, 16.0, 16.0])]);
        assert_eq!(second, vec![([0.0, 0.0, 0.0], [16.0, 16.0, 8.0])]);
        let (first, second) = double_panel_halves("east");
        assert_eq!(first, vec![([8.0, 0.0, 0.0], [16.0, 16.0, 16.0])]);
        assert_eq!(second, vec![([0.0, 0.0, 0.0], [8.0, 16.0, 16.0])]);
    }

    #[test]
    fn a_click_on_a_framed_double_panel_lands_on_the_half_it_touched() {
        // The interaction half (`hitSecondary`,
        // `FramedDoubleBlockEntity.java:249-275`): the outer face of a half is
        // that half's; a side face reads the hit point's half along the facing
        // axis. Local coordinates are fractions of the block.
        assert_eq!(
            double_panel_half("south", [0, 0, 1], [0.5, 0.5, 1.0]),
            DoubleHalf::First
        );
        assert_eq!(
            double_panel_half("south", [0, 0, -1], [0.5, 0.5, 0.0]),
            DoubleHalf::Second
        );
        assert_eq!(
            double_panel_half("south", [1, 0, 0], [1.0, 0.5, 0.25]),
            DoubleHalf::Second
        );
        assert_eq!(
            double_panel_half("south", [1, 0, 0], [1.0, 0.5, 0.75]),
            DoubleHalf::First
        );
        assert_eq!(
            double_panel_half("east", [1, 0, 0], [1.0, 0.5, 0.5]),
            DoubleHalf::First
        );
        assert_eq!(
            double_panel_half("east", [-1, 0, 0], [0.0, 0.5, 0.5]),
            DoubleHalf::Second
        );
        assert_eq!(
            double_panel_half("east", [0, 0, 1], [0.25, 0.5, 1.0]),
            DoubleHalf::Second
        );
        assert_eq!(
            double_panel_half("west", [0, 0, -1], [0.75, 0.5, 0.0]),
            DoubleHalf::Second
        );
    }

    #[test]
    fn placing_a_panel_into_another_panels_inner_half_makes_the_double_panel() {
        // `FramedPanelBlock.canBeReplaced` (`FramedPanelBlock.java:60-61`): the
        // clicked face is the panel's inner face (the opposite of its facing),
        // or the click lies past the centre towards that inner face
        // (`MathUtils.fractionInDir(click, innerFace) > 0.5`).
        assert!(double_panel_replacement(
            "south",
            [0, 0, -1],
            [0.5, 0.5, 0.0]
        ));
        assert!(!double_panel_replacement(
            "south",
            [0, 0, 1],
            [0.5, 0.5, 1.0]
        ));
        assert!(double_panel_replacement(
            "south",
            [1, 0, 0],
            [1.0, 0.5, 0.25]
        ));
        assert!(!double_panel_replacement(
            "south",
            [1, 0, 0],
            [1.0, 0.5, 0.75]
        ));
        assert!(double_panel_replacement(
            "east",
            [-1, 0, 0],
            [0.0, 0.5, 0.5]
        ));
        assert!(double_panel_replacement(
            "east",
            [0, 0, -1],
            [0.25, 0.5, 0.0]
        ));
        assert!(!double_panel_replacement(
            "east",
            [0, 0, -1],
            [0.75, 0.5, 0.0]
        ));
    }

    #[test]
    fn the_wrench_turns_the_framed_double_panel_facing_and_notifies_the_camos() {
        // `FramedDoublePanelBlock.java:65-67`: `TriState.DEFAULT`, so PRIMARY
        // Y-rotates the facing and carrier-notifies (both camos upstream).
        let spin = frame_wrench(
            FRAMED_DOUBLE_PANEL,
            &pair_props(&[("facing", "east")]),
            Spin::Clockwise,
        )
        .expect("double panel turns");
        assert_eq!(spin.writes, pair_props(&[("facing", "south")]));
        assert_eq!(spin.carrier, Some(Spin::Clockwise));
    }

    #[test]
    fn a_framed_double_panel_is_a_frame_and_never_a_camo() {
        assert!(FRAMES.contains(&FRAMED_DOUBLE_PANEL));
        assert!(is_frame_block(FRAMED_DOUBLE_PANEL));
        assert!(!is_camo_block(FRAMED_DOUBLE_PANEL));
    }

    #[test]
    fn a_camoed_marked_cube_wears_its_frame_sprite() {
        // `FramedMarkedCubeGeometry.collectAdditionalPartsUncached` (:40-42): the aux
        // slime/redstone frame model over a camo'd special cube, and nothing else.
        assert_eq!(
            marked_overlay(FRAMED_BOUNCY_CUBE, true, true),
            Some(SLIME_FRAME_SPRITE)
        );
        assert_eq!(
            marked_overlay(FRAMED_REDSTONE_BLOCK, true, true),
            Some(REDSTONE_FRAME_SPRITE)
        );
    }

    #[test]
    fn no_other_frame_wears_a_marked_overlay() {
        // `FBClient.java:390-391` registers the marked geometry only for the two
        // special cubes; the plain cube and the shaped frames draw no border band.
        for frame in [
            FRAMED_CUBE,
            FRAMED_SLAB,
            FRAMED_STAIRS,
            FRAMED_FENCE,
            FRAMED_FENCE_GATE,
        ] {
            assert_eq!(marked_overlay(frame, true, true), None, "{frame}");
        }
        assert_eq!(marked_overlay("minecraft:stone", true, true), None);
    }

    #[test]
    fn an_uncamoed_or_disabled_marked_cube_wears_no_overlay() {
        // Upstream draws the aux model only when the camo is non-empty (:40), and
        // the geometry itself only exists when the client setting is on (:46,:53).
        assert_eq!(marked_overlay(FRAMED_BOUNCY_CUBE, false, true), None);
        assert_eq!(marked_overlay(FRAMED_REDSTONE_BLOCK, false, true), None);
        assert_eq!(marked_overlay(FRAMED_BOUNCY_CUBE, true, false), None);
        assert_eq!(marked_overlay(FRAMED_REDSTONE_BLOCK, true, false), None);
    }

    #[test]
    fn the_marked_overlay_box_is_the_full_cube_scaled_about_its_centre() {
        // The aux models are `cube_all` scaled 1.002 about the centre: in texels
        // (half extent 8 x 1.002 = 8.016 about 8), strictly outside the camo cube
        // on every side so the corner ticks sit over the camo, never z-fighting it.
        let (from, to) = MARKED_OVERLAY_BOX;
        assert_eq!(from, [-0.016, -0.016, -0.016]);
        assert_eq!(to, [16.016, 16.016, 16.016]);
        for axis in 0..3 {
            assert!(from[axis] < 0.0 && to[axis] > 16.0, "axis {axis}");
            assert_eq!(from[axis] + to[axis], 16.0, "axis {axis} stays centred");
        }
    }

    #[test]
    fn the_marked_cubes_are_frames_and_never_camos() {
        for frame in [FRAMED_BOUNCY_CUBE, FRAMED_REDSTONE_BLOCK] {
            assert!(is_frame_block(frame), "{frame}");
            assert!(!is_camo_block(frame), "{frame}");
            assert!(is_marked_cube(frame), "{frame}");
        }
        assert!(!is_marked_cube(FRAMED_CUBE));
        assert!(!is_marked_cube(FRAMED_SLAB));
    }

    #[test]
    fn four_quarter_turns_are_none() {
        let b: Cuboid = ([1.0, 2.0, 3.0], [5.0, 7.0, 9.0]);
        assert_eq!(turn(b, 4), b);
        assert_eq!(turn(turn(b, 1), 3), b);
    }

    #[test]
    fn a_gold_camod_cube_item_previews_the_camo() {
        // Upstream `FramedBlockItemModel.update` (:123-129): with the client
        // setting on, a framed-cube stack carrying a gold camo draws the
        // camo's model, not the frame's.
        assert_eq!(
            item_preview(FRAMED_CUBE, Some("minecraft:gold_block"), true, true),
            ItemPreview::Camo("minecraft:gold_block")
        );
        assert_eq!(
            camo_item_model("minecraft:gold_block").as_deref(),
            Some("minecraft:block/gold_block")
        );
    }

    #[test]
    fn an_uncamod_disabled_or_never_camo_item_previews_the_frame() {
        assert_eq!(
            item_preview(FRAMED_CUBE, None, true, true),
            ItemPreview::Frame
        );
        assert_eq!(
            item_preview(FRAMED_CUBE, Some("minecraft:gold_block"), false, true),
            ItemPreview::Frame
        );
        assert_eq!(
            item_preview(FRAMED_CUBE, Some(AIR), true, true),
            ItemPreview::Frame
        );
        assert_eq!(
            item_preview(FRAMED_CUBE, Some(FRAMED_CUBE), true, true),
            ItemPreview::Frame
        );
        assert_eq!(
            item_preview("minecraft:stick", Some("minecraft:gold_block"), true, true),
            ItemPreview::Frame
        );
    }

    #[test]
    fn a_marked_cube_item_previews_the_camo_under_its_aux_frame() {
        // The marked cubes' item model is their block model with the aux
        // frame over the camo (`FramedMarkedCubeGeometry`); with the overlay
        // setting off it is the plain camo preview.
        assert_eq!(
            item_preview(FRAMED_BOUNCY_CUBE, Some("minecraft:gold_block"), true, true),
            ItemPreview::CamoOverMarked("minecraft:gold_block")
        );
        assert_eq!(
            item_preview(
                FRAMED_REDSTONE_BLOCK,
                Some("minecraft:gold_block"),
                true,
                true
            ),
            ItemPreview::CamoOverMarked("minecraft:gold_block")
        );
        assert_eq!(
            item_preview(
                FRAMED_BOUNCY_CUBE,
                Some("minecraft:gold_block"),
                true,
                false
            ),
            ItemPreview::Camo("minecraft:gold_block")
        );
        assert_eq!(
            item_preview(FRAMED_CUBE, Some("minecraft:gold_block"), true, true),
            ItemPreview::Camo("minecraft:gold_block")
        );
    }

    #[test]
    fn a_shaped_frame_item_cannot_preview_a_cut_camo() {
        // A special-model part is one whole resource model: there is no
        // surface to cut the camo's faces to a slab/stairs/fence/gate shape
        // for an item (the block entity cuts with FaceSprite::quad_on).
        // The shaped item keeps drawing its frame until such a surface lands.
        for frame in [FRAMED_SLAB, FRAMED_STAIRS, FRAMED_FENCE, FRAMED_FENCE_GATE] {
            assert_eq!(
                item_preview(frame, Some("minecraft:gold_block"), true, true),
                ItemPreview::Frame,
                "{frame}"
            );
        }
    }

    #[test]
    fn item_model_ids_follow_the_resource_layout() {
        assert_eq!(
            frame_item_model(FRAMED_CUBE).as_deref(),
            Some("framedblocks:item/framed_cube")
        );
        assert_eq!(
            frame_item_model(FRAMED_REDSTONE_BLOCK).as_deref(),
            Some("framedblocks:item/framed_redstone_block")
        );
        assert_eq!(frame_item_model("minecraft:stick"), None);
        assert_eq!(camo_item_model("gold_block"), None);
        assert_eq!(camo_item_model(FRAMED_CUBE), None);
        assert_eq!(camo_item_model(""), None);
    }

    fn pair_props(list: &[(&str, &str)]) -> Vec<(String, String)> {
        list.iter()
            .map(|(name, value)| ((*name).to_owned(), (*value).to_owned()))
            .collect()
    }

    fn pair_defs(list: &[(&str, &[&str])]) -> Vec<(String, Vec<String>)> {
        list.iter()
            .map(|(name, values)| {
                (
                    (*name).to_owned(),
                    values.iter().map(|v| (*v).to_owned()).collect(),
                )
            })
            .collect()
    }

    #[test]
    fn the_wrench_turns_stairs_facing_and_notifies_the_camo() {
        let props = pair_props(&[
            ("facing", "east"),
            ("half", "bottom"),
            ("shape", "straight"),
            ("waterlogged", "false"),
        ]);
        let spin = frame_wrench(FRAMED_STAIRS, &props, Spin::Clockwise).expect("stairs turn");
        assert_eq!(spin.writes, pair_props(&[("facing", "south")]));
        assert_eq!(spin.carrier, Some(Spin::Clockwise));
        let spin = frame_wrench(FRAMED_STAIRS, &props, Spin::Counterclockwise)
            .expect("sneaking turns the other way");
        assert_eq!(spin.writes, pair_props(&[("facing", "north")]));
        assert_eq!(spin.carrier, Some(Spin::Counterclockwise));
    }

    #[test]
    fn the_wrench_turns_the_gate_facing_and_notifies_the_camo() {
        let props = pair_props(&[("facing", "west"), ("open", "false"), ("in_wall", "false")]);
        let spin = frame_wrench(FRAMED_FENCE_GATE, &props, Spin::Clockwise).expect("gate turns");
        assert_eq!(spin.writes, pair_props(&[("facing", "north")]));
        assert_eq!(spin.carrier, Some(Spin::Clockwise));
    }

    #[test]
    fn the_wrench_flips_the_slab_half_without_touching_the_camo() {
        // Upstream `FramedSlabBlock.rotate` cycles `TOP` in both modes and
        // directions; on this port's slab template that is `type` bottom<->top.
        let bottom = pair_props(&[("type", "bottom"), ("waterlogged", "false")]);
        let spin = frame_wrench(FRAMED_SLAB, &bottom, Spin::Clockwise).expect("slab flips");
        assert_eq!(spin.writes, pair_props(&[("type", "top")]));
        assert_eq!(spin.carrier, None);
        let top = pair_props(&[("type", "top"), ("waterlogged", "false")]);
        let spin = frame_wrench(FRAMED_SLAB, &top, Spin::Counterclockwise).expect("slab flips");
        assert_eq!(spin.writes, pair_props(&[("type", "bottom")]));
        let double = pair_props(&[("type", "double"), ("waterlogged", "false")]);
        assert_eq!(frame_wrench(FRAMED_SLAB, &double, Spin::Clockwise), None);
    }

    #[test]
    fn the_wrench_leaves_cube_fence_and_marked_frames_alone() {
        // Upstream: the cube's default rotation changes nothing (no facing),
        // the fence's `rotate` returns the state itself, and the marked cubes
        // inherit the cube's behaviour — all three answer FAIL, no writes.
        assert_eq!(
            frame_wrench(FRAMED_CUBE, &pair_props(&[]), Spin::Clockwise),
            None
        );
        assert_eq!(
            frame_wrench(FRAMED_BOUNCY_CUBE, &pair_props(&[]), Spin::Clockwise),
            None
        );
        assert_eq!(
            frame_wrench(
                FRAMED_FENCE,
                &pair_props(&[
                    ("north", "true"),
                    ("east", "false"),
                    ("south", "true"),
                    ("west", "false"),
                    ("waterlogged", "false")
                ]),
                Spin::Clockwise
            ),
            None
        );
    }

    #[test]
    fn a_carrier_rotation_turns_the_camo_with_its_frame() {
        // `adjustForCarrierRotation`: the camo state rotates with the frame —
        // horizontal facing turns, an axis swaps x/z, up/down stay.
        let stairs_defs = pair_defs(&[
            ("facing", &["north", "east", "south", "west"]),
            ("half", &["top", "bottom"]),
            ("shape", &["straight", "inner_left"]),
            ("waterlogged", &["true", "false"]),
        ]);
        let props = pair_props(&[
            ("facing", "east"),
            ("half", "bottom"),
            ("shape", "straight"),
            ("waterlogged", "false"),
        ]);
        assert_eq!(
            carrier_rotate(&props, &stairs_defs, Spin::Clockwise),
            pair_props(&[("facing", "south")])
        );
        assert_eq!(
            carrier_rotate(&props, &stairs_defs, Spin::Counterclockwise),
            pair_props(&[("facing", "north")])
        );
        let log_defs = pair_defs(&[("axis", &["x", "y", "z"])]);
        assert_eq!(
            carrier_rotate(&pair_props(&[("axis", "x")]), &log_defs, Spin::Clockwise),
            pair_props(&[("axis", "z")])
        );
        assert_eq!(
            carrier_rotate(&pair_props(&[("axis", "y")]), &log_defs, Spin::Clockwise),
            pair_props(&[])
        );
        let piston_defs =
            pair_defs(&[("facing", &["down", "up", "north", "south", "west", "east"])]);
        assert_eq!(
            carrier_rotate(
                &pair_props(&[("facing", "up")]),
                &piston_defs,
                Spin::Clockwise
            ),
            pair_props(&[])
        );
        assert_eq!(
            carrier_rotate(
                &pair_props(&[("facing", "north")]),
                &piston_defs,
                Spin::Clockwise
            ),
            pair_props(&[("facing", "east")])
        );
    }

    #[test]
    fn the_screwdriver_cycles_a_log_camos_axis() {
        let defs = pair_defs(&[("axis", &["x", "y", "z"])]);
        let mut props = pair_props(&[("axis", "x")]);
        for want in ["y", "z", "x"] {
            let writes = camo_cycle("minecraft:oak_log", &props, &defs).expect("log cycles");
            assert_eq!(writes, pair_props(&[("axis", want)]));
            props = pair_props(&[("axis", want)]);
        }
    }

    #[test]
    fn the_screwdriver_cycles_facing_in_definition_order() {
        let defs = pair_defs(&[
            ("facing", &["north", "east", "south", "west"]),
            ("half", &["top", "bottom"]),
        ]);
        let props = pair_props(&[("facing", "east"), ("half", "bottom")]);
        assert_eq!(
            camo_cycle("minecraft:oak_stairs", &props, &defs),
            Some(pair_props(&[("facing", "south")]))
        );
        // The first axis/direction property in declaration order is the one
        // upstream's default rotator cycles.
        let both = pair_props(&[("facing", "north"), ("axis", "x")]);
        let axis_first = pair_defs(&[("axis", &["x", "y", "z"]), ("facing", &["north", "south"])]);
        assert_eq!(
            camo_cycle("minecraft:oak_log", &both, &axis_first),
            Some(pair_props(&[("axis", "y")]))
        );
        let facing_first =
            pair_defs(&[("facing", &["north", "south"]), ("axis", &["x", "y", "z"])]);
        assert_eq!(
            camo_cycle("minecraft:oak_log", &both, &facing_first),
            Some(pair_props(&[("facing", "south")]))
        );
    }

    #[test]
    fn the_screwdriver_refuses_a_camo_with_no_rotatable_property() {
        assert_eq!(
            camo_cycle("minecraft:gold_block", &pair_props(&[]), &[]),
            None
        );
        let defs = pair_defs(&[("snowy", &["true", "false"])]);
        assert_eq!(
            camo_cycle(
                "minecraft:grass_block",
                &pair_props(&[("snowy", "false")]),
                &defs
            ),
            None
        );
    }

    #[test]
    fn the_screwdriver_cycles_the_redstone_lamps_lit_property() {
        // Upstream registers a single-property rotator for the lamp's `lit`.
        let defs = pair_defs(&[("lit", &["true", "false"])]);
        assert_eq!(
            camo_cycle(
                "minecraft:redstone_lamp",
                &pair_props(&[("lit", "true")]),
                &defs
            ),
            Some(pair_props(&[("lit", "false")]))
        );
    }

    #[test]
    fn the_tool_ids_are_the_upstream_items() {
        assert_eq!(FRAMED_WRENCH, "framedblocks:framed_wrench");
        assert_eq!(FRAMED_SCREWDRIVER, "framedblocks:framed_screwdriver");
    }

    #[test]
    fn a_sneak_click_copies_the_frame_block_and_its_camo() {
        // `FramedBlueprintItem.writeBlueprint`: sneak-use on a framed block
        // stores the block and its camo (state + drop item).
        assert_eq!(
            blueprint_copy(
                FRAMED_STAIRS,
                Some("minecraft:gold_block"),
                Some("minecraft:gold_block")
            ),
            Some(BlueprintCopy {
                block: FRAMED_STAIRS.to_owned(),
                camo: Some("minecraft:gold_block".to_owned()),
                camo_item: Some("minecraft:gold_block".to_owned()),
            })
        );
        // An uncamo'd frame copies its block with no camo.
        assert_eq!(
            blueprint_copy(FRAMED_CUBE, None, None),
            Some(BlueprintCopy {
                block: FRAMED_CUBE.to_owned(),
                camo: None,
                camo_item: None,
            })
        );
        // Anything that is not a shipped frame copies nothing (upstream FAILs
        // off a framed block entity).
        assert_eq!(blueprint_copy("minecraft:stone", None, None), None);
        assert_eq!(blueprint_copy(FRAMED_BLUEPRINT, None, None), None);
    }

    #[test]
    fn the_blueprint_click_matrix_is_upstreams() {
        // Sneak on a frame copies, written or blank; sneak elsewhere clears;
        // a plain click applies only a written blueprint on a frame; every
        // other click falls through.
        assert_eq!(blueprint_click(false, true, true), BlueprintGesture::Copy);
        assert_eq!(blueprint_click(true, true, true), BlueprintGesture::Copy);
        assert_eq!(blueprint_click(true, true, false), BlueprintGesture::Clear);
        assert_eq!(blueprint_click(true, false, true), BlueprintGesture::Apply);
        assert_eq!(blueprint_click(false, false, true), BlueprintGesture::Pass);
        assert_eq!(blueprint_click(true, false, false), BlueprintGesture::Pass);
    }

    #[test]
    fn a_written_blueprint_stamps_its_camo_and_a_copied_empty_clears() {
        let gold = BlueprintCopy {
            block: FRAMED_STAIRS.to_owned(),
            camo: Some("minecraft:gold_block".to_owned()),
            camo_item: Some("minecraft:gold_block".to_owned()),
        };
        assert_eq!(
            blueprint_stamp(&gold),
            BlueprintStamp::Camo {
                state: "minecraft:gold_block",
                item: "minecraft:gold_block"
            }
        );
        // `applyBlueprintData` sets the (empty) camo: a copy of an uncamo'd
        // frame clears the target's camo. A camo whose item is unknown
        // stamps with no drop item, like a state with no item.
        let empty = BlueprintCopy {
            block: FRAMED_CUBE.to_owned(),
            camo: None,
            camo_item: None,
        };
        assert_eq!(blueprint_stamp(&empty), BlueprintStamp::Clear);
        let no_item = BlueprintCopy {
            block: FRAMED_CUBE.to_owned(),
            camo: Some("minecraft:wheat".to_owned()),
            camo_item: None,
        };
        assert_eq!(
            blueprint_stamp(&no_item),
            BlueprintStamp::Camo {
                state: "minecraft:wheat",
                item: ""
            }
        );
    }

    #[test]
    fn a_blueprint_stamp_in_survival_consumes_one_matching_camo_item() {
        // Upstream `FramedBlueprintItem.consumeItems` (`:201-236`): a
        // successful apply in survival takes the camo material (the item a
        // break returns) from the player's inventory. Before this rule the
        // port stamped with no consume at all — stamp + break returned the
        // frame and the camo for free (PR #1946 item 5).
        assert_eq!(
            blueprint_consume(false, Some("minecraft:gold_block"), 3),
            BlueprintConsume::ConsumeOne
        );
        assert_eq!(
            blueprint_consume(false, Some("minecraft:gold_block"), 1),
            BlueprintConsume::ConsumeOne
        );
    }

    #[test]
    fn a_blueprint_stamp_without_the_camo_item_in_survival_is_refused() {
        // Upstream `checkMissingMaterials` (`:137-184`): survival with
        // countItem below the required material FAILs before anything is
        // placed or stamped.
        assert_eq!(
            blueprint_consume(false, Some("minecraft:gold_block"), 0),
            BlueprintConsume::Refuse
        );
    }

    #[test]
    fn a_blueprint_stamp_in_creative_or_without_a_camo_item_is_free() {
        // Creative always builds (`instabuild`, `:145-148`,`:201`); a camo
        // whose block has no drop item costs no inventory item upstream
        // (`getCamoStacksMerged` skips empty drops, `:279-281`).
        assert_eq!(
            blueprint_consume(true, Some("minecraft:gold_block"), 0),
            BlueprintConsume::StampFree
        );
        assert_eq!(
            blueprint_consume(false, None, 0),
            BlueprintConsume::StampFree
        );
        assert_eq!(
            blueprint_consume(false, Some(""), 0),
            BlueprintConsume::StampFree
        );
    }

    #[test]
    fn the_blueprint_item_model_is_written_only_when_it_carries_a_copy() {
        assert_eq!(
            blueprint_model(true),
            "framedblocks:item/framed_blueprint_written"
        );
        assert_eq!(blueprint_model(false), "framedblocks:item/framed_blueprint");
        assert_eq!(FRAMED_BLUEPRINT, "framedblocks:framed_blueprint");
        assert_eq!(BLUEPRINT_TYPE, "framedblocks:blueprint");
    }

    #[test]
    fn an_applicator_deposit_merges_then_spills_to_the_next_empty_slot() {
        // Upstream's GUI slots are ordinary stacks: a deposit tops up the
        // matching slot to the item's max, then takes the first empty slot,
        // and anything past both stays with the player.
        let mut content = ApplicatorContent::blank();
        assert_eq!(
            applicator_deposit(&mut content, "minecraft:gold_block", 3, 64),
            0
        );
        assert_eq!(content.slots[0], Some(("minecraft:gold_block".into(), 3)));
        assert_eq!(
            applicator_deposit(&mut content, "minecraft:gold_block", 70, 64),
            0,
            "61 top up slot 0 and 9 spill into slot 1"
        );
        assert_eq!(content.slots[0], Some(("minecraft:gold_block".into(), 64)));
        assert_eq!(content.slots[1], Some(("minecraft:gold_block".into(), 9)));
        assert_eq!(
            applicator_deposit(&mut content, "minecraft:emerald_block", 2, 64),
            0
        );
        assert_eq!(
            content.slots[2],
            Some(("minecraft:emerald_block".into(), 2)),
            "a different item takes the first empty slot"
        );
    }

    #[test]
    fn an_applicator_deposit_into_full_slots_leaves_the_rest_with_the_player() {
        let mut content = ApplicatorContent::blank();
        for slot in content.slots.iter_mut() {
            *slot = Some(("minecraft:stone".into(), 64));
        }
        assert_eq!(
            applicator_deposit(&mut content, "minecraft:gold_block", 5, 64),
            5,
            "no matching slot and no empty slot: nothing is taken"
        );
        assert_eq!(
            applicator_deposit(&mut content, "minecraft:stone", 5, 64),
            5,
            "matching slots are already at the item max"
        );
    }

    #[test]
    fn an_applicator_apply_in_survival_shrinks_the_selected_slot_by_one() {
        // `AbstractBlockCamoContainerFactory` extracts exactly 1 from the
        // applicator's internal access in survival; the selected slot stays
        // while it still holds items (AUTO_INCREMENT depletes first).
        let mut content = ApplicatorContent::blank();
        applicator_deposit(&mut content, "minecraft:gold_block", 3, 64);
        let used = applicator_apply(&mut content, false).expect("a loaded slot applies");
        assert_eq!(used.item, "minecraft:gold_block");
        assert_eq!(used.slot, 0);
        assert_eq!(content.slots[0], Some(("minecraft:gold_block".into(), 2)));
        assert_eq!(content.selected, 0);
    }

    #[test]
    fn an_applicator_apply_that_empties_its_slot_advances_to_the_next_non_empty() {
        // `CamoApplicatorUtils.updateConfigAfterApplication` in the default
        // AUTO_INCREMENT mode: an emptied selected slot moves to the first
        // non-empty slot after it (wrapping); with none left it stays put.
        let mut content = ApplicatorContent::blank();
        content.slots[1] = Some(("minecraft:gold_block".into(), 1));
        content.slots[3] = Some(("minecraft:emerald_block".into(), 2));
        content.selected = 1;
        let used = applicator_apply(&mut content, false).expect("slot 1 applies");
        assert_eq!(used.item, "minecraft:gold_block");
        assert_eq!(content.slots[1], None);
        assert_eq!(content.selected, 3);
        // Employment again from the new selected slot.
        let used = applicator_apply(&mut content, false).expect("slot 3 applies");
        assert_eq!(used.item, "minecraft:emerald_block");
        assert_eq!(content.selected, 3, "still holds one, so it stays selected");
        let used = applicator_apply(&mut content, false).expect("slot 3 applies last");
        assert_eq!(used.item, "minecraft:emerald_block");
        assert_eq!(content.slots[3], None);
        assert_eq!(content.selected, 3, "nothing filled left to advance to");
        assert_eq!(applicator_apply(&mut content, false), None);
    }

    #[test]
    fn an_applicator_apply_in_creative_consumes_nothing_from_its_slots() {
        // The factory extracts only when `!player.isCreative()` (upstream
        // `applyCamo`): a creative apply stamps the camo and leaves the
        // internal stacks exact.
        let mut content = ApplicatorContent::blank();
        applicator_deposit(&mut content, "minecraft:gold_block", 1, 64);
        let used = applicator_apply(&mut content, true).expect("a loaded slot applies");
        assert_eq!(used.item, "minecraft:gold_block");
        assert_eq!(content.slots[0], Some(("minecraft:gold_block".into(), 1)));
        assert_eq!(content.selected, 0);
    }

    #[test]
    fn a_blank_applicator_applies_nothing() {
        let mut content = ApplicatorContent::blank();
        assert_eq!(applicator_apply(&mut content, false), None);
        assert!(content.is_blank());
        assert_eq!(FRAMED_APPLICATOR, "framedblocks:camo_applicator");
        assert_eq!(APPLICATOR_SLOTS, 16);
    }

    #[test]
    fn the_applicator_click_applies_only_to_an_empty_frame_with_a_loaded_slot() {
        // `FramedBlockEntity.handleInteraction`: the applicator branch runs
        // only on an empty camo; a blank applicator fails the click there,
        // and on a camo'd frame the applicator is never consulted.
        assert_eq!(
            applicator_click(false, true),
            ApplicatorGesture::Apply,
            "empty frame, loaded selected slot"
        );
        assert_eq!(
            applicator_click(false, false),
            ApplicatorGesture::Fail,
            "empty frame, blank applicator: upstream FAIL consumes the click"
        );
        assert_eq!(
            applicator_click(true, true),
            ApplicatorGesture::Pass,
            "camo'd frame: the applicator is not a removal or config tool"
        );
        assert_eq!(applicator_click(true, false), ApplicatorGesture::Pass);
    }

    #[test]
    fn an_applicator_withdraw_takes_only_what_the_slot_holds() {
        let mut content = ApplicatorContent::blank();
        applicator_deposit(&mut content, "minecraft:gold_block", 4, 64);
        assert_eq!(
            applicator_withdraw(&mut content, 0, 2),
            Some(("minecraft:gold_block".into(), 2))
        );
        assert_eq!(content.slots[0], Some(("minecraft:gold_block".into(), 2)));
        assert_eq!(
            applicator_withdraw(&mut content, 0, 99),
            Some(("minecraft:gold_block".into(), 2)),
            "asking past the slot takes the slot, not more"
        );
        assert_eq!(content.slots[0], None);
        assert_eq!(applicator_withdraw(&mut content, 0, 1), None);
        assert_eq!(applicator_withdraw(&mut content, 16, 1), None);
    }

    #[test]
    fn the_marked_item_aux_transform_scales_about_the_centre() {
        // The aux models are cube_all at scale 1.002 about the centre: in
        // block units (model space 0..1) the centre 0.5 stays fixed and
        // every corner moves strictly outside the camo cube.
        let t = MARKED_ITEM_AUX_TRANSFORM;
        for axis in 0..3 {
            let at = |v: f32| t[axis * 4 + axis] * v + t[axis * 4 + 3];
            assert!((at(0.5) - 0.5).abs() < 1e-6, "axis {axis} centre");
            assert!(at(0.0) < 0.0 && at(1.0) > 1.0, "axis {axis} outside");
        }
    }
}
