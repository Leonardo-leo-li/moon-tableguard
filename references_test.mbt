///|
test "orders may repeat a key but cannot drop its leading zeros" {
  let issues = @moon-tableguard.audit_references(
    [["sku"], ["001"], ["001"], ["1"]],
    "sku",
    [["product"], ["001"]],
    "product",
  )
  assert_eq(issues.length(), 1)
  assert_eq(issues[0].code, "UNKNOWN_REFERENCE")
  assert_eq(issues[0].row, 4)
  assert_eq(issues[0].column, 1)
  assert_eq(issues[0].related_row, 0)
}

///|
test "ambiguous references link to the first matching parent only" {
  let issues = @moon-tableguard.audit_references(
    [["sku"], ["A"], ["B"], ["A"]],
    "sku",
    [["sku"], ["unused"], ["A"], ["B"], ["A"], ["A"], ["unused"]],
    "sku",
  )
  assert_eq(issues.length(), 2)
  assert_eq(issues[0].code, "AMBIGUOUS_REFERENCE")
  assert_eq(issues[0].related_row, 3)
  assert_eq(issues[1].row, 4)
  assert_eq(issues[1].related_row, 3)
}

///|
test "missing cell, empty string and unknown reference are distinct" {
  let issues = @moon-tableguard.audit_references(
    [["order", "sku"], ["p"], ["q", ""], ["r", "X"], ["s", " "]],
    "sku",
    [["id", "key"], ["1"], ["2", ""], ["3", " "]],
    "key",
  )
  assert_eq(issues.length(), 3)
  assert_eq(issues[0].code, "MISSING_REFERENCE_CELL")
  assert_eq(issues[1].code, "BLANK_REFERENCE")
  assert_eq(issues[2].code, "UNKNOWN_REFERENCE")
  for i = 0; i < issues.length(); i = i + 1 {
    assert_eq(issues[i].row, i + 2)
    assert_eq(issues[i].column, 2)
  }
}

///|
test "invalid reference headers do not cause cascades" {
  let issues = @moon-tableguard.audit_references(
    [["sku"], ["Z"], ["Z"]],
    "sku",
    [["id", "id"]],
    "id",
  )
  assert_eq(issues.length(), 1)
  assert_eq(issues[0].code, "AMBIGUOUS_PARENT_HEADER")
  assert_eq(issues[0].column, 2)
  let both = @moon-tableguard.audit_references([["x", "x"]], "x", [], "y")
  assert_eq(both.length(), 2)
  assert_eq(both[0].code, "AMBIGUOUS_CHILD_HEADER")
  assert_eq(both[0].column, 2)
  assert_eq(both[1].code, "MISSING_PARENT_HEADER")
  assert_eq(both[1].column, 0)
  let empty = @moon-tableguard.audit_references([], "x", [["id"]], "id")
  assert_eq(empty[0].code, "MISSING_CHILD_HEADER")
}

///|
test "both reference audits use each table's second key occurrence" {
  let child = [["id", "name", "id", "id"], ["1"]]
  let parent = [["kind", "pid", "name", "pid", "pid"], ["2"]]
  let hits = @moon-tableguard.audit_references(child, "id", parent, "pid")
  assert_eq(hits.length(), 2)
  assert_eq(hits[0].code, "AMBIGUOUS_CHILD_HEADER")
  assert_eq(hits[0].column, 3)
  assert_eq(hits[1].code, "AMBIGUOUS_PARENT_HEADER")
  assert_eq(hits[1].column, 4)
  match @moon-tableguard.audit_decimal_references(child, "id", parent, "pid") {
    Ok(_) => fail("ambiguous headers must suppress the join")
    Err(schema) => {
      assert_eq(schema.length(), 2)
      for i = 0; i < 2; i = i + 1 {
        assert_eq(hits[i].row, 1)
        assert_eq(hits[i].related_row, 0)
        assert_eq(schema[i].code, hits[i].code)
        assert_eq(schema[i].column, hits[i].column)
        assert_eq(schema[i].row, 1)
        assert_eq(schema[i].related_row, 0)
      }
    }
  }
}

///|
test "cross-table example with multiline CSV and tab-separated catalog" {
  let csv = "order,sku\n\"two\nlines\",001\nB,1\nC,004\nD,001"
  let tsv = "id\tname\n001\tpen\n004\tpad\n004\tbook"
  match @moon-tableguard.parse_table(csv, ',') {
    Err(reason) => fail(reason)
    Ok(orders) =>
      match @moon-tableguard.parse_table(tsv, '\t') {
        Err(reason) => fail(reason)
        Ok(catalog) => {
          let issues = @moon-tableguard.audit_references(
            orders, "sku", catalog, "id",
          )
          assert_eq(issues.length(), 2)
          assert_eq(issues[0].code, "UNKNOWN_REFERENCE")
          assert_eq(issues[0].row, 3)
          assert_eq(issues[1].code, "AMBIGUOUS_REFERENCE")
          assert_eq(issues[1].row, 4)
          assert_eq(issues[1].related_row, 3)
        }
      }
  }
}
