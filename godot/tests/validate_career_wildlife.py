#!/usr/bin/env python3
"""Validate emitted habitat placements, real resisted startle, and coupled physical encounter."""
import collections
import json
import math
import sys
from pathlib import Path

rows = [json.loads(l) for f in sys.argv[1:] for l in Path(f).read_text().splitlines() if l.strip()]
counts = collections.Counter()
placements = collections.defaultdict(set)
resisted = set()
hits = set()
startles = set()
for row in rows:
    k, d, trial = row['event'], row['data'], row['trial']
    counts[k] += 1
    if k == 'career_wildlife_sites':
        sites = d['sites']
        assert len({x['id'] for x in sites}) == len(sites)
        assert d['reused'] + d['added'] == len(sites)
        for site in sites:
            assert all(math.isfinite(x) for x in site['position'])
            placements[d['stage']].add(site['species'])
        if d['stage'] == 0:
            assert d['reused'] >= 4 and d['bird_crossings'] == 2
    elif k == 'career_target_resisted':
        resisted.add((trial, d['target']))
    elif k == 'career_hit':
        if d['category'] == 'RESISTED TARGET':
            hits.add((trial, d['target']))
    elif k == 'wildlife_startle':
        key = (trial, d['target'])
        assert key in resisted and key in hits and key not in startles, d
        assert d['animated_avoidance'] and d['visual_only'] and d['estimated_contact_delta_ns'] >= 0, d
        startles.add(key)
    elif k == 'wildlife_momentum':
        assert d['momentum_error'] < .01 and 0 <= d['ragdoll_momentum_error'] < .01, d
        assert d['energy_after_j'] <= d['energy_before_j'] + .01, d
        assert d['tire_mass'] > 0 and d['animal_mass'] > 0, d
        assert math.dist(d['impulse'], [d['animal_mass'] * (b-a) for a,b in zip(d['animal_before'],d['animal_after'])]) < .01, d
assert len(placements[0]) >= 4 and {'dairy_cow', 'mountain_hare', 'sheep'} <= placements[0]
assert 'sheep' in placements[1] and 'mountain_hare' in placements[1]
assert 'dairy_cow' not in placements[2] and placements[2] and placements[4]
assert startles and counts['wildlife_momentum'] >= 1
print(json.dumps({'events': len(rows), 'species_by_stage': {str(k): sorted(v) for k,v in placements.items()}, 'actual_startles': len(startles), 'coupled_ragdoll_impacts': counts['wildlife_momentum']}, indent=2))
