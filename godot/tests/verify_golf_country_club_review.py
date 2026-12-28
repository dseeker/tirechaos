#!/usr/bin/env python3
"""Strict actual Golf physical, full-course and record-file parity."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path


def require_review(path: Path, count: int) -> str:
    text = path.read_text()
    if 'SCRIPT ERROR' in text or 'FAIL ' in text or f'GOLF COUNTRY CLUB REVIEW {count} assertions, 0 failures' not in text:
        raise ValueError(f'Actual chapter/input/physics review failed: {path}')
    rows = [line for line in text.splitlines() if line.startswith('GOLF_COUNTRY_CLUB_PHYSICAL ')]
    if len(rows) != 1:
        raise ValueError(f'Expected exactly one actual physical witness: {path}')
    return rows[0]


def require_course(path: Path) -> tuple[list[str], list[dict]]:
    text = path.read_text()
    if 'SCRIPT ERROR' in text or 'FAIL ' in text or 'ADVANCED GOLF ONLY QA 92 assertions, 0 failures' not in text:
        raise ValueError(f'Actual normal all-18-hole completion failed: {path}')
    rows = [line for line in text.splitlines() if line.startswith('RESULT ')]
    records = [json.loads(row[row.index('{'):row.rindex('}') + 1]) for row in rows]
    if len(rows) != 22 or sum(row['reached'] for row in records) != 18:
        raise ValueError(f'All 18 physical greens not witnessed: {path}')
    if records[-1]['total_strokes'] != 24 or records[-1]['total_par'] != 54 or records[-1]['score'] != 2550:
        raise ValueError(f'Actual score/stroke/par changed: {path}')
    return rows, records


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    for arm in ('off', 'on', 'negative'):
        for kind in ('review', 'course', 'record'):
            parser.add_argument(f'--{kind}-{arm}', type=Path, required=True)
    args = parser.parse_args()
    witnesses = [require_review(getattr(args, f'review_{arm}'), 69 if arm == 'on' else 33) for arm in ('off','on','negative')]
    courses = [require_course(getattr(args, f'course_{arm}')) for arm in ('off','on','negative')]
    saves = [getattr(args, f'record_{arm}').read_bytes() for arm in ('off','on','negative')]
    if not witnesses[0] == witnesses[1] == witnesses[2] or not courses[0][0] == courses[1][0] == courses[2][0] or not saves[0] == saves[1] == saves[2]:
        raise SystemExit('FAIL exact actual physical/course/save mismatch')
    records = courses[0][1]
    print(json.dumps({'result':'GREEN', 'physical_sha256':hashlib.sha256(witnesses[0].encode()).hexdigest(),
                      'full_course_results_sha256':hashlib.sha256('\n'.join(courses[0][0]).encode()).hexdigest(),
                      'normal_record_bytes_sha256':hashlib.sha256(saves[0]).hexdigest(), 'real_launches':len(records),
                      'greens':sum(row['reached'] for row in records), 'strokes':records[-1]['total_strokes'], 'par':records[-1]['total_par'],
                      'score':records[-1]['score'], 'actual_distance_m':sum(row['distance_m'] for row in records),
                      'actual_rolling_s':sum(row['duration_s'] for row in records)},indent=2))


if __name__ == '__main__':
    main()
