# JSON note editing: validate after every edit

When appending status notes to machine-readable JSON files (finding registers,
inventories) via string replacement, any double quotes inside the note text
break the JSON silently until the next parse. Hit twice in one session while
updating a security findings register (2027-01-01).

Rules:
- Prefer single quotes or no quotes inside note text appended to JSON strings.
- After EVERY edit to a JSON file, re-validate with a parser
  (e.g. python3 -c "import json; json.load(open(path))") before moving on.
- If a parse error appears at a high column number on a long line, look for
  unescaped quotes in recently appended text first.
