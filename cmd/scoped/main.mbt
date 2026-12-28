///|
fn main {
  let lines = @guard.parse_table("shop,sku\nA,7\nB,7\nC,7\nA,8", ',').unwrap()
  let stocks = @guard.parse_table("id,branch\n7,A\n7,B\n008,A", ',').unwrap()
  let audit = @guard.audit_composite(lines, ["shop", "sku"], stocks, [
    "branch", "id",
  ]).unwrap()
  for error in audit.references {
    let (code, row) = (error.code, error.row)
    println("\{code} row=\{row}")
  }
  for change in audit.drift {
    let (code, row, witness) = (change.code, change.row, change.related_row)
    println("\{code} row=\{row} parent=\{witness}")
  }
}
