# TRIM reproduction — run logs (sanitized)

This folder holds the logs of my GIST benchmark runs, in sanitized form:
personal details such as my username and machine name are replaced (see
"Sanitizing" below). My Day 1 working logs (`trim-logs/`) used to be here too.
They are not in the package (removed in 304c2f8), unverified here.
The logs come from my reproduction of "TRIM: Accelerating High-Dimensional
Vector Similarity Search with Enhanced Triangle-Inequality-Based Pruning"
(Song et al.), https://github.com/petrizhang/TRIM, for course CMKL 41-634.

## Read this first

- **The GIST runs are done.** Each run has four files here:
  `<run>.cmd.txt` (the exact command), `<run>.env.txt` (commit, versions, CPU,
  memory), `<run>.out.txt` (bench.py output) and `<run>.time.txt`
  (`/usr/bin/time -v`). The runs are tHNSW (`gist_thnsw_20261128-232644`, repeat
  `gist_thnsw_rep2_20261130-225245`), tIVFPQ (`gist_tivfpq_20261130-221443`,
  repeat `gist_tivfpq_rep2_20261130-225344`), plain HNSW
  (`gist_hnsw_exact_20261129-001745`) and plain IVFPQ
  (`gist_ivfpq_plain_20261130-224538`, k_factor sweep
  `gist_ivfpq_plain_kfsweep_20261130-224808`). The result CSVs are in
  `../results/`.
- **The smoke test used synthetic data, not GIST.** The script
  `scripts/make_synthetic.py` (in the package's `scripts/` folder) generates the data: 10,000 × 960 random
  vectors and 100 queries, with seed 42. The test only checks that the build and
  the benchmark pipeline run from start to finish. Its recall of 1.0 is only
  because the data is too easy. It is not a result, and it says nothing about
  how TRIM performs on GIST.
- On Day 1 I set up the environment, built the code, built the Python bindings
  (with a fix for CPUs without AVX-512, `fixes.patch` at the package root) and
  ran the synthetic smoke test. My Day 1 notes (`DAY1.md`, `status.md`,
  `run.log`) are not in the package (removed in 304c2f8), unverified here.

## Files not included in this copy

My Day 1 logs mentioned these files, but they are not in this copy. The Day 1 logs themselves (`run.log`, `smoke-thnsw-output.txt`, `status.md`) are not in the package (removed in 304c2f8), so the log references in this table are unverified here. The table says what each one is and, where possible, how to recreate it.

| File named in the logs | What it is | How to recreate it |
|---|---|---|
| `~/trim-logs/patched-src/` (incl. `python/trimlib.cpython-312-x86_64-linux-gnu.so`) | A copy of upstream `include/` and `python/` with the no-AVX-512 fix applied, plus the compiled Python module (202 MB) | From upstream commit `481811b7d0315b45d24fcfdeb05543f454f3b6da` (481811b7) plus `fixes.patch` (package root). See step 1 below (`run.log` 18:21:50–18:23:59) |
| `~/trim-logs/smoke/synthetic-960.hdf5` | The synthetic smoke-test dataset: 10,000 × 960 base vectors and 100 queries (39 MB) | `scripts/make_synthetic.py`, which uses seed 42. See step 2 below (`run.log` Step 4a) |
| `~/trim-logs/smoke/tmp/index/syn_hnswlib16x500.bin` | HNSW index built on the synthetic data (40 MB) | `scripts/smoke_test.sh` (package) builds it when it is missing. The Day 1 script `smoke_thnsw.sh` and its output are not in the package (removed in 304c2f8), unverified here. See step 3 below |
| `~/trim-logs/smoke/tmp/index/syn_pq8x120.bin` | PQ index built on the synthetic data (2.2 MB) | Built by the same `scripts/smoke_test.sh` run (step 3) |
| `C:\trim-reproducibility\logs\wsl-setup-log.md` | Windows-side notes on the WSL2 and Ubuntu setup, cited in `status.md` | Cannot be recreated from this copy. It is a manual setup record kept outside both log folders. `run.log` line 2 records the resulting environment (kernel, `nproc=16`, `mem=23Gi`) |

To recreate them, run the steps below. They assume you cloned upstream to `$HOME/trim` and created the venv (the package README, Steps 1–3, describes the same setup; the Day 1 `run.log` Steps 2–3b are not in the package, removed in 304c2f8, unverified here). First set `PUB` to the package root (the folder that holds `fixes.patch` and `scripts/`):

```bash
PUB=/path/to/trim-repro-package
# 1. patched-src: upstream 481811b7 include/ + python/, plus fixes.patch, then build trimlib
mkdir -p "$HOME/trim-logs/patched-src"
git -C "$HOME/trim" archive 481811b7 include python | tar -x -C "$HOME/trim-logs/patched-src"
cd "$HOME/trim-logs/patched-src" && git apply "$PUB/fixes.patch"
source "$HOME/trim/.venv/bin/activate"
cd "$HOME/trim-logs/patched-src/python" && python setup.py build_ext --inplace
# 2. synthetic dataset (10000 x 960, 100 queries, seed 42 is fixed in the script)
mkdir -p "$HOME/trim-logs/smoke"
python "$PUB/scripts/make_synthetic.py" "$HOME/trim-logs/smoke/synthetic-960.hdf5"
# 3. the two .bin index files are built by the smoke test on first run.
#    smoke_thnsw.sh is not in the package (removed in 304c2f8), unverified here;
#    the package's smoke test runs the same tHNSW command (it writes to $PUB/smoke/).
#    It reads TRIM_DIR, VENV_DIR and TRIMLIB_DIR from scripts/common.sh; set them
#    if your clone, venv or trimlib build is not in the package layout:
bash "$PUB/scripts/smoke_test.sh"
```

## Sanitizing

To sanitize the logs, I replaced personal details with neutral names:
- The home folder is `$HOME` in commands, compiler flags and tool output, so those
  lines still work if you paste them into a shell. In plain text it is `~`.
- The machine name is `HOST` and the username is `USER`.

I also left out large binary files: the synthetic dataset, the index files, and
the patched source tree with its build output. `SANITIZE_REPORT.md` has the details.
Run 3b (results/QPSDCRecall_GIST_IVFPQ_plain_KNN_k10_run3b.csv and logs/gist_ivfpq_plain_run3b_*) is an unplanned repeat of run 3 (plain IVFPQ, k_factor 10.0), started by mistake, and is kept to show run-to-run spread.
