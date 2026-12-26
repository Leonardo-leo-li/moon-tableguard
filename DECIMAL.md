# Preview a change in join keys

Suppose one file stores codes as text and a later import discards leading zeros in both files. An exact foreign-key check can say whether the files are consistent now. It cannot tell which new matches that import would introduce. Run both checks before deciding whether conversion is safe.

## A short example

```moonbit
let items = [["sku"], ["7"], ["9"], ["09"], ["0009"]]
let catalog = [["id"], ["09"], ["09"], ["9"], ["007"]]
let collisions = @guard.audit_decimal_collisions(catalog, "id")
let changes = @guard.audit_decimal_references(items, "sku", catalog, "id")
```

Here `@guard` refers to `"Leonardo-leo-li/moon-tableguard"`. See the [executable tests](decimal_references_test.mbt) for complete assertions. The library works on parsed rows, with a header at record 1.

| Child record | Exact matches | Projected matches | First new parent record | Code |
| --- | ---: | ---: | ---: | --- |
| 2 | 0 | 1 | 5 | FALSE_MATCH |
| 3 | 1 | 3 | 2 | NEW_AMBIGUITY |
| 4 | 2 | 3 | 4 | EXPANDED_AMBIGUITY |
| 5 | 0 | 3 | 2 | FALSE_AMBIGUITY |

Record 4 previously matched catalog records 2 and 3. Pointing back to record 2 would explain the old duplicate. The returned `related_row` points to record 4, which explains the **new** match.

## Policy and boundaries

* The optional projection removes leading ASCII zeroes from nonempty strings containing only ASCII digits. All-zero keys become one zero. Everything else stays unchanged, including signs, whitespace, decimal points, dates, non-ASCII digits and exponent notation. No numeric type conversion or rounding occurs. The input arrays are read-only throughout the check.
* The projection models exactly this rule applied to both columns. It does not emulate Excel, spreadsheet display formats or other type inference. A change is a warning to investigate. It does not establish that a particular record is wrong.
* `audit_table` finds exact duplicates. `audit_decimal_collisions` returns one `DECIMAL_KEY_COLLISION` for each additional distinct spelling in a projected group. In the example above the duplicate is record 3, while the new spelling at 4 collides with record 2. Blanks and missing cells never become zero.
* `audit_references` checks the current relationship. `audit_decimal_references` reports only child records that gain a match. A missing or duplicated column name produces `Err` with schema findings in child-first order. For the projection APIs, an ambiguous header points to the second occurrence. Once the column names are valid, `Ok` contains changes in child record order. Unchanged errors remain the responsibility of the exact audit.
* Projection can only add matches. Count each exact and projected parent key, retaining the first row and first alternative spelling in each group. If the first parent has the same spelling as the child, the alternative is the first new match. Otherwise the first parent is the witness. No scan of all candidate rows per child is required.
* Expected runtime is linear in the input records and key text with hash lookups. Index storage scales with distinct keys and key text, plus the returned report. All rows are held in memory. The reports expose positions and match counts, so treat them as potentially informative even when values are omitted.

## Offline report

Build the [viewer](README.md#optional-offline-viewer) or call the `preview` package from JavaScript. `preflight(childText, childTsv, childColumn, parentText, parentTsv, parentColumn)` accepts strings and two Boolean delimiter flags. The first line contains `OK` followed by input record counts excluding headers, `SCHEMA` for invalid column names, or `ERROR` with the input side and a fixed parser message. Data rows contain seven tab-separated fields in this order.

```text
phase  code  record  column  related_record  exact_matches  projected_matches
```

Phases are child and parent structure, exact references, key collisions, and reference drift. Changes and exact errors may appear for the same record. A zero location means not applicable, as does a dash in a count column. The viewer exports the findings with column headers and no raw cells.

The [independent check](tools/check-preview.cjs) uses a nested-loop join on a deterministic synthetic corpus. It compares complete ordered reports across all four CSV/TSV combinations, followed by a larger indexed lookup. No external data is required.
