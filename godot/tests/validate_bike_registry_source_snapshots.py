#!/usr/bin/env python3
"""Compare actual headless bike-only source snapshots to an exact released base."""
import argparse
import json
from pathlib import Path


def snapshot(path):
    line = next(line for line in Path(path).read_text().splitlines()
                if line.startswith("BIKE SOURCE SNAPSHOT "))
    return json.loads(line.split("BIKE SOURCE SNAPSHOT ", 1)[1])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline")
    parser.add_argument("save")
    parser.add_argument("saved_on")
    parser.add_argument("negative")
    parser.add_argument("positive")
    args = parser.parse_args()
    base = snapshot(args.baseline)
    old = {row["id"]: row for row in base["rows"]}
    assert len(old) == 15 and len(base["cards"]) == 45
    assert all(len(card["sha256"]) == 64 for card in base["cards"])
    for arm, name in (("save", args.save), ("saved-on", args.saved_on),
                      ("negative", args.negative), ("positive", args.positive)):
        text = Path(name).read_text()
        assert "0 failures arm=" + arm in text
        assert not any(line.startswith(("FAIL ", "SCRIPT ERROR", "ERROR:"))
                       for line in text.splitlines())
        actual = snapshot(name)
        assert actual["cards"] == base["cards"]
        assert len(actual["rows"]) == 15
        changed = {}
        for row in actual["rows"]:
            original = old[row["id"]]
            assert row["spec"] == original["spec"]
            differences = {key for key, value in original.items() if row[key] != value}
            if differences:
                changed[row["id"]] = differences
            on = arm in ("saved-on", "positive") and row["id"] in ("child_bike", "adult_bike")
            assert row["pair_enabled"] == on
            if on:
                expected_row = ("child_bike", "adult_bike").index(row["id"])
                assert row["pair_row"] == expected_row
                assert row["pair_path"].endswith("/bike_v1/" + row["id"] + "-residual.png")
            else:
                assert row["pair_row"] == -1 and not row["pair_path"]
        if arm in ("save", "negative"):
            assert not changed
        else:
            assert changed == {"child_bike": {"mesh", "textures"},
                               "adult_bike": {"mesh", "old_material", "textures"}}
        print(arm, "all 15 specifications / 45 cards exact; visual changes:", sorted(changed))
    print("All actual bike-only source parity checks passed.")


if __name__ == "__main__":
    main()
