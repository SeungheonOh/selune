///|
fn assert_hostile_spawn_invariants(
  ew : EntityWorld,
  player_x : Double,
  player_z : Double,
) -> Unit raise {
  let px_i = @math.floor(player_x).to_int()
  let pz_i = @math.floor(player_z).to_int()
  let mut hostiles = 0
  for i in 0..<MAX_MOBS {
    match ew.mobs[i] {
      Some(m) => {
        // At night (tod = 0.75), run_spawn_pass only spawns hostile mobs
        assert_true(m.kind.is_hostile())
        hostiles = hostiles + 1
        let sx = @math.floor(m.x).to_int()
        let sz = @math.floor(m.z).to_int()
        // Strictly outside the 18-block Moonstone Shrine sanctuary: (sx-56)^2 + (sz-56)^2 >= 324
        let shrine_dx = sx - 56
        let shrine_dz = sz - 56
        let shrine_d2 = shrine_dx * shrine_dx + shrine_dz * shrine_dz
        assert_true(shrine_d2 >= 324)
        // Strictly >= 14 blocks from player: (sx - px_i)^2 + (sz - pz_i)^2 >= 196
        let p_dx = sx - px_i
        let p_dz = sz - pz_i
        let p_d2 = p_dx * p_dx + p_dz * p_dz
        assert_true(p_d2 >= 196)
        // 3D Euclidean check matches sanctuary & player exclusion radii
        assert_false(ew.has_nearby_hostile(56.5, m.y, 56.5, 17.99))
      }
      None => ()
    }
  }
  assert_eq(hostiles, ew.mob_count)
  // New Moon (lunar_phase = 0) spawn_mult = 1.5 -> cap_hostile = floor(16 * 1.5) = 24
  assert_true(hostiles <= 24)
}

///|
test "sanctuary stress: 20 seeds at night New Moon (1.5x) never spawn hostiles inside shrine (<18) or near player (<14)" {
  let seeds : Array[UInt64] = [
    1UL,
    2UL,
    7UL,
    13UL,
    42UL,
    99UL,
    256UL,
    1337UL,
    4096UL,
    9001UL,
    12345UL,
    65537UL,
    20261128UL,
    314159265UL,
    7777777UL,
    9876543210UL,
    0x1111222233334444UL,
    0xCAFEBABEUL,
    0xDEADBEEF12345678UL,
    0xFEEDFACE00000001UL,
  ]
  assert_eq(seeds.length(), 20)

  let sky = @survival.SkyState::new(tod=0.75, lunar_phase=0)
  assert_true(sky.is_night())
  assert_eq(sky.lunar_phase, 0)
  assert_eq(sky.spawn_mult(), 1.5)

  let mut total_spawned_shrine = 0
  let mut total_spawned_edge = 0
  let mut total_spawned_wilds = 0

  for seed in seeds {
    let w = @world.World::generate(seed)

    // Scenario A: Player standing at default Moonstone Shrine plaza (56.5, y, 56.5)
    let p_shrine = @physics.Player::spawn(w)
    let ew_shrine = EntityWorld::new(seed ^ 0xA11CE001UL)
    for _pass in 0..<24 {
      let n = ew_shrine.run_spawn_pass(w, p_shrine, sky)
      total_spawned_shrine = total_spawned_shrine + n
      assert_hostile_spawn_invariants(ew_shrine, p_shrine.x, p_shrine.z)
    }
    assert_false(
      ew_shrine.has_nearby_hostile(p_shrine.x, p_shrine.y, p_shrine.z, 13.99),
    )

    // Scenario B: Player standing right outside sanctuary edge (74.5, y, 56.5)
    // Points inside the shrine sanctuary are >= 14 blocks from player, isolating the 18-block sanctuary guard!
    let p_edge = @physics.Player::spawn(w)
    p_edge.x = 74.5
    p_edge.z = 56.5
    p_edge.y = w.spawn_height(74, 56).to_double() + 0.1
    let ew_edge = EntityWorld::new(seed ^ 0xB22DF002UL)
    for _pass in 0..<24 {
      let n = ew_edge.run_spawn_pass(w, p_edge, sky)
      total_spawned_edge = total_spawned_edge + n
      assert_hostile_spawn_invariants(ew_edge, p_edge.x, p_edge.z)
    }
    assert_false(
      ew_edge.has_nearby_hostile(p_edge.x, p_edge.y, p_edge.z, 13.99),
    )

    // Scenario C: Player far from shrine (26.5, y, 26.5), isolating the 14-block player exclusion zone
    let p_wilds = @physics.Player::spawn(w)
    p_wilds.x = 26.5
    p_wilds.z = 26.5
    p_wilds.y = w.spawn_height(26, 26).to_double() + 0.1
    let ew_wilds = EntityWorld::new(seed ^ 0xC33EA003UL)
    for _pass in 0..<24 {
      let n = ew_wilds.run_spawn_pass(w, p_wilds, sky)
      total_spawned_wilds = total_spawned_wilds + n
      assert_hostile_spawn_invariants(ew_wilds, p_wilds.x, p_wilds.z)
    }
    assert_false(
      ew_wilds.has_nearby_hostile(p_wilds.x, p_wilds.y, p_wilds.z, 13.99),
    )
  }

  // Non-vacuity: confirm substantial hostile populations actually spawned in all 3 scenarios
  assert_true(total_spawned_shrine >= 150)
  assert_true(total_spawned_edge >= 150)
  assert_true(total_spawned_wilds >= 150)
}

///|
test "sanctuary helpers: has_nearby_hostile 3D sphere, clear_hostiles_near 2D cylinder & starter sword melee 7" {
  let ew = EntityWorld::new(20261128UL)

  // Empty world has no nearby hostiles
  assert_false(ew.has_nearby_hostile(56.5, 20.0, 56.5, 18.0))
  assert_eq(ew.clear_hostiles_near(56.5, 56.5, 20.0), 0)

  // Passive mobs right on top of the query point NEVER count as hostile
  let wisp_id = ew.spawn_mob(MoonWisp, 56.5, 20.0, 56.5)
  let sheep_id = ew.spawn_mob(GlowSheep, 57.5, 20.0, 56.5)
  assert_true(wisp_id >= 0 && sheep_id >= 0)
  assert_false(ew.has_nearby_hostile(56.5, 20.0, 56.5, 25.0))
  assert_eq(ew.clear_hostiles_near(56.5, 56.5, 25.0), 0)
  assert_eq(ew.mob_count, 2)

  // Exact 3D boundary check for has_nearby_hostile (3-4-5 right triangle -> dist = 5.0)
  let slime_exact = ew.spawn_mob(UmbraSlime, 59.5, 24.0, 56.5)
  assert_true(slime_exact >= 0)
  assert_true(ew.has_nearby_hostile(56.5, 20.0, 56.5, 5.0))
  assert_false(ew.has_nearby_hostile(56.5, 20.0, 56.5, 4.99))

  // Vertical elevation separates 3D has_nearby_hostile from 2D clear_hostiles_near
  let stalker_high = ew.spawn_mob(ShadowStalker, 56.5, 44.0, 60.5)
  assert_true(stalker_high >= 0)
  // 3D dist from (56.5, 20.0, 56.5) to (56.5, 44.0, 60.5) is sqrt(24^2 + 4^2) = sqrt(592) ~ 24.33
  assert_false(ew.has_nearby_hostile(56.5, 20.0, 56.5, 4.99))
  assert_true(ew.has_nearby_hostile(56.5, 20.0, 56.5, 25.0))

  // Hostile on exact 2D boundary (dx = 20.0, dz = 0.0 -> cleared by radius 20.0)
  let stalker_edge = ew.spawn_mob(ShadowStalker, 76.5, 20.0, 56.5)
  // Hostile just outside 2D boundary (dx = 20.5, dz = 0.0 -> preserved by radius 20.0)
  let slime_outside = ew.spawn_mob(UmbraSlime, 77.0, 20.0, 56.5)
  assert_true(stalker_edge >= 0 && slime_outside >= 0)
  assert_eq(ew.mob_count, 6)

  // Clear hostiles within 20.0 blocks (XZ) of shrine center (56.5, 56.5)
  let cleared = ew.clear_hostiles_near(56.5, 56.5, 20.0)
  assert_eq(cleared, 3)
  assert_eq(ew.mob_count, 3)

  // Removed hostiles are None; passive mobs and outside hostile remain intact
  assert_true(ew.mobs[slime_exact] is None)
  assert_true(ew.mobs[stalker_high] is None)
  assert_true(ew.mobs[stalker_edge] is None)
  assert_true(ew.mobs[wisp_id] is Some(_))
  assert_true(ew.mobs[sheep_id] is Some(_))
  assert_true(ew.mobs[slime_outside] is Some(_))

  // Re-checking sanctuary after clear finds zero hostiles within 20.0, but sees outside slime at 20.5
  assert_false(ew.has_nearby_hostile(56.5, 20.0, 56.5, 20.0))
  assert_true(ew.has_nearby_hostile(56.5, 20.0, 56.5, 20.51))
  // Second clear on same radius is idempotent (0 removed)
  assert_eq(ew.clear_hostiles_near(56.5, 56.5, 20.0), 0)
  assert_eq(ew.mob_count, 3)

  // Verify survival starter MoonsteelSword deals exact melee damage 7 against ShadowStalker
  let w = @world.World::generate(42UL)
  let p = @physics.Player::spawn(w)
  p.x = 30.5
  p.y = 31.0
  p.z = 30.5
  p.yaw = 0.0
  p.pitch = 0.0
  let starter = @survival.Inventory::new_survival_starter()
  let ew_combat = EntityWorld::new(77UL)
  let target_id = ew_combat.spawn_mob(ShadowStalker, 30.5, 31.0, 32.5)
  assert_true(target_id >= 0)
  let hp_before = ew_combat.mobs[target_id].unwrap().health
  let (dealt, hint) = ew_combat.player_melee_attack(p, starter.slots[0])
  assert_eq(dealt, 7)
  assert_true(hint is Some(_))
  assert_eq(ew_combat.mobs[target_id].unwrap().health, hp_before - 7)
}
