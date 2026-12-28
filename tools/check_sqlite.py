"""Cross-check the compiled composite join against SQLite TEXT equality."""
import csv
import io
import json
import sqlite3
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# The script has no file inputs. All identifier strings below are synthetic.
stores = ["A", "B", "001", "1", "A|B", 'A,"B', "南区", "A\nB", "🛒"]
codes = ["7", "07", "0007", "0", "00", "B|7", "99", "０７", "x", "9" * 40]
parent = [(s, c) for i, s in enumerate(stores) for j, c in enumerate(codes)
          if (i + j) % 3 != 1]
parent += parent[::6]
child = [(s, c) for s in stores + ["new"] for c in codes + ["007", "absent"]]


def encode(rows):
    buf = io.StringIO(newline="")
    writer = csv.writer(buf)
    writer.writerow(["store", "sku"])
    writer.writerows(rows)
    return buf.getvalue()


def project(code):
    return (code.lstrip("0") or "0") if code.isascii() and code.isdigit() else code


def main():
    db = sqlite3.connect(":memory:")
    db.execute("CREATE TABLE p(store TEXT, sku TEXT, projected TEXT)")
    db.executemany("INSERT INTO p VALUES(?,?,?)", [(s, c, project(c)) for s, c in parent])
    expected, changes = {}, {}
    for row, (store, sku) in enumerate(child, 2):
        count, projected = db.execute(
            "SELECT count(*) FILTER (WHERE sku=?), count(*) FILTER (WHERE projected=?) "
            "FROM p WHERE store=?", (sku, project(sku), store)).fetchone()
        if count != 1:
            expected[row] = "UNKNOWN_REFERENCE" if count == 0 else "AMBIGUOUS_REFERENCE"
        if count != projected:
            changes[row] = (count, projected)
    db.close()
    js = """const [a,b]=JSON.parse(require('node:fs').readFileSync(0,'utf8'));
const engine=require('./_build/js/release/build/preview/preview.js');
process.stdout.write(engine.preflight_scoped(a,false,'sku',b,false,'sku','store','store'));"""
    tsv = subprocess.check_output(["node", "-e", js], cwd=ROOT,
                                  input=json.dumps([encode(child), encode(parent)]).encode()).decode()
    rows = [l.split("\t") for l in tsv.splitlines()]
    assert rows[0] == ["OK", str(len(child)), str(len(parent))]
    got = [(int(r[2]), r[1]) for r in rows if r[0] == "EXACT"]
    drift = [(int(r[2]), (int(r[5]), int(r[6]))) for r in rows if r[0] == "DRIFT"]
    assert got == list(expected.items()), "exact join differs from SQLite"
    assert drift == list(changes.items()), "projected multiplicities differ from SQLite"
    print(f"SQLite TEXT cross-check passed: {len(parent)} parents, {len(child)} children, "
          f"{len(got)} exact findings, {len(drift)} count changes")


if __name__ == "__main__":
    main()
