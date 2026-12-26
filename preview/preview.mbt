///|
fn report_issues(
  out : StringBuilder,
  section : String,
  issues : Array[@guard.Issue],
) -> Unit {
  for hit in issues {
    let code = hit.code
    let row = hit.row
    let col = hit.column
    let other = hit.related_row
    out.write_string("\{section}\t\{code}\t\{row}\t\{col}\t\{other}\t-\t-\n")
  }
}

///|
/// A compact, value-free TSV report for a browser or Node.js client.
/// The first line is OK + record counts, SCHEMA, or ERROR + input side.
/// The subsequent fields are phase, code, row, column, witness, before, after.
/// Child reference keys may repeat. A parent key must be unique.
#export_name("preflight")
pub fn preflight(
  child_text : String,
  child_tsv : Bool,
  child_key : String,
  parent_text : String,
  parent_tsv : Bool,
  parent_key : String,
) -> String {
  let cd = if child_tsv { '\t' } else { ',' }
  let pd = if parent_tsv { '\t' } else { ',' }
  let child = match @guard.parse_table(child_text, cd) {
    Err(reason) => return "ERROR\tCHILD\t" + reason
    Ok(rows) => rows
  }
  let parent = match @guard.parse_table(parent_text, pd) {
    Err(reason) => return "ERROR\tPARENT\t" + reason
    Ok(rows) => rows
  }
  let out = StringBuilder()
  match @guard.audit_decimal_references(child, child_key, parent, parent_key) {
    Err(schema) => {
      out.write_string("SCHEMA\n")
      report_issues(out, "SCHEMA", schema)
    }
    Ok(changes) => {
      let cn = child.length() - 1
      let pn = parent.length() - 1
      out.write_string("OK\t\{cn}\t\{pn}\n")
      report_issues(out, "CHILD", @guard.audit_table(child, [], ""))
      report_issues(out, "PARENT", @guard.audit_table(parent, [], parent_key))
      report_issues(
        out,
        "EXACT",
        @guard.audit_references(child, child_key, parent, parent_key),
      )
      report_issues(
        out,
        "KEY",
        @guard.audit_decimal_collisions(parent, parent_key),
      )
      for change in changes {
        let code = change.code
        let row = change.row
        let col = change.column
        let other = change.related_row
        let a = change.exact_count
        let b = change.projected_count
        out.write_string(
          "DRIFT\t\{code}\t\{row}\t\{col}\t\{other}\t\{a}\t\{b}\n",
        )
      }
    }
  }
  out.to_string()
}
