///|
/// SelûneCraft Formal Z3-Proved Telemetry Ring Buffer & Percentile Kernel.
///
/// Pure integer arithmetic (zero imports) verified live via `moon prove`
/// (Why3 + Z3 SMT). Proves 120-sample rolling ring buffer index wrap `[0..119]`,
/// count monotonicity (`0 <= count <= 120`), chronological slot mapping, and
/// percentile rank ordering (`0 <= idx50 <= idx95 <= idx99 < count`).

///|
/// Advances ring buffer head index by 1 with wrap-around in `[0, 119]`.
pub fn ring_next_head(head : Int) -> Int where {
  proof_require: 0 <= head && head < 120,
  proof_ensure: res => 0 <= res &&
    res < 120 &&
    (if head == 119 { res == 0 } else { res == head + 1 }),
} {
  if head + 1 >= 120 {
    0
  } else {
    head + 1
  }
}

///|
/// Computes the physical slot of the most recently written sample in `[0, 119]`.
pub fn ring_last_index(head : Int) -> Int where {
  proof_require: 0 <= head && head < 120,
  proof_ensure: res => 0 <= res &&
    res < 120 &&
    (if head == 0 { res == 119 } else { res == head - 1 }),
} {
  if head == 0 {
    119
  } else {
    head - 1
  }
}

///|
/// Advances `(head, count)` for one sample push into the 120-slot ring buffer,
/// proving head wrap-around in `[0, 119]` and monotonic bounded count
/// (`0 <= count <= next_count <= 120`).
pub fn ring_push_state(head : Int, count : Int) -> (Int, Int) where {
  proof_require: 0 <= head && head < 120 && 0 <= count && count <= 120,
  proof_ensure: res => match res {
    (next_head, next_count) =>
      0 <= next_head &&
      next_head < 120 &&
      0 <= next_count &&
      next_count <= 120 &&
      next_count >= count &&
      next_count <= count + 1 &&
      (if count < 120 { next_count == count + 1 } else { next_count == 120 }) &&
      (if head == 119 { next_head == 0 } else { next_head == head + 1 })
  },
} {
  let next_head = ring_next_head(head)
  let next_count = if count < 120 { count + 1 } else { 120 }
  (next_head, next_count)
}

///|
/// Maps chronological sample offset `offset` (`0 <= offset < count`) to its
/// physical ring buffer slot in `[0, 119]`.
pub fn ring_ordered_slot(head : Int, count : Int, offset : Int) -> Int where {
  proof_require: 0 <= head &&
    head < 120 &&
    1 <= count &&
    count <= 120 &&
    0 <= offset &&
    offset < count,
  proof_ensure: res => 0 <= res &&
    res < 120 &&
    (if count < 120 { res == offset } else { true }),
} {
  let start = if count < 120 { 0 } else { head }
  let raw = start + offset
  if raw >= 120 {
    raw - 120
  } else {
    raw
  }
}

///|
/// Computes percentile rank index `min(count - 1, floor(pct * count / 100))`
/// strictly in `[0, count - 1]` for any `1 <= count <= 120` and `0 <= pct <= 100`.
pub fn percentile_rank_index(count : Int, pct : Int) -> Int where {
  proof_require: 1 <= count && count <= 120 && 0 <= pct && pct <= 100,
  proof_ensure: res => 0 <= res &&
    res < count &&
    (if pct == 0 { res == 0 } else { true }) &&
    (if pct == 100 { res == count - 1 } else { true }) &&
    (if pct * count / 100 >= count {
      res == count - 1
    } else {
      res == pct * count / 100
    }),
} {
  let raw = pct * count / 100
  if raw >= count {
    count - 1
  } else {
    raw
  }
}

///|
/// Computes `(idx50, idx95, idx99)` for a non-empty ring buffer of `count`
/// samples (`1 <= count <= 120`), proving strict percentile rank ordering:
/// `0 <= idx50 <= idx95 <= idx99 < count`.
pub fn percentile_rank_triple(count : Int) -> (Int, Int, Int) where {
  proof_require: 1 <= count && count <= 120,
  proof_ensure: res => match res {
    (idx50, idx95, idx99) =>
      0 <= idx50 && idx50 <= idx95 && idx95 <= idx99 && idx99 < count
  },
} {
  let idx50 = percentile_rank_index(count, 50)
  let idx95 = percentile_rank_index(count, 95)
  let idx99 = percentile_rank_index(count, 99)
  (idx50, idx95, idx99)
}
