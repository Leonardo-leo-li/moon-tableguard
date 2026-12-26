# Checking a catalog against order lines

Run `moon test --filter '*cross-table example*'` from the project root, or run `moon test` for the full suite. The executable [example test](references_test.mbt) parses synthetic CSV orders and a TSV product catalog. It validates the returned positions as well as the error codes.

| Order record | SKU | Catalog matches | Result |
| --- | --- | --- | --- |
| 2 | `001` | Record 2 | OK |
| 3 | `1` | None | UNKNOWN_REFERENCE |
| 4 | `004` | Records 3 and 4 | AMBIGUOUS_REFERENCE, related row 3 |
| 5 | `001` | Record 2 | OK |

The first order ID contains a newline. All positions count logical records, with the header as record 1.

## API

```moonbit
let issues = @guard.audit_references(orders, "sku", catalog, "id")
```

A child table can reference the same parent many times. The parent must have exactly one matching non-empty key per reference. Labels and keys are compared exactly, including whitespace. Missing cells and empty cells receive distinct findings. The audit never prints a table value.

Missing or ambiguous headers are reported for the child first, then the parent. An empty header name is treated as missing. A duplicate header points to its second column occurrence. Any header error suppresses row-level diagnostics.

For valid headers, findings follow the child record order. A short record with no reference cell reports the expected column. An empty string is a blank reference. Blank and absent parent cells never match. Only an ambiguous reference links to a parent record. Unreferenced duplicates in the parent are outside the scope of this check. Call `audit_table` on each table separately to check widths and uniqueness.

The lookup index uses memory proportional to the number of distinct parent keys. After header lookup, the audit visits each parent and child row once. Returning the diagnostics also requires space proportional to the number of issues.
