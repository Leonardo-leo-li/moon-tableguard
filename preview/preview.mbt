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
  preview(
    child_text,
    child_tsv,
    child_key,
    parent_text,
    parent_tsv,
    parent_key,
    None,
  )
}

///|
/// Check an ordered pair (scope, ID). Scope always matches as exact text.
#export_name("preflight_scoped")
pub fn preflight_scoped(
  child_text : String,
  child_tsv : Bool,
  child_key : String,
  parent_text : String,
  parent_tsv : Bool,
  parent_key : String,
  child_scope : String,
  parent_scope : String,
) -> String {
  preview(
    child_text,
    child_tsv,
    child_key,
    parent_text,
    parent_tsv,
    parent_key,
    Some((child_scope, parent_scope)),
  )
}

///|
fn preview(
  child_text : String,
  child_tsv : Bool,
  child_key : String,
  parent_text : String,
  parent_tsv : Bool,
  parent_key : String,
  scope : (String, String)?,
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
  let result : Result[@guard.CompositeAudit, Array[@guard.Issue]] = match
    scope {
    Some((c, p)) =>
      @guard.audit_composite(child, [c, child_key], parent, [p, parent_key])
    None =>
      match
        @guard.audit_decimal_references(child, child_key, parent, parent_key) {
        Err(schema) => Err(schema)
        Ok(drift) =>
          Ok({
            parent_keys: @guard.audit_table(parent, [], parent_key),
            references: @guard.audit_references(
              child, child_key, parent, parent_key,
            ),
            collisions: @guard.audit_decimal_collisions(parent, parent_key),
            drift,
          })
      }
  }
  match result {
    Err(schema) => {
      out.write_string("SCHEMA\n")
      report_issues(out, "SCHEMA", schema)
    }
    Ok(report) => {
      let cn = child.length() - 1
      let pn = parent.length() - 1
      out.write_string("OK\t\{cn}\t\{pn}\n")
      report_issues(out, "CHILD", @guard.audit_table(child, [], ""))
      if scope is Some(_) {
        report_issues(out, "PARENT", @guard.audit_table(parent, [], ""))
      }
      report_issues(out, "PARENT", report.parent_keys)
      report_issues(out, "EXACT", report.references)
      report_issues(out, "KEY", report.collisions)
      for change in report.drift {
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
