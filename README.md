# MoonTableGuard

Check a CSV or TSV import before a spreadsheet, database or analysis script changes the data. This MoonBit library keeps identifiers such as `001` and `1` distinct and reports duplicate keys by row number without printing their values.

## Try it

Install the [MoonBit toolchain](https://www.moonbitlang.com/download/), then run these commands in the repository root.

```sh
moon check
moon build
moon test
moon run cmd/demo
```

The demo checks a CSV order export against a TSV product catalog. It reports these two problems without revealing the order numbers or product codes.

```text
UNKNOWN_REFERENCE row=3 col=2 parent=0
AMBIGUOUS_REFERENCE row=4 col=2 parent=3
```

One order points to a missing product. Another points to two catalog entries, the first on record 3. See [cross-table checks](REFERENCES.md) for the data and matching rules.

A client can import `"Leonardo-leo-li/moon-tableguard" @guard` in its `moon.pkg` and check a string in memory.

```moonbit
match @guard.parse_table("id,name\n01,A\n01,B", ',') {
  Ok(rows) => {
    let issues = @guard.audit_table(rows, ["id", "name"], "id")
    for item in issues {
      println(item.code)
    }
  }
  Err(reason) => println(reason)
}
```

This prints `DUPLICATE_KEY`. The issue points from logical record 3 back to record 2. The header counts as record 1. In [the sample](fixtures/sample.csv), a quoted note spans two physical lines, so the duplicate is record 4 and the short row is record 5. See [expected findings](fixtures/expected.txt).

## Behavior

- `parse_table` preserves quoted delimiters, escaped double quotes, embedded line breaks and trailing empty cells. It accepts CR, LF and CRLF, skips one leading BOM and rejects malformed quotes. Use `'\t'` for TSV.
- `audit_table` accepts parsed rows, required headers and one unique-key header. An empty key header disables key validation. A missing or ambiguous key column also disables key checks while row-width checks continue.
- Header and key comparisons are exact and case-sensitive. Only the empty string counts as blank. Whitespace, Unicode and leading zeros are preserved.
- Each issue has a code, a one-based record and column, and a related record for duplicate keys. Zero means that a location does not apply. Multiple absent required headers currently share the same location.
- The library works in memory. It performs no type inference, correction, file I/O or network requests. It has no third-party dependencies.

## Development

The suite includes ten parser and table checks plus five cross-table tests. It was built with assistance from ChatGPT, including parser design, code, fixtures and tests. All sample records are synthetic. This is an independent implementation in MoonBit.

[MIT license](LICENSE)
