///|
test "plain rows, exact widths and trailing empty cells" {
  match @moon-tableguard.parse_table("id,name,extra\n001,A,\n002,B,x\n", ',') {
    Ok(rows) => {
      assert_eq(rows.length(), 3)
      assert_eq(rows[1][0], "001")
      assert_eq(rows[1][2], "")
      assert_eq(
        @moon-tableguard.audit_table(rows, ["id", "name"], "id").length(),
        0,
      )
    }
    Err(e) => fail(e)
  }
}

///|
test "RFC-style quotes, doubled quotes and multiline values" {
  match
    @moon-tableguard.parse_table(
      "id,note\r\n1,\"a,b\"\r\n2,\"a\"\"b\n中\"\r\n", ',',
    ) {
    Ok(rows) => {
      assert_eq(rows.length(), 3)
      assert_eq(rows[1][1], "a,b")
      assert_eq(rows[2][1], "a\"b\n中")
    }
    Err(e) => fail(e)
  }
}

///|
test "tsv and CR-only separators" {
  match @moon-tableguard.parse_table("id\tname\rA\t甲\rB\t乙", '\t') {
    Ok(rows) => {
      assert_eq(rows.length(), 3)
      assert_eq(rows[2][1], "乙")
    }
    Err(e) => fail(e)
  }
}

///|
test "empty input and blank lines" {
  match @moon-tableguard.parse_table("", ',') {
    Ok(rows) => assert_eq(rows.length(), 0)
    Err(e) => fail(e)
  }
  match @moon-tableguard.parse_table("\n\n", ',') {
    Ok(rows) => {
      assert_eq(rows.length(), 2)
      assert_eq(rows[0][0], "")
    }
    Err(e) => fail(e)
  }
}

///|
test "bom and empty last field without final newline" {
  match @moon-tableguard.parse_table("﻿id,name\n1,", ',') {
    Ok(rows) => {
      assert_eq(rows[0][0], "id")
      assert_eq(rows[1][1], "")
    }
    Err(e) => fail(e)
  }
}

///|
test "invalid quotation is rejected" {
  match @moon-tableguard.parse_table("a,b\n1,\"not closed", ',') {
    Err(e) => assert_eq(e, "unterminated quoted field")
    Ok(_) => fail("expected failure")
  }
  match @moon-tableguard.parse_table("a,b\n1,a\"b", ',') {
    Err(e) => assert_eq(e, "unexpected quote in unquoted field")
    Ok(_) => fail("expected failure")
  }
  match @moon-tableguard.parse_table("a,b\n1,\"a\"b", ',') {
    Err(e) => assert_eq(e, "unexpected character after closing quote")
    Ok(_) => fail("expected failure")
  }
}

///|
test "row length, missing key, duplicate key and first record link" {
  let rows = [["id", "name"], ["01", "A"], ["01", "B"], ["", "C"], ["02"]]
  let issues = @moon-tableguard.audit_table(rows, ["id", "name"], "id")
  assert_eq(issues.length(), 3)
  assert_eq(issues[0].code, "DUPLICATE_KEY")
  assert_eq(issues[0].row, 3)
  assert_eq(issues[0].related_row, 2)
  assert_eq(issues[1].code, "BLANK_KEY")
  assert_eq(issues[2].code, "RAGGED_RECORD")
}

///|
test "missing and ambiguous headers" {
  let issues = @moon-tableguard.audit_table(
    [["id", "id", ""], ["1", "2", ""]],
    ["id", "name"],
    "id",
  )
  assert_eq(issues.length(), 4)
  assert_eq(issues[0].code, "DUPLICATE_HEADER")
  assert_eq(issues[0].column, 2)
  assert_eq(issues[1].code, "BLANK_HEADER")
  assert_eq(issues[1].column, 3)
  assert_eq(issues[2].code, "MISSING_REQUIRED_HEADER")
  assert_eq(issues[2].column, 0)
  assert_eq(issues[3].code, "AMBIGUOUS_KEY_HEADER")
  assert_eq(issues[3].column, 2)
}

///|
test "second occurrence is stable for separated and triplicated key headers" {
  let rows = [
    ["note", "id", "price", "id", "id"],
    ["", "", "", "", ""],
    ["short"],
  ]
  let hits = @moon-tableguard.audit_table(rows, ["id"], "id")
  assert_eq(hits.length(), 4)
  assert_eq(hits[0].code, "DUPLICATE_HEADER")
  assert_eq(hits[0].column, 4)
  assert_eq(hits[1].code, "DUPLICATE_HEADER")
  assert_eq(hits[1].column, 5)
  assert_eq(hits[2].code, "AMBIGUOUS_KEY_HEADER")
  assert_eq(hits[2].column, 4)
  assert_eq(hits[3].code, "RAGGED_RECORD")
  assert_eq(hits[3].row, 3)
  assert_eq(hits[3].column, 0)
  for i = 0; i < 3; i = i + 1 {
    assert_eq(hits[i].row, 1)
    assert_eq(hits[i].related_row, 0)
  }
  let collisions = @moon-tableguard.audit_decimal_collisions(rows, "id")
  assert_eq(collisions.length(), 1)
  assert_eq(collisions[0].code, hits[2].code)
  assert_eq(collisions[0].column, hits[2].column)
}

///|
test "each absent required header has a separate location-free finding" {
  let hits = @moon-tableguard.audit_table(
    [["id"], ["1"]],
    ["x", "y", "x", "id"],
    "id",
  )
  assert_eq(hits.length(), 2)
  for hit in hits {
    assert_eq(hit.code, "MISSING_REQUIRED_HEADER")
    assert_eq(hit.row, 1)
    assert_eq(hit.column, 0)
    assert_eq(hit.related_row, 0)
  }
}

///|
test "empty table and disabled unique key" {
  let issues = @moon-tableguard.audit_table([], ["id"], "id")
  assert_eq(issues[0].code, "MISSING_HEADER")
  assert_eq(
    @moon-tableguard.audit_table([["x"], ["same"], ["same"]], [], "").length(),
    0,
  )
}

///|
test "privacy and leading zeros" {
  let rows = [["id"], ["01"], ["1"], ["01"]]
  let issues = @moon-tableguard.audit_table(rows, [], "id")
  assert_eq(issues.length(), 1)
  assert_eq(issues[0].row, 4)
  assert_eq(issues[0].related_row, 2)
}
