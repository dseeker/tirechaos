#!/usr/bin/env python3
"""Strict exact physical witness comparison for actual Godot Creator arms."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path


def load(path: Path, expected_count: int) -> tuple[str, dict]:
    log = path.read_text()
    if 'SCRIPT ERROR' in log or 'FAIL ' in log or f'CREATOR APRON REVIEW {expected_count} assertions, 0 failures' not in log:
        raise ValueError(f'Actual game test did not pass: {path}')
    lines = [line for line in log.splitlines() if line.startswith('CREATOR_APRON_PHYSICAL ')]
    if len(lines) != 1:
        raise ValueError(f'Expected one actual solver witness: {path}')
    row = json.loads(lines[0].removeprefix('CREATOR_APRON_PHYSICAL '))
    ticks = [frame['tick'] for frame in row['rows']]
    if len(ticks) < 4 or any(b <= a for a, b in zip(ticks, ticks[1:])):
        raise ValueError(f'Actual sampled tick witness invalid: {path}')
    if row['terminal']['running'] or row['terminal']['hits'] < 1:
        raise ValueError(f'Actual hit/terminal absent: {path}')
    if row['layout'] != row['terminal_layout']:
        raise ValueError(f'Actual layout mutated: {path}')
    return lines[0], row


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    for flag in ('off', 'on', 'negative'):
        parser.add_argument(f'--{flag}', type=Path, required=True)
    args = parser.parse_args()
    branches = [load(args.off, 17), load(args.on, 39), load(args.negative, 17)]
    if not branches[0][0] == branches[1][0] == branches[2][0]:
        raise SystemExit('FAIL exact actual physical witness mismatch')
    witness, row = branches[0]
    print(json.dumps({'result': 'GREEN', 'exact_witness_sha256': hashlib.sha256(witness.encode()).hexdigest(),
                      'solver_samples': len(row['rows']), 'terminal_tick': row['terminal']['tick'],
                      'actual_hits': row['terminal']['hits'], 'terminal_position': row['terminal']['position']}, indent=2))


if __name__ == '__main__':
    main()
