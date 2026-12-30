# MoonTableGuard 0.2.0 verification

## Interactive comparison

With MoonBit and Node.js 20+, run these commands from a source checkout.

```sh
moon check
moon build --target js --release preview
node tools/build-demo.cjs
node tools/site/build.cjs
node tools/check-viewer.cjs _build/pages/viewer.html
```

Open [the comparison](https://leonardo-leo-li.github.io/moon-tableguard/) or
`_build/pages/index.html`. The Shanghai order always requests `007` and the
Beijing catalog entry is always `007`. Change the other catalog entry.

| Shanghai entry | SKU alone | Store and SKU |
|---|---|---|
| `008` | Zero findings, but the order matches Beijing | Missing in Shanghai |
| `7` | Two findings if both columns lose zeros | Missing now and falsely matched after conversion |
| `007` | Duplicate key and ambiguous order | One valid match in Shanghai |

Open either result in the full viewer and inspect both tables. Edit the
key or scope to invalidate the old report, then rerun the check. Only a
fixed demo preset is passed in the link. No cell content is included.
[The site check](tools/site/check.cjs) verifies all six reports, viewer
links, redaction and stale-result clearing. Zero findings cannot establish
that the chosen key expresses the intended business relationship.

## Core and viewer checks

[Changes since 0.1.0](https://github.com/Leonardo-leo-li/moon-tableguard/compare/33ebbd7f157dd56d1c798eb9c84f64d1832eab93...main) · [MIT](LICENSE)

Run these commands from the repository root. Use the MoonBit toolchain and Node.js 20 or later, plus Python 3.9 or later. No external test datasets are needed.

```sh
moon check
moon build
moon test
moon test --target js
moon run cmd/scoped
moon run --target js cmd/scoped
moon build --target js --release preview
node tools/build-demo.cjs
node tools/check-viewer.cjs
python3 -B tools/check_sqlite.py
```

## What changes

Two shops may both sell SKU 7. A one-column lookup on a catalog containing (A, 7) and (B, 7) reports a duplicate and cannot tell which product a sale refers to. With the shop in the key, A and B match once each. A sale for (C, 7) has no parent. Both results are correct for their declared schemas.

[The runnable example](cmd/scoped/main.mbt) adds (A, 008) and a sale for (A, 8). Only the last component is projected. The sale has no exact match, but stripping zeros on both sides would create a match. Never normalize the shop's identifier. See [the composite API and output](COMPOSITE.md).

## Why zero findings can hide a wrong match

Open `_build/MoonTableGuard.html`. Use CSV on both sides and enter `sku` as both ID columns. Treat shop codes `01` and `1` as different stores.

| Sales (left) | Catalog (right) |
|---|---|
| `shop,sku` | `branch,sku` |
| `01,007` | `01,007` |
| `1,9` | `1,9` |
| `01,010` | `1,010` |

1. Set the scope columns to `shop` and `branch`. Expect **one** finding. Only shop `1` stocks `010`.
2. Clear both scope columns. Expect **zero** findings. SKU alone now links the sale to the wrong shop. A clean report depends on choosing the right business key.
3. Restore both scope columns and append `01,7` to the catalog. Expect **three** findings. The missing item remains. Removing leading zeros would merge two catalog codes and give the sale of `007` two matches instead of one.

[The viewer check](tools/check-viewer.cjs) runs those steps on a simulated document. It also tries every ordering of the three sales and both catalogs with and without scope, giving 6 × (6 + 24) × 2 = 360 combinations. It checks the displayed counts and each exported diagnostic against the known row positions. For example, the extra match must point to `01,7` even when that row comes before `01,007`.

## Independent check

[check_sqlite.py](tools/check_sqlite.py) uses SQLite with TEXT columns as an independent equality model. It generates 70 parent and 120 child records including quoted commas, a newline, Unicode, a 40-digit code and repeated keys. A parameterized SQL query counts parents first by the full key and then with the last column normalized separately. It checks every reported exact error and every count transition against the compiled MoonBit export. Expect 70 exact findings and 48 count changes. These are different questions and the counts overlap.

This compares multiplicity, not insertion into a database with a uniqueness constraint. Blanks and absent cells have separate diagnostics in the MoonBit tests. The viewer takes one scope column per table. Library clients may supply more.

## Related work

[justjavac/csv 0.1.0](https://mooncakes.io/docs/justjavac/csv@0.1.0) ([source](https://github.com/justjavac/moonbit-simd), MIT) focuses on CSV decoding. The additional task here is reasoning about references after decoding. [SQLite composite keys](https://www.sqlite.org/foreignkeys.html#fk_composite) provide context. Python's bundled SQLite is used for tests only. Neither parsing nor storage code is imported from these projects.

The examples are synthetic. Codex assisted with design, implementation, tests, documentation and verification. The registry comparisons concern documented scope, not a performance ranking or a claim of unique functionality.
