#!/usr/bin/env bash
# GIST-960 tIVFPQ benchmark: the upstream README command, unchanged except -d (dataset path).
# Starts in the background with nohup and is timed with /usr/bin/time -v.
# Run it after run_gist_thnsw.sh has finished (it refuses to start while another bench.py runs).
#   DRY_RUN=1 scripts/run_gist_tivfpq.sh  print the command, run nothing
#   scripts/run_gist_tivfpq.sh            start the run
#   RUN_TAG=rep2 scripts/run_gist_tivfpq.sh   repeat run: results/..._k10_rep2.csv, logs/gist_tivfpq_rep2_<time>.*
#   GAMMA=0.5564 RUN_TAG=autogamma scripts/run_gist_tivfpq.sh  automatic gamma at p = 1 (scripts/gamma_p1.py)
# Outputs: results/QPSDCRecall_GIST_tIVFPQ_KNN_k10.csv, logs/gist_tivfpq_<time>.{out,time,env}.txt and .pid
# Threads: OMP_NUM_THREADS=16 (scripts/common.sh) for FAISS IVFPQ training; queries are single-threaded.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/common.sh

GAMMA="${GAMMA:-0.62}"  # gamma override; default = upstream README value. Main results in my report: GAMMA=0.5564 RUN_TAG=autogamma
[[ "$GAMMA" =~ ^[0-9]*\.?[0-9]+$ ]] || { echo "GAMMA must be a number, got: $GAMMA" >&2; exit 1; }
CSV=./results/QPSDCRecall_GIST_tIVFPQ_KNN_k10${RUN_TAG:+_$RUN_TAG}.csv  # RUN_TAG=rep2 etc. for repeat runs (never overwrite)
CMD=(python3 "$TRIM_DIR/bench/bench.py" -qt ann -k 10 -nq 1000 -d "$GIST_PATH" -m tIVFPQ
  -b 'ivfpq_index_path:"./tmp/index/gist_ivfpq4096x30.bin";C:4096;m:30;nbits:8'
  -s "trim_opened:[true];gamma:[$GAMMA];k_factor:[0.0];nprobe:[40,60,80,100,150,200,250,300,400,500,600]"
  -si "./tmp/index/gist_ivfpq4096x30.bin"
  -sr "$CSV")

if [ "${DRY_RUN:-0}" = 1 ]; then
  echo "DRY RUN — would run (from $(pwd)):"; printf '%q ' "${CMD[@]}"; echo; echo "results: $CSV"; echo "logs: logs/gist_tivfpq${RUN_TAG:+_$RUN_TAG}_<time>.{out,time,env,cmd}.txt, .pid"; exit 0
fi

require_gist
refuse_if_running
refuse_if_exists "$CSV"
mkdir -p tmp/index results logs
RUN=logs/gist_tivfpq${RUN_TAG:+_$RUN_TAG}_$(date +%Y%m%d-%H%M%S)
write_env "$RUN.env.txt"
printf '%q ' "${CMD[@]}" > "$RUN.cmd.txt"; echo >> "$RUN.cmd.txt"
nohup /usr/bin/time -v -o "$RUN.time.txt" "${CMD[@]}" > "$RUN.out.txt" 2>&1 &
echo $! > "$RUN.pid"
echo "Started tIVFPQ GIST run, PID $(cat "$RUN.pid")"
echo "  progress: tail -f $RUN.out.txt"
echo "  timing:   $RUN.time.txt (written when the run ends)"
echo "  results:  $CSV"
