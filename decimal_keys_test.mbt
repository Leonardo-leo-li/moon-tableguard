///|
test "decimal preview reports new spellings once, separately from duplicates" {
  let table = [
    ["line", "sku"],
    ["a", "001"],
    ["b", "001"],
    ["c", "1"],
    ["d", "01"],
    ["e", "1"],
    ["f", "01"],
  ]
  let hits = @moon-tableguard.audit_decimal_collisions(table, "sku")
  assert_eq(hits.length(), 2)
  for i = 0; i < hits.length(); i = i + 1 {
    assert_eq(hits[i].code, "DECIMAL_KEY_COLLISION")
    assert_eq(hits[i].row, i + 4)
    assert_eq(hits[i].column, 2)
    assert_eq(hits[i].related_row, 2)
  }
  assert_eq(table[1][1], "001")
  let exact = @moon-tableguard.audit_table(table, ["sku"], "sku")
  assert_eq(exact.length(), 3)
  assert_eq(exact[0].code, "DUPLICATE_KEY")
  assert_eq(exact[1].related_row, 4)
}

///|
test "decimal preview is exact for huge numbers and the all-zero family" {
  let huge = "987654321098765432109876543210987654321"
  let hits = @moon-tableguard.audit_decimal_collisions(
    [
      ["id"],
      ["000"],
      ["0"],
      ["00"],
      ["00" + huge],
      [huge],
      ["987654321098765432109876543210987654322"],
    ],
    "id",
  )
  assert_eq(hits.length(), 3)
  assert_eq(hits[0].related_row, 2)
  assert_eq(hits[1].related_row, 2)
  assert_eq(hits[2].row, 6)
  assert_eq(hits[2].related_row, 5)
}

///|
test "decimal preview leaves non-ASCII digits, signs, suffixes and blanks alone" {
  let hits = @moon-tableguard.audit_decimal_collisions(
    [
      ["id"],
      ["1"],
      [" 01"],
      ["01 "],
      ["-01"],
      ["+01"],
      ["01.0"],
      ["01e0"],
      ["0０1"],
      ["０１"],
      ["٠١"],
      ["0A"],
      ["A"],
      [""],
      [],
      ["0"],
      ["00 1"],
      ["01\n"],
      ["1\n"],
    ],
    "id",
  )
  assert_eq(hits.length(), 0)
}

///|
test "decimal preview rejects missing or ambiguous key headers before reading rows" {
  let a = @moon-tableguard.audit_decimal_collisions([], "x")
  assert_eq(a.length(), 1)
  assert_eq(a[0].code, "MISSING_KEY_HEADER")
  let b = @moon-tableguard.audit_decimal_collisions(
    [["id", "id"], ["01", "1"], ["1", "01"]],
    "id",
  )
  assert_eq(b.length(), 1)
  assert_eq(b[0].code, "AMBIGUOUS_KEY_HEADER")
  assert_eq(b[0].column, 2)
}

///|
test "decimal preview uses logical records even with quoted newlines" {
  match
    @moon-tableguard.parse_table(
      "note,sku\r\n\"red\r\nblue\",003\r\nshort\r\norange,3", ',',
    ) {
    Err(reason) => fail(reason)
    Ok(rows) => {
      let hits = @moon-tableguard.audit_decimal_collisions(rows, "sku")
      assert_eq(hits.length(), 1)
      assert_eq(hits[0].row, 4)
      assert_eq(hits[0].related_row, 2)
      assert_eq(hits[0].column, 2)
    }
  }
}
