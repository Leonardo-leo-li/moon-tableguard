///|
test "store scope eliminates false duplicates and detects a missing store" {
  let result = @moon-tableguard.audit_composite(
    [["s", "k"], ["A", "7"], ["B", "7"], ["C", "7"]],
    ["s", "k"],
    [["s", "k"], ["A", "7"], ["B", "7"]],
    ["s", "k"],
  ).unwrap()
  assert_eq(result.parent_keys.length(), 0)
  assert_eq(result.references.length(), 1)
  assert_eq(result.references[0].row, 4)
  assert_eq(result.references[0].code, "UNKNOWN_REFERENCE")
  assert_eq(result.drift.length(), 0)
}

///|
test "three column tuples resist delimiter collisions and different column order" {
  let master = [
    ["id", "zone", "shop"],
    ["7", "A|B", "C"],
    ["7", "A", "B|C"],
    ["007", "A", "B|C"],
    ["7", "A|B", "C"],
  ]
  let child = [
    ["x", "y", "z"],
    ["A|B", "C", "7"],
    ["A", "B|C", "7"],
    ["A", "B|C", "07"],
  ]
  let check = @moon-tableguard.audit_composite(child, ["x", "y", "z"], master, [
    "zone", "shop", "id",
  ]).unwrap()
  assert_eq(check.parent_keys.length(), 1)
  assert_eq(check.parent_keys[0].row, 5)
  assert_eq(check.parent_keys[0].column, 1)
  assert_eq(check.parent_keys[0].related_row, 2)
  assert_eq(check.collisions.length(), 1)
  assert_eq(check.collisions[0].related_row, 3)
  assert_eq(check.references.length(), 2)
  assert_eq(check.references[0].code, "AMBIGUOUS_REFERENCE")
  assert_eq(check.references[0].related_row, 2)
  assert_eq(check.drift.length(), 2)
  assert_eq(check.drift[0].code, "NEW_AMBIGUITY")
  assert_eq(check.drift[0].related_row, 4)
  assert_eq(check.drift[1].code, "FALSE_AMBIGUITY")
  assert_eq(check.drift[1].projected_count, 2)
  assert_eq(master[3][0], "007")
}

///|
test "scope preserves zeros and blank or absent components disable the tuple" {
  let rows = [
    ["s", "k"],
    ["1", "7"],
    ["01", "007"],
    ["", "1"],
    ["A"],
    ["A", ""],
    [" ", "000"],
  ]
  let headers = ["s", "k"]
  let check = @moon-tableguard.audit_composite(rows, headers, rows, headers).unwrap()
  assert_eq(check.collisions.length(), 0)
  assert_eq(check.drift.length(), 0)
  assert_eq(check.parent_keys.length(), 3)
  assert_eq(check.references.length(), 3)
  assert_eq(check.parent_keys[0].column, 1)
  assert_eq(check.parent_keys[1].code, "MISSING_KEY_CELL")
  assert_eq(check.references[1].code, "MISSING_REFERENCE_CELL")
  assert_eq(check.references[2].code, "BLANK_REFERENCE")
  assert_eq(check.references[2].column, 2)
}

///|
test "reject malformed composite key definitions before matching" {
  let rows = [["s", "s", "k"], ["X", "X", "007"]]
  match
    @moon-tableguard.audit_composite(rows, ["s", "s"], rows, ["absent", "k"]) {
    Ok(_) => fail("schema accepted")
    Err(errors) => {
      assert_eq(errors.length(), 3)
      assert_eq(errors[0].code, "AMBIGUOUS_CHILD_HEADER")
      assert_eq(errors[0].column, 2)
      assert_eq(errors[1].code, "REPEATED_CHILD_HEADER")
      assert_eq(errors[2].code, "MISSING_PARENT_HEADER")
    }
  }
  for names in [[], ["a"], ["a", "b", "c"]] {
    match @moon-tableguard.audit_composite(rows, names, rows, ["a", "b"]) {
      Ok(_) => fail("invalid arity")
      Err(errors) => assert_eq(errors[0].code, "INVALID_KEY_ARITY")
    }
  }
}
