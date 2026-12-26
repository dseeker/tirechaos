#!/usr/bin/env python3
"""Validate actual parked-scene visual coverage and build a review contact sheet.

This is not a photorealism score, a frame-rate benchmark, or natural gameplay.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
from statistics import median
from PIL import Image, ImageDraw, ImageOps

LABELS = ['01-launch-wide', '02-launch-ground', '03-flank-left', '04-flank-right']
NAMES = ['Irish Meadows', 'Highland', 'Dolomite', 'Caldera', 'Swiss Alps', 'Everest']

def check_directory(path: Path, sha: str, expected_stage: int | None = None):
    m = json.loads((path / 'coverage.json').read_text())
    assert m['source_commit'] == sha and m['schema'] == 1
    assert m['renderer'] == 'forward_plus' and m['physical_units'] and m['profile_active']
    assert any(v in m['adapter'].lower() for v in ('llvmpipe', 'lavapipe')), m['adapter']
    stage = m['stage']
    assert 0 <= stage < len(NAMES) and m['stage_name'] == NAMES[stage]
    if expected_stage is not None:
        assert stage == expected_stage
    lo_x, hi_x, lo_z, hi_z = m['bounds']
    start = m['start_tire']
    assert m['radius_m'] > 0 and lo_x < start[0] < hi_x and lo_z < start[2] < hi_z
    assert [row['label'] for row in m['shots']] == LABELS
    metrics = []
    for i, row in enumerate(m['shots']):
        assert row['state'] == 'READY' and math.dist(row['tire_position'], start) < .001
        assert all(math.isfinite(x) for k in ('site', 'camera_position', 'camera_forward', 'look') for x in row[k])
        assert 40 <= row['fov'] <= 90 and abs(math.hypot(*row['camera_forward']) - 1) < .001
        assert math.dist(row['camera_position'], row['look']) > .1
        site = row['site']
        assert lo_x <= site[0] <= hi_x and lo_z <= site[2] <= hi_z
        if i >= 2:
            assert site[1] < start[1] - 1.0 and abs(site[2] - start[2]) > 1.0
            assert (site[2] < start[2]) == (i == 2)
        path_png = path / (row['label'] + '.png')
        assert hashlib.sha256(path_png.read_bytes()).hexdigest() == row['sha256']
        with Image.open(path_png) as im:
            assert im.format == 'PNG' and list(im.size) == row['size']
            assert im.width >= 480 and im.height >= 270
            # Display luma is a diagnostic only, never acceptance of artwork.
            pixels = list(im.convert('L').getdata())
            assert max(pixels) - min(pixels) >= 30, f'Blank or constant frame: {path_png}'
            metrics.append({'label': row['label'], 'median_display_luma': median(pixels),
                            'below_16_fraction': sum(x < 16 for x in pixels)/len(pixels),
                            'above_245_fraction': sum(x > 245 for x in pixels)/len(pixels)})
    print(f"PASS stage {stage}: {m['stage_name']}, four actual PNGs, real profile, stationary tire")
    return m, metrics

def main():
    p = argparse.ArgumentParser()
    p.add_argument('--commit', required=True)
    p.add_argument('--dir', type=Path, required=True)
    p.add_argument('--stage', type=int)
    p.add_argument('--combine', action='store_true')
    args = p.parse_args()
    if not args.combine:
        _, metrics = check_directory(args.dir, args.commit, args.stage)
        (args.dir / 'display-luma.json').write_text(json.dumps(metrics, indent=2)+'\n')
        return
    results = [check_directory(args.dir / f'world-profile-stage-{i}', args.commit, i) for i in range(6)]
    width, height, padding, title_h, row_h = 1960, 0, 10, 78, 315
    height = title_h + row_h*6 + padding
    board = Image.new('RGB', (width, height), '#10202d')
    draw = ImageDraw.Draw(board)
    draw.text((16, 10), 'TIRE CHAOS | v0.4 native world-profile review', fill='white', font_size=25)
    draw.text((16, 44), f'Actual Forward+ CPU Vulkan frames | camera-only inspection | not GPU performance or a natural run | {args.commit[:12]}', fill='#a4c4d5', font_size=17)
    names = ['Launch landscape', 'Ground / tire scale', 'Left flank', 'Right flank']
    for i, (m, metrics) in enumerate(results):
        y = title_h + row_h*i
        draw.text((16, y), NAMES[i], fill='#ffca72', font_size=20)
        for j, label in enumerate(LABELS):
            x = padding + 490*j
            with Image.open(args.dir / f'world-profile-stage-{i}' / f'{label}.png') as im:
                board.paste(ImageOps.contain(im.convert('RGB'), (480, 270)), (x, y+28))
            draw.text((x+4, y+300), names[j], fill='#d2e6ef', font_size=13)
    board.save(args.dir / 'world-profile-review.jpg', quality=91)
    (args.dir/'world-profile-review.json').write_text(json.dumps([{'manifest':m,'metrics':metrics} for m,metrics in results], indent=2)+'\n')

if __name__ == '__main__':
    main()
