///|
// Resolve a column once per table. A schema error suppresses row-level
// findings, since selecting an arbitrary column would lead to false matches.
fn reference_column(
  rows : Array[Array[String]],
  name : String,
  side : String,
  issues : Array[Issue],
) -> Int32 {
  let mut index = -1
  if name != "" && rows.length() > 0 {
    let headers = rows[0]
    for i = 0; i < headers.length(); i = i + 1 {
      if headers[i] == name {
        if index >= 0 {
          issues.push(issue("AMBIGUOUS_" + side + "_HEADER", 1, i + 1, 0))
          return -1
        }
        index = i
      }
    }
  }
  if index < 0 {
    issues.push(issue("MISSING_" + side + "_HEADER", 1, 0, 0))
  }
  index
}

///|
/// Check a many-to-one reference between two tables with header rows.
/// Report ambiguity only for keys that are actually referenced. For a full
/// parent uniqueness check, run audit_table on the parent separately.
/// Diagnostic locations are one-based. Only AMBIGUOUS_REFERENCE carries
/// a related_row, pointing into the parent table. Values remain private.
pub fn audit_references(
  child : Array[Array[String]],
  child_header : String,
  parent : Array[Array[String]],
  parent_header : String,
) -> Array[Issue] {
  let issues : Array[Issue] = []
  let c = reference_column(child, child_header, "CHILD", issues)
  let p = reference_column(parent, parent_header, "PARENT", issues)
  if c < 0 || p < 0 {
    return issues
  }
  let first : Map[String, Int32] = Map::from_array([])
  let ambiguous : Map[String, Bool] = Map::from_array([])
  for r = 1; r < parent.length(); r = r + 1 {
    let cells = parent[r]
    if p >= cells.length() || cells[p] == "" {
      continue
    }
    let key = cells[p]
    if first.contains(key) {
      ambiguous[key] = true
    } else {
      first[key] = r + 1
    }
  }
  for r = 1; r < child.length(); r = r + 1 {
    let cells = child[r]
    if c >= cells.length() {
      issues.push(issue("MISSING_REFERENCE_CELL", r + 1, c + 1, 0))
      continue
    }
    let key = cells[c]
    if key == "" {
      issues.push(issue("BLANK_REFERENCE", r + 1, c + 1, 0))
    } else if !first.contains(key) {
      issues.push(issue("UNKNOWN_REFERENCE", r + 1, c + 1, 0))
    } else if ambiguous.contains(key) {
      issues.push(issue("AMBIGUOUS_REFERENCE", r + 1, c + 1, first[key]))
    }
  }
  issues
}
