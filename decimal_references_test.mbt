///|
test "decimal drift covers all four transitions with a new parent witness" {
  let orders = [
    ["order", "sku"],
    ["a", "7"],
    ["b", "0009"],
    ["c", "9"],
    ["d", "09"],
    ["e", "007"],
    ["f", "9"],
  ]
  let products = [["id"], ["09"], ["09"], ["9"], ["007"]]
  match
    @moon-tableguard.audit_decimal_references(orders, "sku", products, "id") {
    Err(_) => fail("valid headers")
    Ok(changes) => {
      assert_eq(changes.length(), 5)
      let codes = [
        "FALSE_MATCH", "FALSE_AMBIGUITY", "NEW_AMBIGUITY", "EXPANDED_AMBIGUITY",
        "NEW_AMBIGUITY",
      ]
      let expected_rows = [2, 3, 4, 5, 7]
      let before = [0, 0, 1, 2, 1]
      let after = [1, 3, 3, 3, 3]
      let witness = [5, 2, 2, 4, 2]
      for i = 0; i < changes.length(); i = i + 1 {
        let item = changes[i]
        assert_eq(item.code, codes[i])
        assert_eq(item.row, expected_rows[i])
        assert_eq(item.column, 2)
        assert_eq(item.exact_count, before[i])
        assert_eq(item.projected_count, after[i])
        assert_eq(item.related_row, witness[i])
      }
      assert_eq(orders[1][1], "7")
      assert_eq(products[4][0], "007")
    }
  }
}

///|
test "decimal drift ignores unchanged errors and never matches absent cells" {
  let orders = [["x"], [], [""], ["7"], ["08"], ["1"], [" 1"], ["１"]]
  let products = [
    ["a", "id"],
    ["b"],
    ["c", ""],
    ["d", "7"],
    ["e", "7"],
    ["f", "8 "],
  ]
  match @moon-tableguard.audit_decimal_references(orders, "x", products, "id") {
    Err(_) => fail("valid headers")
    Ok(changes) => assert_eq(changes.length(), 0)
  }
  let base = @moon-tableguard.audit_references(orders, "x", products, "id")
  assert_eq(base.length(), 7)
  assert_eq(base[2].code, "AMBIGUOUS_REFERENCE")
}

///|
test "decimal drift handles zeros and long identifiers without numeric rounding" {
  let long_id = "12345678901234567890123456789012345678901234567890"
  let orders = [["k"], ["00"], [long_id], [long_id + "1"]]
  let products = [["id"], ["0"], ["000"], ["00" + long_id]]
  match @moon-tableguard.audit_decimal_references(orders, "k", products, "id") {
    Err(_) => fail("valid headers")
    Ok(changes) => {
      assert_eq(changes.length(), 2)
      assert_eq(changes[0].code, "FALSE_AMBIGUITY")
      assert_eq(changes[0].projected_count, 2)
      assert_eq(changes[1].code, "FALSE_MATCH")
      assert_eq(changes[1].related_row, 4)
    }
  }
}

///|
test "decimal drift surfaces both schema errors without guessing columns" {
  match
    @moon-tableguard.audit_decimal_references(
      [["a", "a"], ["1", "2"]],
      "a",
      [["b"]],
      "id",
    ) {
    Ok(_) => fail("invalid headers")
    Err(issues) => {
      assert_eq(issues.length(), 2)
      assert_eq(issues[0].code, "AMBIGUOUS_CHILD_HEADER")
      assert_eq(issues[0].column, 2)
      assert_eq(issues[1].code, "MISSING_PARENT_HEADER")
    }
  }
}

///|
test "both sides are projected and child records can be multiline" {
  let csv = "order,sku\n\"new\nline\",0003\nb,03\nc,3"
  let products = [["id"], ["03"], ["3"]]
  match @moon-tableguard.parse_table(csv, ',') {
    Err(reason) => fail(reason)
    Ok(orders) =>
      match
        @moon-tableguard.audit_decimal_references(orders, "sku", products, "id") {
        Err(_) => fail("valid headers")
        Ok(changes) => {
          assert_eq(changes.length(), 3)
          assert_eq(changes[0].row, 2)
          assert_eq(changes[0].code, "FALSE_AMBIGUITY")
          assert_eq(changes[1].related_row, 3)
          assert_eq(changes[2].related_row, 2)
          assert_eq(changes[2].exact_count, 1)
        }
      }
  }
}
