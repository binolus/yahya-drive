"""Renames what people see from Telegrive to Yahya Drive.

Only text inside Dart string literals changes, and only the capitalised
word: method channel names (telegrive/...), file names and the caption
format stay as they are, so the drive stays readable by Telegrive.
"""
import re
from pathlib import Path

LIB = Path(__file__).resolve().parent.parent / "lib"
NEW = "Yahya Drive"

# Lines that are part of the drive's format or the license notice.
KEEP = [
    "detailsLabel = 'Telegrive details'",
    "legalNotice",
    "Telegrive is free software",
    "static const String volume",
]

string_re = re.compile(r"""('(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*")""")

changed = {}
for path in LIB.rglob("*.dart"):
    if path.name.endswith(".g.dart"):
        continue
    text = path.read_text(encoding="utf-8")
    out = []
    count = [0]
    for line in text.splitlines(keepends=True):
        stripped = line.lstrip()
        if stripped.startswith("//") or any(k in line for k in KEEP):
            out.append(line)
            continue

        def sub(m):
            s = m.group(0)
            if "Telegrive" not in s:
                return s
            count[0] += s.count("Telegrive")
            return s.replace("Telegrive", NEW)

        out.append(string_re.sub(sub, line))
    count = count[0]
    if count:
        path.write_text("".join(out), encoding="utf-8", newline="")
        changed[str(path.relative_to(LIB))] = count

for name, n in sorted(changed.items()):
    print(f"{n:3} {name}")
print("total", sum(changed.values()))
