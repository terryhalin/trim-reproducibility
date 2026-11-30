#!/usr/bin/env bash
# GIST-960 plain HNSW baseline (no TRIM pruning, no PQ landmarks). Local script, not in the package yet.
# Same as scripts/run_gist_thnsw.sh except:
#   build: dco:"exact" and no pq_* keys -> trim.py uses ExactDCO (trim-forwards.h:96), no PQ index loaded
#   search: enable_batch_dco:[false] (plain beam search, hnsw_searcher.h _ann_search_level0);
#           gamma:[0.0] only because bench.py:180 writes a 'gamma' CSV column; ExactDCO ignores it (get_gamma()=0)
#   same HNSW graph file (gist_hnswlib16x500.bin, M=16, efConstruction=500), same ef list, k=10, nq=1000
# Why not -m hnsw: bench/hnsw.py has no ann_query (BaseANN returns []) and its get_* methods lack self,
# so it cannot run -qt ann without an upstream change.
#   DRY_RUN=1 run_gist_hnsw_exact.sh   print the command, run nothing
set -euo pipefail
cd "${PKG_DIR:-$HOME/trim-repro-package}"
source scripts/common.sh

CSV=./results/QPSDCRecall_GIST_HNSW_exact_KNN_k10.csv
CMD=(python3 "$TRIM_DIR/bench/bench.py" -qt ann -k 10 -nq 1000 -d "$GIST_PATH" -m trim
  -b "hnswlib_index_path:\"./tmp/index/gist_hnswlib16x500.bin\";M:16;efConstruction:500;dco:\"exact\""
  -s "enable_batch_dco:[false];gamma:[0.0];ef:[10,30,50,70,90,150,300,400,600,800,1000]"
  -si "./tmp/index/gist_hnsw16x500_exact.empty"
  -sr "$CSV")

if [ "${DRY_RUN:-0}" = 1 ]; then
  echo "DRY RUN — would run (from $(pwd)):"; printf '%q ' "${CMD[@]}"; echo; exit 0
fi

require_gist
refuse_if_running
refuse_if_exists "$CSV"
[ -f ./tmp/index/gist_hnswlib16x500.bin ] || die "HNSW graph ./tmp/index/gist_hnswlib16x500.bin missing (run tHNSW first)"
mkdir -p tmp/index results logs
RUN=logs/gist_hnsw_exact_$(date +%Y%m%d-%H%M%S)
write_env "$RUN.env.txt"
printf '%q ' "${CMD[@]}" > "$RUN.cmd.txt"; echo >> "$RUN.cmd.txt"
nohup /usr/bin/time -v -o "$RUN.time.txt" "${CMD[@]}" > "$RUN.out.txt" 2>&1 &
echo $! > "$RUN.pid"
echo "Started plain HNSW GIST baseline, PID $(cat "$RUN.pid")"
echo "  progress: tail -f $RUN.out.txt"
echo "  timing:   $RUN.time.txt (written when the run ends)"
echo "  results:  $CSV"
