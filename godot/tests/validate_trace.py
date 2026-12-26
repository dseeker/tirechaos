"""Validate a locally recorded JSONL trace; standard-library only."""
import argparse
import collections
import json
import math
from pathlib import Path


def validate(path: Path) -> None:
    records = [json.loads(line) for line in path.read_text().splitlines()]
    assert records[0]["event"] == "session_start"
    assert records[-1]["event"] == "session_end", "trace is incomplete"
    assert records[0]["data"]["schema"] == 1
    assert [r["seq"] for r in records] == list(range(1, len(records) + 1))
    assert all(a["physics_tick"] <= b["physics_tick"] for a, b in zip(records, records[1:]))
    assert all(a["monotonic_usec"] <= b["monotonic_usec"] for a, b in zip(records, records[1:]))
    scored = collections.defaultdict(set)
    scores = collections.Counter()
    counts = collections.Counter(r["event"] for r in records)
    target_counts = {r["trial"]:r["data"]["targets"] for r in records if r["event"]=="trial_ready"}
    for record in records:
        event, trial, data = record["event"], record["trial"], record["data"]
        if event == "target_scored":
            assert data["id"] not in scored[trial], (trial, data["id"])
            scored[trial].add(data["id"])
            scores[trial] += data["points"]
        if "score" in data:
            assert scores[trial] == data["score"], (event, trial, scores[trial], data["score"])
            assert 0 <= data["knocked"] <= target_counts.get(trial,27)
            assert len(scored[trial]) == data["knocked"]
        if event == "sample":
            assert all(math.isfinite(x) for x in data["center"])
            assert len(data["targets"]) == target_counts.get(trial,27)
            assert len({t["id"] for t in data["targets"]}) == target_counts.get(trial,27)
            if "soft_positions" in data:
                assert len(data["soft_positions"]) == data["vertices"]
    print(f"{path.name}: {len(records)} records, {counts['launch']} launches, "
          f"{counts['target_scored']} score events; all sequence, score and sample invariants passed")
    print(json.dumps(dict(sorted(counts.items())), indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", type=Path)
    validate(parser.parse_args().trace)
