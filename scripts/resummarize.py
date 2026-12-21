"""Rebuild summary.md / summary.json from episodes.jsonl files: a run that stopped early, or a main run
plus a separate ablation run. --drop-from-first removes the given conditions from the FIRST run only
(e.g. a condition that was cut off there and re-run completely in the second).
Usage: PYTHONPATH=. python scripts/resummarize.py OUT_DIR RUN_DIR [RUN_DIR ...] [--drop-from-first C2-L1 ...]"""
import json, sys
from pathlib import Path
from testbed.experiment import summarize, to_markdown

args = sys.argv[1:]
drop = set()
if "--drop-from-first" in args:
    i = args.index("--drop-from-first")
    args, drop = args[:i], set(args[i + 1:])
out, srcs = Path(args[0]), args[1:]
rows = []
for k, src in enumerate(srcs):
    for line in open(Path(src) / "episodes.jsonl"):
        r = json.loads(line)
        if k == 0 and r["condition"] in drop:
            continue
        rows.append(r)
out.mkdir(parents=True, exist_ok=True)
s = summarize(rows)
(out / "summary.json").write_text(json.dumps(s, indent=1, default=str))
hdr = f"# Results: model={rows[0]['model']}, merged from {', '.join(srcs)} ({len(rows)} episodes)\n\n"
(out / "summary.md").write_text(to_markdown(s, hdr))
print(to_markdown(s, hdr))
