///|
// A strict delimited-text parser. Supports quoted fields, doubled quotes,
// multiline fields, CRLF, LF and CR row separators, and trailing empty cells.
// The returned error contains no original cell values.
pub fn parse_table(
  input : String,
  delimiter : Char,
) -> Result[Array[Array[String]], String] {
  if delimiter == '"' || delimiter == '\r' || delimiter == '\n' {
    return Err("invalid delimiter")
  }
  // 0 = beginning of field, 1 = unquoted, 2 = quoted, 3 = after quote
  let mut state = 0
  let rows : Array[Array[String]] = []
  let mut row : Array[String] = []
  let mut field = StringBuilder()
  let mut pending = false
  let mut skip_lf = false
  let mut first_char = true
  for ch in input.iter() {
    if first_char {
      first_char = false
      if ch == '﻿' {
        continue
      }
    }
    if skip_lf {
      skip_lf = false
      if ch == '\n' {
        continue
      }
    }
    if state == 2 {
      if ch == '"' {
        state = 3
      } else {
        field.write_char(ch)
      }
      pending = true
      continue
    }
    if state == 3 && ch == '"' {
      field.write_char('"')
      state = 2
      pending = true
      continue
    }
    if ch == delimiter {
      row.push(field.to_string())
      field = StringBuilder()
      state = 0
      pending = true
      continue
    }
    if ch == '\r' || ch == '\n' {
      row.push(field.to_string())
      rows.push(row)
      row = []
      field = StringBuilder()
      state = 0
      pending = false
      if ch == '\r' {
        skip_lf = true
      }
      continue
    }
    if state == 3 {
      return Err("unexpected character after closing quote")
    }
    if ch == '"' {
      if state != 0 {
        return Err("unexpected quote in unquoted field")
      }
      state = 2
    } else {
      field.write_char(ch)
      state = 1
    }
    pending = true
  }
  if state == 2 {
    return Err("unterminated quoted field")
  }
  if pending {
    row.push(field.to_string())
    rows.push(row)
  }
  Ok(rows)
}

///|
// All locations are one-based logical record and column numbers.
// Column 0 denotes a whole-record or missing-column diagnostic.
// related_row links a duplicate key to its first occurrence, otherwise 0.
// No raw data values appear in diagnostics.
pub(all) struct Issue {
  code : String
  row : Int32
  column : Int32
  related_row : Int32
}

///|
fn issue(
  code : String,
  row : Int32,
  column : Int32,
  related_row : Int32,
) -> Issue {
  { code, row, column, related_row, }
}

///|
// Validate exact, case-sensitive headers and a single optional unique key.
// The first record is the header. Blank means empty text, not whitespace.
// A missing or duplicate key header disables ambiguous key validation;
// structural problems are still reported. Reports are deterministic.
// An ambiguous key points to its second occurrence, even for three or more.
pub fn audit_table(
  rows : Array[Array[String]],
  required_headers : Array[String],
  key_header : String,
) -> Array[Issue] {
  let issues : Array[Issue] = []
  if rows.length() == 0 {
    issues.push(issue("MISSING_HEADER", 1, 0, 0))
    return issues
  }
  let headers = rows[0]
  let first_column : Map[String, Int32] = Map::from_array([])
  let mut key_col = -1
  let mut second_key_col = -1
  for i = 0; i < headers.length(); i = i + 1 {
    let h = headers[i]
    if h == "" {
      issues.push(issue("BLANK_HEADER", 1, i + 1, 0))
    }
    if first_column.contains(h) {
      issues.push(issue("DUPLICATE_HEADER", 1, i + 1, 0))
    } else {
      first_column[h] = i
    }
    if key_header != "" && h == key_header {
      if key_col < 0 {
        key_col = i
      } else if second_key_col < 0 {
        second_key_col = i
      }
    }
  }
  let checked_required : Map[String, Int32] = Map::from_array([])
  for h in required_headers {
    if !checked_required.contains(h) {
      checked_required[h] = 1
      if !first_column.contains(h) {
        issues.push(issue("MISSING_REQUIRED_HEADER", 1, 0, 0))
      }
    }
  }
  if key_header != "" {
    if key_col < 0 {
      issues.push(issue("MISSING_KEY_HEADER", 1, 0, 0))
    } else if second_key_col >= 0 {
      issues.push(issue("AMBIGUOUS_KEY_HEADER", 1, second_key_col + 1, 0))
    }
  }
  let first_key : Map[String, Int32] = Map::from_array([])
  for r = 1; r < rows.length(); r = r + 1 {
    let cells = rows[r]
    if cells.length() != headers.length() {
      issues.push(issue("RAGGED_RECORD", r + 1, 0, 0))
    }
    if key_col < 0 || second_key_col >= 0 || key_col >= cells.length() {
      continue
    }
    let key = cells[key_col]
    if key == "" {
      issues.push(issue("BLANK_KEY", r + 1, key_col + 1, 0))
    } else if first_key.contains(key) {
      issues.push(issue("DUPLICATE_KEY", r + 1, key_col + 1, first_key[key]))
    } else {
      first_key[key] = r + 1
    }
  }
  issues
}
