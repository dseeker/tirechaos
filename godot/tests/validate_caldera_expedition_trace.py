#!/usr/bin/env python3
"""Independently verify genuine native playtest events, never generate them."""
import collections
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from test_web import validate_physical_finish


def main(path):
    trials = collections.defaultdict(list)
    for line in Path(path).read_text().splitlines():
        event = json.loads(line)
        trials[event['trial']].append(event)
    seen = set()
    cumulative_path = 0
    passed = False
    contact_proofs = 0
    previous_score = 0
    completed = 0
    active_map = {'regional_map': True, 'map_boundary_policy': 'regional_local_floor',
                  'physical_bounds': [-2240.0, 2240.0, -2240.0, 2240.0]}
    for trial, events in sorted(trials.items()):
        loadouts = [e['data'] for e in events if e['event'] == 'career_launch_loadout']
        if not loadouts:
            continue
        assert len(loadouts) == 1, (trial, loadouts)
        loadout = loadouts[0]
        assert loadout['career_mode'] == 0 and loadout['career_tire_id'] == 'luxury_car'
        assert loadout['variant'] == -1 and loadout['consumable'] == 0 and loadout['stock'] == {}
        assert loadout['stage_hit_count'] == len(seen) and loadout['stage_score'] == previous_score
        assert not any(e['event'] in ('powerup_used', 'career_variant_armed') for e in events)
        by_event = collections.defaultdict(list)
        for e in events:
            by_event[e['event']].append(e)
        for hit in by_event['career_hit']:
            data = hit['data']
            target = data['target']
            assert target not in seen and data['evidence_ns'] > 0 and data['speed_mps'] > 0, data
            seen.add(target)
            if target.startswith('B3-EXP-'):
                contacts = [e for e in by_event['contact'] if e['data']['body'] == target and e['seq'] < hit['seq']]
                # Fragment chain collisions use their own evidence events; our
                # tested direct expedition contacts must be actual tire contact.
                assert contacts, (trial, data)
                contact_proofs += 1
        assert len(by_event['run_complete']) == 1 and len(by_event['career_attempt_result']) == 1, trial
        complete = by_event['run_complete'][0]['data']
        result = by_event['career_attempt_result'][0]['data']
        validate_physical_finish(complete, result, active_map)
        assert result['hits'] == len(seen) and set(result['challenge_metrics']['hit_ids']) == seen
        assert result['score'] == complete['stage_score'] and result['score'] >= previous_score
        assert result['hit_goal'] == 6 and not result['ability_used']
        previous_score = result['score']
        cumulative_path += complete['path_length']
        completed += 1
        passed = result['passed']
        print(f"PASS trial={trial} {complete['reason']} path={complete['path_length']:.3f}m score={previous_score} hits={len(seen)} passed={passed}")
    assert passed and previous_score >= 3000 and len(seen) >= 6 and contact_proofs >= 4
    print(f"PASS clean gate: trials={completed}, path={cumulative_path:.3f}m, score={previous_score}, unique={len(seen)}, actual expedition direct contacts={contact_proofs}")


if __name__ == '__main__':
    main(sys.argv[1])
