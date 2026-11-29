///|
/// Pure MoonBit 1.0 RC1 UI View-Model, Formatting & Dirty-Flag Diff Engine
/// for SelûneCraft (`src/ui_vm`).
///
/// Moves all deterministic HUD and modal view-model calculations out of browser
/// `web/ui.js` into pure typed MoonBit functions with compact JSON serialization
/// and fine-grained dirty-flag diffing for minimal DOM updates.

///|
pub const MAX_HEALTH : Int32 = 20

///|
pub const MAX_HUNGER : Int32 = 20

///|
pub const MAX_OXYGEN : Int32 = 10

///|
pub const VITAL_ICON_COUNT : Int32 = 10

///|
pub const DURABILITY_HIGH_THRESHOLD : Double = 0.5

///|
pub const DURABILITY_MID_THRESHOLD : Double = 0.22

///|
pub const DURABILITY_COLOR_HIGH : String = "#38E8C6"

///|
pub const DURABILITY_COLOR_MID : String = "#FBBF24"

///|
pub const DURABILITY_COLOR_LOW : String = "#FF758F"

///|
pub const DEFAULT_BURN_TOTAL_MS : Int32 = 15000

///|
pub const DEFAULT_SMELT_TOTAL_MS : Int32 = 10000

///|
pub const LUNAR_PHASE_COUNT : Int32 = 8

///|
pub const HOTBAR_SLOT_COUNT : Int32 = 9

///|
pub const BACKPACK_SLOT_COUNT : Int32 = 27

///|
pub const PLAYER_SLOT_COUNT : Int32 = 36

///|
pub const HAND_CRAFT_SLOTS : Int32 = 4

///|
pub const TABLE_CRAFT_SLOTS : Int32 = 9

///|
pub const CHEST_SLOT_COUNT : Int32 = 27

///|
pub const DEFAULT_DEATH_CAUSE : String = "You perished beneath the moonlit sky."

///|
pub const DIRTY_NONE : Int32 = 0

///|
pub const DIRTY_VITALS : Int32 = 1

///|
pub const DIRTY_LUNAR : Int32 = 2

///|
pub const DIRTY_MINING : Int32 = 4

///|
pub const DIRTY_HOTBAR : Int32 = 8

///|
pub const DIRTY_SCREEN : Int32 = 16

///|
pub const DIRTY_INVENTORY : Int32 = 32

///|
pub const DIRTY_FURNACE : Int32 = 64

///|
pub const DIRTY_CHEST : Int32 = 128

///|
pub const DIRTY_CURSOR : Int32 = 256

///|
pub const DIRTY_DEATH : Int32 = 512

///|
pub const DIRTY_ALL : Int32 = 1023

///|
pub const HOTBAR_ALL_SLOTS_MASK : Int32 = 511

///|
#derive(Eq, Debug)
pub(all) enum VitalFill {
  Empty
  Half
  Full
}

///|
pub fn VitalFill::to_int(self : VitalFill) -> Int32 {
  match self {
    Empty => 0
    Half => 1
    Full => 2
  }
}

///|
pub fn VitalFill::to_name(self : VitalFill) -> String {
  match self {
    Empty => "empty"
    Half => "half"
    Full => "full"
  }
}

///|
#derive(Eq, Debug)
pub(all) enum BubbleFill {
  Empty
  Full
}

///|
pub fn BubbleFill::to_int(self : BubbleFill) -> Int32 {
  match self {
    Empty => 0
    Full => 1
  }
}

///|
pub fn BubbleFill::to_name(self : BubbleFill) -> String {
  match self {
    Empty => "empty"
    Full => "full"
  }
}

///|
#derive(Eq, Debug)
pub(all) enum DurabilityTier {
  High
  Medium
  Low
}

///|
pub fn DurabilityTier::to_name(self : DurabilityTier) -> String {
  match self {
    High => "high"
    Medium => "medium"
    Low => "low"
  }
}

///|
pub fn DurabilityTier::color(self : DurabilityTier) -> String {
  match self {
    High => DURABILITY_COLOR_HIGH
    Medium => DURABILITY_COLOR_MID
    Low => DURABILITY_COLOR_LOW
  }
}

///|
#derive(Eq, Debug)
pub(all) enum ActiveScreen {
  None
  Inventory
  Crafting
  Furnace
  Chest
}

///|
pub fn ActiveScreen::to_name(self : ActiveScreen) -> String {
  match self {
    None => "none"
    Inventory => "inventory"
    Crafting => "crafting"
    Furnace => "furnace"
    Chest => "chest"
  }
}

///|
pub fn ActiveScreen::from_name(name : String) -> ActiveScreen {
  match ascii_lower(name) {
    "inventory" => Inventory
    "crafting" => Crafting
    "furnace" => Furnace
    "chest" => Chest
    _ => None
  }
}

///|
#derive(Eq, Debug)
pub(all) struct VitalsInput {
  health : Int32
  hunger : Int32
  oxygen : Int32
  eye_in_water : Bool
  is_creative : Bool
}

///|
pub fn VitalsInput::new(
  health~ : Int32 = MAX_HEALTH,
  hunger~ : Int32 = MAX_HUNGER,
  oxygen~ : Int32 = MAX_OXYGEN,
  eye_in_water~ : Bool = false,
  is_creative~ : Bool = false,
) -> VitalsInput {
  { health, hunger, oxygen, eye_in_water, is_creative, }
}

///|
pub fn VitalsInput::from_doubles(
  health : Double,
  hunger : Double,
  oxygen : Double,
  eye_in_water : Bool,
  is_creative : Bool,
) -> VitalsInput {
  {
    health: round_finite_int(health),
    hunger: round_finite_int(hunger),
    oxygen: round_finite_int(oxygen),
    eye_in_water,
    is_creative,
  }
}

///|
#derive(Eq, Debug)
pub(all) struct VitalsVm {
  visible : Bool
  health : Int32
  hunger : Int32
  oxygen : Int32
  show_oxygen : Bool
  hearts : Array[VitalFill]
  hunger_icons : Array[VitalFill]
  oxygen_icons : Array[BubbleFill]
}

///|
#derive(Eq, Debug)
pub(all) struct DurabilityBarVm {
  visible : Bool
  ratio : Double
  percent_int : Int32
  width_css : String
  tier : DurabilityTier
  color : String
}

///|
#derive(Eq, Debug)
pub(all) struct LunarPhaseVm {
  index : Int32
  name : String
  slug : String
  illumination : Double
  is_full : Bool
  is_new : Bool
  is_waxing : Bool
  is_waning : Bool
  disc_fill : String
  stroke_color : String
  stroke_width : String
  overlay_path : String
  overlay_fill : String
}

///|
#derive(Eq, Debug)
pub(all) struct MiningInput {
  active : Bool
  elapsed_ms : Int32
  required_ms : Int32
  break_stage : Int32
}

///|
pub fn MiningInput::idle() -> MiningInput {
  { active: false, elapsed_ms: 0, required_ms: 0, break_stage: 0, }
}

///|
pub fn MiningInput::new(
  active~ : Bool = false,
  elapsed_ms~ : Int32 = 0,
  required_ms~ : Int32 = 0,
  break_stage~ : Int32 = 0,
) -> MiningInput {
  { active, elapsed_ms, required_ms, break_stage, }
}

///|
#derive(Eq, Debug)
pub(all) struct MiningBarVm {
  visible : Bool
  percent : Double
  percent_int : Int32
  width_css : String
  crack_stage : Int32
}

///|
#derive(Eq, Debug)
pub(all) struct SlotInput {
  id : String
  name : String
  count : Int32
  durability : Int32
  max_durability : Int32
  tile : Int32
  block_id : Int32
  is_tool : Bool
  is_food : Bool
}

///|
pub fn SlotInput::new(
  id : String,
  name~ : String = "",
  count~ : Int32 = 1,
  durability~ : Int32 = 0,
  max_durability~ : Int32 = 0,
  tile~ : Int32 = 0,
  block_id~ : Int32 = 0,
  is_tool~ : Bool = false,
  is_food~ : Bool = false,
) -> SlotInput {
  {
    id,
    name,
    count,
    durability,
    max_durability,
    tile,
    block_id,
    is_tool,
    is_food,
  }
}

///|
#derive(Eq, Debug)
pub(all) struct SlotVm {
  index : Int32
  occupied : Bool
  selected : Bool
  slot_num_label : String
  id : String
  display_name : String
  count : Int32
  show_count : Bool
  count_label : String
  tile : Int32
  block_id : Int32
  is_tool : Bool
  is_food : Bool
  durability : Int32
  max_durability : Int32
  durability_bar : DurabilityBarVm
  tooltip : String
}

///|
#derive(Eq, Debug)
pub(all) struct HotbarVm {
  selected : Int32
  is_creative : Bool
  slots : Array[SlotVm]
  active_label : String
}

///|
#derive(Eq, Debug)
pub(all) struct FurnaceInput {
  pos_x : Int32
  pos_y : Int32
  pos_z : Int32
  input_slot : SlotInput?
  fuel_slot : SlotInput?
  output_slot : SlotInput?
  burn_left_ms : Int32
  burn_total_ms : Int32
  progress_ms : Int32
  smelt_total_ms : Int32
  state_name : String
}

///|
pub fn FurnaceInput::idle(
  pos_x~ : Int32 = 0,
  pos_y~ : Int32 = 0,
  pos_z~ : Int32 = 0,
) -> FurnaceInput {
  {
    pos_x,
    pos_y,
    pos_z,
    input_slot: None,
    fuel_slot: None,
    output_slot: None,
    burn_left_ms: 0,
    burn_total_ms: DEFAULT_BURN_TOTAL_MS,
    progress_ms: 0,
    smelt_total_ms: DEFAULT_SMELT_TOTAL_MS,
    state_name: "Idle",
  }
}

///|
#derive(Eq, Debug)
pub(all) struct FurnaceVm {
  pos_x : Int32
  pos_y : Int32
  pos_z : Int32
  input : SlotVm
  fuel : SlotVm
  output : SlotVm
  is_burning : Bool
  status_label : String
  burn_left_ms : Int32
  burn_total_ms : Int32
  burn_percent : Double
  burn_height_css : String
  burn_seconds_label : String
  progress_ms : Int32
  smelt_total_ms : Int32
  smelt_percent : Double
  smelt_percent_int : Int32
  smelt_width_css : String
  smelt_label : String
}

///|
#derive(Eq, Debug)
pub(all) struct ChestInput {
  pos_x : Int32
  pos_y : Int32
  pos_z : Int32
  slots : Array[SlotInput?]
}

///|
pub fn ChestInput::empty(
  pos_x~ : Int32 = 0,
  pos_y~ : Int32 = 0,
  pos_z~ : Int32 = 0,
) -> ChestInput {
  { pos_x, pos_y, pos_z, slots: [], }
}

///|
#derive(Eq, Debug)
pub(all) struct ChestVm {
  pos_x : Int32
  pos_y : Int32
  pos_z : Int32
  pos_label : String
  slots : Array[SlotVm]
}

///|
#derive(Eq, Debug)
pub(all) struct InventoryVm {
  backpack : Array[SlotVm]
  hotbar : Array[SlotVm]
  craft_grid : Array[SlotVm]
  craft_grid_size : Int32
  craft_preview : SlotVm
  craft_ready : Bool
}

///|
#derive(Eq, Debug)
pub(all) struct CursorVm {
  visible : Bool
  slot : SlotVm
  count_label : String
}

///|
#derive(Eq, Debug)
pub(all) struct DeathScreenVm {
  visible : Bool
  cause : String
}

///|
#derive(Eq, Debug)
pub(all) struct UiFrameInput {
  vitals : VitalsInput
  lunar_phase : Int32
  lunar_name_override : String
  mining : MiningInput
  slots : Array[SlotInput?]
  selected_slot : Int32
  active_screen : ActiveScreen
  craft_grid : Array[SlotInput?]
  craft_preview : SlotInput?
  cursor : SlotInput?
  furnace : FurnaceInput?
  chest : ChestInput?
  dead : Bool
  death_cause : String
}

///|
pub fn UiFrameInput::default() -> UiFrameInput {
  {
    vitals: VitalsInput::new(),
    lunar_phase: 0,
    lunar_name_override: "",
    mining: MiningInput::idle(),
    slots: [],
    selected_slot: 0,
    active_screen: None,
    craft_grid: [],
    craft_preview: None,
    cursor: None,
    furnace: None,
    chest: None,
    dead: false,
    death_cause: "",
  }
}

///|
#derive(Eq, Debug)
pub(all) struct UiViewModel {
  vitals : VitalsVm
  lunar : LunarPhaseVm
  mining : MiningBarVm
  hotbar : HotbarVm
  active_screen : ActiveScreen
  inventory : InventoryVm
  furnace : FurnaceVm?
  chest : ChestVm?
  cursor : CursorVm
  death : DeathScreenVm
}

///|
#derive(Eq, Debug)
pub(all) struct UiDirtyFlags {
  mask : Int32
  vitals : Bool
  lunar : Bool
  mining : Bool
  hotbar : Bool
  hotbar_slots_mask : Int32
  hotbar_label : Bool
  screen : Bool
  inventory : Bool
  furnace : Bool
  chest : Bool
  cursor : Bool
  death : Bool
}

///|
pub fn UiDirtyFlags::is_clean(self : UiDirtyFlags) -> Bool {
  self.mask == DIRTY_NONE
}

///|
pub fn UiDirtyFlags::any(self : UiDirtyFlags) -> Bool {
  self.mask != DIRTY_NONE
}

///|
#derive(Eq, Debug)
pub(all) struct UiPatch {
  revision : Int32
  dirty : UiDirtyFlags
  vm : UiViewModel
}

///|
pub(all) struct UiVmEngine {
  mut prev : UiViewModel?
  mut revision : Int32
}

///|
pub fn UiVmEngine::new() -> UiVmEngine {
  { prev: None, revision: 0, }
}

///|
pub fn UiVmEngine::reset(self : UiVmEngine) -> Unit {
  self.prev = None
}

///|
pub fn UiVmEngine::current(self : UiVmEngine) -> UiViewModel? {
  self.prev
}

///|
/// Pure helpers for numeric clamping, rounding, and deterministic formatting.
fn clamp_int(v : Int32, lo : Int32, hi : Int32) -> Int32 {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
fn clamp_double(v : Double, lo : Double, hi : Double) -> Double {
  if v.is_nan() || v.is_inf() {
    lo
  } else if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
fn round_finite_int(v : Double) -> Int32 {
  if v.is_nan() || v.is_inf() {
    0
  } else {
    @math.round(v).to_int()
  }
}

///|
fn ascii_lower(s : String) -> String {
  let buf = StringBuilder(capacity=s.length())
  for ch in s {
    let code = ch.to_int()
    if code >= 65 && code <= 90 {
      buf.write_char((code + 32).unsafe_to_char())
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
/// Format a finite number with exact 1 fractional digit (matching JS `toFixed(1)`).
pub fn format_fixed1(raw : Double) -> String {
  if raw.is_nan() || raw.is_inf() {
    return "0.0"
  }
  let scaled_d = @math.round(raw * 10.0)
  if scaled_d > 9.0e15 || scaled_d < -9.0e15 {
    return "0.0"
  }
  let scaled = scaled_d.to_int64()
  if scaled == 0L {
    return "0.0"
  }
  let neg = scaled < 0L
  let abs_val = if neg { -scaled } else { scaled }
  let whole = abs_val / 10L
  let frac = (abs_val % 10L).to_int()
  let buf = StringBuilder(capacity=16)
  if neg {
    buf.write_char('-')
  }
  buf.write_string(whole.to_string())
  buf.write_char('.')
  buf.write_char((48 + frac).unsafe_to_char())
  buf.to_string()
}

///|
/// Compute the 10 heart icon states from raw health (`0..20` clamped).
pub fn compute_hearts(health : Int32) -> Array[VitalFill] {
  let hp = clamp_int(health, 0, MAX_HEALTH)
  let out : Array[VitalFill] = Array(capacity=VITAL_ICON_COUNT)
  for i in 0..<VITAL_ICON_COUNT {
    let rem = hp - i * 2
    if rem >= 2 {
      out.push(Full)
    } else if rem == 1 {
      out.push(Half)
    } else {
      out.push(Empty)
    }
  }
  out
}

///|
/// Compute the 10 hunger drumstick icon states from raw hunger (`0..20` clamped).
pub fn compute_hunger(hunger : Int32) -> Array[VitalFill] {
  let hg = clamp_int(hunger, 0, MAX_HUNGER)
  let out : Array[VitalFill] = Array(capacity=VITAL_ICON_COUNT)
  for i in 0..<VITAL_ICON_COUNT {
    let rem = hg - i * 2
    if rem >= 2 {
      out.push(Full)
    } else if rem == 1 {
      out.push(Half)
    } else {
      out.push(Empty)
    }
  }
  out
}

///|
/// Compute the 10 oxygen bubble icon states from raw oxygen (`0..10` clamped).
pub fn compute_oxygen(oxygen : Int32) -> Array[BubbleFill] {
  let ox = clamp_int(oxygen, 0, MAX_OXYGEN)
  let out : Array[BubbleFill] = Array(capacity=VITAL_ICON_COUNT)
  for i in 0..<VITAL_ICON_COUNT {
    if i < ox {
      out.push(Full)
    } else {
      out.push(Empty)
    }
  }
  out
}

///|
/// Compute the complete survival/creative vitals HUD view-model.
pub fn compute_vitals(input : VitalsInput) -> VitalsVm {
  let hp = clamp_int(input.health, 0, MAX_HEALTH)
  let hg = clamp_int(input.hunger, 0, MAX_HUNGER)
  let ox = clamp_int(input.oxygen, 0, MAX_OXYGEN)
  let visible = !input.is_creative
  let show_oxygen = visible && (input.eye_in_water || ox < MAX_OXYGEN)
  {
    visible,
    health: hp,
    hunger: hg,
    oxygen: ox,
    show_oxygen,
    hearts: compute_hearts(hp),
    hunger_icons: compute_hunger(hg),
    oxygen_icons: compute_oxygen(ox),
  }
}

///|
/// Miniature SVG markup for a single heart icon (`full` / `half` / `empty`).
pub fn heart_svg(state : VitalFill) -> String {
  match state {
    Full =>
      "<svg class=\"vital-icon\" viewBox=\"0 0 16 16\" aria-hidden=\"true\"><path d=\"M8 14.2S2 10.4 2 5.8A3.3 3.3 0 0 1 8 4a3.3 3.3 0 0 1 6 1.8c0 4.6-6 8.4-6 8.4z\" fill=\"#ff5c7c\" stroke=\"#4a1020\" stroke-width=\"1.1\"/><circle cx=\"5.4\" cy=\"5.6\" r=\"1.1\" fill=\"#ffb3c2\"/></svg>"
    Half =>
      "<svg class=\"vital-icon\" viewBox=\"0 0 16 16\" aria-hidden=\"true\"><defs><clipPath id=\"hc\"><rect x=\"0\" y=\"0\" width=\"8\" height=\"16\"/></clipPath></defs><path d=\"M8 14.2S2 10.4 2 5.8A3.3 3.3 0 0 1 8 4a3.3 3.3 0 0 1 6 1.8c0 4.6-6 8.4-6 8.4z\" fill=\"#1c2a44\" stroke=\"#4a1020\" stroke-width=\"1.1\"/><path d=\"M8 14.2S2 10.4 2 5.8A3.3 3.3 0 0 1 8 4a3.3 3.3 0 0 1 6 1.8c0 4.6-6 8.4-6 8.4z\" fill=\"#ff5c7c\" clip-path=\"url(#hc)\"/></svg>"
    Empty =>
      "<svg class=\"vital-icon\" viewBox=\"0 0 16 16\" aria-hidden=\"true\"><path d=\"M8 14.2S2 10.4 2 5.8A3.3 3.3 0 0 1 8 4a3.3 3.3 0 0 1 6 1.8c0 4.6-6 8.4-6 8.4z\" fill=\"#1c2a44\" stroke=\"#35507a\" stroke-width=\"1.1\"/></svg>"
  }
}

///|
/// Miniature SVG markup for a single hunger drumstick icon (`full` / `half` / `empty`).
pub fn hunger_svg(state : VitalFill) -> String {
  match state {
    Full =>
      "<svg class=\"vital-icon\" viewBox=\"0 0 16 16\" aria-hidden=\"true\"><ellipse cx=\"9.6\" cy=\"6.6\" rx=\"4.6\" ry=\"3.8\" fill=\"#f59e0b\" stroke=\"#573108\" stroke-width=\"1.1\"/><path d=\"M5.4 9.6L3 12m0 0l-1-1m1 1l1 1\" stroke=\"#e5ecf5\" stroke-width=\"1.7\" stroke-linecap=\"round\"/></svg>"
    Half =>
      "<svg class=\"vital-icon\" viewBox=\"0 0 16 16\" aria-hidden=\"true\"><ellipse cx=\"9.6\" cy=\"6.6\" rx=\"4.6\" ry=\"3.8\" fill=\"#1c2a44\" stroke=\"#573108\" stroke-width=\"1.1\"/><path d=\"M9.6 2.8a4.6 3.8 0 0 0 0 7.6z\" fill=\"#f59e0b\"/><path d=\"M5.4 9.6L3 12\" stroke=\"#e5ecf5\" stroke-width=\"1.7\" stroke-linecap=\"round\"/></svg>"
    Empty =>
      "<svg class=\"vital-icon\" viewBox=\"0 0 16 16\" aria-hidden=\"true\"><ellipse cx=\"9.6\" cy=\"6.6\" rx=\"4.6\" ry=\"3.8\" fill=\"#1c2a44\" stroke=\"#35507a\" stroke-width=\"1.1\"/><path d=\"M5.4 9.6L3 12\" stroke=\"#536888\" stroke-width=\"1.5\" stroke-linecap=\"round\"/></svg>"
  }
}

///|
/// Miniature SVG markup for a single oxygen bubble icon (`full` / `empty`).
pub fn bubble_svg(state : BubbleFill) -> String {
  match state {
    Full =>
      "<svg class=\"vital-icon\" viewBox=\"0 0 16 16\" aria-hidden=\"true\"><circle cx=\"8\" cy=\"8\" r=\"5.5\" fill=\"rgba(56,189,248,0.28)\" stroke=\"#38bdf8\" stroke-width=\"1.3\"/><circle cx=\"6.2\" cy=\"6.1\" r=\"1.4\" fill=\"#d6f6ff\"/></svg>"
    Empty =>
      "<svg class=\"vital-icon\" viewBox=\"0 0 16 16\" aria-hidden=\"true\"><circle cx=\"8\" cy=\"8\" r=\"5.5\" fill=\"none\" stroke=\"#2d476c\" stroke-width=\"1.1\" stroke-dasharray=\"2 2\"/></svg>"
  }
}

///|
/// Clamped durability ratio in `[0.0, 1.0]`; returns `0.0` when `max_durability <= 0`.
pub fn durability_ratio(durability : Int32, max_durability : Int32) -> Double {
  if max_durability <= 0 {
    0.0
  } else {
    clamp_double(durability.to_double() / max_durability.to_double(), 0.0, 1.0)
  }
}

///|
/// Durability color ramp tier: `> 0.5` High (`#38E8C6`), `> 0.22` Medium (`#FBBF24`), else Low (`#FF758F`).
pub fn durability_tier(ratio : Double) -> DurabilityTier {
  let r = clamp_double(ratio, 0.0, 1.0)
  if r > DURABILITY_HIGH_THRESHOLD {
    High
  } else if r > DURABILITY_MID_THRESHOLD {
    Medium
  } else {
    Low
  }
}

///|
/// Durability hex color ramp (`#38E8C6` / `#FBBF24` / `#FF758F`).
pub fn durability_color(ratio : Double) -> String {
  durability_tier(ratio).color()
}

///|
/// Compute the durability bar view-model for a slot.
pub fn compute_durability_bar(
  is_tool : Bool,
  durability : Int32,
  max_durability : Int32,
) -> DurabilityBarVm {
  if !is_tool || max_durability <= 0 {
    return {
      visible: false,
      ratio: 0.0,
      percent_int: 0,
      width_css: "0%",
      tier: Low,
      color: DURABILITY_COLOR_LOW,
    }
  }
  let ratio = durability_ratio(durability, max_durability)
  let pct_int = clamp_int(@math.round(ratio * 100.0).to_int(), 0, 100)
  let tier = durability_tier(ratio)
  let visible = durability < max_durability
  {
    visible,
    ratio,
    percent_int: pct_int,
    width_css: pct_int.to_string() + "%",
    tier,
    color: tier.color(),
  }
}

///|
/// Wrap any signed lunar phase index into `0..7`.
pub fn normalize_lunar_phase(phase_idx : Int32) -> Int32 {
  (phase_idx % LUNAR_PHASE_COUNT + LUNAR_PHASE_COUNT) % LUNAR_PHASE_COUNT
}

///|
/// Canonical English display name for Selûne lunar phase `0..7`.
pub fn lunar_phase_name(phase_idx : Int32) -> String {
  match normalize_lunar_phase(phase_idx) {
    0 => "New Moon"
    1 => "Waxing Crescent"
    2 => "First Quarter"
    3 => "Waxing Gibbous"
    4 => "Full Selûne"
    5 => "Waning Gibbous"
    6 => "Last Quarter"
    _ => "Waning Crescent"
  }
}

///|
/// Compute typed lunar phase glyph metadata for `phase_idx` (wrapped into `0..7`).
pub fn compute_lunar_phase(
  phase_idx : Int32,
  name_override~ : String = "",
) -> LunarPhaseVm {
  let p = normalize_lunar_phase(phase_idx)
  let name = if name_override != "" {
    name_override
  } else {
    lunar_phase_name(p)
  }
  match p {
    0 =>
      {
        index: 0,
        name,
        slug: "new_moon",
        illumination: 0.0,
        is_full: false,
        is_new: true,
        is_waxing: false,
        is_waning: false,
        disc_fill: "#14223d",
        stroke_color: "#768ead",
        stroke_width: "1.2",
        overlay_path: "",
        overlay_fill: "",
      }
    1 =>
      {
        index: 1,
        name,
        slug: "waxing_crescent",
        illumination: 0.25,
        is_full: false,
        is_new: false,
        is_waxing: true,
        is_waning: false,
        disc_fill: "#14223d",
        stroke_color: "#a7bad4",
        stroke_width: "1",
        overlay_path: "M8 2a6 6 0 0 1 0 12 3.8 6 0 0 0 0-12z",
        overlay_fill: "#dce7f5",
      }
    2 =>
      {
        index: 2,
        name,
        slug: "first_quarter",
        illumination: 0.5,
        is_full: false,
        is_new: false,
        is_waxing: true,
        is_waning: false,
        disc_fill: "#14223d",
        stroke_color: "#a7bad4",
        stroke_width: "1",
        overlay_path: "M8 2a6 6 0 0 1 0 12z",
        overlay_fill: "#dce7f5",
      }
    3 =>
      {
        index: 3,
        name,
        slug: "waxing_gibbous",
        illumination: 0.75,
        is_full: false,
        is_new: false,
        is_waxing: true,
        is_waning: false,
        disc_fill: "#dce7f5",
        stroke_color: "#a7bad4",
        stroke_width: "1",
        overlay_path: "M8 2a6 6 0 0 0 0 12 3.2 6 0 0 1 0-12z",
        overlay_fill: "#14223d",
      }
    4 =>
      {
        index: 4,
        name,
        slug: "full_selune",
        illumination: 1.0,
        is_full: true,
        is_new: false,
        is_waxing: false,
        is_waning: false,
        disc_fill: "#e8f6ff",
        stroke_color: "#38e8c6",
        stroke_width: "1.3",
        overlay_path: "",
        overlay_fill: "",
      }
    5 =>
      {
        index: 5,
        name,
        slug: "waning_gibbous",
        illumination: 0.75,
        is_full: false,
        is_new: false,
        is_waxing: false,
        is_waning: true,
        disc_fill: "#dce7f5",
        stroke_color: "#a7bad4",
        stroke_width: "1",
        overlay_path: "M8 2a6 6 0 0 1 0 12 3.2 6 0 0 0 0-12z",
        overlay_fill: "#14223d",
      }
    6 =>
      {
        index: 6,
        name,
        slug: "last_quarter",
        illumination: 0.5,
        is_full: false,
        is_new: false,
        is_waxing: false,
        is_waning: true,
        disc_fill: "#14223d",
        stroke_color: "#a7bad4",
        stroke_width: "1",
        overlay_path: "M8 2a6 6 0 0 0 0 12z",
        overlay_fill: "#dce7f5",
      }
    _ =>
      {
        index: 7,
        name,
        slug: "waning_crescent",
        illumination: 0.25,
        is_full: false,
        is_new: false,
        is_waxing: false,
        is_waning: true,
        disc_fill: "#14223d",
        stroke_color: "#a7bad4",
        stroke_width: "1",
        overlay_path: "M8 2a6 6 0 0 0 0 12 3.8 6 0 0 1 0-12z",
        overlay_fill: "#dce7f5",
      }
  }
}

///|
/// Crisp miniature SVG disc for any Selûne lunar phase (`0..7`, wrapped).
pub fn lunar_phase_svg(phase_idx : Int32) -> String {
  let m = compute_lunar_phase(phase_idx)
  let buf = StringBuilder(capacity=200)
  buf.write_string("<svg viewBox=\"0 0 16 16\" width=\"13\" height=\"13\">")
  buf.write_string("<circle cx=\"8\" cy=\"8\" r=\"6\" fill=\"")
  buf.write_string(m.disc_fill)
  buf.write_string("\" stroke=\"")
  buf.write_string(m.stroke_color)
  buf.write_string("\" stroke-width=\"")
  buf.write_string(m.stroke_width)
  buf.write_string("\"/>")
  if m.overlay_path != "" {
    buf.write_string("<path d=\"")
    buf.write_string(m.overlay_path)
    buf.write_string("\" fill=\"")
    buf.write_string(m.overlay_fill)
    buf.write_string("\"/>")
  }
  buf.write_string("</svg>")
  buf.to_string()
}

///|
/// Compute the mining crack progress bar view-model.
pub fn compute_mining_bar(input : MiningInput) -> MiningBarVm {
  let visible = input.active || input.break_stage > 0
  if !visible {
    return {
      visible: false,
      percent: 0.0,
      percent_int: 0,
      width_css: "0.0%",
      crack_stage: 0,
    }
  }
  let pct = if input.required_ms > 0 {
    clamp_double(
      input.elapsed_ms.to_double() / input.required_ms.to_double() * 100.0,
      0.0,
      100.0,
    )
  } else {
    clamp_double(input.break_stage.to_double() * 25.0, 0.0, 100.0)
  }
  let pct_int = clamp_int(@math.round(pct).to_int(), 0, 100)
  let crack_stage = if input.break_stage > 0 {
    clamp_int(input.break_stage, 0, 4)
  } else {
    clamp_int(@math.floor(pct / 25.0).to_int(), 0, 4)
  }
  {
    visible: true,
    percent: pct,
    percent_int: pct_int,
    width_css: format_fixed1(pct) + "%",
    crack_stage,
  }
}

///|
fn empty_slot_vm(
  index : Int32,
  selected : Bool,
  slot_num_label : String,
  tooltip : String,
) -> SlotVm {
  {
    index,
    occupied: false,
    selected,
    slot_num_label,
    id: "",
    display_name: "",
    count: 0,
    show_count: false,
    count_label: "",
    tile: 0,
    block_id: 0,
    is_tool: false,
    is_food: false,
    durability: 0,
    max_durability: 0,
    durability_bar: compute_durability_bar(false, 0, 0),
    tooltip,
  }
}

///|
fn is_slot_populated(item : SlotInput) -> Bool {
  item.id != "" && item.count > 0
}

///|
/// Build a single hotbar slot view-model (`index` in `0..8`).
pub fn compute_hotbar_slot(
  index : Int32,
  item : SlotInput?,
  selected : Bool,
  hide_count : Bool,
) -> SlotVm {
  let num = (index + 1).to_string()
  match item {
    Some(s) if is_slot_populated(s) => {
      let display_name = if s.name != "" { s.name } else { s.id }
      let show_count = !hide_count && s.count > 1
      let count_label = if show_count { s.count.to_string() } else { "" }
      let dur_bar = compute_durability_bar(
        s.is_tool,
        s.durability,
        s.max_durability,
      )
      let tooltip = if s.is_tool && s.max_durability > 0 {
        "[" +
        num +
        "] " +
        display_name +
        " (" +
        s.durability.to_string() +
        "/" +
        s.max_durability.to_string() +
        ")"
      } else {
        "[" + num + "] " + display_name
      }
      {
        index,
        occupied: true,
        selected,
        slot_num_label: num,
        id: s.id,
        display_name,
        count: s.count,
        show_count,
        count_label,
        tile: s.tile,
        block_id: s.block_id,
        is_tool: s.is_tool,
        is_food: s.is_food,
        durability: s.durability,
        max_durability: s.max_durability,
        durability_bar: dur_bar,
        tooltip,
      }
    }
    _ => empty_slot_vm(index, selected, num, "[" + num + "] Empty")
  }
}

///|
/// Build a single inventory/crafting/furnace/chest slot view-model.
pub fn compute_inventory_slot(index : Int32, item : SlotInput?) -> SlotVm {
  match item {
    Some(s) if is_slot_populated(s) => {
      let display_name = if s.name != "" { s.name } else { s.id }
      let show_count = s.count > 1
      let count_label = if show_count { s.count.to_string() } else { "" }
      let dur_bar = compute_durability_bar(
        s.is_tool,
        s.durability,
        s.max_durability,
      )
      let tooltip = if s.count > 1 {
        display_name + " ×" + s.count.to_string()
      } else {
        display_name
      }
      {
        index,
        occupied: true,
        selected: false,
        slot_num_label: "",
        id: s.id,
        display_name,
        count: s.count,
        show_count,
        count_label,
        tile: s.tile,
        block_id: s.block_id,
        is_tool: s.is_tool,
        is_food: s.is_food,
        durability: s.durability,
        max_durability: s.max_durability,
        durability_bar: dur_bar,
        tooltip,
      }
    }
    _ => empty_slot_vm(index, false, "", "")
  }
}

///|
fn slot_at(slots : Array[SlotInput?], idx : Int32) -> SlotInput? {
  if idx >= 0 && idx < slots.length() {
    slots[idx]
  } else {
    None
  }
}

///|
/// Compute the 9-slot HUD hotbar view-model and active item label.
pub fn compute_hotbar(
  slots : Array[SlotInput?],
  selected_idx : Int32,
  is_creative : Bool,
) -> HotbarVm {
  let sel = clamp_int(selected_idx, 0, HOTBAR_SLOT_COUNT - 1)
  let out : Array[SlotVm] = Array(capacity=HOTBAR_SLOT_COUNT)
  for i in 0..<HOTBAR_SLOT_COUNT {
    out.push(compute_hotbar_slot(i, slot_at(slots, i), i == sel, is_creative))
  }
  let active = out[sel]
  let active_label = if !active.occupied {
    "Hand"
  } else if active.is_tool && active.max_durability > 0 {
    active.display_name +
    " · " +
    active.durability.to_string() +
    "/" +
    active.max_durability.to_string()
  } else if !is_creative && active.count > 1 {
    active.display_name + " ×" + active.count.to_string()
  } else {
    active.display_name
  }
  { selected: sel, is_creative, slots: out, active_label, }
}

///|
/// Compute the Silverfire Furnace burn & smelt progress view-model.
pub fn compute_furnace(input : FurnaceInput) -> FurnaceVm {
  let burn_left = if input.burn_left_ms > 0 { input.burn_left_ms } else { 0 }
  let progress = if input.progress_ms > 0 { input.progress_ms } else { 0 }
  let is_burning = ascii_lower(input.state_name) == "burning" || burn_left > 0
  let status_label = if is_burning { "Burning" } else { "Idle" }
  let burn_denom = if input.burn_total_ms == 0 {
    DEFAULT_BURN_TOTAL_MS
  } else if input.burn_total_ms < 1 {
    1
  } else {
    input.burn_total_ms
  }
  let burn_pct = clamp_double(
    burn_left.to_double() / burn_denom.to_double() * 100.0,
    0.0,
    100.0,
  )
  let smelt_denom = if input.smelt_total_ms == 0 {
    DEFAULT_SMELT_TOTAL_MS
  } else if input.smelt_total_ms < 1 {
    1
  } else {
    input.smelt_total_ms
  }
  let smelt_pct = clamp_double(
    progress.to_double() / smelt_denom.to_double() * 100.0,
    0.0,
    100.0,
  )
  let smelt_pct_int = clamp_int(@math.round(smelt_pct).to_int(), 0, 100)
  {
    pos_x: input.pos_x,
    pos_y: input.pos_y,
    pos_z: input.pos_z,
    input: compute_inventory_slot(0, input.input_slot),
    fuel: compute_inventory_slot(1, input.fuel_slot),
    output: compute_inventory_slot(2, input.output_slot),
    is_burning,
    status_label,
    burn_left_ms: burn_left,
    burn_total_ms: burn_denom,
    burn_percent: burn_pct,
    burn_height_css: format_fixed1(burn_pct) + "%",
    burn_seconds_label: format_fixed1(burn_left.to_double() / 1000.0) + "s",
    progress_ms: progress,
    smelt_total_ms: smelt_denom,
    smelt_percent: smelt_pct,
    smelt_percent_int: smelt_pct_int,
    smelt_width_css: format_fixed1(smelt_pct) + "%",
    smelt_label: smelt_pct_int.to_string() + "%",
  }
}

///|
/// Compute the 27-slot Moonstone Chest storage view-model.
pub fn compute_chest(input : ChestInput) -> ChestVm {
  let out : Array[SlotVm] = Array(capacity=CHEST_SLOT_COUNT)
  for i in 0..<CHEST_SLOT_COUNT {
    out.push(compute_inventory_slot(i, slot_at(input.slots, i)))
  }
  let pos_label = "Position (" +
    input.pos_x.to_string() +
    ", " +
    input.pos_y.to_string() +
    ", " +
    input.pos_z.to_string() +
    ")"
  {
    pos_x: input.pos_x,
    pos_y: input.pos_y,
    pos_z: input.pos_z,
    pos_label,
    slots: out,
  }
}

///|
/// Compute the player inventory + crafting grid modal view-model.
pub fn compute_inventory_vm(
  slots : Array[SlotInput?],
  craft_grid : Array[SlotInput?],
  craft_preview : SlotInput?,
  screen : ActiveScreen,
) -> InventoryVm {
  let backpack : Array[SlotVm] = Array(capacity=BACKPACK_SLOT_COUNT)
  for i in HOTBAR_SLOT_COUNT..<PLAYER_SLOT_COUNT {
    backpack.push(compute_inventory_slot(i, slot_at(slots, i)))
  }
  let hotbar : Array[SlotVm] = Array(capacity=HOTBAR_SLOT_COUNT)
  for i in 0..<HOTBAR_SLOT_COUNT {
    hotbar.push(compute_inventory_slot(i, slot_at(slots, i)))
  }
  let (craft_count, craft_grid_size) = match screen {
    Inventory => (HAND_CRAFT_SLOTS, 2)
    Crafting => (TABLE_CRAFT_SLOTS, 3)
    _ => (0, 0)
  }
  let craft_out : Array[SlotVm] = Array(capacity=craft_count)
  for i in 0..<craft_count {
    craft_out.push(
      compute_inventory_slot(PLAYER_SLOT_COUNT + i, slot_at(craft_grid, i)),
    )
  }
  let preview_vm = if craft_count > 0 {
    compute_inventory_slot(-1, craft_preview)
  } else {
    empty_slot_vm(-1, false, "", "")
  }
  {
    backpack,
    hotbar,
    craft_grid: craft_out,
    craft_grid_size,
    craft_preview: preview_vm,
    craft_ready: preview_vm.occupied,
  }
}

///|
/// Compute the floating drag cursor stack view-model.
pub fn compute_cursor(cursor : SlotInput?, screen : ActiveScreen) -> CursorVm {
  if screen == None {
    return {
      visible: false,
      slot: empty_slot_vm(-1, false, "", ""),
      count_label: "",
    }
  }
  let slot_vm = compute_inventory_slot(-1, cursor)
  {
    visible: slot_vm.occupied,
    slot: slot_vm,
    count_label: slot_vm.count_label,
  }
}

///|
/// Compute the death overlay view-model.
pub fn compute_death_screen(dead : Bool, cause : String) -> DeathScreenVm {
  if !dead {
    { visible: false, cause: "", }
  } else {
    let msg = if cause != "" { cause } else { DEFAULT_DEATH_CAUSE }
    { visible: true, cause: msg, }
  }
}

///|
/// Pure end-to-end computation of a full `UiViewModel` from frame input.
pub fn compute_view_model(input : UiFrameInput) -> UiViewModel {
  let death = compute_death_screen(input.dead, input.death_cause)
  let effective_screen = if death.visible {
    ActiveScreen::None
  } else {
    input.active_screen
  }
  let vitals = compute_vitals(input.vitals)
  let lunar = compute_lunar_phase(
    input.lunar_phase,
    name_override=input.lunar_name_override,
  )
  let mining = compute_mining_bar(input.mining)
  let hotbar = compute_hotbar(
    input.slots,
    input.selected_slot,
    input.vitals.is_creative,
  )
  let inventory = compute_inventory_vm(
    input.slots,
    input.craft_grid,
    input.craft_preview,
    effective_screen,
  )
  let furnace = if effective_screen == Furnace {
    match input.furnace {
      Some(f) => Some(compute_furnace(f))
      None => Some(compute_furnace(FurnaceInput::idle()))
    }
  } else {
    None
  }
  let chest = if effective_screen == Chest {
    match input.chest {
      Some(c) => Some(compute_chest(c))
      None => Some(compute_chest(ChestInput::empty()))
    }
  } else {
    None
  }
  let cursor = compute_cursor(input.cursor, effective_screen)
  {
    vitals,
    lunar,
    mining,
    hotbar,
    active_screen: effective_screen,
    inventory,
    furnace,
    chest,
    cursor,
    death,
  }
}

///|
/// Pure structural diff between two view-models producing exact dirty flags
/// and a 9-bit hotbar slot diff mask for minimal DOM updates.
pub fn diff_view_models(
  prev : UiViewModel?,
  next : UiViewModel,
) -> UiDirtyFlags {
  match prev {
    None =>
      {
        mask: DIRTY_ALL,
        vitals: true,
        lunar: true,
        mining: true,
        hotbar: true,
        hotbar_slots_mask: HOTBAR_ALL_SLOTS_MASK,
        hotbar_label: true,
        screen: true,
        inventory: true,
        furnace: true,
        chest: true,
        cursor: true,
        death: true,
      }
    Some(p) => {
      let vitals = p.vitals != next.vitals
      let lunar = p.lunar != next.lunar
      let mining = p.mining != next.mining
      let mut hotbar_slots_mask = 0
      for i in 0..<HOTBAR_SLOT_COUNT {
        if p.hotbar.slots[i] != next.hotbar.slots[i] {
          hotbar_slots_mask = hotbar_slots_mask | (1 << i)
        }
      }
      let hotbar_label = p.hotbar.active_label != next.hotbar.active_label
      let hotbar = hotbar_slots_mask != 0 ||
        hotbar_label ||
        p.hotbar.selected != next.hotbar.selected ||
        p.hotbar.is_creative != next.hotbar.is_creative
      let screen = p.active_screen != next.active_screen
      let inventory = p.inventory != next.inventory
      let furnace = p.furnace != next.furnace
      let chest = p.chest != next.chest
      let cursor = p.cursor != next.cursor
      let death = p.death != next.death
      let mut mask = DIRTY_NONE
      if vitals {
        mask = mask | DIRTY_VITALS
      }
      if lunar {
        mask = mask | DIRTY_LUNAR
      }
      if mining {
        mask = mask | DIRTY_MINING
      }
      if hotbar {
        mask = mask | DIRTY_HOTBAR
      }
      if screen {
        mask = mask | DIRTY_SCREEN
      }
      if inventory {
        mask = mask | DIRTY_INVENTORY
      }
      if furnace {
        mask = mask | DIRTY_FURNACE
      }
      if chest {
        mask = mask | DIRTY_CHEST
      }
      if cursor {
        mask = mask | DIRTY_CURSOR
      }
      if death {
        mask = mask | DIRTY_DEATH
      }
      {
        mask,
        vitals,
        lunar,
        mining,
        hotbar,
        hotbar_slots_mask,
        hotbar_label,
        screen,
        inventory,
        furnace,
        chest,
        cursor,
        death,
      }
    }
  }
}

///|
/// Stateful diff tracker: computes the next `UiViewModel`, diffs it against
/// the prior frame, increments `revision` iff any section changed, and returns `UiPatch`.
pub fn UiVmEngine::update(self : UiVmEngine, input : UiFrameInput) -> UiPatch {
  let vm = compute_view_model(input)
  let dirty = diff_view_models(self.prev, vm)
  if dirty.any() {
    self.revision = self.revision + 1
  }
  self.prev = Some(vm)
  { revision: self.revision, dirty, vm, }
}

///|
/// Update the engine and emit compact JSON containing only dirty sections.
pub fn UiVmEngine::update_patch_json(
  self : UiVmEngine,
  input : UiFrameInput,
) -> String {
  self.update(input).to_patch_json()
}

///|
/// Compact JSON serialization helpers (strict RFC 8259 JSON, zero external deps).
fn hex_nibble(n : Int32) -> Char {
  let v = n & 15
  if v < 10 {
    (48 + v).unsafe_to_char()
  } else {
    (97 + v - 10).unsafe_to_char()
  }
}

///|
fn write_json_str(buf : StringBuilder, s : String) -> Unit {
  buf.write_char('"')
  for ch in s {
    let code = ch.to_int()
    match code {
      34 => buf.write_string("\\\"")
      92 => buf.write_string("\\\\")
      8 => buf.write_string("\\b")
      12 => buf.write_string("\\f")
      10 => buf.write_string("\\n")
      13 => buf.write_string("\\r")
      9 => buf.write_string("\\t")
      _ =>
        if code < 32 {
          buf.write_string("\\u00")
          buf.write_char(hex_nibble(code >> 4))
          buf.write_char(hex_nibble(code))
        } else {
          buf.write_char(ch)
        }
    }
  }
  buf.write_char('"')
}

///|
fn write_json_bool(buf : StringBuilder, b : Bool) -> Unit {
  buf.write_string(if b { "true" } else { "false" })
}

///|
fn write_json_num3(buf : StringBuilder, raw : Double) -> Unit {
  if raw.is_nan() || raw.is_inf() {
    buf.write_char('0')
    return
  }
  let scaled_d = @math.round(raw * 1000.0)
  if scaled_d > 9.0e15 || scaled_d < -9.0e15 {
    buf.write_char('0')
    return
  }
  let scaled = scaled_d.to_int64()
  if scaled == 0L {
    buf.write_char('0')
    return
  }
  let neg = scaled < 0L
  let abs_val = if neg { -scaled } else { scaled }
  let int_part = abs_val / 1000L
  let frac_part = (abs_val % 1000L).to_int()
  if neg {
    buf.write_char('-')
  }
  buf.write_string(int_part.to_string())
  if frac_part == 0 {
    return
  }
  buf.write_char('.')
  let d1 = frac_part / 100
  let d2 = frac_part / 10 % 10
  let d3 = frac_part % 10
  buf.write_char((48 + d1).unsafe_to_char())
  if d2 != 0 || d3 != 0 {
    buf.write_char((48 + d2).unsafe_to_char())
  }
  if d3 != 0 {
    buf.write_char((48 + d3).unsafe_to_char())
  }
}

///|
fn write_vitals_json(buf : StringBuilder, v : VitalsVm) -> Unit {
  buf.write_string("{\"visible\":")
  write_json_bool(buf, v.visible)
  buf.write_string(",\"health\":")
  buf.write_string(v.health.to_string())
  buf.write_string(",\"hunger\":")
  buf.write_string(v.hunger.to_string())
  buf.write_string(",\"oxygen\":")
  buf.write_string(v.oxygen.to_string())
  buf.write_string(",\"showOxygen\":")
  write_json_bool(buf, v.show_oxygen)
  buf.write_string(",\"hearts\":[")
  for i in 0..<v.hearts.length() {
    if i > 0 {
      buf.write_char(',')
    }
    buf.write_string(v.hearts[i].to_int().to_string())
  }
  buf.write_string("],\"hungerIcons\":[")
  for i in 0..<v.hunger_icons.length() {
    if i > 0 {
      buf.write_char(',')
    }
    buf.write_string(v.hunger_icons[i].to_int().to_string())
  }
  buf.write_string("],\"oxygenIcons\":[")
  for i in 0..<v.oxygen_icons.length() {
    if i > 0 {
      buf.write_char(',')
    }
    buf.write_string(v.oxygen_icons[i].to_int().to_string())
  }
  buf.write_string("]}")
}

///|
fn write_lunar_json(buf : StringBuilder, m : LunarPhaseVm) -> Unit {
  buf.write_string("{\"index\":")
  buf.write_string(m.index.to_string())
  buf.write_string(",\"name\":")
  write_json_str(buf, m.name)
  buf.write_string(",\"slug\":")
  write_json_str(buf, m.slug)
  buf.write_string(",\"illumination\":")
  write_json_num3(buf, m.illumination)
  buf.write_string(",\"isFull\":")
  write_json_bool(buf, m.is_full)
  buf.write_string(",\"isNew\":")
  write_json_bool(buf, m.is_new)
  buf.write_string(",\"isWaxing\":")
  write_json_bool(buf, m.is_waxing)
  buf.write_string(",\"isWaning\":")
  write_json_bool(buf, m.is_waning)
  buf.write_string(",\"discFill\":")
  write_json_str(buf, m.disc_fill)
  buf.write_string(",\"stroke\":")
  write_json_str(buf, m.stroke_color)
  buf.write_string(",\"strokeWidth\":")
  write_json_str(buf, m.stroke_width)
  buf.write_string(",\"overlayPath\":")
  write_json_str(buf, m.overlay_path)
  buf.write_string(",\"overlayFill\":")
  write_json_str(buf, m.overlay_fill)
  buf.write_char('}')
}

///|
fn write_mining_json(buf : StringBuilder, m : MiningBarVm) -> Unit {
  buf.write_string("{\"visible\":")
  write_json_bool(buf, m.visible)
  buf.write_string(",\"percent\":")
  write_json_num3(buf, m.percent)
  buf.write_string(",\"percentInt\":")
  buf.write_string(m.percent_int.to_string())
  buf.write_string(",\"width\":")
  write_json_str(buf, m.width_css)
  buf.write_string(",\"crackStage\":")
  buf.write_string(m.crack_stage.to_string())
  buf.write_char('}')
}

///|
fn write_durability_bar_json(buf : StringBuilder, d : DurabilityBarVm) -> Unit {
  buf.write_string("{\"visible\":")
  write_json_bool(buf, d.visible)
  buf.write_string(",\"ratio\":")
  write_json_num3(buf, d.ratio)
  buf.write_string(",\"percent\":")
  buf.write_string(d.percent_int.to_string())
  buf.write_string(",\"width\":")
  write_json_str(buf, d.width_css)
  buf.write_string(",\"tier\":")
  write_json_str(buf, d.tier.to_name())
  buf.write_string(",\"color\":")
  write_json_str(buf, d.color)
  buf.write_char('}')
}

///|
fn write_slot_json(buf : StringBuilder, s : SlotVm) -> Unit {
  buf.write_string("{\"index\":")
  buf.write_string(s.index.to_string())
  buf.write_string(",\"occupied\":")
  write_json_bool(buf, s.occupied)
  if s.selected {
    buf.write_string(",\"selected\":true")
  }
  if s.slot_num_label != "" {
    buf.write_string(",\"num\":")
    write_json_str(buf, s.slot_num_label)
  }
  if !s.occupied {
    if s.tooltip != "" {
      buf.write_string(",\"tooltip\":")
      write_json_str(buf, s.tooltip)
    }
    buf.write_char('}')
    return
  }
  buf.write_string(",\"id\":")
  write_json_str(buf, s.id)
  buf.write_string(",\"name\":")
  write_json_str(buf, s.display_name)
  buf.write_string(",\"count\":")
  buf.write_string(s.count.to_string())
  if s.show_count {
    buf.write_string(",\"countLabel\":")
    write_json_str(buf, s.count_label)
  }
  buf.write_string(",\"tile\":")
  buf.write_string(s.tile.to_string())
  buf.write_string(",\"blockId\":")
  buf.write_string(s.block_id.to_string())
  if s.is_tool {
    buf.write_string(",\"isTool\":true,\"durability\":")
    buf.write_string(s.durability.to_string())
    buf.write_string(",\"maxDurability\":")
    buf.write_string(s.max_durability.to_string())
    if s.durability_bar.visible {
      buf.write_string(",\"durBar\":")
      write_durability_bar_json(buf, s.durability_bar)
    }
  }
  if s.is_food {
    buf.write_string(",\"isFood\":true")
  }
  buf.write_string(",\"tooltip\":")
  write_json_str(buf, s.tooltip)
  buf.write_char('}')
}

///|
fn write_slot_array_json(buf : StringBuilder, slots : Array[SlotVm]) -> Unit {
  buf.write_char('[')
  for i in 0..<slots.length() {
    if i > 0 {
      buf.write_char(',')
    }
    write_slot_json(buf, slots[i])
  }
  buf.write_char(']')
}

///|
fn write_hotbar_json(buf : StringBuilder, h : HotbarVm) -> Unit {
  buf.write_string("{\"selected\":")
  buf.write_string(h.selected.to_string())
  buf.write_string(",\"creative\":")
  write_json_bool(buf, h.is_creative)
  buf.write_string(",\"label\":")
  write_json_str(buf, h.active_label)
  buf.write_string(",\"slots\":")
  write_slot_array_json(buf, h.slots)
  buf.write_char('}')
}

///|
fn write_furnace_json(buf : StringBuilder, f : FurnaceVm) -> Unit {
  buf.write_string("{\"pos\":[")
  buf.write_string(f.pos_x.to_string())
  buf.write_char(',')
  buf.write_string(f.pos_y.to_string())
  buf.write_char(',')
  buf.write_string(f.pos_z.to_string())
  buf.write_string("],\"input\":")
  write_slot_json(buf, f.input)
  buf.write_string(",\"fuel\":")
  write_slot_json(buf, f.fuel)
  buf.write_string(",\"output\":")
  write_slot_json(buf, f.output)
  buf.write_string(",\"burning\":")
  write_json_bool(buf, f.is_burning)
  buf.write_string(",\"status\":")
  write_json_str(buf, f.status_label)
  buf.write_string(",\"burnLeftMs\":")
  buf.write_string(f.burn_left_ms.to_string())
  buf.write_string(",\"burnTotalMs\":")
  buf.write_string(f.burn_total_ms.to_string())
  buf.write_string(",\"burnPct\":")
  write_json_num3(buf, f.burn_percent)
  buf.write_string(",\"burnHeight\":")
  write_json_str(buf, f.burn_height_css)
  buf.write_string(",\"burnLabel\":")
  write_json_str(buf, f.burn_seconds_label)
  buf.write_string(",\"progressMs\":")
  buf.write_string(f.progress_ms.to_string())
  buf.write_string(",\"smeltTotalMs\":")
  buf.write_string(f.smelt_total_ms.to_string())
  buf.write_string(",\"smeltPct\":")
  write_json_num3(buf, f.smelt_percent)
  buf.write_string(",\"smeltPctInt\":")
  buf.write_string(f.smelt_percent_int.to_string())
  buf.write_string(",\"smeltWidth\":")
  write_json_str(buf, f.smelt_width_css)
  buf.write_string(",\"smeltLabel\":")
  write_json_str(buf, f.smelt_label)
  buf.write_char('}')
}

///|
fn write_chest_json(buf : StringBuilder, c : ChestVm) -> Unit {
  buf.write_string("{\"pos\":[")
  buf.write_string(c.pos_x.to_string())
  buf.write_char(',')
  buf.write_string(c.pos_y.to_string())
  buf.write_char(',')
  buf.write_string(c.pos_z.to_string())
  buf.write_string("],\"posLabel\":")
  write_json_str(buf, c.pos_label)
  buf.write_string(",\"slots\":")
  write_slot_array_json(buf, c.slots)
  buf.write_char('}')
}

///|
fn write_inventory_json(buf : StringBuilder, inv : InventoryVm) -> Unit {
  buf.write_string("{\"backpack\":")
  write_slot_array_json(buf, inv.backpack)
  buf.write_string(",\"hotbar\":")
  write_slot_array_json(buf, inv.hotbar)
  buf.write_string(",\"craftGrid\":")
  write_slot_array_json(buf, inv.craft_grid)
  buf.write_string(",\"craftGridSize\":")
  buf.write_string(inv.craft_grid_size.to_string())
  buf.write_string(",\"craftPreview\":")
  write_slot_json(buf, inv.craft_preview)
  buf.write_string(",\"craftReady\":")
  write_json_bool(buf, inv.craft_ready)
  buf.write_char('}')
}

///|
fn write_cursor_json(buf : StringBuilder, c : CursorVm) -> Unit {
  buf.write_string("{\"visible\":")
  write_json_bool(buf, c.visible)
  if c.visible {
    buf.write_string(",\"slot\":")
    write_slot_json(buf, c.slot)
    buf.write_string(",\"countLabel\":")
    write_json_str(buf, c.count_label)
  }
  buf.write_char('}')
}

///|
fn write_death_json(buf : StringBuilder, d : DeathScreenVm) -> Unit {
  buf.write_string("{\"visible\":")
  write_json_bool(buf, d.visible)
  if d.visible {
    buf.write_string(",\"cause\":")
    write_json_str(buf, d.cause)
  }
  buf.write_char('}')
}

///|
pub fn VitalsVm::to_json(self : VitalsVm) -> String {
  let buf = StringBuilder(capacity=160)
  write_vitals_json(buf, self)
  buf.to_string()
}

///|
pub fn LunarPhaseVm::to_json(self : LunarPhaseVm) -> String {
  let buf = StringBuilder(capacity=220)
  write_lunar_json(buf, self)
  buf.to_string()
}

///|
pub fn MiningBarVm::to_json(self : MiningBarVm) -> String {
  let buf = StringBuilder(capacity=96)
  write_mining_json(buf, self)
  buf.to_string()
}

///|
pub fn SlotVm::to_json(self : SlotVm) -> String {
  let buf = StringBuilder(capacity=160)
  write_slot_json(buf, self)
  buf.to_string()
}

///|
pub fn HotbarVm::to_json(self : HotbarVm) -> String {
  let buf = StringBuilder(capacity=512)
  write_hotbar_json(buf, self)
  buf.to_string()
}

///|
pub fn FurnaceVm::to_json(self : FurnaceVm) -> String {
  let buf = StringBuilder(capacity=384)
  write_furnace_json(buf, self)
  buf.to_string()
}

///|
pub fn ChestVm::to_json(self : ChestVm) -> String {
  let buf = StringBuilder(capacity=768)
  write_chest_json(buf, self)
  buf.to_string()
}

///|
pub fn InventoryVm::to_json(self : InventoryVm) -> String {
  let buf = StringBuilder(capacity=1024)
  write_inventory_json(buf, self)
  buf.to_string()
}

///|
pub fn CursorVm::to_json(self : CursorVm) -> String {
  let buf = StringBuilder(capacity=160)
  write_cursor_json(buf, self)
  buf.to_string()
}

///|
pub fn DeathScreenVm::to_json(self : DeathScreenVm) -> String {
  let buf = StringBuilder(capacity=96)
  write_death_json(buf, self)
  buf.to_string()
}

///|
/// Serialize the complete `UiViewModel` to compact JSON.
pub fn UiViewModel::to_json(self : UiViewModel) -> String {
  let buf = StringBuilder(capacity=1536)
  buf.write_string("{\"vitals\":")
  write_vitals_json(buf, self.vitals)
  buf.write_string(",\"lunar\":")
  write_lunar_json(buf, self.lunar)
  buf.write_string(",\"mining\":")
  write_mining_json(buf, self.mining)
  buf.write_string(",\"hotbar\":")
  write_hotbar_json(buf, self.hotbar)
  buf.write_string(",\"screen\":")
  write_json_str(buf, self.active_screen.to_name())
  buf.write_string(",\"inventory\":")
  write_inventory_json(buf, self.inventory)
  buf.write_string(",\"furnace\":")
  match self.furnace {
    Some(f) => write_furnace_json(buf, f)
    None => buf.write_string("null")
  }
  buf.write_string(",\"chest\":")
  match self.chest {
    Some(c) => write_chest_json(buf, c)
    None => buf.write_string("null")
  }
  buf.write_string(",\"cursor\":")
  write_cursor_json(buf, self.cursor)
  buf.write_string(",\"death\":")
  write_death_json(buf, self.death)
  buf.write_char('}')
  buf.to_string()
}

///|
/// Serialize a `UiPatch` to minimal dirty-only JSON so `web/ui.js` updates only changed DOM subtrees.
pub fn UiPatch::to_patch_json(self : UiPatch) -> String {
  let d = self.dirty
  let buf = StringBuilder(capacity=if d.is_clean() { 32 } else { 512 })
  buf.write_string("{\"rev\":")
  buf.write_string(self.revision.to_string())
  buf.write_string(",\"dirty\":")
  buf.write_string(d.mask.to_string())
  if d.vitals {
    buf.write_string(",\"vitals\":")
    write_vitals_json(buf, self.vm.vitals)
  }
  if d.lunar {
    buf.write_string(",\"lunar\":")
    write_lunar_json(buf, self.vm.lunar)
  }
  if d.mining {
    buf.write_string(",\"mining\":")
    write_mining_json(buf, self.vm.mining)
  }
  if d.hotbar {
    buf.write_string(",\"hotbarMask\":")
    buf.write_string(d.hotbar_slots_mask.to_string())
    buf.write_string(",\"hotbarLabelDirty\":")
    write_json_bool(buf, d.hotbar_label)
    buf.write_string(",\"hotbar\":")
    write_hotbar_json(buf, self.vm.hotbar)
  }
  if d.screen {
    buf.write_string(",\"screen\":")
    write_json_str(buf, self.vm.active_screen.to_name())
  }
  if d.inventory {
    buf.write_string(",\"inventory\":")
    write_inventory_json(buf, self.vm.inventory)
  }
  if d.furnace {
    buf.write_string(",\"furnace\":")
    match self.vm.furnace {
      Some(f) => write_furnace_json(buf, f)
      None => buf.write_string("null")
    }
  }
  if d.chest {
    buf.write_string(",\"chest\":")
    match self.vm.chest {
      Some(c) => write_chest_json(buf, c)
      None => buf.write_string("null")
    }
  }
  if d.cursor {
    buf.write_string(",\"cursor\":")
    write_cursor_json(buf, self.vm.cursor)
  }
  if d.death {
    buf.write_string(",\"death\":")
    write_death_json(buf, self.vm.death)
  }
  buf.write_char('}')
  buf.to_string()
}
