///|
// Model a single import policy: treat a nonempty string of ASCII digits as
// an unsigned decimal identifier. No integer or floating-point conversion.
// The exact bytes of non-digit identifiers are significant.
fn decimal_id(key : String) -> String {
  // Only strings beginning with zero can be shortened.
  if !key.has_prefix("0") {
    return key
  }
  let mut leading = true
  let digits = StringBuilder()
  for ch in key.iter() {
    if ch < '0' || ch > '9' {
      return key
    }
    if leading && ch == '0' {
      continue
    }
    leading = false
    digits.write_char(ch)
  }
  if leading {
    "0"
  } else {
    digits.to_string()
  }
}

///|
/// Preview collisions if an importer discards leading zeros in ASCII decimal
/// IDs. Report one DECIMAL_KEY_COLLISION for each new spelling after the
/// first, linked to the first record in the group. Exact duplicates, blanks
/// and short rows are handled by audit_table. The input is never changed.
pub fn audit_decimal_collisions(
  rows : Array[Array[String]],
  key_header : String,
) -> Array[Issue] {
  let issues : Array[Issue] = []
  let column = reference_column(rows, key_header, "KEY", issues)
  if column < 0 {
    return issues
  }
  let seen : Map[String, Bool] = Map::from_array([])
  let first : Map[String, Int32] = Map::from_array([])
  for i = 1; i < rows.length(); i = i + 1 {
    let cells = rows[i]
    if column >= cells.length() {
      continue
    }
    let key = cells[column]
    if key == "" || seen.contains(key) {
      continue
    }
    seen[key] = true
    let projected = decimal_id(key)
    if first.contains(projected) {
      issues.push(
        issue("DECIMAL_KEY_COLLISION", i + 1, column + 1, first[projected]),
      )
    } else {
      first[projected] = i + 1
    }
  }
  issues
}
