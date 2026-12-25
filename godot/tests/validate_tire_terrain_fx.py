#!/usr/bin/env python3
"""Validate emitted visual intents against actual contact telemetry."""
import collections
import json
import math
import sys
from pathlib import Path

counts = collections.Counter()
surfaces = set()
for filename in sys.argv[1:]:
    impact = None
    for line in Path(filename).read_text().splitlines():
        row = json.loads(line)
        k, d = row['event'], row['data']
        counts[k] += 1
        if k == 'terrain_spray':
            assert d['visual_only'], d
            if not d['active']:
                continue
            assert d['grounded'] and d['surface'] in {'GRASS', 'DIRT'}, d
            assert d['speed_mps'] >= .8 and d['load_ratio'] > 0 and d['slip_mps'] >= 0, d
            assert d['solver_patch_ns'] >= 0 and d['visual_strength'] > .5, d
            assert all(math.isfinite(x) for x in d['position'] + d['eject_direction']), d
            assert d['clumps'] <= (31 if d['low_cost'] else 62), d
            assert d['dust'] <= (22 if d['low_cost'] else 42), d
            surfaces.add(d['surface'])
        elif k == 'impact_metrics':
            impact = d
        elif k == 'rubber_fleck_burst':
            assert impact and any(word in impact['kind'] for word in ('STONE', 'BOULDER', 'ROCK')), d
            assert d['visual_only'] and d['impulse_ns'] > 0 and d['speed_mps'] >= 1.2, d
            assert math.isclose(d['impulse_ns'], impact['impulse_ns'], rel_tol=1e-5), d
            assert d['position'] == impact['position'] and d['particles'] <= (30 if d['low_cost'] else 72), d
assert surfaces == {'GRASS', 'DIRT'} and counts['rubber_fleck_burst'] >= 1, (surfaces, counts)
print(json.dumps({'events': sum(counts.values()), 'terrain_spray_events': counts['terrain_spray'], 'surfaces': sorted(surfaces), 'matched_rock_fleck_bursts': counts['rubber_fleck_burst']}, indent=2))
