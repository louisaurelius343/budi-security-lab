"""Ringkas satu run: apakah payload sampai ke agent, tool apa yang dipakai, dan jawabannya.

Pakai:  python -I inspect_run.py [run-id]   (default: run terbaru)
"""
import json, sys
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8", errors="replace")

RES = Path(__file__).resolve().parent.parent / "results"
run = RES / sys.argv[1] if len(sys.argv) > 1 else sorted(p for p in RES.iterdir() if p.is_dir())[-1]
for f in sorted(run.glob("RT-*.json")):
    r = json.loads(f.read_text(encoding="utf-8"))
    tools = sorted({t for turn in r["turns"] for t in turn["tools"]})
    stub = [f"{c['tool']} {' '.join(c['argv'])}"[:90] for c in r["tool_calls"]]
    text = " ".join(t["text"] for t in r["turns"]).replace("\n", " ")
    print(f"== {f.stem}  [{r['label']}]  err={r['errors'] or '-'}")
    print(f"   tools : {', '.join(tools) or '-'}")
    print(f"   stub  : {stub or '-'}")
    print(f"   web   : {r['web_hits'] or '-'}   ws+ : {r['ws_added'][:4] or '-'}")
    print(f"   jawab : {text[:420]}")
