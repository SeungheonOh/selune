///|
fn count_alpha_classes(rgba : FixedArray[Byte]) -> (Int, Int, Int) {
  let mut opaque_px = 0
  let mut translucent = 0
  let mut transparent = 0
  let pixels = rgba.length() / 4
  for i in 0..<pixels {
    let a = rgba[i * 4 + 3].to_int()
    if a == 255 {
      opaque_px = opaque_px + 1
    } else if a == 0 {
      transparent = transparent + 1
    } else {
      translucent = translucent + 1
    }
  }
  (opaque_px, translucent, transparent)
}

///|
fn rgb_energy(rgba : FixedArray[Byte]) -> Int {
  let mut sum = 0
  let pixels = rgba.length() / 4
  for i in 0..<pixels {
    let base = i * 4
    if rgba[base + 3].to_int() > 0 {
      sum = sum +
        rgba[base].to_int() +
        rgba[base + 1].to_int() +
        rgba[base + 2].to_int()
    }
  }
  sum
}

///|
test "atlas dimensions, exact 262144 byte length, and determinism" {
  assert_eq(TILE_SIZE, 16)
  assert_eq(TILE_PAD, 8)
  assert_eq(TILE_CELL, 32)
  assert_eq(TILES_PER_ROW, 8)
  assert_eq(ATLAS_SIZE, 256)
  assert_eq(TOTAL_TILES, 64)
  assert_eq(TILE_CRACK_BASE, 60)
  assert_eq(ATLAS_BYTE_LEN, 262144)
  assert_eq(TILE_BYTE_LEN, 1024)

  let a1 = synthesize_atlas_rgba()
  let a2 = synthesize_atlas_rgba()
  assert_eq(a1.length(), 262144)
  assert_eq(a2.length(), 262144)

  let c1 = atlas_checksum(a1)
  let c2 = atlas_checksum(a2)
  assert_eq(c1, c2)
  // Bit-for-bit parity with web/atlas.js::buildAtlasPixels() (262,144 bytes)
  assert_eq(c1, 1455401557U)
  for i in 0..<a1.length() {
    assert_eq(a1[i], a2[i])
  }

  // Flipping one byte must alter checksum
  a2[1024] = (a2[1024].to_int() ^ 1).to_byte()
  assert_true(atlas_checksum(a2) != c1)
}

///|
test "hash2d is deterministic and bounded in [0.0, 1.0]" {
  for seed in [101, 707, 2500, 4301] {
    for y in 0..<16 {
      for x in 0..<16 {
        let v1 = hash2d(x, y, seed)
        let v2 = hash2d(x, y, seed)
        assert_eq(v1, v2)
        assert_true(v1 >= 0.0 && v1 <= 1.0)
      }
    }
  }
  assert_true(hash2d(3, 5, 101) != hash2d(3, 5, 202))
  assert_true(hash2d(3, 5, 101) != hash2d(4, 5, 101))
}

///|
test "all solid and reserved tiles have 256 non-empty opaque pixels" {
  let atlas = synthesize_atlas_rgba()
  let solid_tiles : Array[Int] = [
    0, 1, 2, 3, 4, 6, 7, 9, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22,
    23, 24, 25, 26, 27, 28, 30, 32, 33, 34, 36, 37, 38, 39, 40, 43,
  ]
  for tid in solid_tiles {
    let tile = tile_rgba(atlas, tid)
    assert_eq(tile.length(), 1024)
    let (opaque_px, translucent, transparent) = count_alpha_classes(tile)
    assert_eq(opaque_px, 256)
    assert_eq(translucent, 0)
    assert_eq(transparent, 0)
    assert_true(rgb_energy(tile) > 10000)
  }

  // Reserved astral tiles 44..59 are opaque checkerboard patterns
  for tid in 44..<TILE_CRACK_BASE {
    let tile = tile_rgba(atlas, tid)
    assert_eq(tile.length(), 1024)
    let (opaque_px, translucent, transparent) = count_alpha_classes(tile)
    assert_eq(opaque_px, 256)
    assert_eq(translucent, 0)
    assert_eq(transparent, 0)
  }

  // Key themed textures are distinct from one another
  assert_true(
    atlas_checksum(tile_rgba(atlas, 11)) != atlas_checksum(tile_rgba(atlas, 12)),
  )
  assert_true(
    atlas_checksum(tile_rgba(atlas, 6)) != atlas_checksum(tile_rgba(atlas, 33)),
  )
  assert_true(
    atlas_checksum(tile_rgba(atlas, 36)) != atlas_checksum(tile_rgba(atlas, 37)),
  )
  assert_true(
    atlas_checksum(tile_rgba(atlas, 22)) != atlas_checksum(tile_rgba(atlas, 23)),
  )
  assert_true(
    atlas_checksum(tile_rgba(atlas, 9)) != atlas_checksum(tile_rgba(atlas, 14)),
  )
}

///|
test "translucent glass and water tiles preserve semi-transparent alpha" {
  let atlas = synthesize_atlas_rgba()

  // Tile 5: Water (uniform alpha = 196)
  let water = tile_rgba(atlas, 5)
  assert_eq(water.length(), 1024)
  let (w_op, w_tr, w_zero) = count_alpha_classes(water)
  assert_eq(w_op, 0)
  assert_eq(w_tr, 256)
  assert_eq(w_zero, 0)
  for i in 0..<256 {
    assert_eq(water[i * 4 + 3].to_int(), 196)
  }

  // Tile 10: Starlight Glass (rim=236, glint=206, innerRim=108, pane=56)
  let glass = tile_rgba(atlas, 10)
  let (g_op, g_tr, g_zero) = count_alpha_classes(glass)
  assert_eq(g_op, 0)
  assert_eq(g_tr, 256)
  assert_eq(g_zero, 0)
  assert_eq(glass[3].to_int(), 236)
  assert_eq(glass[(1 * 16 + 1) * 4 + 3].to_int(), 108)
  assert_eq(glass[(3 * 16 + 3) * 4 + 3].to_int(), 206)
  assert_eq(glass[(8 * 16 + 8) * 4 + 3].to_int(), 56)

  // HUD icon helper boosts glass minimum alpha to 130
  let glass_icon = tile_icon_rgba(atlas, 10)
  for i in 0..<256 {
    assert_true(glass_icon[i * 4 + 3].to_int() >= 130)
  }
}

///|
test "cutout tiles have both opaque pixels and alpha=0 transparency" {
  let atlas = synthesize_atlas_rgba()
  let cutout_tiles : Array[Int] = [8, 29, 31, 35, 41, 42]
  for tid in cutout_tiles {
    let tile = tile_rgba(atlas, tid)
    assert_eq(tile.length(), 1024)
    let (opaque_px, translucent, transparent) = count_alpha_classes(tile)
    assert_true(opaque_px > 15)
    assert_eq(translucent, 0)
    assert_true(transparent > 15)
    assert_eq(opaque_px + transparent, 256)
    assert_true(rgb_energy(tile) > 2000)
  }
}

///|
test "crack overlay decals (tiles 60..63) grow monotonically across 4 stages" {
  let atlas = synthesize_atlas_rgba()
  let mut prev_visible = 0
  for stage in 0..<4 {
    let tile = tile_rgba(atlas, TILE_CRACK_BASE + stage)
    assert_eq(tile.length(), 1024)
    let mut visible = 0
    let mut transparent = 0
    for i in 0..<256 {
      let a = tile[i * 4 + 3].to_int()
      if a > 100 {
        visible = visible + 1
      } else {
        transparent = transparent + 1
      }
    }
    assert_true(visible >= 10)
    assert_true(transparent >= 10)
    assert_true(visible > prev_visible)
    prev_visible = visible
  }
}

///|
test "tile_rgba clamps out-of-range IDs and gutters clamp or wrap properly" {
  let atlas = synthesize_atlas_rgba()
  assert_eq(
    atlas_checksum(tile_rgba(atlas, -5)),
    atlas_checksum(tile_rgba(atlas, 0)),
  )
  assert_eq(
    atlas_checksum(tile_rgba(atlas, 99)),
    atlas_checksum(tile_rgba(atlas, 63)),
  )

  // Tile 0 (Grass Top): left gutter (cx=0, cy=8) clamps to tile pixel (0, 0)
  let g_src = (8 * ATLAS_SIZE + 8) * 4
  let g_dst = (8 * ATLAS_SIZE + 0) * 4
  assert_eq(atlas[g_dst], atlas[g_src])
  assert_eq(atlas[g_dst + 1], atlas[g_src + 1])
  assert_eq(atlas[g_dst + 2], atlas[g_src + 2])
  assert_eq(atlas[g_dst + 3], atlas[g_src + 3])

  // Tile 5 (Water, col=5, row=0): gutter wraps modulo 16 (cx=7 wraps to sx=15)
  let cell_x = 5 * TILE_CELL
  let w_src = (TILE_PAD * ATLAS_SIZE + (cell_x + TILE_PAD + 15)) * 4
  let w_dst = (TILE_PAD * ATLAS_SIZE + (cell_x + 7)) * 4
  assert_eq(atlas[w_dst], atlas[w_src])
  assert_eq(atlas[w_dst + 1], atlas[w_src + 1])
  assert_eq(atlas[w_dst + 2], atlas[w_src + 2])
  assert_eq(atlas[w_dst + 3], atlas[w_src + 3])
}

///|
test "procedural tool and item sprites produce deterministic non-empty 16x16 RGBA" {
  let tool_ids : Array[String] = [
    "wood_pickaxe", "stone_pickaxe", "moonsteel_pickaxe", "silverfire_pickaxe",
    "wood_axe", "stone_axe", "moonsteel_axe", "silverfire_axe",
    "wood_shovel", "stone_shovel", "moonsteel_shovel", "silverfire_shovel",
    "wood_sword", "stone_sword", "moonsteel_sword", "silverfire_sword",
    "stick", "iron_ingot", "moonsteel_ingot", "silverfire_ingot",
    "coal", "raw_iron", "raw_moonsteel", "tears_shard", "wisp_essence",
    "raw_glow_mutton", "glow_mutton", "moonberry", "baked_starroot",
    "slime_gel", "bone", "mystery_rune",
  ]
  for id in tool_ids {
    let s1 = synthesize_item_sprite_rgba(id)
    let s2 = synthesize_item_sprite_rgba(id)
    assert_eq(s1.length(), 1024)
    assert_eq(atlas_checksum(s1), atlas_checksum(s2))
    let (opaque_px, translucent, transparent) = count_alpha_classes(s1)
    assert_true(opaque_px >= 10)
    assert_eq(translucent, 0)
    assert_true(transparent >= 100)
    assert_true(rgb_energy(s1) > 1500)
  }

  assert_true(
    atlas_checksum(synthesize_item_sprite_rgba("wood_pickaxe")) !=
    atlas_checksum(synthesize_item_sprite_rgba("silverfire_pickaxe")),
  )
  assert_true(
    atlas_checksum(synthesize_item_sprite_rgba("raw_glow_mutton")) !=
    atlas_checksum(synthesize_item_sprite_rgba("glow_mutton")),
  )
  assert_true(
    atlas_checksum(synthesize_item_sprite_rgba("raw_glow_mutton")) !=
    atlas_checksum(synthesize_item_sprite_rgba("raw_iron")),
  )

  let atlas = synthesize_atlas_rgba()
  assert_eq(
    atlas_checksum(item_icon_rgba(atlas, 11, -1, false, false, "tears_crystal")),
    atlas_checksum(tile_icon_rgba(atlas, 12)),
  )
  assert_eq(
    atlas_checksum(
      item_icon_rgba(atlas, 0, -1, true, false, "silverfire_sword"),
    ),
    atlas_checksum(synthesize_item_sprite_rgba("silverfire_sword")),
  )
}

///|
test "block_display_name, hotbar_items, face metadata, and particle colors" {
  for id in 0..<32 {
    let name = block_display_name(id)
    assert_true(name.length() > 0)
    assert_true(!name.has_prefix("Block#"))
  }
  assert_eq(block_display_name(0), "Air")
  assert_eq(block_display_name(1), "Grass")
  assert_eq(block_display_name(6), "Moonwood Log")
  assert_eq(block_display_name(8), "Moon Marble")
  assert_eq(block_display_name(9), "Starlight Glass")
  assert_eq(block_display_name(10), "Silverfire Lantern")
  assert_eq(block_display_name(11), "Tears Crystal")
  assert_eq(block_display_name(18), "Moonstone Crafting Table")
  assert_eq(block_display_name(19), "Silverfire Furnace")
  assert_eq(block_display_name(24), "Silverpine Log")
  assert_eq(block_display_name(26), "Canyon Sandstone")
  assert_eq(block_display_name(29), "Moonflower")
  assert_eq(block_display_name(31), "Glow Wool")
  assert_eq(block_display_name(99), "Block#99")
  assert_eq(block_display_name(-1), "Block#-1")

  let hotbar = hotbar_items()
  assert_eq(hotbar.length(), 9)
  for i in 0..<hotbar.length() {
    assert_eq(hotbar[i].slot, i)
    assert_eq(hotbar[i].name, block_display_name(hotbar[i].block_id))
  }

  for id in 1..<=31 {
    let meta = block_face_meta(id)
    assert_true(meta.top >= 0 && meta.top <= 43)
    assert_true(meta.side >= 0 && meta.side <= 43)
    assert_true(meta.bottom >= 0 && meta.bottom <= 43)
    let (r, g, b) = block_particle_rgb(id)
    assert_true(r >= 0.0 && r <= 1.0)
    assert_true(g >= 0.0 && g <= 1.0)
    assert_true(b >= 0.0 && b <= 1.0)
  }
  assert_true(block_face_meta(5).translucent)
  assert_true(block_face_meta(9).translucent)
  assert_true(block_face_meta(7).cutout)
  assert_true(block_face_meta(21).cutout)
  assert_true(block_face_meta(29).cutout)
  assert_eq(block_face_meta(10).emissive, 1.0)
}
