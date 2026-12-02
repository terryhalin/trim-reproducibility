# TRIM reproduction package (CMKL 41-634)

## 1. What this is

This package repeats the key results of **TRIM: Accelerating High-Dimensional Vector Similarity Search with Enhanced Triangle-Inequality-Based Pruning** (Song et al., Proc. ACM Manag. Data 3(6), Article 373, December 2025, [doi:10.1145/3769838](https://doi.org/10.1145/3769838)). It uses the authors' own code from https://github.com/petrizhang/TRIM to run tHNSW and tIVFPQ on the GIST dataset, plus plain baselines without TRIM.

**Main result:** in my runs, tHNSW was faster than my plain HNSW baseline at recall ≥ 0.99, as the paper claims. The paper's claim that tIVFPQ is faster than plain IVFPQ did not hold: it was slower, or about equal against the k′ = 6000 baseline. The details are in [COMPARISON.md](COMPARISON.md).

**Status: all GIST runs are done.** These are:
- setup and smoke test
- tHNSW and tIVFPQ with the upstream README's fixed γ, one repeat each
- the plain HNSW and plain IVFPQ baselines
- automatic γ at p = 1, the main setting in my report, one repeat each
- the k′ = 6000 plain IVFPQ baseline
- pinned repeat runs

Anything marked **unverified** is not supported by a file in this package.

### What TRIM does, in short

TRIM speeds up nearest-neighbour search, which means finding the stored vectors closest to a query vector. It uses a cheap lower bound on the distance (from the triangle inequality). With that bound it can skip, or "prune", candidates that are too far away, so it computes fewer exact distances. The paper adds TRIM to existing search indexes:

| Variant | In scope? | Notes |
|---|---|---|
| **tHNSW** (TRIM on an HNSW graph, hnswlib) | yes | README command, GIST-960, k=10 |
| **tIVFPQ** (TRIM on FAISS IVFPQ) | yes | README command, GIST-960, k=10 |
| tIVFPQfs (TRIM on fast-scan IVFPQ) | **no** on CPUs without AVX-512 | Its code is AVX-512 only. `fixes.patch` compiles it out on such CPUs. My machine (see ENVIRONMENT.md) has no AVX-512. |

Terms:
- **HNSW** is a graph index. Each vector links to nearby vectors, and search walks the graph.
- **IVFPQ** is a FAISS index. It groups vectors into clusters and stores them compressed.
- **PQ** (product quantization) is the compressed copy of each vector.
- **AVX-512** is a set of fast CPU instructions. My CPU does not have it.
- **GIST-960** is the benchmark dataset of 960-dimensional vectors. **k=10** means each query asks for its 10 nearest neighbours.
- **Recall** is the share of true nearest neighbours found. **QPS** is queries per second.
- **γ** (gamma) sets how tight TRIM's distance bound is. **p** is the confidence that the bound still holds.

## 2. What you need

- Ubuntu 24.04 (WSL2 or native Linux), x86-64 with AVX2
- 16 cores recommended
- 24 GB RAM recommended
- About 15 GB free disk. This is an estimate (**unverified**): I did not measure total disk use. The dataset alone is 3,933,056,096 bytes (`GIST_BYTES` in `scripts/common.sh`). The GIST index files are not in this package, so their sizes are not recorded here (unverified here).
- Internet access for the clone, pip and the dataset download
- Time, on my machine: the smoke test takes about 5 s. The first tHNSW run takes 10:02.94 and the first tIVFPQ run 8:23.61, because they build the indexes. Later runs reuse the indexes and are shorter (examples in section 4).

The exact versions I used are in [ENVIRONMENT.md](ENVIRONMENT.md).

## 3. Quick start

Run every command from the package folder. All paths are relative to it. The scripts read their settings from `scripts/common.sh`, and the defaults match the folder layout in section 7. If your files are somewhere else, set these environment variables: `TRIM_DIR`, `VENV_DIR`, `TRIMLIB_DIR` (the folder holding the built `trimlib*.so`) and `GIST_PATH`.

### Step 1. Clone the authors' code at the exact commit

Use the commit ID, not a branch name. Then later upstream changes cannot change the code you run.

```bash
cd trim-repro-package
git init TRIM
git -C TRIM remote add origin https://github.com/petrizhang/TRIM.git
git -C TRIM fetch --depth 1 origin 481811b7d0315b45d24fcfdeb05543f454f3b6da
git -C TRIM checkout --detach FETCH_HEAD
git -C TRIM rev-parse HEAD     # must print 481811b7d0315b45d24fcfdeb05543f454f3b6da
```

### Step 2. Apply my fix (`fixes.patch`)

Without it, the Python bindings (the C++ code that Python calls) do not compile on CPUs without AVX-512. The error is `tIVFPQfs.h:120: 'L2SqrSIMD16ExtAVX512' is not a member of 'hnswlib'`. The patch compiles tIVFPQfs only when the compiler targets AVX-512. It does not change the tHNSW or tIVFPQ code. The patch header has the details.

```bash
git -C TRIM apply --check ../fixes.patch   # dry run: must print nothing
git -C TRIM apply ../fixes.patch
git -C TRIM diff --stat                    # include/trim/trim-forwards.h | 8 ++++++++
```

### Step 3. Install the packages (exact versions)

System packages, with the versions from ENVIRONMENT.md:

```bash
sudo apt-get update
sudo apt-get install -y \
  build-essential=12.10ubuntu1 \
  cmake=3.28.3-1build7 \
  libopenblas-dev=0.3.26+ds-1ubuntu0.1 \
  liblapack-dev=3.12.0-3build1.1 \
  libhdf5-dev=1.10.10+repack-3.1ubuntu4 \
  git python3-venv python3-dev time
```

- `git`, `python3-venv`, `python3-dev` and `time` (for `/usr/bin/time`) were already installed on my machine. So my logs do not record their versions (UNKNOWN). The upstream README does not list them, but the steps below need them.
- Ubuntu replaces packages when it ships security updates, so a pinned version may disappear. If apt says a version is not available, install the package without `=version` and write down the version you got.

Python packages go in a virtual environment, a private Python setup for this project only. Ubuntu 24.04 blocks system-wide `pip install` (PEP 668).

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install pip==26.3
pip install numpy==2.5.5 pandas==3.1.1 scipy==1.18.1 h5py==3.16.0 \
            faiss-cpu==1.16.0 hnswlib==0.8.0 pybind11==3.1.0 setuptools==84.2.1
```

The upstream README does not list `setuptools`, but Python 3.12 needs it to run `setup.py`.

### Step 4. Build the C++ library and the Python module

This builds the C++ static libraries and then the Python module `trimlib`, which the benchmarks import. It also builds example programs, which the benchmarks do not use.

```bash
mkdir -p TRIM/build && cd TRIM/build
cmake ..
make -j16
cd ../python                     # NOT build/python: python/ is at the repo root (upstream README error)
python setup.py build_ext --inplace   # needs the venv from Step 3 active
ls trimlib*.so                   # trimlib.cpython-312-x86_64-linux-gnu.so
cd ../..
```

Do not run `python setup.py install` (see section 6). Python finds `trimlib` through `PYTHONPATH`, the list of folders Python searches for modules. `scripts/common.sh` sets it to `TRIM/python` (or `$TRIMLIB_DIR`) for you. To set it yourself:

```bash
export PYTHONPATH="$PWD/TRIM/python"
python -c "import trimlib; print(trimlib.__file__)"
```

### Step 5. Smoke test (synthetic data, about 5 seconds)

This quick test on small made-up data checks that the build and the benchmark pipeline work.

```bash
scripts/smoke_test.sh
```

- The script makes a small synthetic dataset in `smoke/`: 10,000 vectors, 100 queries, 960 dimensions like GIST, and a fixed seed, so the data is the same every time. Then it runs the upstream README's tHNSW command on it.
- **Expected:** `smoke/results/QPSDCRecall_SYN_tHNSW_KNN_k10.csv` with a header and **11 rows**, one per `ef`. The script prints `SMOKE TEST PASS`. `ef` is the search effort: higher means slower but more thorough.
- Recall is about 1.0 at every `ef`, because the synthetic data is easy. This only shows that the pipeline works. Its numbers are not results.
- The 5 s is the time of my Day 1 run of the same tHNSW command. The Day 1 run.log that recorded it is not in the package (removed in 304c2f8), so this is unverified here. The script also generates the dataset first, and I did not log the script's own run time.

### Step 6. Get the GIST dataset

Download `gist-960.hdf5` from https://huggingface.co/datasets/songyitong/TRIM_Datasets. The direct file link is https://huggingface.co/datasets/songyitong/TRIM_Datasets/resolve/main/gist-960.hdf5. I checked it on 2026-12-01 with a HEAD request (no download). It redirects to the Hugging Face CDN and reports a size of 3,933,056,096 bytes, the same size the scripts check.

```bash
mkdir -p data
mv /path/to/gist-960.hdf5 data/gist-960.hdf5
stat -c %s data/gist-960.hdf5      # must print 3933056096
```

The run scripts check this size and refuse to start if it is different. If you keep the file somewhere else, set `GIST_PATH=/path/to/gist-960.hdf5` instead of moving it. Do not commit the dataset.

### Step 7. Run the TRIM benchmarks

```bash
DRY_RUN=1 scripts/run_gist_thnsw.sh    # optional: print the exact command, run nothing
scripts/run_gist_thnsw.sh              # starts in the background with nohup; prints PID and log paths
tail -f logs/gist_thnsw_*.out.txt      # follow progress; Ctrl-C stops following, not the run
# when it has finished:
scripts/run_gist_tivfpq.sh
```

Section 4 explains these runs and the other experiments.

## 4. Running the experiments

**Run one benchmark at a time.** Two runs at once would compete for the CPU and make the QPS numbers wrong. Each script refuses to start while another `bench.py` is running. Each script also refuses to start if its results CSV already exists (see section 6).

### TRIM runs (fixed γ from the upstream README)

`scripts/run_gist_thnsw.sh` and `scripts/run_gist_tivfpq.sh` run the upstream README commands. The only change is `-d`, the dataset path. The fixed γ values are 0.67 (tHNSW) and 0.62 (tIVFPQ). Add `RUN_TAG=rep2` for a repeat run, so the output files get a `_rep2` suffix.

Each run writes:
- `results/QPSDCRecall_GIST_tHNSW_KNN_k10.csv` or `results/QPSDCRecall_GIST_tIVFPQ_KNN_k10.csv`: QPS, recall, pruning ratio and distance computations for each setting. The pruning ratio is the share of candidates TRIM skipped without computing an exact distance.
- `logs/<run>.out.txt`: everything bench.py prints
- `logs/<run>.time.txt`: `/usr/bin/time -v` output (wall time, peak memory)
- `logs/<run>.env.txt`: commit, versions, CPU and memory at start
- `logs/<run>.cmd.txt`: the exact command
- `logs/<run>.pid`: the background process ID (not committed)

The first run builds the indexes in `tmp/index/`. Later runs reuse them, so the build time is recorded only once (`*.build.seconds.txt`).

**Runtime** (wall clock, on my machine, see ENVIRONMENT.md):

| Run | First run (builds the index) | Later run (reuses the index) |
|---|---|---|
| tHNSW | 10:02.94, of which index build 559.98 s (`logs/gist_thnsw_20261128-232644.time.txt`, `.out.txt` "Index built in 559.98…s") | 0:41.20 (`logs/gist_thnsw_rep2_20261130-225245.time.txt`) |
| tIVFPQ | 8:23.61, of which index build 399.80 s (`logs/gist_tivfpq_20261130-221443.time.txt`, `.out.txt` "Index built in 399.80…s") | 1:40.04 (`logs/gist_tivfpq_rep2_20261130-225344.time.txt`) |

**Peak memory** (maximum resident set size from `/usr/bin/time -v`): 8,837,016 kB (8.43 GiB) for the first tHNSW run (`logs/gist_thnsw_20261128-232644.time.txt`) and 8,702,460 kB (8.30 GiB) for the first tIVFPQ run (`logs/gist_tivfpq_20261130-221443.time.txt`). Every other run in `logs/` stayed below these values.

### Baselines (plain HNSW and plain IVFPQ, no TRIM)

The upstream README commands run only the TRIM variants, so I added two baseline scripts. Run them after Step 7, because they reuse its index files.

- **Plain HNSW:** `scripts/run_gist_hnsw_exact.sh`. It runs through trimlib with `dco:"exact"` on the same graph file. This is TRIM's exact-distance code path, **not** the standalone hnswlib library's own search, so it may not match the paper's HNSW baseline (unverified). Result: `results/QPSDCRecall_GIST_HNSW_exact_KNN_k10.csv`. Unlike the other scripts, it changes to `$HOME/trim-repro-package`, not to the folder it is in. If your package is somewhere else, set `PKG_DIR`:

  ```bash
  PKG_DIR="$PWD" scripts/run_gist_hnsw_exact.sh
  ```

- **Plain IVFPQ:** `scripts/run_gist_ivfpq_plain.sh`. It uses `-m tIVFPQ` with `trim_opened:[false]` and the same index file. That means a FAISS IVFPQ search, then exact re-ranking of k′ = k × k_factor candidates. The paper does not state its k′, so the k_factor values are my choice. Results: `results/QPSDCRecall_GIST_IVFPQ_plain_KNN_k10.csv` (k_factor 10) and `results/QPSDCRecall_GIST_IVFPQ_plain_KNN_k10_kfsweep.csv` (k_factor 10, 20, 50, 100, 200, 500).

  ```bash
  scripts/run_gist_ivfpq_plain.sh     # k_factor 10 (default)
  K_FACTORS=10.0,20.0,50.0,100.0,200.0,500.0 RUN_TAG=kfsweep scripts/run_gist_ivfpq_plain.sh
  ```

### Automatic γ at p = 1 (main setting in my report)

The paper's default is p = 1 with γ derived automatically (paper p. 11, p. 16). The upstream README instead gives fixed values (0.67 for tHNSW, 0.62 for tIVFPQ). Here I derive γ at p = 1 on GIST and rerun both benchmarks with it. Run this after Step 7, because it reads the index files that Step 7 builds.

**1. Derive γ** (about 10 s per seed; reads the dataset and the index files, builds nothing):

```bash
python3 scripts/gamma_p1.py thnsw     # 5 seeds; prints each final_gamma and the median
python3 scripts/gamma_p1.py tivfpq
```

`scripts/gamma_p1.py` calls upstream `compute_gamma_for_others` from `TRIM/bench/gamma.py` unchanged, with p = 1. It uses upstream's GIST sample size: 1000 base vectors × the first 1000 test queries. My one change: the data sample is seeded, and I take the median over seeds 1–5. My medians were **0.6045** for tHNSW (seeds gave 0.5892, 0.6586, 0.6045, 0.5241, 0.6054) and **0.5564** for tIVFPQ (0.5651, 0.5564, 0.4779, 0.5346, 0.5567). The seeds spread widely, so γ itself is uncertain.

**2. Rerun the benchmarks with that γ**, one after the other:

```bash
GAMMA=0.6045 RUN_TAG=autogamma scripts/run_gist_thnsw.sh
# when it has finished:
GAMMA=0.5564 RUN_TAG=autogamma scripts/run_gist_tivfpq.sh
```

`GAMMA` only replaces the γ value in the upstream command. Everything else is the same as Step 7. Outputs: `results/QPSDCRecall_GIST_tHNSW_KNN_k10_autogamma.csv`, `results/QPSDCRecall_GIST_tIVFPQ_KNN_k10_autogamma.csv` and `logs/gist_*_autogamma_*`. My repeats used `RUN_TAG=autogamma_rep2`. Runtime on my machine, reusing the indexes: 1:06.01 (tHNSW) and 2:26.57 (tIVFPQ) (`logs/gist_thnsw_autogamma_20261201-163010.time.txt`, `logs/gist_tivfpq_autogamma_20261201-163139.time.txt`).

### Plain IVFPQ with k′ = 6000 (paper-like baseline)

For a paper-like plain IVFPQ baseline with k′ = 6000 and 8000, I ran the plain IVFPQ script twice:

```bash
K_FACTORS=600.0,800.0 RUN_TAG=kp6000 scripts/run_gist_ivfpq_plain.sh
# when it has finished:
K_FACTORS=600.0,800.0 RUN_TAG=kp6000_rep2 scripts/run_gist_ivfpq_plain.sh
```

Results: `results/QPSDCRecall_GIST_IVFPQ_plain_KNN_k10_kp6000.csv` and `results/QPSDCRecall_GIST_IVFPQ_plain_KNN_k10_kp6000_rep2.csv` (see COMPARISON.md).

### Pinned repeat runs

To pin a run to one CPU, put `taskset -c <core>` before the benchmark command, as in my pinned runs:

```bash
taskset -c 2 python3 $HOME/trim/bench/bench.py …
```

The full commands are in `logs/gist_*_pinned_r1_*.cmd.txt` (and `_r2`, `_r3`). The results are the `_pinned_r1`, `_pinned_r2` and `_pinned_r3` files in `results/`. See COMPARISON.md, "Pinned repeat runs".

## 5. Results

- `results/`: one CSV per run (QPS, recall, pruning ratio, distance computations for each setting).
- `logs/`: the run logs (`.out`, `.time`, `.env` and `.cmd` files). [logs/README.md](logs/README.md) describes them.
- [COMPARISON.md](COMPARISON.md): my numbers next to the paper's, with automatic γ first.

To check your own run, fill in COMPARISON.md using `results/*.csv` and the numbers reported in the paper. Every "my value" must point to a file in `results/` or `logs/`. Mark anything without a supporting file as unverified.

## 6. Known issues

| Problem | What to do |
|---|---|
| `bench/trim.py` sets `num_threads = os.cpu_count() - 2` (14 on a 16-CPU machine). It crashes on machines with fewer than 3 CPUs: unverified (reported in my notes, not tested). | Nothing; I leave it unchanged. It only sizes the thread pool that precomputes PQ reconstruction errors when the index loads. Queries run one at a time, so QPS measures single-thread performance. The scripts set `OMP_NUM_THREADS=16`, which affects FAISS index training. hnswlib's index build uses all CPUs by default. |
| The upstream README says `cd python` after building in `build/`, but `python/` is at the repo root. | Use `cd ../python` (Step 4). |
| `python setup.py install` is deprecated. On CPUs without AVX-512 it fails with the same error as the build. | Use `build_ext --inplace` + `PYTHONPATH` (Step 4). |
| No AVX-512: the bindings do not compile. `CMakeLists.txt` also forces AVX-512 compiler flags, so the five example programs in `TRIM/build` may crash on such CPUs. | Apply `fixes.patch` (Step 2). The benchmarks do not use the example programs. |
| `bench.py` adds rows to an existing results CSV instead of replacing it. | The run scripts refuse to start if their CSV already exists, so two runs cannot mix. To run again, move the old CSV somewhere else first. |
| `scripts/run_gist_hnsw_exact.sh` changes to `$HOME/trim-repro-package`. | Set `PKG_DIR` if the package is somewhere else (section 4). |

## 7. Folder layout

```
trim-repro-package/
  README.md         this file
  COMPARISON.md     my results vs the paper
  ENVIRONMENT.md    machine and software versions
  NOTICE.md         credit to the original authors
  LICENSE           Apache 2.0
  fixes.patch       my AVX-512 build fix (Step 2)
  scripts/          common.sh, smoke_test.sh, make_synthetic.py, gamma_p1.py, run_gist_*.sh
  results/          benchmark CSVs
  logs/             run logs, /usr/bin/time output; README.md, SANITIZE_REPORT.md
  TRIM/             upstream clone (Step 1)                 - not committed
  .venv/            Python virtual environment (Step 3)     - not committed
  data/             gist-960.hdf5 (Step 6)                  - not committed
  tmp/index/        indexes built by bench.py               - not committed
  smoke/            smoke-test data and results (Step 5)    - not committed
```

## 8. Credits and license

Upstream TRIM is licensed under Apache 2.0 ([LICENSE](LICENSE)). Credit to the original authors is in [NOTICE.md](NOTICE.md).
