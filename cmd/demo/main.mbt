///|
fn main {
  let csv = "order,sku\n\"two\nlines\",001\nB,1\nC,004\nD,001"
  let tsv = "id\tname\n001\tpen\n004\tpad\n004\tbook"
  match @guard.parse_table(csv, ',') {
    Err(reason) => println(reason)
    Ok(orders) =>
      match @guard.parse_table(tsv, '\t') {
        Err(reason) => println(reason)
        Ok(catalog) => {
          let issues = @guard.audit_references(orders, "sku", catalog, "id")
          for item in issues {
            let code = item.code
            let row = item.row
            let col = item.column
            let parent = item.related_row
            println("\{code} row=\{row} col=\{col} parent=\{parent}")
          }
        }
      }
  }
}
