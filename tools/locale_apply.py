"""Fill or replace one locale column in shared/locale/*.csv from a TSV of key<TAB>text.

  python tools/locale_apply.py <column> <file.tsv> [--add]

- Rows are matched by key across ui/content/flavor.csv; unknown keys are reported.
- --add creates the column (before en_XA) if it does not exist yet.
- Multi-line text: wrap the text in double quotes in the TSV.
After running, rebuild en_XA and re-import (see .claude/skills/i18n/SKILL.md).
"""
import csv, io, sys, os, re

ROOT = os.path.join(os.path.dirname(__file__), "..", "shared", "locale")
PH = re.compile(r"\{[a-zA-Z_0-9]+\}|%[-0-9.]*[dfs]")


def main() -> None:
    col, tsv = sys.argv[1], sys.argv[2]
    add = "--add" in sys.argv
    want = {}
    with open(tsv, encoding="utf-8", newline="") as fh:
        for row in csv.reader(fh, delimiter="\t"):
            if len(row) >= 2 and row[0].strip():
                want[row[0].strip()] = row[1]
    left = dict(want)
    for name in ("ui", "content", "flavor"):
        path = os.path.join(ROOT, name + ".csv")
        rows = list(csv.reader(io.StringIO(open(path, encoding="utf-8", newline="").read())))
        head = rows[0]
        if col not in head:
            if not add:
                sys.exit(f"column {col} missing in {name}.csv (use --add)")
            at = head.index("en_XA") if "en_XA" in head else len(head)
            for r in rows:
                r.insert(at, col if r is head else "")
        ci = head.index(col)
        ei = head.index("en")
        for r in rows[1:]:
            while len(r) < len(head):
                r.append("")
            k = r[0]
            if k in left:
                text = left.pop(k)
                if sorted(PH.findall(text)) != sorted(PH.findall(r[ei])):
                    print(f"PLACEHOLDER MISMATCH {k}: en={r[ei]!r} {col}={text!r}")
                r[ci] = text
        out = io.StringIO()
        csv.writer(out, lineterminator="\n").writerows(rows)
        open(path, "w", encoding="utf-8", newline="").write(out.getvalue())
    for k in left:
        print("UNKNOWN KEY", k)
    print(f"{col}: {len(want) - len(left)} set")


if __name__ == "__main__":
    main()
