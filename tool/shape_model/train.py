"""Trains the letter-shape model and exports it for the app.

  python train.py <data dir> [epochs]

Reads train_*.npz / val.npz / test.npz written by gen.py, trains a compact CNN
(drawing + target letter in, 6 scores and a 16x16 missing-part map out),
reports test metrics, and writes
  assets/models/letter_shape.tflite         the model (float16 weights)
  tool/shape_model/metrics.json             test results
  test/fixtures/shape_model_render.json     rendering check for the Dart side
"""
import glob
import json
import os
import sys

import numpy as np
import tensorflow as tf

import gen

ROOT = gen.ROOT
NAMES = ['same', 'shape', 'proportion', 'alignment', 'missing', 'extra']
LOSS_W = np.array([2.0, 1.5, 1.0, 1.0, 1.5, 1.0], np.float32)


def load(paths):
    parts = [np.load(p) for p in paths]
    cat = lambda k: np.concatenate([p[k] for p in parts])
    return cat('X'), cat('Y'), cat('H'), cat('M'), cat('T'), cat('D')


def build_model():
    inp = tf.keras.Input((gen.RES, gen.RES, 2), name='input')

    def block(x, f):
        x = tf.keras.layers.Conv2D(f, 3, padding='same', use_bias=False)(x)
        x = tf.keras.layers.BatchNormalization()(x)
        return tf.keras.layers.ReLU()(x)

    x = block(inp, 32); x = block(x, 32); x = tf.keras.layers.MaxPool2D()(x)      # 32
    x = block(x, 64); x = block(x, 64); x = tf.keras.layers.MaxPool2D()(x)        # 16
    f16 = x
    x = block(x, 128); x = block(x, 128); x = tf.keras.layers.MaxPool2D()(x)      # 8
    x = block(x, 192)
    f8 = x
    g = tf.keras.layers.Concatenate()([tf.keras.layers.GlobalAveragePooling2D()(x),
                                       tf.keras.layers.GlobalMaxPooling2D()(x)])
    g = tf.keras.layers.Dense(192, activation='relu')(g)
    g = tf.keras.layers.Dropout(0.2)(g)
    scores = tf.keras.layers.Dense(6, activation='sigmoid', name='scores')(g)

    h = tf.keras.layers.Concatenate()([f16, tf.keras.layers.UpSampling2D()(f8)])
    h = block(h, 64)
    heat = tf.keras.layers.Conv2D(1, 1, activation='sigmoid', name='heat')(h)
    return tf.keras.Model(inp, [scores, heat])


def scores_loss(y, p):
    p = tf.clip_by_value(p, 1e-6, 1 - 1e-6)
    bce = -(y * tf.math.log(p) + (1 - y) * tf.math.log(1 - p))
    return tf.reduce_mean(bce * LOSS_W, axis=-1)


def auc(y, s):
    order = np.argsort(s)
    ranks = np.empty(len(s)); ranks[order] = np.arange(1, len(s) + 1)
    pos = y == 1
    n1, n0 = pos.sum(), (~pos).sum()
    return float((ranks[pos].sum() - n1 * (n1 + 1) / 2) / (n1 * n0))


def evaluate(pred_scores, pred_heat, Y, H, M):
    out = {}
    same_true = Y[:, 0] == 1
    same_pred = pred_scores[:, 0] >= 0.5
    out['same_accuracy'] = float((same_true == same_pred).mean())
    out['same_auc'] = auc(Y[:, 0], pred_scores[:, 0])
    out['right_letter_rejected'] = float((~same_pred[same_true]).mean())
    out['wrong_letter_accepted'] = float(same_pred[~same_true].mean())
    for i, n in enumerate(NAMES[1:], 1):
        rows = same_true if n not in ('proportion', 'alignment', 'extra') else np.ones(len(Y), bool)
        err = np.abs(pred_scores[rows, i] - Y[rows, i])
        out[f'{n}_mae'] = float(err.mean())
        out[f'{n}_within_0.1'] = float((err <= 0.1).mean())
        out[f'{n}_corr'] = float(np.corrcoef(pred_scores[rows, i], Y[rows, i])[0, 1])
    # Missing parts found: right letter with >= 8 % of the path missing.
    miss = same_true & (Y[:, 4] >= 0.08)
    out['missing_detected'] = float((pred_scores[miss, 4] >= 0.04).mean())
    complete = same_true & (Y[:, 4] == 0)
    out['complete_flagged_missing'] = float((pred_scores[complete, 4] >= 0.08).mean())
    # Where: the hottest predicted cell lies on (or next to) a truly missing cell.
    hits = []
    for i in np.flatnonzero(miss & (M > 0)):
        t = H[i] > 0.25
        if not t.any():
            continue
        t = tf.nn.max_pool2d(t[None, :, :, None].astype(np.float32), 3, 1, 'SAME').numpy()[0, :, :, 0] > 0
        k = np.unravel_index(np.argmax(pred_heat[i, :, :, 0]), t.shape)
        hits.append(bool(t[k]))
    out['missing_located'] = float(np.mean(hits)) if hits else None
    return out


def main():
    data = sys.argv[1]
    epochs = int(sys.argv[2]) if len(sys.argv) > 2 else 24
    tf.keras.utils.set_random_seed(7)
    Xtr, Ytr, Htr, Mtr, _, _ = load(sorted(glob.glob(os.path.join(data, 'train_*.npz'))))
    Xva, Yva, Hva, Mva, _, _ = load([os.path.join(data, 'val.npz')])
    Xte, Yte, Hte, Mte, Tte, Dte = load([os.path.join(data, 'test.npz')])
    f = lambda X: X.astype(np.float32) / 255
    # Map target with its mask as a second channel (wrong-letter samples have
    # no meaningful missing-part map, so they don't train it).
    hm = lambda H, M: np.stack([H.astype(np.float32) / 255,
                                np.broadcast_to(M[:, None, None], H.shape).astype(np.float32)], -1)
    print('train', len(Xtr), 'val', len(Xva), 'test', len(Xte))

    def heat_loss(y, p):
        t, m = y[..., :1], y[..., 1:]
        p = tf.clip_by_value(p, 1e-6, 1 - 1e-6)
        bce = -(t * tf.math.log(p) + (1 - t) * tf.math.log(1 - p))
        return tf.reduce_mean(bce * m, axis=[1, 2, 3])

    model = build_model()
    model.summary(line_length=100)
    model.compile(optimizer=tf.keras.optimizers.Adam(2e-3),
                  loss={'scores': scores_loss, 'heat': heat_loss},
                  loss_weights={'scores': 1.0, 'heat': 2.0})
    cb = [tf.keras.callbacks.ReduceLROnPlateau(patience=2, factor=0.4, verbose=1),
          tf.keras.callbacks.EarlyStopping(patience=5, restore_best_weights=True, verbose=1)]
    model.fit(f(Xtr), {'scores': Ytr, 'heat': hm(Htr, Mtr)},
              validation_data=(f(Xva), {'scores': Yva, 'heat': hm(Hva, Mva)}),
              epochs=epochs, batch_size=128, callbacks=cb, verbose=2)

    ps, ph = model.predict(f(Xte), batch_size=256, verbose=0)
    metrics = evaluate(ps, ph, Yte, Hte.astype(np.float32) / 255, Mte)

    # Export: float16 weights keep it small with no loss of accuracy.
    conv = tf.lite.TFLiteConverter.from_keras_model(model)
    conv.optimizations = [tf.lite.Optimize.DEFAULT]
    conv.target_spec.supported_types = [tf.float16]
    tfl = conv.convert()
    out_dir = os.path.join(ROOT, 'assets', 'models')
    os.makedirs(out_dir, exist_ok=True)
    out_path = os.path.join(out_dir, 'letter_shape.tflite')
    open(out_path, 'wb').write(tfl)

    # The converted model must agree with the trained one.
    it = tf.lite.Interpreter(model_content=tfl)
    it.allocate_tensors()
    ins, outs = it.get_input_details()[0], it.get_output_details()
    diffs = []
    for i in range(200):
        it.set_tensor(ins['index'], f(Xte[i:i + 1]))
        it.invoke()
        got = {tuple(o['shape']): it.get_tensor(o['index']) for o in outs}
        diffs.append(np.abs(got[(1, 6)] - ps[i:i + 1]).max())
    metrics['tflite_max_diff'] = float(np.max(diffs))
    metrics['tflite_bytes'] = len(tfl)
    metrics['test_samples'] = int(len(Xte))
    metrics['outputs'] = [{'name': o['name'], 'shape': [int(v) for v in o['shape']]} for o in outs]
    json.dump(metrics, open(os.path.join(os.path.dirname(__file__), 'metrics.json'), 'w'), indent=2)
    print(json.dumps(metrics, indent=2))

    # Rendering check for Dart: a few letters drawn by gen.render.
    letters = gen.load_templates()
    fixture = []
    for k in (0, 13, 20, 48):
        lid, ch, strokes = letters[k]
        dense = [gen.densify(s) for s in strokes]
        moved = [s * 0.9 + 0.04 for s in dense]
        fixture.append({'letterId': lid, 'width': 2.2,
                        'strokes': [[[round(float(x), 6), round(float(y), 6)] for x, y in s] for s in moved],
                        'pixels': [round(float(v), 5) for v in gen.render(moved, 2.2).ravel()]})
    fx_dir = os.path.join(ROOT, 'test', 'fixtures')
    os.makedirs(fx_dir, exist_ok=True)
    json.dump(fixture, open(os.path.join(fx_dir, 'shape_model_render.json'), 'w'))


if __name__ == '__main__':
    main()
