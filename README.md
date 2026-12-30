# MoonTableGuard

**[立即体验 · 门店错配对照](https://leonardo-leo-li.github.io/moon-tableguard/)** · [完整 CSV / TSV 预检工具](https://leonardo-leo-li.github.io/moon-tableguard/viewer.html)

一笔沪店的 `007` 订单，按货号查到京店的记录，报告仍显示 0 项发现。加上门店这一列，才看出沪店没有这个货号。将沪店的编号依次切换成 [7](https://leonardo-leo-li.github.io/moon-tableguard/#zeros) 和 [007](https://leonardo-leo-li.github.io/moon-tableguard/#fixed)，比较去零误配和两店同号。

[Try the live comparison](https://leonardo-leo-li.github.io/moon-tableguard/) or [open the full viewer](https://leonardo-leo-li.github.io/moon-tableguard/viewer.html). Both run compiled MoonBit in the browser. Only synthetic examples appear in the comparison. The viewer processes files locally. [Rebuild and verify](VERIFICATION.md#interactive-comparison).

[0.2.0 changes and reproducible checks](VERIFICATION.md) · [Runnable example](cmd/scoped/main.mbt) · [Expected output](cmd/scoped/expected.txt)

```sh
moon add Leonardo-leo-li/moon-tableguard@0.2.0
```

To run the examples below, use the source checkout from the [repository](https://github.com/Leonardo-leo-li/moon-tableguard).

[中文快速开始与复验](QUICKSTART.zh-CN.md) · [Registry](https://mooncakes.io/docs/Leonardo-leo-li/moon-tableguard)

Check a CSV or TSV import before a spreadsheet, database or analysis script changes the data. This MoonBit library keeps identifiers such as `001` and `1` distinct. It also previews which links would change **if both columns lost their leading zeros**. Reports identify records and match counts without printing cell values.

For example, an order with SKU `7` has no exact match in a catalog containing only `007`. Converting both to numbers silently creates a link. If the catalog also contains `7`, that same conversion turns one correct match into two candidates. [See the four cases and the API](DECIMAL.md).

## Try it

If an identifier is unique within a store but can recur in another store,
use [composite keys](COMPOSITE.md). Run `moon run cmd/scoped` for an example
or load **门店不同，货号相同** in the offline viewer. The first columns define
the exact scope. Only the last component is tested for lost leading zeros.
Check that your installed module includes `audit_composite` before using
this source-tree feature.

In your own MoonBit project, install the library with `moon add Leonardo-leo-li/moon-tableguard`. Add `"Leonardo-leo-li/moon-tableguard" @guard` inside the `import { ... }` block of the consuming package's `moon.pkg`. The example below uses that alias.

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
- `audit_composite` checks parent uniqueness, many-to-one references, possible collisions and changes in match counts for ordered lists of two or more columns.
- Header and key comparisons are exact and case-sensitive. Only the empty string counts as blank. Whitespace, Unicode and leading zeros are preserved.
- Each issue has a code, a one-based record and column, and a related record for duplicate keys. Zero means that a location does not apply. Each distinct missing required header yields one finding at record 1, column 0.
- A repeated key first becomes ambiguous at its second occurrence. For the header `note,id,price,id,id`, the single-table audit reports `DUPLICATE_HEADER` at columns 4 and 5 and one `AMBIGUOUS_KEY_HEADER` at column 4. Both reference audits and the decimal collision check use the same second-occurrence rule. Header findings have related record 0.
- The library works in memory. It performs no type inference, correction, file I/O or network requests. It has no third-party dependencies.

## Optional offline viewer

Run the following commands in the repository root with MoonBit and Node.js 20 or newer.

```sh
moon build --target js --release preview
node tools/check-preview.cjs
node tools/build-demo.cjs
node tools/check-viewer.cjs
```

Open `_build/MoonTableGuard.html` directly in a browser. The Chinese-language viewer accepts two pasted tables or UTF-8 files up to 2 MiB each. Select the delimiters and key column names, then click **开始预检**. Use **下载脱敏报告** to export a TSV of all findings. Data is processed in the browser. The page has no external scripts and does not store table data. The unbuilt template in `tools/` needs the compiled MoonBit core.

The viewer runs the same library as the command-line tests. Its example tables are synthetic. Exact errors and hypothetical changes are reported separately. One record can have both. Enter the two optional scope headers for a two-column key. Leave both empty for single-column checks.

## Development

Run `moon fmt --check`, `moon check`, `moon build`, `moon test` and `moon test --target js`. The JavaScript check compares 512 deterministic table pairs with a separate nested-loop reference and checks a 20,000-row join. To inspect the distribution locally, run `moon package --list`.

To check the documented [multiline CSV](fixtures/sample.csv) against its [expected findings](fixtures/expected.txt), run the following commands from the repository root. CI runs the same comparison. The check passes the CSV through the compiled MoonBit parser and audit with both LF and CRLF line endings. It verifies logical record counts, diagnostic order, columns and the link to the first duplicate.

```sh
moon build --target js --release preview
node tools/check-fixture.cjs
node tools/check-reports.cjs
node tools/check-scoped.cjs
```

The report check exercises six valid, malformed and ambiguous input pairs. It checks that the compiled export omits synthetic cell and header markers. To measure a local workload, run `node tools/check-reports.cjs --measure`. It verifies the expected findings before timing. [Method and example measurements](QUICKSTART.zh-CN.md#measurements).

This is an independent MoonBit implementation. ChatGPT and Codex assisted with design, code, tests, the viewer and documentation. No third-party CSV or matching implementation was copied. The optional viewer embeds code produced by the official [MoonBit toolchain](https://www.moonbitlang.com/download/) and its [core library](https://github.com/moonbitlang/core). The repository contains source and build scripts, not a hosted service.

[MIT license](LICENSE)
