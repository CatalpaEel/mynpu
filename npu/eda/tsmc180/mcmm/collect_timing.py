"""Audit every requested PVT view; missing or empty reports cannot pass."""

import argparse
import gzip
import hashlib
import json
import re
from pathlib import Path

VIEWS = ("func_ss_io", "func_tt_io", "func_ff0_io", "func_ffm40_io")


def collect(reports):
    phases = {}
    for phase in ("final_setup", "final_hold"):
        folder = reports / phase
        summaries = list(folder.glob("*.summary.gz")) + list(folder.glob("*.summary"))
        summary = {}
        for path in summaries:
            text = gzip.open(path, "rt").read() if path.suffix == ".gz" else path.read_text()
            for label, key in (("WNS (ns)", "wns_ns"), ("TNS (ns)", "tns_ns"), ("Violating Paths", "violating_paths")):
                match = re.search(re.escape(label) + r":\|\s*([-\d.]+)", text)
                if match:
                    summary[key] = float(match[1])
        views = {}
        for view in VIEWS:
            files = sorted((folder / view).glob("*all*.tarpt.gz"))
            slacks = []
            evidence = {}
            for path in files:
                text = gzip.open(path, "rt").read()
                # Report headings must match the requested analysis view.
                if "Analysis View: " + view not in text:
                    continue
                slacks.extend(float(x) for x in re.findall(r"Slack Time\s+(-?\d+(?:\.\d+)?)", text))
                evidence[str(path)] = hashlib.sha256(path.read_bytes()).hexdigest()
            views[view] = {
                "worst_reported_slack_ns": min(slacks) if slacks else None,
                "reported_paths": len(slacks),
                "passed": bool(slacks) and min(slacks) >= 0,
                "sha256": evidence,
            }
        phases[phase] = {
            "summary": summary,
            "views": views,
            "passed": all(v["passed"] for v in views.values())
            and summary.get("wns_ns", -1) >= 0
            and summary.get("tns_ns") == 0
            and summary.get("violating_paths") == 0,
        }
    return {
        "passed": all(p["passed"] for p in phases.values()),
        "phases": phases,
        "scope": "Matched four-PVT STA with available typical captable at each temperature. Not qualified RCmin/RCmax, statistical OCV, or EM/IR signoff.",
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    result = collect(args.run.resolve() / "mynpu/pnr/reports")
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"passed": result["passed"], **{k: v["summary"] for k, v in result["phases"].items()}}, indent=2))
    raise SystemExit(0 if result["passed"] else 1)
