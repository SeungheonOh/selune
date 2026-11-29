///|
test "starter kit: Inventory::new_survival_starter exact slots, counts, durabilities & empty tail" {
  let inv = Inventory::new_survival_starter()

  // Exact 5 starter hotbar slots
  assert_eq(inv.slots[0], Stack(MoonsteelSword, 1, 251))
  assert_eq(inv.slots[1], Stack(StonePickaxe, 1, 132))
  assert_eq(inv.slots[2], Stack(WoodAxe, 1, 60))
  assert_eq(inv.slots[3], Stack(Torch, 8, 0))
  assert_eq(inv.slots[4], Stack(Moonberry, 6, 0))

  // Tool durability matches tier constants
  assert_eq(ItemId::MoonsteelSword.max_durability(), 251)
  assert_eq(ItemId::StonePickaxe.max_durability(), 132)
  assert_eq(ItemId::WoodAxe.max_durability(), 60)
  assert_eq(ItemId::Torch.max_durability(), 0)
  assert_eq(ItemId::Moonberry.max_durability(), 0)

  // All remaining hotbar + backpack slots (5..35), cursor, and crafting grid start Empty
  for i in 5..<INVENTORY_SLOTS {
    assert_eq(inv.slots[i], Empty)
  }
  assert_eq(inv.cursor, Empty)
  for i in 0..<CRAFT_GRID_SLOTS {
    assert_eq(inv.craft_grid[i], Empty)
  }

  // Exact total item conservation
  assert_eq(inv.total_count(MoonsteelSword), 1)
  assert_eq(inv.total_count(StonePickaxe), 1)
  assert_eq(inv.total_count(WoodAxe), 1)
  assert_eq(inv.total_count(Torch), 8)
  assert_eq(inv.total_count(Moonberry), 6)

  // Stack caps and tool classifications
  assert_true(ItemId::MoonsteelSword.is_tool())
  assert_true(ItemId::StonePickaxe.is_tool())
  assert_true(ItemId::WoodAxe.is_tool())
  assert_false(ItemId::Torch.is_tool())
  assert_false(ItemId::Moonberry.is_tool())
  assert_eq(ItemId::MoonsteelSword.max_stack(), 1)
  assert_eq(ItemId::Torch.max_stack(), 64)
  assert_eq(ItemId::Moonberry.max_stack(), 64)
}

///|
test "starter kit: MoonsteelSword melee damage is 7 and full melee damage ladder matches tiers" {
  let inv = Inventory::new_survival_starter()
  match inv.slots[0] {
    Stack(it, c, dur) => {
      assert_eq(it, MoonsteelSword)
      assert_eq(c, 1)
      assert_eq(dur, 251)
      assert_eq(it.melee_damage(), 7)
      assert_eq(it.tool_kind(), ITEM_TOOL_SWORD)
      assert_eq(it.tool_tier(), 3)
    }
    Empty => fail("slot 0 must hold MoonsteelSword")
  }

  // Non-sword starter items deal hand melee damage (1)
  assert_eq(ItemId::StonePickaxe.melee_damage(), 1)
  assert_eq(ItemId::WoodAxe.melee_damage(), 1)
  assert_eq(ItemId::Torch.melee_damage(), 1)
  assert_eq(ItemId::Moonberry.melee_damage(), 1)

  // Complete sword melee ladder (Wood=3, Stone=5, Moonsteel=7, Silverfire=9)
  assert_eq(ItemId::WoodSword.melee_damage(), 3)
  assert_eq(ItemId::StoneSword.melee_damage(), 5)
  assert_eq(ItemId::MoonsteelSword.melee_damage(), 7)
  assert_eq(ItemId::SilverfireSword.melee_damage(), 9)
}

///|
test "starter kit: verified tool durability decrement to breakage across all 3 starter tools" {
  let inv = Inventory::new_survival_starter()

  // Wear MoonsteelSword (slot 0) from 251 -> 1 -> Empty on 251st use
  for use_idx in 1..<=250 {
    wear_held_tool(inv, 0)
    assert_eq(inv.slots[0], Stack(MoonsteelSword, 1, 251 - use_idx))
  }
  wear_held_tool(inv, 0)
  assert_eq(inv.slots[0], Empty)
  assert_eq(inv.total_count(MoonsteelSword), 0)
  // Wearing an already-empty slot is a safe no-op
  wear_held_tool(inv, 0)
  assert_eq(inv.slots[0], Empty)

  // Wear StonePickaxe (slot 1) from 132 -> 1 -> Empty on 132nd use
  for use_idx in 1..<=131 {
    wear_held_tool(inv, 1)
    assert_eq(inv.slots[1], Stack(StonePickaxe, 1, 132 - use_idx))
  }
  wear_held_tool(inv, 1)
  assert_eq(inv.slots[1], Empty)
  assert_eq(inv.total_count(StonePickaxe), 0)

  // Wear WoodAxe (slot 2) from 60 -> 1 -> Empty on 60th use
  for use_idx in 1..<=59 {
    wear_held_tool(inv, 2)
    assert_eq(inv.slots[2], Stack(WoodAxe, 1, 60 - use_idx))
  }
  wear_held_tool(inv, 2)
  assert_eq(inv.slots[2], Empty)
  assert_eq(inv.total_count(WoodAxe), 0)

  // Non-tool starter slots (Torch, Moonberry) are unaffected by wear_held_tool
  wear_held_tool(inv, 3)
  wear_held_tool(inv, 4)
  assert_eq(inv.slots[3], Stack(Torch, 8, 0))
  assert_eq(inv.slots[4], Stack(Moonberry, 6, 0))

  // Hotbar slot index wraparound (slot 9 -> slot 0, slot -7 -> slot 2)
  let inv2 = Inventory::new_survival_starter()
  wear_held_tool(inv2, HOTBAR_SLOTS)
  assert_eq(inv2.slots[0], Stack(MoonsteelSword, 1, 250))
  wear_held_tool(inv2, -7)
  assert_eq(inv2.slots[2], Stack(WoodAxe, 1, 59))
}

///|
test "starter kit: Moonberry food consumption, hunger clamping, refusal when full/dead & torch drain" {
  let inv = Inventory::new_survival_starter()
  let vitals = Vitals::new()

  // Moonberry restores 2 hunger; non-food starter items restore 0 and cannot be eaten
  assert_eq(ItemId::Moonberry.food_value(), 2)
  assert_eq(ItemId::MoonsteelSword.food_value(), 0)
  assert_eq(ItemId::Torch.food_value(), 0)
  vitals.hunger = 10
  assert_false(vitals.eat(MoonsteelSword))
  assert_false(vitals.eat(StonePickaxe))
  assert_false(vitals.eat(WoodAxe))
  assert_false(vitals.eat(Torch))
  assert_eq(vitals.hunger, 10)

  // Full hunger refuses eating without consuming inventory
  vitals.hunger = MAX_VITAL
  assert_false(vitals.eat(Moonberry))
  assert_eq(inv.slots[4], Stack(Moonberry, 6, 0))

  // Eat all 6 starter Moonberries from hunger 8 -> 10 -> 12 -> 14 -> 16 -> 18 -> 20
  vitals.hunger = 8
  for eaten in 1..<=6 {
    assert_true(vitals.eat(Moonberry))
    assert_true(inv.consume_one(4))
    assert_eq(vitals.hunger, 8 + eaten * 2)
    let rem = 6 - eaten
    if rem > 0 {
      assert_eq(inv.slots[4], Stack(Moonberry, rem, 0))
    } else {
      assert_eq(inv.slots[4], Empty)
    }
  }
  assert_eq(vitals.hunger, 20)
  assert_eq(inv.total_count(Moonberry), 0)
  assert_false(inv.consume_one(4))

  // Eating near cap clamps cleanly at MAX_VITAL (20)
  vitals.hunger = 19
  assert_true(vitals.eat(Moonberry))
  assert_eq(vitals.hunger, 20)

  // Dead player cannot eat food
  vitals.dead = true
  vitals.hunger = 6
  assert_false(vitals.eat(Moonberry))
  assert_eq(vitals.hunger, 6)

  // Starter Torches (slot 3) consume cleanly 8 -> 0 -> Empty
  for used in 1..<=8 {
    assert_true(inv.consume_one(3))
    let rem = 8 - used
    if rem > 0 {
      assert_eq(inv.slots[3], Stack(Torch, rem, 0))
    } else {
      assert_eq(inv.slots[3], Empty)
    }
  }
  assert_false(inv.consume_one(3))
  assert_eq(inv.total_count(Torch), 0)
}
