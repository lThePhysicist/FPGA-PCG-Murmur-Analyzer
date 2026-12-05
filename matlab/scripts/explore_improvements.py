"""explore_improvements.py - experiments to raise sensitivity (especially for WEAK murmurs).

SAME protocol as run_02_train_evaluate.m in MATLAB (Statistics Toolbox
olmayan makinede calissin diye Python/scikit-learn):
  * PATIENT-wise stratified 5 folds, 10 repeats (a patient is never in both training and test)
  * Tree size / threshold / weight chosen by nested 4-fold patient-wise CV (test fold unseen)
  * Augmentation (6 copies) on training folds only
  * Test: original records only, SAME integer decision as hardware: num*2^16 < den*K -> left
  * Invalid segmentation ("Err" on the board) = no alarm
Every variant is a decision tree over the 4 ratio features the hardware already
computes -> RTL unchanged, only the table in pcg_params_pkg.sv changes.

Girdi: cache_py.mat (MATLAB: results/feature_cache.mat'tan aktarilir)
Kullanim: python3 scripts/explore_improvements.py <cache_py.mat> <cikti.json>
"""
import json, sys
import numpy as np
from scipy.io import loadmat
from sklearn.tree import DecisionTreeClassifier

C = loadmat(sys.argv[1])
y = C['y'].ravel().astype(int); subj = C['subj'].ravel().astype(int)
valid = C['valid'].ravel() > 0; grade = C['grade'].ravel()
Xo, Xa = C['Xo'].astype(float), C['Xa'].astype(float)
NUM, DEN = C['NUM'].astype(np.int64), C['DEN'].astype(np.int64)
n = len(y); weak = (y == 1) & (grade == 3); strong = (y == 1) & (grade == 4)
NAMES = ['R_sd', 'R_sp', 'R_ss', 'R_mf']
GRID = list(zip([1, 2, 3, 4, 6, 8], [20, 20, 15, 15, 10, 10]))   # (splits, min leaf) = run_02


def group_folds(s, lab, k, seed):
    """pcg_group_folds.m: patient-wise, stratified by patient label."""
    u, g = np.unique(s, return_inverse=True)
    sl = np.zeros(len(u), int); np.maximum.at(sl, g, lab)
    rs = np.random.default_rng(seed); sf = np.zeros(len(u), int)
    for c in (0, 1):
        ii = rs.permutation(np.flatnonzero(sl == c)); sf[ii] = np.arange(len(ii)) % k
    return sf[g]


def train(idx, feat, splits, leaf, wpos):
    X = [Xo[idx]] + [Xa[idx, k, :] for k in range(Xa.shape[1])]
    X = np.vstack(X)[:, feat]; Y = np.tile(y[idx], Xa.shape[1] + 1)
    ok = ~np.isnan(X).any(1); X, Y = X[ok], Y[ok]
    # Prior 'uniform' (MATLAB) = equal class weights; wpos > 1 -> a missed murmur costs more
    w = np.where(Y == 1, wpos * 0.5 / max(1, Y.sum()), 0.5 / max(1, (Y == 0).sum()))
    m = DecisionTreeClassifier(max_leaf_nodes=splits + 1, min_samples_leaf=leaf, random_state=0)
    return m.fit(X, Y, sample_weight=w), feat


def compile_tree(model, t):
    """pcg_tree_compile.m: Q16 threshold table; leaf: p(murmur) > t."""
    m, feat = model; tr = m.tree_; nodes = []
    for i in range(tr.node_count):
        v = tr.value[i, 0]; p1 = v[1] / v.sum()
        if tr.children_left[i] < 0:
            nodes.append((-1, 0, 0, 0, int(p1 > t)))   # feat -1 = yaprak
        else:
            nodes.append((feat[tr.feature[i]], int(round(tr.threshold[i] * 2**16)),
                          tr.children_left[i], tr.children_right[i], 0))
    return nodes


FALLBACK = False   # True: decide even on poorly segmented records (if denominators > 0)


def hw_predict(T, idx):
    """Same integer decision as pcg_tree_predict.m / tree_classifier.sv."""
    out = np.zeros(len(idx), int)
    for o, r in enumerate(idx):
        if not valid[r] and not (FALLBACK and (DEN[r, :2] > 0).all()): continue
        i = 0
        while T[i][0] >= 0:
            f, K, L, R, _ = T[i]
            i = L if NUM[r, f] * 2**16 <= DEN[r, f] * K else R
        out[o] = T[i][4]
    return out


def bacc(yy, p):
    se = ((yy == 1) & (p == 1)).sum() / max(1, (yy == 1).sum())
    sp = ((yy == 0) & (p == 0)).sum() / max(1, (yy == 0).sum())
    return (se + sp) / 2, se, sp


def run_variant(feat, tset, wset, fb=False, R=10, K=5, KI=4):
    global FALLBACK; FALLBACK = fb
    preds = np.zeros((n, R), int); chosen = []
    for r in range(R):
        fold = group_folds(subj, y, K, 1 + r)
        for f in range(K):
            tr = np.flatnonzero(fold != f); te = np.flatnonzero(fold == f)
            inner = group_folds(subj[tr], y[tr], KI, 100 * r + f)
            best, hp = -1, None
            for (s, l) in GRID:
                for w in wset:
                    pin = {t: np.zeros(len(tr), int) for t in tset}
                    for q in range(KI):
                        a, b = tr[inner != q], tr[inner == q]
                        mdl = train(a, feat, s, l, w)
                        for t in tset:
                            pin[t][inner == q] = hw_predict(compile_tree(mdl, t), b)
                    for t in tset:
                        sc = bacc(y[tr], pin[t])[0]
                        if sc > best + 1e-9: best, hp = sc, (s, l, w, t)
            chosen.append(hp)
            mdl = train(tr, feat, hp[0], hp[1], hp[2])
            preds[te, r] = hw_predict(compile_tree(mdl, hp[3]), te)
    S = np.array([[*bacc(y, preds[:, r])[1:], bacc(y, preds[:, r])[0],
                   preds[weak, r].mean(), preds[strong, r].mean(),
                   (preds[:, r] == y).mean()] for r in range(R)])
    return S, chosen


V = [
    ('A', 'Mevcut model (R_sd, R_sp)',           [0, 1],       [0.5],                   [1.0]),
    ('B', '+ R_ss, R_mf features',               [0, 1, 2, 3], [0.5],                   [1.0]),
    ('C', 'A + cost-sensitive + threshold shift', [0, 1],       [0.35, 0.4, 0.45, 0.5],  [1.0, 1.5, 2.0]),
    ('D', 'B + cost-sensitive + threshold shift', [0, 1, 2, 3], [0.35, 0.4, 0.45, 0.5],  [1.0, 1.5, 2.0]),
    ('E', 'A + decide on poor segmentation', [0, 1],      [0.5],                   [1.0], True),
    ('F', 'C + decide on poor segmentation', [0, 1],      [0.35, 0.4, 0.45, 0.5],  [1.0, 1.5, 2.0], True),
    ('G', 'B + decide on poor segmentation', [0, 1, 2, 3], [0.5],                  [1.0], True),
    ('H', 'D + decide on poor segmentation', [0, 1, 2, 3], [0.35, 0.4, 0.45, 0.5], [1.0, 1.5, 2.0], True),
]
res = {}
for key, name, feat, tset, wset, *fb in V:
    S, ch = run_variant(feat, tset, wset, bool(fb and fb[0]))
    m, sd = S.mean(0), S.std(0)
    res[key] = dict(name=name, sens=m[0], spec=m[1], bacc=m[2], bacc_sd=sd[2], weak=m[3], strong=m[4],
                    acc=m[5], chosen=[list(map(float, c)) for c in ch])
    print(f'{key} {name:38s} sens {100*m[0]:5.1f}% | spec {100*m[1]:5.1f}% | bacc {100*m[2]:5.1f}% '
          f'(+-{100*sd[2]:.1f}) | weak {100*m[3]:5.1f}% | strong {100*m[4]:5.1f}% | acc {100*m[5]:.1f}%', flush=True)
json.dump(dict(res=res, n=int(n), n_pos=int(y.sum()), n_weak=int(weak.sum()), n_strong=int(strong.sum()),
               n_valid_pos=int((valid & (y == 1)).sum())), open(sys.argv[2], 'w'), indent=1)
