"""Synthetic handwriting for the letter-shape model.

Each sample is a letter "written" from the app's stroke templates
(assets/data/stroke_templates.json) with controlled mistakes, and labels that
are computed exactly from those mistakes:

  same       1 if the drawing is the target letter, else 0
  shape      how closely each part follows the letter once size, slant and
             stretch are removed (wobble, parts moved or bent)
  proportion width/height kept (1) or squashed / stretched (0)
  alignment  top on the header line and bottom on the base line (vertical
             placement and size relative to the writing lines)
  missing    share of the letter's path not drawn (whole parts or pieces)
  extra      extra ink that is not part of the letter

plus a 16x16 map of where the missing parts should have been.

Input: two 64x64 channels over the whole square writing pad, (0) the drawing
and (1) the clean target letter, both drawn by `render` - a distance-based
anti-aliased line renderer that lib/services/shape_model.dart reproduces
exactly, so the phone feeds the model the same pixels it was trained on.
"""
import json
import math
import os
import sys

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
RES = 64          # input pixels per side
HEAT = 16         # missing-part map pixels per side
STEP = 0.012      # densify step, in pad units (the pad is 1 x 1)
TARGET_WIDTH = 1.6  # target channel line width, in pixels


def load_templates():
    d = json.load(open(os.path.join(ROOT, 'assets', 'data', 'stroke_templates.json'), encoding='utf-8'))
    out = []
    for k in sorted(d):
        strokes = [np.array([[p['x'], p['y']] for p in s], dtype=np.float64) for s in d[k]['strokes']]
        out.append((k, d[k]['character'], strokes))
    return out


def densify(stroke, step=STEP):
    """Evenly spaced points along a polyline (keeps both ends)."""
    if len(stroke) < 2:
        return stroke.copy()
    seg = np.diff(stroke, axis=0)
    lens = np.hypot(seg[:, 0], seg[:, 1])
    total = lens.sum()
    if total < 1e-9:
        return stroke[:1].copy()
    n = max(2, int(math.ceil(total / step)) + 1)
    cum = np.concatenate([[0], np.cumsum(lens)])
    t = np.linspace(0, total, n)
    x = np.interp(t, cum, stroke[:, 0])
    y = np.interp(t, cum, stroke[:, 1])
    return np.stack([x, y], 1)


def length(stroke):
    return float(np.hypot(*np.diff(stroke, axis=0).T).sum()) if len(stroke) > 1 else 0.0


_GRID = None


def _grid(res):
    global _GRID
    if _GRID is None or _GRID[0] != res:
        c = (np.arange(res) + 0.5) / res
        gx, gy = np.meshgrid(c, c)
        _GRID = (res, np.stack([gx.ravel(), gy.ravel()], 1))
    return _GRID[1]


def render(strokes, width_px, res=RES):
    """Anti-aliased lines: a pixel's value is clamp(w/2 + 0.5 - d, 0, 1) where
    d is the distance in pixels from the pixel centre to the nearest segment
    (a single point is a dot). Mirrored by ShapeModel.render in Dart."""
    img = np.zeros(res * res, dtype=np.float32)
    g = _grid(res)
    r = width_px / 2 + 0.5
    reach = r / res  # pixels further than this from a stroke stay 0
    for s in strokes:
        if len(s) == 0:
            continue
        # Only pixels near this stroke can be lit.
        near = ((g[:, 0] >= s[:, 0].min() - reach) & (g[:, 0] <= s[:, 0].max() + reach) &
                (g[:, 1] >= s[:, 1].min() - reach) & (g[:, 1] <= s[:, 1].max() + reach))
        idx = np.flatnonzero(near)
        if len(idx) == 0:
            continue
        gp = g[idx]
        if len(s) == 1:
            a = s[0]
            d = np.hypot(gp[:, 0] - a[0], gp[:, 1] - a[1]) * res
        else:
            a, b = s[:-1], s[1:]
            ab = b - a
            l2 = (ab ** 2).sum(1)
            l2[l2 == 0] = 1e-12
            # pixels x segments
            px = gp[:, None, 0] - a[None, :, 0]
            py = gp[:, None, 1] - a[None, :, 1]
            tt = np.clip((px * ab[None, :, 0] + py * ab[None, :, 1]) / l2[None], 0, 1)
            dx = px - tt * ab[None, :, 0]
            dy = py - tt * ab[None, :, 1]
            d = np.sqrt(dx * dx + dy * dy).min(1) * res
        img[idx] = np.maximum(img[idx], np.clip(r - d, 0, 1).astype(np.float32))
    return img.reshape(res, res)


def bbox(strokes):
    p = np.concatenate([s for s in strokes if len(s)])
    return p[:, 0].min(), p[:, 0].max(), p[:, 1].min(), p[:, 1].max()


def smooth_noise(n, rng, amp, waves=3):
    """Low-frequency 2-D wobble along a stroke of n points."""
    t = np.linspace(0, 1, n)
    out = np.zeros((n, 2))
    for _ in range(waves):
        f = rng.uniform(0.5, 3.0)
        ph = rng.uniform(0, 2 * math.pi, 2)
        out[:, 0] += np.sin(2 * math.pi * f * t + ph[0])
        out[:, 1] += np.sin(2 * math.pi * f * t + ph[1])
    return out / waves * amp


class Generator:
    def __init__(self, seed):
        self.rng = np.random.default_rng(seed)
        self.letters = load_templates()
        self.dense = [[densify(s) for s in strokes] for _, _, strokes in self.letters]
        self.target_img = [render(d, TARGET_WIDTH) for d in self.dense]
        # Letters that look alike, for hard "wrong letter" samples.
        flat = np.stack([im.ravel() for im in self.target_img])
        norm = flat / (np.linalg.norm(flat, axis=1, keepdims=True) + 1e-9)
        sim = norm @ norm.T
        np.fill_diagonal(sim, -1)
        self.similar = np.argsort(-sim, axis=1)[:, :6]

    def sample(self):
        rng = self.rng
        n = len(self.letters)
        ti = int(rng.integers(n))
        wrong = rng.random() < 0.2
        if wrong:
            di = int(self.similar[ti][rng.integers(6)]) if rng.random() < 0.6 else int(rng.integers(n))
            if di == ti:
                di = (ti + 1) % n
        else:
            di = ti
        clean = [s.copy() for s in self.dense[di]]
        total_len = sum(length(s) for s in clean)

        # How careful this "child" is: some near-perfect, most in between.
        care = rng.choice(['neat', 'normal', 'messy'], p=[0.3, 0.5, 0.2])
        wob = {'neat': 0.006, 'normal': 0.018, 'messy': 0.04}[care] * rng.uniform(0.3, 1.2)
        part_off = {'neat': 0.008, 'normal': 0.025, 'messy': 0.06}[care] * rng.uniform(0.2, 1.2)

        # 1. Mistakes inside the letter: wobble, parts moved / turned / resized.
        drawn, keep = [], []
        for s in clean:
            p = s + smooth_noise(len(s), rng, wob) + rng.normal(0, 0.0015, s.shape)
            c = p.mean(0)
            ang = rng.normal(0, 0.06 if care != 'messy' else 0.14)
            sc = 1 + rng.normal(0, 0.04 if care != 'messy' else 0.1)
            rot = np.array([[math.cos(ang), -math.sin(ang)], [math.sin(ang), math.cos(ang)]])
            p = (p - c) @ rot.T * sc + c + rng.normal(0, part_off, 2)
            drawn.append(p)
            keep.append(np.ones(len(s), bool))

        # 2. Missing parts: a whole stroke, or a piece of one.
        if not wrong:
            r = rng.random()
            if r < 0.22 and len(drawn) >= 2:
                k = int(rng.integers(len(drawn)))
                keep[k][:] = False
            elif r < 0.36:
                k = int(rng.integers(len(drawn)))
                m = len(keep[k])
                cut = int(m * rng.uniform(0.25, 0.85))
                if rng.random() < 0.5:
                    keep[k][:cut] = False
                else:
                    keep[k][m - cut:] = False

        # Correspondence: the clean point each drawn point came from.
        undo_src = [c.copy() for c in clean]

        # 3. Global stretch (proportion), slant, size and position on the pad.
        sx = math.exp(rng.normal(0, 0.06 if care == 'neat' else 0.16))
        sy = math.exp(rng.normal(0, 0.04 if care == 'neat' else 0.1))
        tilt = rng.normal(0, 0.05 if care != 'messy' else 0.12)
        size = math.exp(rng.normal(0, 0.06 if care == 'neat' else 0.18))
        dy = rng.normal(0, 0.02 if care == 'neat' else 0.07)
        dx = rng.normal(0, 0.06)
        x0, x1, y0, y1 = bbox(clean)
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        ct, st = math.cos(tilt), math.sin(tilt)

        def glob(p):
            q = p - [cx, cy]
            q = q * [sx * size, sy * size]
            q = q @ np.array([[ct, -st], [st, ct]]).T
            return q + [cx + dx, cy + dy]

        drawn = [glob(p) for p in drawn]

        # 4. Extra ink: a scribble or a doubled part.
        extra_strokes = []
        if rng.random() < 0.15:
            if rng.random() < 0.5:
                n_pts = int(rng.integers(12, 40))
                start = rng.uniform(0.15, 0.85, 2)
                walk = np.cumsum(rng.normal(0, 0.02, (n_pts, 2)) + rng.normal(0, 0.012, 2), 0)
                extra_strokes.append(np.clip(start + walk, 0.02, 0.98))
            else:
                k = int(rng.integers(len(drawn)))
                extra_strokes.append(drawn[k] + rng.normal(0, 0.05, 2))

        # Strokes as written (dropped pieces removed; a cut stroke may split in two).
        written = []
        for p, kp in zip(drawn, keep):
            idx = np.flatnonzero(kp)
            if len(idx) == 0:
                continue
            breaks = np.flatnonzero(np.diff(idx) > 1)
            for part in np.split(idx, breaks + 1):
                written.append(p[part])
        written += extra_strokes
        written = [np.clip(w, 0.0, 1.0) for w in written]
        if not written:
            return self.sample()

        width = float(rng.uniform(1.0, 3.4))
        img = render(written, width)

        # ---- labels ----
        same = 0.0 if wrong else 1.0
        if wrong:
            shape = 0.0
        else:
            # Undo the global transform; what is left is the letter's own shape error.
            inv_t = np.array([[ct, st], [-st, ct]])
            errs = []
            for p, src, kp in zip(drawn, undo_src, keep):
                if not kp.any():
                    continue
                q = (p[kp] - [cx + dx, cy + dy]) @ inv_t.T / [sx * size, sy * size] + [cx, cy]
                errs.append(np.hypot(*(q - src[kp]).T))
            e = np.concatenate(errs)
            h = max(x1 - x0, y1 - y0)
            shape = float(np.clip(1 - e.mean() / h / 0.12, 0, 1))
        tgt = self.dense[ti]
        tx0, tx1, ty0, ty1 = bbox(tgt)
        wx0, wx1, wy0, wy1 = bbox(written)
        t_aspect = (tx1 - tx0) / max(ty1 - ty0, 1e-3)
        w_aspect = (wx1 - wx0) / max(wy1 - wy0, 1e-3)
        stretch = abs(math.log(sx / sy)) if not wrong else abs(math.log(max(w_aspect, 1e-3) / max(t_aspect, 1e-3)))
        proportion = float(np.clip(1 - stretch / math.log(1.7), 0, 1))
        # Vertical placement of the letter body against the target's lines.
        body = [glob(c) for c in clean] if not wrong else written
        _, _, by0, by1 = bbox(body)
        th = ty1 - ty0
        alignment = float(np.clip(1 - (abs(by0 - ty0) + abs(by1 - ty1)) / 2 / (0.22 * th), 0, 1))
        dropped = sum(length(c[~kp]) if (~kp).sum() > 1 else 0.0 for c, kp in zip(clean, keep))
        missing = 1.0 if wrong else float(np.clip(dropped / total_len, 0, 1))
        extra = float(np.clip(sum(length(s) for s in extra_strokes) / total_len, 0, 1)) if extra_strokes else 0.0

        heat = np.zeros((HEAT, HEAT), np.float32)
        if not wrong:
            miss_parts = []
            for p, kp in zip(drawn, keep):
                if (~kp).any():
                    miss_parts.append(np.clip(p[~kp], 0, 1))
            if miss_parts:
                heat = render(miss_parts, 1.0, HEAT)
        heat_mask = 0.0 if wrong else 1.0

        x = np.stack([img, self.target_img[ti]], -1)
        y = np.array([same, shape, proportion, alignment, missing, extra], np.float32)
        return x, y, heat, heat_mask, ti, di


def build(n, seed, out):
    g = Generator(seed)
    X = np.zeros((n, RES, RES, 2), np.uint8)
    Y = np.zeros((n, 6), np.float32)
    H = np.zeros((n, HEAT, HEAT), np.uint8)
    M = np.zeros(n, np.float32)
    T = np.zeros(n, np.int16)
    D = np.zeros(n, np.int16)
    for i in range(n):
        x, y, h, m, ti, di = g.sample()
        X[i] = np.round(x * 255)
        Y[i], H[i], M[i], T[i], D[i] = y, np.round(h * 255), m, ti, di
    np.savez_compressed(out, X=X, Y=Y, H=H, M=M, T=T, D=D)


if __name__ == '__main__':
    n, seed, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
    build(n, seed, out)
    print('wrote', out, n)
