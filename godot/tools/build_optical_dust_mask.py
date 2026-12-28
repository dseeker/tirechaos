#!/usr/bin/env python3
"""Derive a linear dust mask from a pinned, genuine public-domain sensor photograph."""
from pathlib import Path
import argparse
import hashlib

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

SOURCE_SHA = 'd0801a153c1d1d855331afb3e28a26ff648e4ffb36fa26e02909e925946a980d'


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('output', type=Path)
    args = p.parse_args()
    if hashlib.sha256(args.source.read_bytes()).hexdigest() != SOURCE_SHA:
        raise ValueError('Wrong photographic source')
    with Image.open(args.source) as im:
        if im.size != (4752, 3168):
            raise ValueError('Unexpected photograph dimensions')
        samples = np.asarray(im.convert('L').resize((960, 640), Image.Resampling.LANCZOS), dtype=np.float32) / 255.0
    # Remove the uneven wall illumination/vignette and the original high-ISO
    # noise; retain only locally darker actual optical contamination.
    smooth = gaussian_filter(samples, 1.25, mode='reflect')
    background = gaussian_filter(smooth, 13.0, mode='reflect')
    contrast = np.clip((background - smooth - 0.024) / 0.132, 0.0, 1.0)
    mask = np.rint(contrast * contrast * (3.0 - 2.0 * contrast) * 255.0).astype(np.uint8)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(mask).save(args.output, optimize=True)
    print('Mask SHA256:', hashlib.sha256(args.output.read_bytes()).hexdigest())
    print('Nonzero coverage:', np.count_nonzero(mask) / mask.size, 'mean:', mask.mean()/255.0)


if __name__ == '__main__':
    main()
