# Composite identifiers in two tables

A store can reuse the same SKU as another store. If the catalog contains
`(A, 7)` and `(B, 7)`, looking up only the SKU reports a duplicate and
makes all references to `7` ambiguous. With a store and SKU as the key,
`(A, 7)` and `(B, 7)` each have one match. A line for `(C, 7)` has none.

Run `moon run cmd/scoped` from this checkout. The [example](cmd/scoped/main.mbt)
adds a fourth line for `(A, 8)` and a catalog entry `(A, 008)`. It prints

```text
UNKNOWN_REFERENCE row=4
UNKNOWN_REFERENCE row=5
FALSE_MATCH row=5 parent=4
```

The last line predicts a match only if a later import removes leading
zeros. The other two lines describe the original tables. The library
does not rewrite either input.

## API

```moonbit
let report = @guard.audit_composite(
  lines, ["tenant", "shop", "sku"],
  stocks, ["organization", "branch", "id"],
)
```

Supply two arrays of parsed records with a header row. The key definitions
must have equal length, with two or more different nonempty header names
on each side. Header names are case sensitive. They are paired by position
in the supplied lists, regardless of physical column order. Handle the
`Result` before accessing the output.

* `Err` reports `INVALID_KEY_ARITY` for unequal or too short lists.
  Missing, ambiguous and repeated selections use `MISSING_*`, `AMBIGUOUS_*`
  and `REPEATED_*` with `CHILD_HEADER` or `PARENT_HEADER`. An ambiguous
  name points at the second occurrence. Missing or repeated selections
  have column zero. Schema errors suppress all row matches.
* `Ok` returns a `CompositeAudit` with four independent arrays.

| Array | Findings | Related record |
| --- | --- | --- |
| `parent_keys` | First missing or empty component, duplicate complete tuple | First exact parent for duplicates |
| `references` | First missing or empty component, unknown or ambiguous reference | First exact parent for ambiguity |
| `collisions` | New parent spelling in an existing projected group | First member of the group |
| `drift` | Extra matches under the [decimal policy](DECIMAL.md) | Earliest newly matching parent |

A record with an incomplete key is excluded from both matching passes.
The first invalid component in the selected order determines the location.
A missing cell yields `MISSING_KEY_CELL` or `MISSING_REFERENCE_CELL`.
An empty cell yields `BLANK_KEY` or `BLANK_REFERENCE`. Spaces are significant.
All other row findings point to the last key column. Record and column
numbers start at one. Related record zero means no witness applies.

Run `audit_table(rows, [], "")` separately on both tables to see ragged
records and other structural findings. The viewer includes these checks.
A row with extra cells can still have a complete key.

## Matching rules and limits

The exact pass compares every component as text. The second pass keeps
all scope columns exact and only projects the last component, on both sides.
For example, stores `01` and `1` stay distinct even when both stock item
`0007`. Each scope component carries a length prefix internally, followed
by its original text. A fixed number of components precedes the final
identifier. This distinguishes `("A|B","C")` from `("A","B|C")` without
reserving a separator. Values do not appear in the report.

For a fixed key width, the implementation indexes the parent table once
and visits each child once. Memory grows with the distinct parent tuples,
projected groups and findings. All records are held in memory. The API
does not model automatic conversion in scope columns, select a preferred
match, or diagnose semantic errors in otherwise valid identifiers.

The offline viewer supports one scope column and one ID column. The
`preflight_scoped` JavaScript export takes the six `preflight` arguments
followed by the child scope header and parent scope header. It uses the
same seven report columns. The export omits names and values, so keep
track of the chosen scope and ID definitions separately.

## Reproduce the checks

Run `moon test`, `moon test --target js`, then
`moon build --target js --release preview` and `node tools/check-scoped.cjs`.
The independent reference scans each tuple pair directly. It compares
every report field for 512 generated cases across four CSV/TSV combinations,
including punctuation, multiline text, Unicode, blanks and long IDs.
The viewer checks run with `node tools/build-demo.cjs` followed by
`node tools/check-viewer.cjs`. They exercise the inlined JavaScript against
a simulated document.

Codex assisted with this implementation, synthetic examples, tests and documentation.
