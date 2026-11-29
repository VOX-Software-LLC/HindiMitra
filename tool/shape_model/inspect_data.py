"""Prints label statistics for a generated .npz and saves a contact sheet
(drawing | target pairs) so the synthetic handwriting can be eyeballed."""
import sys

import cv2
import numpy as np

NAMES = ['same', 'shape', 'proportion', 'alignment', 'missing', 'extra']

d = np.load(sys.argv[1])
Y = d['Y']
for i, n in enumerate(NAMES):
    print(f'{n:10s} mean {Y[:, i].mean():.2f}  p10 {np.percentile(Y[:, i], 10):.2f}  '
          f'p50 {np.median(Y[:, i]):.2f}  p90 {np.percentile(Y[:, i], 90):.2f}')
X = d['X']
k = min(24, len(X))
tiles = []
for i in range(k):
    pair = np.concatenate([X[i, :, :, 0], X[i, :, :, 1]], 1)
    heat = cv2.resize(d['H'][i], (64, 64), interpolation=cv2.INTER_NEAREST)
    tiles.append(np.pad(np.concatenate([pair, heat], 1), 2, constant_values=128))
rows = [np.concatenate(tiles[r * 4:(r + 1) * 4], 1) for r in range(k // 4)]
sheet = 255 - np.concatenate(rows, 0)
cv2.imwrite(sys.argv[2], cv2.resize(sheet, (sheet.shape[1] * 2, sheet.shape[0] * 2), interpolation=cv2.INTER_NEAREST))
for i in range(k):
    print(i, np.round(Y[i], 2))
