///|
test "report separates existing errors from projected problems without values" {
  let report = @preview.preflight(
    "order,sku\n\"hidden\nvalue\",001\nprivate,7", false, "sku", "id\tlabel\n1\ta\n001\tb\n07\tc",
    true, "id",
  )
  let expected = "OK\t2\t3\n" +
    "EXACT\tUNKNOWN_REFERENCE\t3\t2\t0\t-\t-\n" +
    "KEY\tDECIMAL_KEY_COLLISION\t3\t1\t2\t-\t-\n" +
    "DRIFT\tNEW_AMBIGUITY\t2\t2\t2\t1\t2\n" +
    "DRIFT\tFALSE_MATCH\t3\t2\t4\t0\t1\n"
  assert_eq(report, expected)
}

///|
test "report omits malformed input and stops on an invalid schema" {
  let bad = @preview.preflight(
    "sku\n\"private", false, "sku", "id", false, "id",
  )
  assert_eq(bad, "ERROR\tCHILD\tunterminated quoted field")
  let bad_parent = @preview.preflight(
    "sku", false, "sku", "pid\nx\"y", false, "pid",
  )
  assert_eq(bad_parent, "ERROR\tPARENT\tunexpected quote in unquoted field")
  let missing = @preview.preflight(
    "repeated,repeated\n01,1", false, "repeated", "id\n1", false, "absent",
  )
  assert_eq(
    missing,
    "SCHEMA\nSCHEMA\tAMBIGUOUS_CHILD_HEADER\t1\t2\t0\t-\t-\n" +
    "SCHEMA\tMISSING_PARENT_HEADER\t1\t0\t0\t-\t-\n",
  )
}

///|
test "report counts logical rows even when there are no issues" {
  assert_eq(
    @preview.preflight("id\r\n1\r\n1", false, "id", "k\n1", false, "k"),
    "OK\t2\t1\n",
  )
  assert_eq(@preview.preflight("a", true, "a", "b", true, "b"), "OK\t0\t0\n")
}
