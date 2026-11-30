#!/usr/bin/env bash
# GIST-960 plain IVFPQ baseline (no TRIM pruning). Same index and settings as run_gist_tivfpq.sh except:
#   search: trim_opened:[false] -> ivfpq_searcher.h _ann_search_original: FAISS IVFPQ search for
#           k' = k * k_factor candidates, then exact distances for all of them (refine).
#           k_factor:[10.0] (must be a float: setter_proxy.h:53 rejects the integer 10) is the upstream default (ivfpq_searcher.h:32), i.e. k' = 100.
#           gamma:[0.62] is only there because bench.py writes a gamma column; the plain path ignores it.
#   index:  the same ./tmp/index/gist_ivfpq4096x30.bin (C'=4096, m=30, nbits=8) built by the tIVFPQ run.
#   DRY_RUN=1 scripts/run_gist_ivfpq_plain.sh   print the command, run nothing
#   scripts/run_gist_ivfpq_plain.sh             start the run (RUN_TAG=rep2 for a repeat)
# Outputs: results/QPSDCRecall_GIST_IVFPQ_plain_KNN_k10.csv, logs/gist_ivfpq_plain_<time>.{out,time,env,cmd}.txt and .pid
# Threads: OMP_NUM_THREADS=16 (scripts/common.sh); queries are one at a time.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/common.sh

K_FACTORS="${K_FACTORS:-10.0}"  # comma list of floats; e.g. K_FACTORS=10.0,50.0 RUN_TAG=kfsweep
CSV=./results/QPSDCRecall_GIST_IVFPQ_plain_KNN_k10${RUN_TAG:+_$RUN_TAG}.csv
CMD=(python3 "$TRIM_DIR/bench/bench.py" -qt ann -k 10 -nq 1000 -d "$GIST_PATH" -m tIVFPQ
  -b 'ivfpq_index_path:"./tmp/index/gist_ivfpq4096x30.bin";C:4096;m:30;nbits:8'
  -s "trim_opened:[false];gamma:[0.62];k_factor:[$K_FACTORS];nprobe:[40,60,80,100,150,200,250,300,400,500,600]"
  -si "./tmp/index/gist_ivfpq4096x30.bin"
  -sr "$CSV")

if [ "${DRY_RUN:-0}" = 1 ]; then
  echo "DRY RUN — would run (from $(pwd)):"; printf '%q ' "${CMD[@]}"; echo; echo "results: $CSV"; echo "logs: logs/gist_ivfpq_plain${RUN_TAG:+_$RUN_TAG}_<time>.{out,time,env,cmd}.txt, .pid"; exit 0
fi

require_gist
refuse_if_running
refuse_if_exists "$CSV"
[ -f ./tmp/index/gist_ivfpq4096x30.bin ] || die "IVFPQ index ./tmp/index/gist_ivfpq4096x30.bin missing (run run_gist_tivfpq.sh first)"
mkdir -p tmp/index results logs
RUN=logs/gist_ivfpq_plain${RUN_TAG:+_$RUN_TAG}_$(date +%Y%m%d-%H%M%S)
write_env "$RUN.env.txt"
printf '%q ' "${CMD[@]}" > "$RUN.cmd.txt"; echo >> "$RUN.cmd.txt"
nohup /usr/bin/time -v -o "$RUN.time.txt" "${CMD[@]}" > "$RUN.out.txt" 2>&1 &
echo $! > "$RUN.pid"
echo "Started plain IVFPQ GIST baseline, PID $(cat "$RUN.pid")"
echo "  progress: tail -f $RUN.out.txt"
echo "  timing:   $RUN.time.txt (written when the run ends)"
echo "  results:  $CSV"
