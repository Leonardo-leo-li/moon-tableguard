///|
/// Match cardinalities for a child record before and after the decimal
/// projection. related_row is the earliest *new* parent match, not just the
/// first member of the bucket. No original or projected ID is returned.
pub(all) struct ReferenceDrift {
  code : String
  row : Int32
  column : Int32
  related_row : Int32
  exact_count : Int32
  projected_count : Int32
}

///|
/// Report only changes made by projecting BOTH key columns to unsigned
/// decimal strings. Use audit_references for the underlying exact errors.
/// An invalid schema returns Err with the same diagnostics as the exact API.
pub fn audit_decimal_references(
  child : Array[Array[String]],
  child_header : String,
  parent : Array[Array[String]],
  parent_header : String,
) -> Result[Array[ReferenceDrift], Array[Issue]] {
  let issues : Array[Issue] = []
  let c = reference_column(child, child_header, "CHILD", issues)
  let p = reference_column(parent, parent_header, "PARENT", issues)
  if c < 0 || p < 0 {
    return Err(issues)
  }
  let exact : Map[String, Int32] = Map::from_array([])
  let total : Map[String, Int32] = Map::from_array([])
  let first : Map[String, Int32] = Map::from_array([])
  let other : Map[String, Int32] = Map::from_array([])
  for r = 1; r < parent.length(); r = r + 1 {
    let cells = parent[r]
    if p >= cells.length() || cells[p] == "" {
      continue
    }
    let key = cells[p]
    let group = decimal_id(key)
    if exact.contains(key) {
      exact[key] = exact[key] + 1
    } else {
      exact[key] = 1
    }
    if first.contains(group) {
      total[group] = total[group] + 1
      if !other.contains(group) && parent[first[group]][p] != key {
        other[group] = r
      }
    } else {
      total[group] = 1
      first[group] = r
    }
  }
  let changes : Array[ReferenceDrift] = []
  for r = 1; r < child.length(); r = r + 1 {
    let cells = child[r]
    if c >= cells.length() || cells[c] == "" {
      continue
    }
    let key = cells[c]
    let group = decimal_id(key)
    if !total.contains(group) {
      continue
    }
    let before = if exact.contains(key) { exact[key] } else { 0 }
    let after = total[group]
    if before == after {
      continue
    }
    // Projection can only add matches. Since a match was added, if the
    // first row was already an exact match the second spelling must exist.
    let anchor = first[group]
    let witness = if parent[anchor][p] == key { other[group] } else { anchor }
    let code = drift_code(before, after)
    changes.push({
      code,
      row: r + 1,
      column: c + 1,
      related_row: witness + 1,
      exact_count: before,
      projected_count: after,
    })
  }
  Ok(changes)
}

///|
fn drift_code(before : Int32, after : Int32) -> String {
  if before == 0 {
    if after == 1 {
      "FALSE_MATCH"
    } else {
      "FALSE_AMBIGUITY"
    }
  } else if before == 1 {
    "NEW_AMBIGUITY"
  } else {
    "EXPANDED_AMBIGUITY"
  }
}
