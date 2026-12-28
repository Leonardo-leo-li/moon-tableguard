# MoonTableGuard 0.2.0 verification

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
python3 -B tools/check_sqlite.py
```

## What changes

Two shops may both sell SKU 7. A one-column lookup on a catalog containing (A, 7) and (B, 7) reports a duplicate and cannot tell which product a sale refers to. With the shop in the key, A and B match once each. A sale for (C, 7) has no parent. Both results are correct for their declared schemas.

[The runnable example](cmd/scoped/main.mbt) adds (A, 008) and a sale for (A, 8). Only the last component is projected. The sale has no exact match, but stripping zeros on both sides would create a match. Never normalize the shop's identifier. See [the composite API and output](COMPOSITE.md).

## Independent check

[check_sqlite.py](tools/check_sqlite.py) uses SQLite with TEXT columns as an independent equality model. It generates 70 parent and 120 child records including quoted commas, a newline, Unicode, a 40-digit code and repeated keys. A parameterized SQL query counts parents first by the full key and then with the last column normalized separately. It checks every reported exact error and every count transition against the compiled MoonBit export. Expect 70 exact findings and 48 count changes. These are different questions and the counts overlap.

This compares multiplicity, not insertion into a database with a uniqueness constraint. Blanks and absent cells have separate diagnostics in the MoonBit tests. The viewer takes one scope column per table. Library clients may supply more.

## Related work

[justjavac/csv 0.1.0](https://mooncakes.io/docs/justjavac/csv@0.1.0) ([source](https://github.com/justjavac/moonbit-simd), MIT) focuses on CSV decoding. The additional task here is reasoning about references after decoding. [SQLite composite keys](https://www.sqlite.org/foreignkeys.html#fk_composite) provide context. Python's bundled SQLite is used for tests only. Neither parsing nor storage code is imported from these projects.

The examples are synthetic. Codex assisted with design, implementation, tests, documentation and verification. The registry comparisons concern documented scope, not a performance ranking or a claim of unique functionality.
