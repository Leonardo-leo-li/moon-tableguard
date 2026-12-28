///|
/// Exact and projected checks on one ordered, multi-column relationship.
/// Issues never carry cell or header text. Structural checks are separate.
pub(all) struct CompositeAudit {
  parent_keys : Array[Issue]
  references : Array[Issue]
  collisions : Array[Issue]
  drift : Array[ReferenceDrift]
}

///|
fn tuple_columns(
  rows : Array[Array[String]],
  names : Array[String],
  side : String,
  problems : Array[Issue],
) -> Array[Int32] {
  let columns = []
  let seen : Map[String, Bool] = Map::from_array([])
  for name in names {
    if seen.contains(name) {
      problems.push(issue("REPEATED_" + side + "_HEADER", 1, 0, 0))
      continue
    }
    seen[name] = true
    columns.push(reference_column(rows, name, side, problems))
  }
  columns
}

///|
// Scope components are length-prefixed. The remaining suffix is the entire
// final identifier. With fixed arity, no data-dependent delimiter can collide.
fn tuple_keys(
  cells : Array[String],
  columns : Array[Int32],
  row : Int32,
  parent : Bool,
  problems : Array[Issue],
) -> (String, String)? {
  let prefix = StringBuilder()
  for i, col in columns {
    if col >= cells.length() {
      let code = if parent {
        "MISSING_KEY_CELL"
      } else {
        "MISSING_REFERENCE_CELL"
      }
      problems.push(issue(code, row, col + 1, 0))
      return None
    }
    let value = cells[col]
    if value == "" {
      let code = if parent { "BLANK_KEY" } else { "BLANK_REFERENCE" }
      problems.push(issue(code, row, col + 1, 0))
      return None
    }
    if i == columns.length() - 1 {
      let scope = prefix.to_string()
      return Some((scope + value, scope + decimal_id(value)))
    }
    let size = value.length()
    prefix.write_string("\{size}:")
    prefix.write_string(value)
  }
  None
}

///|
priv struct TupleGroup {
  first : Int32
  first_key : String
  mut other : Int32
  mut total : Int32
}

///|
/// Match each child key against parent keys. Both header lists must have
/// equal length >= 2. The final component alone participates in the optional
/// decimal projection. Every other component is compared exactly throughout.
/// Run audit_table(rows, [], "") separately for general structure checks.
pub fn audit_composite(
  child : Array[Array[String]],
  child_headers : Array[String],
  parent : Array[Array[String]],
  parent_headers : Array[String],
) -> Result[CompositeAudit, Array[Issue]] {
  if child_headers.length() < 2 ||
    child_headers.length() != parent_headers.length() {
    return Err([issue("INVALID_KEY_ARITY", 1, 0, 0)])
  }
  let schema = []
  let cc = tuple_columns(child, child_headers, "CHILD", schema)
  let pc = tuple_columns(parent, parent_headers, "PARENT", schema)
  if !schema.is_empty() {
    return Err(schema)
  }
  let parent_keys = []
  let references = []
  let collisions = []
  let drift = []
  let pcol = pc[pc.length() - 1] + 1
  let ccol = cc[cc.length() - 1] + 1
  let exact : Map[String, (Int32, Int32)] = Map::from_array([])
  let groups : Map[String, TupleGroup] = Map::from_array([])
  for i = 1; i < parent.length(); i = i + 1 {
    let row = i + 1
    guard tuple_keys(parent[i], pc, row, true, parent_keys)
      is Some((key, projected)) else {
      continue
    }
    let fresh = !exact.contains(key)
    if fresh {
      exact[key] = (row, 1)
    } else {
      let (witness, count) = exact[key]
      exact[key] = (witness, count + 1)
      parent_keys.push(issue("DUPLICATE_KEY", row, pcol, witness))
    }
    match groups.get(projected) {
      None =>
        groups[projected] = { first: row, first_key: key, other: 0, total: 1, }
      Some(group) => {
        group.total += 1
        if fresh {
          collisions.push(
            issue("DECIMAL_KEY_COLLISION", row, pcol, group.first),
          )
          if group.other == 0 {
            group.other = row
          }
        }
      }
    }
  }
  for i = 1; i < child.length(); i = i + 1 {
    let row = i + 1
    guard tuple_keys(child[i], cc, row, false, references)
      is Some((key, projected)) else {
      continue
    }
    let before = match exact.get(key) {
      None => {
        references.push(issue("UNKNOWN_REFERENCE", row, ccol, 0))
        0
      }
      Some((first, count)) => {
        if count > 1 {
          references.push(issue("AMBIGUOUS_REFERENCE", row, ccol, first))
        }
        count
      }
    }
    guard groups.get(projected) is Some(group) else { continue }
    if before == group.total {
      continue
    }
    let related = if key == group.first_key { group.other } else { group.first }
    drift.push({
      code: drift_code(before, group.total),
      row,
      column: ccol,
      related_row: related,
      exact_count: before,
      projected_count: group.total,
    })
  }
  Ok({ parent_keys, references, collisions, drift, })
}
