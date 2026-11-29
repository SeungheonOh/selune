///|
fn assert_valid_json(raw : String) -> Json raise {
  @json.parse(raw)
}

///|
fn vital_ints(arr : Array[VitalFill]) -> Array[Int32] {
  let out : Array[Int32] = Array(capacity=arr.length())
  for v in arr {
    out.push(v.to_int())
  }
  out
}

///|
fn bubble_ints(arr : Array[BubbleFill]) -> Array[Int32] {
  let out : Array[Int32] = Array(capacity=arr.length())
  for b in arr {
    out.push(b.to_int())
  }
  out
}

///|
test "hearts icon array across edge values 0, 1, 10, 19, 20, -5, 99" {
  assert_eq(vital_ints(compute_hearts(0)), [0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
  assert_eq(vital_ints(compute_hearts(1)), [1, 0, 0, 0, 0, 0, 0, 0, 0, 0])
  assert_eq(vital_ints(compute_hearts(2)), [2, 0, 0, 0, 0, 0, 0, 0, 0, 0])
  assert_eq(vital_ints(compute_hearts(10)), [2, 2, 2, 2, 2, 0, 0, 0, 0, 0])
  assert_eq(vital_ints(compute_hearts(15)), [2, 2, 2, 2, 2, 2, 2, 1, 0, 0])
  assert_eq(vital_ints(compute_hearts(19)), [2, 2, 2, 2, 2, 2, 2, 2, 2, 1])
  assert_eq(vital_ints(compute_hearts(20)), [2, 2, 2, 2, 2, 2, 2, 2, 2, 2])
  assert_eq(vital_ints(compute_hearts(-5)), [0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
  assert_eq(vital_ints(compute_hearts(99)), [2, 2, 2, 2, 2, 2, 2, 2, 2, 2])
  assert_eq(compute_hearts(-5).length(), 10)
  assert_eq(compute_hearts(99).length(), 10)
  assert_eq(VitalFill::Empty.to_name(), "empty")
  assert_eq(VitalFill::Half.to_name(), "half")
  assert_eq(VitalFill::Full.to_name(), "full")
}

///|
test "hunger drumstick icon array across edge values 0, 1, 10, 19, 20, -5, 99" {
  assert_eq(vital_ints(compute_hunger(0)), [0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
  assert_eq(vital_ints(compute_hunger(1)), [1, 0, 0, 0, 0, 0, 0, 0, 0, 0])
  assert_eq(vital_ints(compute_hunger(10)), [2, 2, 2, 2, 2, 0, 0, 0, 0, 0])
  assert_eq(vital_ints(compute_hunger(19)), [2, 2, 2, 2, 2, 2, 2, 2, 2, 1])
  assert_eq(vital_ints(compute_hunger(20)), [2, 2, 2, 2, 2, 2, 2, 2, 2, 2])
  assert_eq(vital_ints(compute_hunger(-5)), [0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
  assert_eq(vital_ints(compute_hunger(99)), [2, 2, 2, 2, 2, 2, 2, 2, 2, 2])
}

///|
test "oxygen bubble icon array across edge values 0, 1, 10, 19, 20, -5, 99" {
  assert_eq(bubble_ints(compute_oxygen(0)), [0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
  assert_eq(bubble_ints(compute_oxygen(1)), [1, 0, 0, 0, 0, 0, 0, 0, 0, 0])
  assert_eq(bubble_ints(compute_oxygen(5)), [1, 1, 1, 1, 1, 0, 0, 0, 0, 0])
  assert_eq(bubble_ints(compute_oxygen(10)), [1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
  assert_eq(bubble_ints(compute_oxygen(19)), [1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
  assert_eq(bubble_ints(compute_oxygen(20)), [1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
  assert_eq(bubble_ints(compute_oxygen(-5)), [0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
  assert_eq(bubble_ints(compute_oxygen(99)), [1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
  assert_eq(BubbleFill::Empty.to_name(), "empty")
  assert_eq(BubbleFill::Full.to_name(), "full")
}

///|
test "vitals visibility, oxygen bar trigger, creative mode, double rounding and svgs" {
  let dry_full = compute_vitals(VitalsInput::new())
  assert_true(dry_full.visible)
  assert_false(dry_full.show_oxygen)
  assert_eq(dry_full.health, 20)
  assert_eq(dry_full.hunger, 20)
  assert_eq(dry_full.oxygen, 10)

  // Eye in water shows oxygen even at full 10 bubbles
  let underwater = compute_vitals(VitalsInput::new(eye_in_water=true))
  assert_true(underwater.visible)
  assert_true(underwater.show_oxygen)

  // Out of water but oxygen < 10 still shows oxygen bar
  let recovering = compute_vitals(
    VitalsInput::new(oxygen=9, eye_in_water=false),
  )
  assert_true(recovering.show_oxygen)
  assert_eq(bubble_ints(recovering.oxygen_icons), [1, 1, 1, 1, 1, 1, 1, 1, 1, 0])

  // Creative mode hides vitals and oxygen
  let creative = compute_vitals(
    VitalsInput::new(
      health=5,
      hunger=3,
      oxygen=2,
      eye_in_water=true,
      is_creative=true,
    ),
  )
  assert_false(creative.visible)
  assert_false(creative.show_oxygen)

  // Clamping out-of-range vitals and double rounding
  let clamped = compute_vitals(
    VitalsInput::new(health=-5, hunger=99, oxygen=99),
  )
  assert_eq(clamped.health, 0)
  assert_eq(clamped.hunger, 20)
  assert_eq(clamped.oxygen, 10)
  let rounded = compute_vitals(
    VitalsInput::from_doubles(18.6, 10.4, 7.5, false, false),
  )
  assert_eq(rounded.health, 19)
  assert_eq(rounded.hunger, 10)
  assert_eq(rounded.oxygen, 8)
  let nan_v = compute_vitals(
    VitalsInput::from_doubles(0.0 / 0.0, 1.0 / 0.0, -1.0 / 0.0, false, false),
  )
  assert_eq(nan_v.health, 0)
  assert_eq(nan_v.hunger, 0)
  assert_eq(nan_v.oxygen, 0)

  // SVG icon helpers produce distinct valid SVG markup per state
  assert_true(heart_svg(Full).contains("#ffb3c2"))
  assert_true(heart_svg(Half).contains("clipPath"))
  assert_true(heart_svg(Empty).contains("#35507a"))
  assert_true(hunger_svg(Full).contains("#f59e0b"))
  assert_true(hunger_svg(Half).contains("M9.6 2.8"))
  assert_true(hunger_svg(Empty).contains("#536888"))
  assert_true(bubble_svg(Full).contains("#38bdf8"))
  assert_true(bubble_svg(Empty).contains("stroke-dasharray"))
}

///|
test "tool durability ratio, thresholds and color ramp (#38E8C6 / #FBBF24 / #FF758F)" {
  // Exact ratio clamping
  assert_eq(durability_ratio(100, 100), 1.0)
  assert_eq(durability_ratio(50, 100), 0.5)
  assert_eq(durability_ratio(0, 100), 0.0)
  assert_eq(durability_ratio(-10, 100), 0.0)
  assert_eq(durability_ratio(150, 100), 1.0)
  assert_eq(durability_ratio(10, 0), 0.0)
  assert_eq(durability_ratio(10, -5), 0.0)

  // Threshold boundaries: > 0.5 -> #38E8C6, > 0.22 -> #FBBF24, <= 0.22 -> #FF758F
  assert_eq(durability_tier(1.0), High)
  assert_eq(durability_color(1.0), "#38E8C6")
  assert_eq(durability_tier(0.5001), High)
  assert_eq(durability_color(0.5001), "#38E8C6")

  assert_eq(durability_tier(0.5), Medium)
  assert_eq(durability_color(0.5), "#FBBF24")
  assert_eq(durability_tier(0.2201), Medium)
  assert_eq(durability_color(0.2201), "#FBBF24")

  assert_eq(durability_tier(0.22), Low)
  assert_eq(durability_color(0.22), "#FF758F")
  assert_eq(durability_tier(0.1), Low)
  assert_eq(durability_color(0.1), "#FF758F")
  assert_eq(durability_tier(0.0), Low)
  assert_eq(durability_color(0.0), "#FF758F")
  assert_eq(durability_color(-1.0), "#FF758F")
  assert_eq(durability_color(0.0 / 0.0), "#FF758F")
  assert_eq(durability_color(2.5), "#38E8C6")

  // Durability bar view-model visibility rules
  let full_tool = compute_durability_bar(true, 131, 131)
  assert_false(full_tool.visible)
  assert_eq(full_tool.percent_int, 100)
  assert_eq(full_tool.color, "#38E8C6")

  let mid_tool = compute_durability_bar(true, 50, 100)
  assert_true(mid_tool.visible)
  assert_eq(mid_tool.percent_int, 50)
  assert_eq(mid_tool.width_css, "50%")
  assert_eq(mid_tool.tier, Medium)
  assert_eq(mid_tool.color, "#FBBF24")

  let low_tool = compute_durability_bar(true, 22, 100)
  assert_true(low_tool.visible)
  assert_eq(low_tool.percent_int, 22)
  assert_eq(low_tool.width_css, "22%")
  assert_eq(low_tool.tier, Low)
  assert_eq(low_tool.color, "#FF758F")

  let broken_tool = compute_durability_bar(true, 0, 100)
  assert_true(broken_tool.visible)
  assert_eq(broken_tool.percent_int, 0)
  assert_eq(broken_tool.width_css, "0%")
  assert_eq(broken_tool.color, "#FF758F")

  let non_tool = compute_durability_bar(false, 10, 100)
  assert_false(non_tool.visible)
  assert_eq(non_tool.percent_int, 0)
}

///|
test "lunar phase glyph metadata 0..7 and positive/negative wrap-around" {
  let expected_names = [
    "New Moon", "Waxing Crescent", "First Quarter", "Waxing Gibbous", "Full Selûne",
    "Waning Gibbous", "Last Quarter", "Waning Crescent",
  ]
  let expected_illum = [0.0, 0.25, 0.5, 0.75, 1.0, 0.75, 0.5, 0.25]
  for p in 0..<8 {
    let vm = compute_lunar_phase(p)
    assert_eq(vm.index, p)
    assert_eq(vm.name, expected_names[p])
    assert_eq(vm.illumination, expected_illum[p])
    assert_eq(vm.is_new, p == 0)
    assert_eq(vm.is_full, p == 4)
    assert_eq(vm.is_waxing, p >= 1 && p <= 3)
    assert_eq(vm.is_waning, p >= 5 && p <= 7)
    let svg = lunar_phase_svg(p)
    assert_true(
      svg.has_prefix("<svg viewBox=\"0 0 16 16\" width=\"13\" height=\"13\">"),
    )
    assert_true(svg.has_suffix("</svg>"))
    if p == 0 || p == 4 {
      assert_eq(vm.overlay_path, "")
      assert_false(svg.contains("<path"))
    } else {
      assert_true(vm.overlay_path != "")
      assert_true(svg.contains("<path"))
    }
  }
  // Full Selûne ring accent
  assert_eq(compute_lunar_phase(4).stroke_color, "#38e8c6")
  assert_eq(compute_lunar_phase(4).disc_fill, "#e8f6ff")

  // Wrap-around on negative and overflow indices
  assert_eq(normalize_lunar_phase(-1), 7)
  assert_eq(normalize_lunar_phase(-8), 0)
  assert_eq(normalize_lunar_phase(-9), 7)
  assert_eq(normalize_lunar_phase(-12), 4)
  assert_eq(normalize_lunar_phase(8), 0)
  assert_eq(normalize_lunar_phase(9), 1)
  assert_eq(normalize_lunar_phase(12), 4)
  assert_eq(normalize_lunar_phase(100), 4)
  assert_eq(compute_lunar_phase(-1), compute_lunar_phase(7))
  assert_eq(compute_lunar_phase(12), compute_lunar_phase(4))
  assert_eq(lunar_phase_name(-4), "Full Selûne")

  // Custom override name preserves glyph metadata
  let custom = compute_lunar_phase(4, name_override="Eclipse of Selûne")
  assert_eq(custom.index, 4)
  assert_eq(custom.name, "Eclipse of Selûne")
  assert_true(custom.is_full)
}

///|
test "furnace burn and smelt progress percentages and labels" {
  let idle = compute_furnace(FurnaceInput::idle(pos_x=12, pos_y=64, pos_z=-7))
  assert_false(idle.is_burning)
  assert_eq(idle.status_label, "Idle")
  assert_eq(idle.burn_percent, 0.0)
  assert_eq(idle.burn_height_css, "0.0%")
  assert_eq(idle.burn_seconds_label, "0.0s")
  assert_eq(idle.smelt_percent, 0.0)
  assert_eq(idle.smelt_percent_int, 0)
  assert_eq(idle.smelt_width_css, "0.0%")
  assert_eq(idle.smelt_label, "0%")
  assert_false(idle.input.occupied)
  assert_false(idle.fuel.occupied)
  assert_false(idle.output.occupied)

  let active = compute_furnace({
    pos_x: 1,
    pos_y: 2,
    pos_z: 3,
    input_slot: Some(SlotInput::new("raw_iron", name="Raw Iron", count=5)),
    fuel_slot: Some(SlotInput::new("coal", name="Coal", count=3)),
    output_slot: Some(SlotInput::new("iron_ingot", name="Iron Ingot", count=2)),
    burn_left_ms: 12500,
    burn_total_ms: 20000,
    progress_ms: 3333,
    smelt_total_ms: 10000,
    state_name: "Burning",
  })
  assert_true(active.is_burning)
  assert_eq(active.status_label, "Burning")
  assert_eq(active.burn_height_css, "62.5%")
  assert_eq(active.burn_seconds_label, "12.5s")
  assert_eq(active.smelt_width_css, "33.3%")
  assert_eq(active.smelt_percent_int, 33)
  assert_eq(active.smelt_label, "33%")
  assert_eq(active.input.index, 0)
  assert_eq(active.input.tooltip, "Raw Iron ×5")
  assert_eq(active.fuel.index, 1)
  assert_eq(active.output.index, 2)

  // Default denominators when totals are 0, clamping when progress exceeds total or negative
  let clamped = compute_furnace({
    pos_x: 0,
    pos_y: 0,
    pos_z: 0,
    input_slot: None,
    fuel_slot: None,
    output_slot: None,
    burn_left_ms: 30000,
    burn_total_ms: 0,
    progress_ms: 25000,
    smelt_total_ms: 0,
    state_name: "idle",
  })
  assert_true(clamped.is_burning) // burn_left_ms > 0 marks burning
  assert_eq(clamped.burn_total_ms, DEFAULT_BURN_TOTAL_MS)
  assert_eq(clamped.smelt_total_ms, DEFAULT_SMELT_TOTAL_MS)
  assert_eq(clamped.burn_height_css, "100.0%")
  assert_eq(clamped.burn_seconds_label, "30.0s")
  assert_eq(clamped.smelt_width_css, "100.0%")
  assert_eq(clamped.smelt_label, "100%")

  let neg = compute_furnace({
    pos_x: 0,
    pos_y: 0,
    pos_z: 0,
    input_slot: None,
    fuel_slot: None,
    output_slot: None,
    burn_left_ms: -500,
    burn_total_ms: -10,
    progress_ms: -100,
    smelt_total_ms: -5,
    state_name: "BURNING",
  })
  assert_true(neg.is_burning) // case-insensitive "BURNING"
  assert_eq(neg.burn_left_ms, 0)
  assert_eq(neg.burn_height_css, "0.0%")
  assert_eq(neg.smelt_width_css, "0.0%")
}

///|
test "mining crack bar percentage and stage calculation" {
  let idle = compute_mining_bar(MiningInput::idle())
  assert_false(idle.visible)
  assert_eq(idle.percent, 0.0)
  assert_eq(idle.width_css, "0.0%")
  assert_eq(idle.crack_stage, 0)

  // Active timed mining
  let mid = compute_mining_bar(
    MiningInput::new(active=true, elapsed_ms=375, required_ms=1000),
  )
  assert_true(mid.visible)
  assert_eq(mid.percent_int, 38)
  assert_eq(mid.width_css, "37.5%")
  assert_eq(mid.crack_stage, 1)

  // Over-elapsed clamps at 100.0%
  let done = compute_mining_bar(
    MiningInput::new(
      active=true,
      elapsed_ms=2500,
      required_ms=1000,
      break_stage=4,
    ),
  )
  assert_true(done.visible)
  assert_eq(done.percent, 100.0)
  assert_eq(done.percent_int, 100)
  assert_eq(done.width_css, "100.0%")
  assert_eq(done.crack_stage, 4)

  // Fallback to break_stage * 25 when required_ms == 0
  let staged = compute_mining_bar(
    MiningInput::new(active=false, elapsed_ms=0, required_ms=0, break_stage=3),
  )
  assert_true(staged.visible)
  assert_eq(staged.percent, 75.0)
  assert_eq(staged.width_css, "75.0%")
  assert_eq(staged.crack_stage, 3)

  // Excessive break_stage clamps to 100.0% and stage 4
  let over_stage = compute_mining_bar(
    MiningInput::new(active=true, elapsed_ms=0, required_ms=0, break_stage=9),
  )
  assert_eq(over_stage.percent, 100.0)
  assert_eq(over_stage.crack_stage, 4)
}

///|
test "hotbar, inventory, crafting, chest, cursor and death view models" {
  let slots : Array[SlotInput?] = [
    Some(
      SlotInput::new(
        "moonsteel_pickaxe",
        name="Moonsteel Pickaxe",
        count=1,
        durability=40,
        max_durability=100,
        tile=20,
        is_tool=true,
      ),
    ),
    Some(
      SlotInput::new(
        "cobblestone",
        name="Cobblestone",
        count=32,
        tile=4,
        block_id=4,
      ),
    ),
    Some(SlotInput::new("ghost_item", name="Ghost", count=0)),
    None,
  ]
  // Survival hotbar with tool selected
  let hb0 = compute_hotbar(slots, 0, false)
  assert_eq(hb0.slots.length(), 9)
  assert_eq(hb0.selected, 0)
  assert_true(hb0.slots[0].selected)
  assert_false(hb0.slots[1].selected)
  assert_eq(hb0.slots[0].tooltip, "[1] Moonsteel Pickaxe (40/100)")
  assert_eq(hb0.active_label, "Moonsteel Pickaxe · 40/100")
  assert_true(hb0.slots[0].durability_bar.visible)
  assert_eq(hb0.slots[0].durability_bar.color, "#FBBF24")
  assert_eq(hb0.slots[1].count_label, "32")
  assert_false(hb0.slots[2].occupied) // count 0 treated as empty
  assert_eq(hb0.slots[2].tooltip, "[3] Empty")

  // Survival stack selected
  let hb1 = compute_hotbar(slots, 1, false)
  assert_eq(hb1.active_label, "Cobblestone ×32")

  // Creative mode hides stack counts & omits ×count in active label
  let hb1_cre = compute_hotbar(slots, 1, true)
  assert_false(hb1_cre.slots[1].show_count)
  assert_eq(hb1_cre.slots[1].count_label, "")
  assert_eq(hb1_cre.active_label, "Cobblestone")

  // Empty slot selected & out-of-bounds selection clamped
  let hb_empty = compute_hotbar(slots, 99, false)
  assert_eq(hb_empty.selected, 8)
  assert_eq(hb_empty.active_label, "Hand")
  let hb_neg = compute_hotbar(slots, -5, false)
  assert_eq(hb_neg.selected, 0)

  // Inventory screen 2x2 craft grid + preview
  let inv_vm = compute_inventory_vm(
    slots,
    [Some(SlotInput::new("oak_log", name="Oak Log", count=4))],
    Some(SlotInput::new("planks", name="Oak Planks", count=4)),
    Inventory,
  )
  assert_eq(inv_vm.backpack.length(), 27)
  assert_eq(inv_vm.backpack[0].index, 9)
  assert_eq(inv_vm.backpack[26].index, 35)
  assert_eq(inv_vm.hotbar.length(), 9)
  assert_eq(inv_vm.craft_grid_size, 2)
  assert_eq(inv_vm.craft_grid.length(), 4)
  assert_eq(inv_vm.craft_grid[0].index, 36)
  assert_eq(inv_vm.craft_grid[3].index, 39)
  assert_true(inv_vm.craft_ready)
  assert_eq(inv_vm.craft_preview.tooltip, "Oak Planks ×4")

  // Crafting table 3x3 craft grid
  let tbl_vm = compute_inventory_vm(slots, [], None, Crafting)
  assert_eq(tbl_vm.craft_grid_size, 3)
  assert_eq(tbl_vm.craft_grid.length(), 9)
  assert_eq(tbl_vm.craft_grid[8].index, 44)
  assert_false(tbl_vm.craft_ready)

  // Chest view-model
  let chest = compute_chest({
    pos_x: -4,
    pos_y: 70,
    pos_z: 19,
    slots: [Some(SlotInput::new("moonstone", name="Moonstone", count=16))],
  })
  assert_eq(chest.pos_label, "Position (-4, 70, 19)")
  assert_eq(chest.slots.length(), 27)
  assert_eq(chest.slots[0].tooltip, "Moonstone ×16")
  assert_false(chest.slots[26].occupied)

  // Cursor only visible when modal open
  let cur_closed = compute_cursor(
    Some(SlotInput::new("torch", name="Torch", count=8)),
    None,
  )
  assert_false(cur_closed.visible)
  let cur_open = compute_cursor(
    Some(SlotInput::new("torch", name="Torch", count=8)),
    Inventory,
  )
  assert_true(cur_open.visible)
  assert_eq(cur_open.count_label, "8")

  // Death screen defaults & screen parse
  let d_alive = compute_death_screen(false, "Shadow-Stalker")
  assert_false(d_alive.visible)
  let d_default = compute_death_screen(true, "")
  assert_true(d_default.visible)
  assert_eq(d_default.cause, DEFAULT_DEATH_CAUSE)
  let d_custom = compute_death_screen(true, "Fell into the Astral Void")
  assert_eq(d_custom.cause, "Fell into the Astral Void")
  assert_eq(ActiveScreen::from_name("FURNACE"), Furnace)
  assert_eq(ActiveScreen::from_name("chest"), Chest)
  assert_eq(ActiveScreen::from_name("unknown"), None)
}

///|
test "dirty-flag diff engine tracks minimal section and per-hotbar-slot deltas" {
  let eng = UiVmEngine::new()
  let base_slots : Array[SlotInput?] = [
    Some(
      SlotInput::new(
        "stone_pickaxe",
        name="Stone Pickaxe",
        count=1,
        durability=100,
        max_durability=131,
        is_tool=true,
      ),
    ),
    Some(SlotInput::new("cobblestone", name="Cobblestone", count=64)),
    Some(SlotInput::new("torch", name="Torch", count=12)),
  ]
  let f0 = { ..UiFrameInput::default(), slots: base_slots, selected_slot: 0, }

  // Frame 1: initial sync marks DIRTY_ALL
  let p1 = eng.update(f0)
  assert_eq(p1.revision, 1)
  assert_eq(p1.dirty.mask, DIRTY_ALL)
  assert_eq(p1.dirty.hotbar_slots_mask, HOTBAR_ALL_SLOTS_MASK)
  assert_true(p1.dirty.any())
  assert_false(p1.dirty.is_clean())

  // Frame 2: identical input -> zero dirty flags, revision unchanged, minimal JSON
  let p2 = eng.update(f0)
  assert_eq(p2.revision, 1)
  assert_true(p2.dirty.is_clean())
  assert_eq(p2.dirty.mask, DIRTY_NONE)
  assert_eq(p2.dirty.hotbar_slots_mask, 0)
  assert_eq(p2.to_patch_json(), "{\"rev\":1,\"dirty\":0}")

  // Frame 3: vitals-only change
  let f3 = { ..f0, vitals: VitalsInput::new(health=17, hunger=20, oxygen=10), }
  let p3 = eng.update(f3)
  assert_eq(p3.revision, 2)
  assert_eq(p3.dirty.mask, DIRTY_VITALS)
  assert_true(p3.dirty.vitals)
  assert_false(p3.dirty.hotbar)
  assert_false(p3.dirty.lunar)

  // Frame 4: lunar-only change (wrap-around 8 == 0 is clean, 12 == 4 is dirty)
  let p4_noop = eng.update({ ..f3, lunar_phase: 8, })
  assert_true(p4_noop.dirty.is_clean())
  assert_eq(p4_noop.revision, 2)
  let f4 = { ..f3, lunar_phase: 12, }
  let p4 = eng.update(f4)
  assert_eq(p4.revision, 3)
  assert_eq(p4.dirty.mask, DIRTY_LUNAR)
  assert_eq(p4.vm.lunar.index, 4)

  // Frame 5: mining-only change
  let f5 = {
    ..f4,
    mining: MiningInput::new(active=true, elapsed_ms=250, required_ms=1000),
  }
  let p5 = eng.update(f5)
  assert_eq(p5.revision, 4)
  assert_eq(p5.dirty.mask, DIRTY_MINING)

  // Frame 6: hotbar selection 0 -> 2 updates ONLY bits 0 and 2 (mask = 1 | 4 = 5)
  let f6 = { ..f5, selected_slot: 2, }
  let p6 = eng.update(f6)
  assert_eq(p6.revision, 5)
  assert_eq(p6.dirty.mask, DIRTY_HOTBAR)
  assert_eq(p6.dirty.hotbar_slots_mask, (1 << 0) | (1 << 2))
  assert_true(p6.dirty.hotbar_label)
  assert_false(p6.dirty.inventory)

  // Frame 7: wear pickaxe in slot 0 (not currently selected) -> bit 0 only, label clean
  let worn_slots : Array[SlotInput?] = [
    Some(
      SlotInput::new(
        "stone_pickaxe",
        name="Stone Pickaxe",
        count=1,
        durability=20,
        max_durability=131,
        is_tool=true,
      ),
    ),
    base_slots[1],
    base_slots[2],
  ]
  let f7 = { ..f6, slots: worn_slots, }
  let p7 = eng.update(f7)
  assert_eq(p7.dirty.mask, DIRTY_HOTBAR | DIRTY_INVENTORY)
  assert_eq(p7.dirty.hotbar_slots_mask, 1 << 0)
  assert_false(p7.dirty.hotbar_label)
  assert_eq(p7.vm.hotbar.slots[0].durability_bar.color, "#FF758F")

  // Frame 8: open furnace modal, then advance smelt timer (furnace-only dirty)
  let f8 = {
    ..f7,
    active_screen: Furnace,
    furnace: Some({
      ..FurnaceInput::idle(pos_x=5, pos_y=64, pos_z=9),
      burn_left_ms: 10000,
      progress_ms: 2000,
      state_name: "Burning",
    }),
  }
  let p8 = eng.update(f8)
  assert_eq(p8.dirty.mask, DIRTY_SCREEN | DIRTY_FURNACE)
  let f9 = {
    ..f8,
    furnace: Some({
      ..FurnaceInput::idle(pos_x=5, pos_y=64, pos_z=9),
      burn_left_ms: 9500,
      progress_ms: 2500,
      state_name: "Burning",
    }),
  }
  let p9 = eng.update(f9)
  assert_eq(p9.dirty.mask, DIRTY_FURNACE)

  // Frame 10: pickup cursor item while furnace open -> cursor-only dirty
  let f10 = {
    ..f9,
    cursor: Some(SlotInput::new("coal", name="Coal", count=4)),
  }
  let p10 = eng.update(f10)
  assert_eq(p10.dirty.mask, DIRTY_CURSOR)
  assert_true(p10.vm.cursor.visible)

  // Frame 11: death closes active furnace modal and hides cursor
  let f11 = { ..f10, dead: true, death_cause: "Burned by Silverfire", }
  let p11 = eng.update(f11)
  assert_eq(p11.vm.active_screen, None)
  assert_eq(p11.vm.furnace, None)
  assert_false(p11.vm.cursor.visible)
  assert_true(p11.vm.death.visible)
  assert_eq(
    p11.dirty.mask,
    DIRTY_SCREEN | DIRTY_FURNACE | DIRTY_CURSOR | DIRTY_DEATH,
  )

  // Reset forces next frame to re-emit DIRTY_ALL
  eng.reset()
  let p12 = eng.update(f11)
  assert_eq(p12.dirty.mask, DIRTY_ALL)
  assert_true(eng.current() == Some(p12.vm))
}

///|
test "compact JSON serialization produces valid RFC 8259 JSON for full and patch outputs" {
  let eng = UiVmEngine::new()
  let tricky_item = SlotInput::new(
    "quoted_blade",
    name="Selûne \"Moon\" \\ Blade\nMk1",
    count=1,
    durability=30,
    max_durability=100,
    tile=42,
    is_tool=true,
  )
  let frame = {
    ..UiFrameInput::default(),
    vitals: VitalsInput::new(health=19, hunger=10, oxygen=6, eye_in_water=true),
    lunar_phase: 4,
    mining: MiningInput::new(active=true, elapsed_ms=500, required_ms=1000),
    slots: [Some(tricky_item)],
    selected_slot: 0,
    active_screen: Chest,
    chest: Some({
      pos_x: 10,
      pos_y: 65,
      pos_z: -3,
      slots: [Some(SlotInput::new("raw_iron", name="Raw Iron", count=12))],
    }),
    cursor: Some(SlotInput::new("torch", name="Torch", count=3)),
  }
  let full_vm = compute_view_model(frame)
  let full_json = full_vm.to_json()
  let _ = assert_valid_json(full_json)
  let _ = assert_valid_json(full_vm.vitals.to_json())
  let _ = assert_valid_json(full_vm.lunar.to_json())
  let _ = assert_valid_json(full_vm.mining.to_json())
  let _ = assert_valid_json(full_vm.hotbar.to_json())
  let _ = assert_valid_json(full_vm.hotbar.slots[0].to_json())
  let _ = assert_valid_json(full_vm.inventory.to_json())
  let _ = assert_valid_json(full_vm.cursor.to_json())
  let _ = assert_valid_json(full_vm.death.to_json())
  match full_vm.chest {
    Some(c) => {
      let _ = assert_valid_json(c.to_json())
    }
    None => fail("expected chest view-model")
  }
  let furn_vm = compute_furnace(FurnaceInput::idle())
  let _ = assert_valid_json(furn_vm.to_json())

  // Patch JSON: initial has all keys, clean has only rev+dirty, partial has only dirty section
  let first_patch = eng.update_patch_json(frame)
  let _ = assert_valid_json(first_patch)
  assert_true(first_patch.contains("\"dirty\":1023"))
  assert_true(first_patch.contains("\"color\":\"#FBBF24\""))
  assert_true(first_patch.contains("Full Selûne"))

  let clean_patch = eng.update_patch_json(frame)
  let _ = assert_valid_json(clean_patch)
  assert_eq(clean_patch, "{\"rev\":1,\"dirty\":0}")

  let lunar_patch = eng.update_patch_json({ ..frame, lunar_phase: 5, })
  let _ = assert_valid_json(lunar_patch)
  assert_true(lunar_patch.contains("\"dirty\":2"))
  assert_true(lunar_patch.contains("\"lunar\":"))
  assert_false(lunar_patch.contains("\"vitals\":"))
  assert_false(lunar_patch.contains("\"hotbar\":"))
  assert_false(lunar_patch.contains("\"chest\":"))
}

///|
test "format_fixed1 and JSON escaping handle rounding carries, -0.0, NaN/Inf and control chars" {
  assert_eq(format_fixed1(0.0), "0.0")
  assert_eq(format_fixed1(-0.04), "0.0")
  assert_eq(format_fixed1(99.96), "100.0")
  assert_eq(format_fixed1(33.34), "33.3")
  assert_eq(format_fixed1(-12.56), "-12.6")
  assert_eq(format_fixed1(0.0 / 0.0), "0.0")
  assert_eq(format_fixed1(1.0 / 0.0), "0.0")
  assert_eq(format_fixed1(-1.0 / 0.0), "0.0")

  // Verify control characters (\t, \r, \b, \f, \u0001) serialize to valid RFC 8259 JSON
  let ctrl_cause = "Line1\tCol2\r\nEnd\u{08}\u{0c}\u{01}"
  let d = compute_death_screen(true, ctrl_cause)
  let raw = d.to_json()
  let _ = assert_valid_json(raw)
  assert_true(raw.contains("\\t"))
  assert_true(raw.contains("\\r\\n"))
  assert_true(raw.contains("\\b"))
  assert_true(raw.contains("\\f"))
  assert_true(raw.contains("\\u0001"))
}

///|
test "diff_view_models isolates chest, crafting preview and creative mode transitions" {
  let base_frame = {
    ..UiFrameInput::default(),
    slots: [Some(SlotInput::new("cobblestone", name="Cobblestone", count=16))],
    selected_slot: 0,
    active_screen: Inventory,
  }
  let vm0 = compute_view_model(base_frame)
  assert_true(diff_view_models(Some(vm0), vm0).is_clean())

  // Craft preview change triggers DIRTY_INVENTORY only
  let vm_craft = compute_view_model({
    ..base_frame,
    craft_grid: [Some(SlotInput::new("oak_log", name="Oak Log", count=1))],
    craft_preview: Some(SlotInput::new("planks", name="Oak Planks", count=4)),
  })
  let d_craft = diff_view_models(Some(vm0), vm_craft)
  assert_eq(d_craft.mask, DIRTY_INVENTORY)
  assert_true(d_craft.inventory)
  assert_false(d_craft.hotbar)

  // Chest slot change while chest open triggers DIRTY_CHEST only
  let chest_a = compute_view_model({
    ..base_frame,
    active_screen: Chest,
    chest: Some(ChestInput::empty(pos_x=1, pos_y=64, pos_z=2)),
  })
  let chest_b = compute_view_model({
    ..base_frame,
    active_screen: Chest,
    chest: Some({
      pos_x: 1,
      pos_y: 64,
      pos_z: 2,
      slots: [Some(SlotInput::new("coal", name="Coal", count=8))],
    }),
  })
  let d_chest = diff_view_models(Some(chest_a), chest_b)
  assert_eq(d_chest.mask, DIRTY_CHEST)
  assert_true(d_chest.chest)
  assert_false(d_chest.screen)

  // Creative mode toggle dirties vitals + hotbar (slot 0 hides count + active_label drops ×16)
  let vm_cre = compute_view_model({
    ..base_frame,
    vitals: VitalsInput::new(is_creative=true),
  })
  let d_cre = diff_view_models(Some(vm0), vm_cre)
  assert_eq(d_cre.mask, DIRTY_VITALS | DIRTY_HOTBAR)
  assert_eq(d_cre.hotbar_slots_mask, 1 << 0)
  assert_true(d_cre.hotbar_label)
}
