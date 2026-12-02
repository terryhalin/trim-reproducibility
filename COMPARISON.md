# Paper vs my results

> Every "my value" cites a file in `results/` or `logs/`. Every "paper value" cites a table, figure or page of the paper (doi:10.1145/3769838; page = PDF page = article page 373:N). Anything without a source is marked **unverified**.
> All my runs: GIST-960, k = 10, 1,000 queries, single-thread queries, on different hardware from the paper (see "Deviations").

How to read the tables:
- **recall@10** is the share of the true 10 nearest neighbours that the search finds.
- **QPS** is queries per second.
- **Speedup** compares TRIM with the same index without TRIM, at the same recall.
- **Pruning ratio** is the share of candidates TRIM skips without computing an exact distance.
- **gamma** sets how tight TRIM's distance bound is.

**How I compare at equal recall:** for each target recall, I take the highest QPS among the rows whose recall is at least the target. I do not interpolate. These are single runs (plus one repeat of each TRIM run), so every speedup below is **unverified as a stable estimate**.

**Paper curves:** the plotted points in Figures 7, 9, 14 and 16 are vector graphics. I could only extract their axis labels, not the values. Where the paper text gives no number, the paper value is "not extractable (unverified)".

## Automatic γ at p = 1 (main setting in my report)

γ derived with `scripts/gamma_p1.py` (README Step 7b): tHNSW **0.6045**, tIVFPQ **0.5564**. Two runs each: `results/QPSDCRecall_GIST_tHNSW_KNN_k10_autogamma.csv` and `…_autogamma_rep2.csv`; `results/QPSDCRecall_GIST_tIVFPQ_KNN_k10_autogamma.csv` and `…_autogamma_rep2.csv`. Recall and the distance counters are identical in both runs; only QPS changes. tIVFPQ QPS differs by 11–13% between the two runs, so I give it as a range.

| setting | paper value | my value (automatic γ) | claim holds |
|---|---|---|---|
| tHNSW QPS at recall ≥ 0.99 | not extractable from Fig. 7 (p. 17) | 432.4 / 428.1 (ef 50, recall 0.9907, CSV line 4) | — |
| tHNSW vs plain HNSW at recall ≥ 0.99 | +91% (p. 17) | faster than my baseline (127.8, `results/QPSDCRecall_GIST_HNSW_exact_KNN_k10.csv` line 12) in both runs; size **unverified** (Deviation 1) | faster: yes; size: unverified |
| tHNSW pruning ratio | GIST value not extractable | 0.895 (ef 10) to 0.928; 0.913 at ef 50 | — |
| tHNSW exact distances per query | not extractable | 1304.1 at ef 50 (vs 1033.6 with fixed γ at ef 800) | — |
| tIVFPQ QPS at recall ≥ 0.95 / ≥ 0.99 | not extractable | 100.5–112.2 / 71.1–81.3 (CSV lines 6–7 / 9–10) | — |
| tIVFPQ vs plain IVFPQ at recall ≥ 0.95 | +9% (p. 18) | slower: 100.5–112.2 vs 367.5 (`…_kfsweep.csv`, k_factor 100, nprobe 200) | **no** in my runs |
| tIVFPQ pruning ratio | GIST value not extractable | 0.525 (nprobe 40) to 0.886; 0.717 at nprobe 150 | — |
| tIVFPQ exact distances per query | not extractable | 13651.4 at nprobe 150, 2.1× the fixed-γ run (6494.6); 18136.3 at nprobe 300 (recall 0.99), 2.25× the fixed-γ run at nprobe 500 (8067.8) | — |

The sections below use the README's fixed γ (0.67 / 0.62) and are my second set of results.

## tHNSW — GIST-960, k=10 (`results/QPSDCRecall_GIST_tHNSW_KNN_k10.csv`)

| setting | paper value | my value | difference | claim holds |
|---|---|---|---|---|
| QPS at recall@10 ≥ 0.99 | not extractable from Fig. 7 (p. 17) (unverified) | 360.2 (ef 800, recall 0.9908); repeat 370.7 (`results/QPSDCRecall_GIST_tHNSW_KNN_k10_rep2.csv`) | not comparable: different CPU (p. 17) | — |
| Speedup over plain HNSW at recall ≥ 0.99 | +91% (p. 17, §6.2.1) | +182% (repeat +190%): tHNSW 360.2 vs my HNSW baseline 127.8 (ef 1000, recall 0.9908, `results/QPSDCRecall_GIST_HNSW_exact_KNN_k10.csv`). **Unverified, not a confirmed number**: my baseline is not the paper's baseline (see "Deviations" 1) | mine is about 2× the paper's | tHNSW is faster in my runs too; the size of the speedup is **unverified** |
| Speedup over plain HNSW at recall ≥ 0.97 / ≥ 0.95 | not given | +124% (tHNSW ef 300, 680.5 vs HNSW ef 400, 304.0); +194% (tHNSW ef 70, 1159.6 vs HNSW ef 300, 393.8). Same files, same caveat (unverified) | — | — |
| Pruning ratio (gamma = 0.67) | GIST value not extractable; "up to 99.3%" across all datasets, not GIST-specific (p. 17) | 0.877 (ef 10) to 0.937 (ef 400); 0.934 at ef 800 | not comparable | — |
| Distance computations per query | not extractable from Fig. 9 (p. 18); text: on GIST, HNSW_RaBitQ needs fewer DCs than tHNSW (p. 18) | at ef 800: 1033.6 exact (`actual_distance_computation`) out of 16649.8 candidates (`total_distance_computation`). HNSW baseline at ef 1000: 1004.5 / 14839.7, but the counters' meaning in the exact run is **unverified** (pruning_ratio is nonzero although exact mode prunes nothing) | — | — |
| Index build time | 233 s (Table 2, p. 19) | 559.98 s (graph + PQ, `logs/gist_thnsw_20261128-232644.out.txt` "Index built in 559.98…s"), 16 threads | +140%, but the paper's thread count is not stated and the CPU differs (unverified as a comparison) | not comparable |
| Build-time overhead of tHNSW over HNSW | +18% (p. 19) | not measured: my HNSW baseline reused the same graph (`logs/gist_hnsw_exact_20261129-001745.out.txt` "Index built in 1.8e-05s"), so no separate build exists (unverified) | — | not tested |

## tIVFPQ — GIST-960, k=10 (`results/QPSDCRecall_GIST_tIVFPQ_KNN_k10.csv`)

My plain IVFPQ baseline is FAISS IVFPQ plus exact re-ranking of k′ = 10 × k_factor candidates, on the same index file (`scripts/run_gist_ivfpq_plain.sh`). With the upstream default k_factor 10, recall stops at 0.6848 (`results/QPSDCRecall_GIST_IVFPQ_plain_KNN_k10.csv`), so no comparison at 0.95 is possible there. The comparisons below use my k_factor sweep (10, 20, 50, 100, 200, 500) in `results/QPSDCRecall_GIST_IVFPQ_plain_KNN_k10_kfsweep.csv`. The paper does not state its k′ (p. 6, p. 17), so this choice is mine.

| setting | paper value | my value | difference | claim holds |
|---|---|---|---|---|
| QPS at recall@10 ≥ 0.95 | not extractable from Fig. 7 (p. 17) (unverified) | 182.4 (nprobe 150, recall 0.9573); repeat 175.6 (`results/QPSDCRecall_GIST_tIVFPQ_KNN_k10_rep2.csv`) | not comparable: different CPU (p. 17) | — |
| Speedup over plain FAISS IVFPQ at recall ≥ 0.95 | +9% (p. 18, §6.2.2) | **−50%** (repeat −52%): tIVFPQ 182.4 vs plain IVFPQ 367.5 (k_factor 100, nprobe 200, recall 0.9561) | tIVFPQ is slower in my runs | **no** in my runs; the cause is **unverified** |
| Speedup at recall ≥ 0.97 / ≥ 0.99 | not given | −49% (tIVFPQ nprobe 200, 156.2 vs IVFPQ k_factor 200 / nprobe 200, 308.4); −33% (tIVFPQ nprobe 500, 106.7 vs IVFPQ k_factor 500 / nprobe 400, 158.4) | — | — |
| Pruning ratio (gamma = 0.62) | GIST value not extractable (unverified) | 0.711 (nprobe 40) to 0.956 (nprobe 600); 0.863 at nprobe 150 | — | — |
| Distance computations per query | not extractable from Fig. 9 (p. 18) | at nprobe 150: 6494.6 exact out of 52565.0 candidates. Plain IVFPQ at k_factor 100 / nprobe 200: 1000 exact (k′) | tIVFPQ computes about 6.5× more exact distances than plain IVFPQ at a similar recall. This may explain part of the slowdown (**unverified**, not tested) | — |
| Index build time | 98 s (Table 2, p. 19; row labelled "tIVFPQ (fs)", unclear whether plain or FastScan) | 399.80 s (`logs/gist_tivfpq_20261130-221443.out.txt` "Index built in 399.80…s") | not comparable (CPU, threads) | — |

## Plain IVFPQ with k′ = 6000 (paper-like baseline)

The paper's plain IVFPQ line in Fig. 9(a) looks flat at about 6,000 refined candidates. I read that by eye from the plot, so "about 6,000 candidates" is **unverified**. To match it, I ran plain IVFPQ with k′ = 6000 and 8000 (k_factor 600.0 and 800.0), twice: `results/QPSDCRecall_GIST_IVFPQ_plain_KNN_k10_kp6000.csv` and `…_kp6000_rep2.csv`. Same rule as above: the highest QPS among rows reaching the target. Both runs are given as a range.

| target | plain IVFPQ, k′ = 6000 | tIVFPQ fixed γ / plain | tIVFPQ automatic γ / plain |
|---|---|---|---|
| recall ≥ 0.95 | 173.9–175.4 QPS (CSV line 6 / line 7) | 1.00–1.05×: about equal | 0.57–0.65×: slower |
| recall ≥ 0.99 | 141.7–157.0 QPS (CSV line 10 / line 9) | 0.67–0.75×: still slower | 0.45–0.57×: slower |

- k′ = 8000 adds no recall over k′ = 6000 here and is slower: 153.5–153.6 QPS at ≥ 0.95 and 127.4–127.9 QPS at ≥ 0.99 (CSV line 17 and line 20 in both files).
- The two k′ = 6000 runs agree within 0.9% at ≥ 0.95, but differ by 10.3% at ≥ 0.99, because single rows dip in one run or the other. Recall is identical row by row.
- So my cheaper earlier baseline explains part of the gap: with a paper-like k′, fixed-γ tIVFPQ is about equal at 95% recall (the paper reports +9%, p. 18). It is still slower at 99% recall, and automatic-γ tIVFPQ is slower at both. Why it is slower at 99% is **unverified**.

## Pinned repeat runs

To test whether timing noise changes my conclusions, I repeated five configurations 3 times each, pinned with `taskset -c 2` (same indexes and settings; `_pinned_r1`, `_pinned_r2`, `_pinned_r3` files in `results/` and `logs/`). WSL2 does not show core types, so whether CPU 2 is a P-core is **unverified**. Recall is identical to the unpinned runs in every row. Same rule as above. Each ratio is the range over all pinned pairings.

| target | tIVFPQ fixed γ / plain IVFPQ k′ = 6000 | tIVFPQ automatic γ / plain IVFPQ k′ = 6000 | tHNSW (automatic γ) / plain HNSW |
|---|---|---|---|
| recall ≥ 0.95 | 0.88–1.01×: about equal or slightly slower | 0.53–0.62×: slower | 0.98–1.12×: about equal to slightly faster |
| recall ≥ 0.99 | 0.59–0.68×: slower | 0.44–0.48×: slower | 2.55–3.03×: faster |

Sources (CSV line, line 1 = header; r1/r2/r3):
- tIVFPQ fixed γ: `results/QPSDCRecall_GIST_tIVFPQ_KNN_k10_pinned_r{1,2,3}.csv`. 165.3–183.3 QPS at ≥ 0.95 (line 6 in all three). 93.3–102.5 QPS at ≥ 0.99 (lines 11 / 12 / 11).
- tIVFPQ automatic γ: `results/QPSDCRecall_GIST_tIVFPQ_KNN_k10_autogamma_pinned_r{1,2,3}.csv`. 99.2–113.0 QPS at ≥ 0.95 (lines 6 / 6 / 7). 69.2–72.3 QPS at ≥ 0.99 (line 10 in all three).
- Plain IVFPQ k′ = 6000: `results/QPSDCRecall_GIST_IVFPQ_plain_KNN_k10_kp6000_pinned_r{1,2,3}.csv`. 181.6–187.0 QPS at ≥ 0.95 (line 6). 150.4–157.6 QPS at ≥ 0.99 (line 9).
- tHNSW automatic γ: `results/QPSDCRecall_GIST_tHNSW_KNN_k10_autogamma_pinned_r{1,2,3}.csv`. 413.8–443.6 QPS at ≥ 0.95 (lines 3 / 2 / 3). 393.5–431.4 QPS at ≥ 0.99 (lines 4 / 6 / 4).
- Plain HNSW: `results/QPSDCRecall_GIST_HNSW_exact_KNN_k10_pinned_r{1,2,3}.csv`. 395.2–423.4 QPS at ≥ 0.95 (line 8). 142.2–154.4 QPS at ≥ 0.99 (line 12).

- Pinning did not reduce the noise. The median per-row QPS spread across runs went up for every method I can compare, for example fixed-γ tIVFPQ from 2.6% (2 unpinned runs) to 39.7% (3 pinned runs). Single rows still drop to about half speed. The cause is **unverified**.
- At ≥ 0.99, the conclusions hold: tIVFPQ is slower than the k′ = 6000 baseline, and tHNSW is clearly faster than plain HNSW. At ≥ 0.95, both earlier claims (fixed-γ tIVFPQ about equal; tHNSW faster) fall within the noise and are no longer clear results.

## Out of scope (not run)

| setting | paper value | my value | difference | claim holds |
|---|---|---|---|---|
| tIVFPQfs vs IVFPQfs (FastScan) | +53% on GIST (p. 19, Fig. 10) | not run: the upstream code needs AVX-512, which my CPU lacks (see README) | — | not tested |
| Automatic gamma (p = 1) | default setting (p. 11, p. 16) | not run: no option in the bench pipeline; I used fixed gamma (see "Deviations" 2) | — | not tested |
| k = 100 | tHNSW +88%, tIVFPQ +147% on GIST (p. 17–18) | not run | — | not tested |
| Range search (ARS) | p. 18–19 | not run | — | not tested |
| Other baselines (HNSW_RaBitQ, HNSW_ADS, HNSW_PCA, HNSW_OPQ, Tribase, IVFRaBitQfs) | p. 16–18 | not run: not in the upstream bench | — | not tested |
| Other seven datasets (GloVe, NYTimes, Tiny5M, SIFT10M, Cohere, OpenAI, SIFT100M) | Table 1, p. 16 | not run: only GIST is on my machine | — | not tested |
| Disk-based experiments (tDiskANN) | pp. 14–15 (§5) and 19–20 (§6.3) | not run | — | not tested |
| Ablation, effect of p/gamma, effect of m (Fig. 14–16) | p. 21–22 | not run | — | not tested |

## Deviations

1. **HNSW baseline.** My plain HNSW baseline is TRIM's own code (trimlib) with exact distances (`dco:"exact"`, `scripts/run_gist_hnsw_exact.sh`) on the same graph file. The paper does not say which HNSW library it used (p. 17). My baseline's speed may differ from the paper's baseline, so the +182% speedup above is **not confirmed** (unverified). Its QPS is also not monotonic: 114.1 at ef 800 but 127.8 at ef 1000 (`results/QPSDCRecall_GIST_HNSW_exact_KNN_k10.csv`).
2. **Gamma.** My main runs use automatic γ at p = 1 (0.6045 / 0.5564), derived with upstream's own `compute_gamma_for_others` on a seeded sample, median of 5 seeds (README Step 7b). The paper uses p = 1 with γ derived automatically (p. 11, p. 16) but prints no GIST value, so whether its GIST γ matches mine is **unverified**. My second set uses the README's fixed γ (0.67 / 0.62).
3. **Plain IVFPQ k′.** I chose the k_factor values myself (see above); the paper's value is not stated.
4. **Hardware.** My CPU is an Intel Core Ultra 7 155H, 16 threads, 23 GiB RAM, on WSL2 (`logs/gist_thnsw_20261128-232644.env.txt`: `cpu`, `nproc`, `mem`, `host`). It has no AVX-512: the bindings fail to build without `fixes.patch` (the patch header records the error). The env files do not list CPU flags, and ENVIRONMENT.md marks AVX-512 as UNKNOWN, so "no AVX-512" rests on that build error only. The paper used a Xeon Gold 6342 with 512 GB (p. 17). I only compare relative speedups, not absolute QPS.
5. **Timing.** `bench.py` times each query from Python, so QPS includes Python call overhead. Whether the paper's harness does the same is unverified.

## Timing noise

Recall is identical in every repeat; only QPS changes (computed by me from the CSVs):
- tHNSW repeat vs first run: −2.0% to +8.7% per row, mean absolute difference 2.6% (`results/QPSDCRecall_GIST_tHNSW_KNN_k10.csv` vs `…_rep2.csv`).
- tIVFPQ repeat vs first run: −3.7% to +4.8%, mean 2.6% (`results/QPSDCRecall_GIST_tIVFPQ_KNN_k10.csv` vs `…_rep2.csv`).
- Plain IVFPQ, k_factor 10 rows of the sweep vs the first run: −37.7% to +180.4%, mean 28.9% (`results/QPSDCRecall_GIST_IVFPQ_plain_KNN_k10.csv` vs `…_kfsweep.csv`). Plain IVFPQ QPS is very noisy, so the tIVFPQ comparison is less reliable than the tHNSW one.

## Sources

- My values: the file named in each row. Row = the `ef` or `nprobe` (and `k_factor`) value given next to the number.
- Paper values: the page, table or figure named in each row.

## Why results differ

None of these is confirmed; all are **unverified**:
- tHNSW speedup larger than the paper's: my HNSW baseline is trimlib's exact-distance mode, and the paper does not say which HNSW library it used (p. 17) (Deviation 1), and fixed gamma (Deviation 2).
- tIVFPQ slower than plain IVFPQ: tIVFPQ computes many more exact distances than plain IVFPQ with a large k′ (see the table); my k′ choice (Deviation 3); noisy plain IVFPQ timing; fixed gamma.
- Absolute numbers: different CPU (no AVX-512, AVX2 code paths), WSL2 instead of native Linux, library versions (faiss-cpu 1.16.0 vs the bundled 1.11.0), and Python-loop timing in bench.py.
