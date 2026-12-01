"""Automatic gamma at p = 1 on GIST-960, using upstream bench/gamma.py's own function.

This is how I derived the gamma values for my main results (tHNSW 0.6045, tIVFPQ 0.5564).
It calls upstream `compute_gamma_for_others` (TRIM/bench/gamma.py) unchanged, with p = [1.0].

Sample (upstream GIST setting): n_data random base vectors (gamma.py:175, sample_size = 1000)
x the first n_query test queries (gamma.py:204, query[:1000]) = 1,000,000 pairs.
Differences from upstream: the data sample is seeded (upstream is unseeded, gamma.py:194),
and I run several seeds and take the median of the final gamma values.

Landmarks are read from the index files that the benchmark builds (Step 7), so run Step 7 first:
  tHNSW : tmp/index/gist_pq8x120.bin      (IndexPQ reconstruction, as gamma.py:197-202)
  tIVFPQ: tmp/index/gist_ivfpq4096x30.bin (IVFPQ reconstruction, tIVFPQ.h:105)
Read-only: builds nothing and writes only to stdout.

Usage (from the package folder, with the venv active):
  python3 scripts/gamma_p1.py thnsw            # 5 seeds (1..5), 1000 x 1000, prints the median
  python3 scripts/gamma_p1.py tivfpq
  python3 scripts/gamma_p1.py thnsw --seeds 3 --n-data 1000 --n-query 1000
Paths come from the same environment variables as scripts/common.sh:
  TRIM_DIR (default ./TRIM), GIST_PATH (default ./data/gist-960.hdf5), INDEX_DIR (default ./tmp/index)
"""
import argparse, os, pathlib, statistics, time
import numpy as np, h5py, faiss

ap = argparse.ArgumentParser()
ap.add_argument("which", choices=["thnsw", "tivfpq"])
ap.add_argument("--seeds", default="1,2,3,4,5")
ap.add_argument("--n-data", type=int, default=1000)
ap.add_argument("--n-query", type=int, default=1000)
a = ap.parse_args()

TRIM_DIR = pathlib.Path(os.environ.get("TRIM_DIR", "./TRIM"))
GIST = os.environ.get("GIST_PATH", "./data/gist-960.hdf5")
IDX = pathlib.Path(os.environ.get("INDEX_DIR", "./tmp/index"))
GAMMA_PY = TRIM_DIR / "bench" / "gamma.py"

# Load only the function definitions of upstream gamma.py (everything before "# Load dataset").
src = GAMMA_PY.read_text().split("# Load dataset")[0].replace("import utils\n", "")
ns = {}
exec(compile(src, str(GAMMA_PY), "exec"), ns)
compute_gamma_for_others = ns["compute_gamma_for_others"]

if a.which == "thnsw":
    index = faiss.read_index(str(IDX / "gist_pq8x120.bin"))
    codes = faiss.vector_to_array(index.codes).reshape(index.ntotal, index.pq.M)
    get_landmarks = lambda di: index.pq.decode(codes[di])
else:
    index = faiss.read_index(str(IDX / "gist_ivfpq4096x30.bin"))
    index.make_direct_map()  # in memory only; the file is not changed
    get_landmarks = lambda di: np.stack([index.reconstruct(int(i)) for i in di])

finals = []
for seed in [int(s) for s in a.seeds.split(",")]:
    rng = np.random.default_rng(seed)
    t0 = time.time()
    with h5py.File(GIST, "r") as f:
        n = f["train"].shape[0]
        di = np.sort(rng.choice(n, size=a.n_data, replace=False))
        data = f["train"][di]
        query = f["test"][: a.n_query]
    landmarks = get_landmarks(di)
    final = float(compute_gamma_for_others([1.0], data, landmarks, query)[0])
    finals.append(final)
    print(f"which={a.which} seed={seed} n_data={a.n_data} n_query={a.n_query} "
          f"pairs={a.n_data * a.n_query} final_gamma={final:.4f} time={time.time() - t0:.1f}s", flush=True)

print(f"which={a.which} seeds={a.seeds} min={min(finals):.4f} max={max(finals):.4f} "
      f"mean={statistics.mean(finals):.4f} median={statistics.median(finals):.4f}")
