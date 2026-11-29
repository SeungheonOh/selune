///|
test "biome stress: 10 distinct seeds have all 3 biomes, Moonmeadow shrine, deterministic hashes & snow strictly y > 38" {
  // Verify canonical biome display names
  assert_eq(Biome::Moonmeadow.name(), "Moonmeadow")
  assert_eq(Biome::SilverpineHighlands.name(), "Silverpine Highlands")
  assert_eq(Biome::StarlightCanyon.name(), "Starlight Canyon")

  let seeds : Array[UInt64] = [
    1UL,
    7UL,
    42UL,
    1337UL,
    9001UL,
    20261128UL,
    314159265UL,
    9999999999UL,
    0xCAFEBABEUL,
    0xDEADBEEF12345678UL,
  ]
  assert_eq(seeds.length(), 10)

  let hashes : Array[UInt64] = []
  let mut total_snow_blocks = 0

  for seed in seeds {
    // 100% deterministic world generation across repeated calls
    let w1 = World::generate(seed)
    let w2 = World::generate(seed)
    let h1 = w1.world_hash()
    let h2 = w2.world_hash()
    assert_eq(h1, h2)

    // Ensure every distinct seed produces a distinct world hash
    for prev in hashes {
      assert_true(h1 != prev)
    }
    hashes.push(h1)

    // Moonstone Shrine center (56, 67), spawn plaza (56, 56), and landmark midpoint (56, 59)
    // must always stay in Moonmeadow, with safe dry spawn ground
    assert_eq(biome_at(seed, 56, 56), Moonmeadow)
    assert_eq(biome_at(seed, 56, 59), Moonmeadow)
    assert_eq(biome_at(seed, 56, 67), Moonmeadow)
    for dz in -2..<=2 {
      for dx in -2..<=2 {
        assert_eq(biome_at(seed, 56 + dx, 56 + dz), Moonmeadow)
      }
    }
    let sy = w1.spawn_height(56, 56)
    assert_true(sy > WATER_LEVEL)
    assert_true(sy < WORLD_H - 2)
    assert_true(block_is_solid(w1.get_block(56, sy - 1, 56)))
    assert_eq(w1.get_block(56, sy, 56), BLOCK_AIR)
    assert_eq(w1.get_block(56, sy + 1, 56), BLOCK_AIR)

    // Scan every column and every voxel in the 112x48x112 world
    let mut meadow_cols = 0
    let mut highland_cols = 0
    let mut canyon_cols = 0
    let mut seed_snow = 0
    let mut shrine_marble = 0

    for z in 0..<WORLD_D {
      for x in 0..<WORLD_W {
        let b = biome_at(seed, x, z)
        match b {
          Moonmeadow => meadow_cols = meadow_cols + 1
          SilverpineHighlands => highland_cols = highland_cols + 1
          StarlightCanyon => canyon_cols = canyon_cols + 1
        }
        // Bedrock floor invariant
        assert_eq(w1.get_block(x, 0, z), BLOCK_BEDROCK)
        for y in 1..<WORLD_H {
          let blk = w1.get_block(x, y, z)
          if blk == BLOCK_SNOW {
            // Snow caps strictly obey y > 38 and belong to Silverpine Highlands
            assert_true(y > 38)
            assert_eq(b, SilverpineHighlands)
            seed_snow = seed_snow + 1
          }
          if x >= 52 && x <= 60 && z >= 63 && z <= 71 && blk == BLOCK_MARBLE {
            shrine_marble = shrine_marble + 1
          }
        }
      }
    }

    // All 3 biomes must meaningfully appear on every seed
    assert_eq(meadow_cols + highland_cols + canyon_cols, WORLD_W * WORLD_D)
    assert_true(meadow_cols > 500)
    assert_true(highland_cols > 200)
    assert_true(canyon_cols > 200)
    // Moonstone Shrine architecture is present
    assert_true(shrine_marble > 40)
    total_snow_blocks = total_snow_blocks + seed_snow
  }

  // Non-vacuity: snow caps actually generate across the 10-seed stress sweep
  assert_true(total_snow_blocks > 0)
}
