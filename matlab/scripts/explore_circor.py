"""explore_circor.py - training experiments with training-b + CirCor (PhysioNet 2022).

Protocol (same rules as explore_improvements.py):
  * PATIENT-wise folds; patients of both datasets are split together (no patient
    ever has a record/window in both training and test)
  * Tree size / threshold / weight chosen by nested CV, test fold never looked at
  * Same integer decision as hardware (num*2^16 <= den*K), tree <= 31 nodes
  * Reported: (1) training-b test records (comparable to earlier results)
              (2) CirCor test windows, (3) CirCor: majority vote of 3 measurements per record
               (kartin N_VOTE = 3 ozelligi, LD8)
Kullanim: python3 scripts/explore_circor.py <cache_py.mat> <circor_py.mat> <cikti.json>
"""
import json, sys
import numpy as np
from scipy.io import loadmat
from sklearn.tree import DecisionTreeClassifier

B = loadmat(sys.argv[1]); Cc = loadmat(sys.argv[2])
# ---- training-b ----
yb = B['y'].ravel().astype(int); sb = B['subj'].ravel().astype(int)
vb = B['valid'].ravel() > 0; gb = B['grade'].ravel()
Xb, Xab = B['Xo'].astype(float), B['Xa'].astype(float)
Nb, Db = B['NUM'].astype(np.int64), B['DEN'].astype(np.int64)
# ---- CirCor (window rows) ----
yc = Cc['label'].ravel().astype(int); sc = Cc['subj'].ravel().astype(int) + 100000
vc = Cc['valid'].ravel() > 0; wc = Cc['weak'].ravel() > 0; rc = Cc['recid'].ravel().astype(int)
Xc = Cc['Xo'].astype(float); Nc, Dc = Cc['NUM'].astype(np.int64), Cc['DEN'].astype(np.int64)
GRID = [(1, 20), (2, 20), (3, 15), (4, 15), (6, 10), (8, 10), (11, 10), (15, 10)]


def group_folds(s, lab, k, seed):
    u, g = np.unique(s, return_inverse=True)
    sl = np.zeros(len(u), int); np.maximum.at(sl, g, lab)
    rs = np.random.default_rng(seed); sf = np.zeros(len(u), int)
    for c in (0, 1):
        ii = rs.permutation(np.flatnonzero(sl == c)); sf[ii] = np.arange(len(ii)) % k
    return sf[g]


def fit(Xs, Ys, feat, splits, leaf, wpos, wsrc):
    """Xs/Ys: lists (one per source). wsrc: source weight (b, CirCor)."""
    X, Y, W = [], [], []
    for X_, Y_, ws in zip(Xs, Ys, wsrc):
        ok = ~np.isnan(X_[:, feat]).any(1)
        X.append(X_[ok][:, feat]); Y.append(Y_[ok]); W.append(np.full(ok.sum(), ws))
    X, Y, W = np.vstack(X), np.concatenate(Y), np.concatenate(W)
    w = W * np.where(Y == 1, wpos * 0.5 / max(1, (W * (Y == 1)).sum()), 0.5 / max(1, (W * (Y == 0)).sum()))
    m = DecisionTreeClassifier(max_leaf_nodes=splits + 1, min_samples_leaf=leaf, random_state=0)
    return m.fit(X, Y, sample_weight=w), feat


def compile_tree(model, t):
    m, feat = model; tr = m.tree_; nodes = []
    for i in range(tr.node_count):
        v = tr.value[i, 0]; p1 = v[1] / v.sum()
        if tr.children_left[i] < 0: nodes.append((-1, 0, 0, 0, int(p1 > t)))
        else: nodes.append((feat[tr.feature[i]], int(round(tr.threshold[i] * 2**16)),
                            tr.children_left[i], tr.children_right[i], 0))
    return nodes


def predict(T, N, D, v, fb):
    """Same integer decision as hardware, vectorised over all rows (Python int64)."""
    T = np.array(T, dtype=np.int64)
    act = v | (fb & (D[:, :2] > 0).all(1)) if fb else v.copy()
    node = np.zeros(len(N), int)
    for _ in range(len(T)):
        f = T[node, 0]; inner = act & (f >= 0)
        if not inner.any(): break
        r = np.flatnonzero(inner); ff = f[r]
        left = N[r, ff] * 2**16 <= D[r, ff] * T[node[r], 1]
        node[r] = np.where(left, T[node[r], 2], T[node[r], 3])
    return np.where(act, T[node, 4], 0)


def bacc(y, p):
    se = ((y == 1) & (p == 1)).sum() / max(1, (y == 1).sum()); sp = ((y == 0) & (p == 0)).sum() / max(1, (y == 0).sum())
    return (se + sp) / 2, se, sp


# combined patient indices
S_all = np.concatenate([sb, sc]); Y_all = np.concatenate([yb, yc])
nb = len(yb)


def run(name, feat, tset, wset, fb, use_c, wsrc=(1.0, 1.0), R=10, K=5, KI=4):
    pb = np.zeros((nb, R), int); pc = np.full((len(yc), R), -1)
    for r in range(R):
        fold = group_folds(S_all, Y_all, K, 1 + r); fb_, fc_ = fold[:nb], fold[nb:]
        for f in range(K):
            trb, teb = np.flatnonzero(fb_ != f), np.flatnonzero(fb_ == f)
            trc, tec = np.flatnonzero(fc_ != f), np.flatnonzero(fc_ == f)
            # inner CV (patient-wise, inside training)
            inner = group_folds(np.concatenate([sb[trb], sc[trc]]), np.concatenate([yb[trb], yc[trc]]), KI, 100 * r + f)
            ib, ic = inner[:len(trb)], inner[len(trb):]
            best, hp = -1, None
            for (s, l) in GRID:
                for w in wset:
                    pin = {t: (np.zeros(len(trb), int), np.zeros(len(trc), int)) for t in tset}
                    for q in range(KI):
                        a_b, b_b = trb[ib != q], trb[ib == q]; a_c, b_c = trc[ic != q], trc[ic == q]
                        Xs = [np.vstack([Xb[a_b]] + [Xab[a_b, k, :] for k in range(Xab.shape[1])])]
                        Ys = [np.tile(yb[a_b], Xab.shape[1] + 1)]
                        if use_c: Xs.append(Xc[a_c]); Ys.append(yc[a_c])
                        mdl = fit(Xs, Ys, feat, s, l, w, wsrc)
                        for t in tset:
                            T = compile_tree(mdl, t)
                            pin[t][0][ib == q] = predict(T, Nb[b_b], Db[b_b], vb[b_b], fb)
                            if use_c: pin[t][1][ic == q] = predict(T, Nc[b_c], Dc[b_c], vc[b_c], fb)
                    for t in tset:
                        yy = np.concatenate([yb[trb], yc[trc]]) if use_c else yb[trb]
                        pp = np.concatenate(pin[t]) if use_c else pin[t][0]
                        sc_ = bacc(yy, pp)[0]
                        if sc_ > best + 1e-9: best, hp = sc_, (s, l, w, t)
            Xs = [np.vstack([Xb[trb]] + [Xab[trb, k, :] for k in range(Xab.shape[1])])]
            Ys = [np.tile(yb[trb], Xab.shape[1] + 1)]
            if use_c: Xs.append(Xc[trc]); Ys.append(yc[trc])
            T = compile_tree(fit(Xs, Ys, feat, hp[0], hp[1], hp[2], wsrc), hp[3])
            pb[teb, r] = predict(T, Nb[teb], Db[teb], vb[teb], fb)
            pc[tec, r] = predict(T, Nc[tec], Dc[tec], vc[tec], fb)
    out = dict(name=name)
    Mb = np.array([[*bacc(yb, pb[:, r])[1:], bacc(yb, pb[:, r])[0], pb[(yb == 1) & (gb == 3), r].mean()] for r in range(R)])
    out.update(b_sens=Mb[:, 0].mean(), b_spec=Mb[:, 1].mean(), b_bacc=Mb[:, 2].mean(), b_bacc_sd=Mb[:, 2].std(), b_weak=Mb[:, 3].mean())
    Mc = np.array([[*bacc(yc, pc[:, r])[1:], bacc(yc, pc[:, r])[0], pc[(yc == 1) & wc, r].mean()] for r in range(R)])
    out.update(c_sens=Mc[:, 0].mean(), c_spec=Mc[:, 1].mean(), c_bacc=Mc[:, 2].mean(), c_weak=Mc[:, 3].mean())
    # majority vote of 3 measurements (windows per record)
    V = []
    for r in range(R):
        ids = np.unique(rc); yv = np.array([yc[rc == i][0] for i in ids])
        pv = np.array([int(pc[rc == i, r].mean() > 0.5) for i in ids])
        wv = np.array([wc[rc == i][0] for i in ids])
        V.append([*bacc(yv, pv)[1:], bacc(yv, pv)[0], pv[(yv == 1) & wv].mean()])
    V = np.array(V); out.update(v_sens=V[:, 0].mean(), v_spec=V[:, 1].mean(), v_bacc=V[:, 2].mean(), v_weak=V[:, 3].mean())
    print(f"{name:42s} | b: duy {100*out['b_sens']:5.1f} oz {100*out['b_spec']:5.1f} den {100*out['b_bacc']:5.1f} zayif {100*out['b_weak']:5.1f}"
          f" | CirCor: duy {100*out['c_sens']:5.1f} oz {100*out['c_spec']:5.1f} den {100*out['c_bacc']:5.1f}"
          f" | 3-oy: duy {100*out['v_sens']:5.1f} oz {100*out['v_spec']:5.1f} den {100*out['v_bacc']:5.1f} zayif {100*out['v_weak']:5.1f}", flush=True)
    return out


T4 = [0.35, 0.4, 0.45, 0.5]; W3 = [1.0, 1.5, 2.0]
res = {}
res['E'] = run('E: training-b only, R_sd+R_sp, decide on Err', [0, 1], [0.5], [1.0], True, False)
res['G'] = run('G: b + CirCor, R_sd+R_sp, decide on Err', [0, 1], [0.5], [1.0], True, True)
res['H'] = run('H: G + 4 features', [0, 1, 2, 3], [0.5], [1.0], True, True)
res['I'] = run('I: H + cost + threshold', [0, 1, 2, 3], T4, W3, True, True)
json.dump(res, open(sys.argv[3], 'w'), indent=1)
