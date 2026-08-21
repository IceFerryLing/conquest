#!/usr/bin/env bash
set -Eeuo pipefail

# CONQUEST launcher for the platform's dual-node, 16-H200 topology.
# Rank 0 builds the direct-cuBLAS profile and launches eight MPI ranks per
# node. Each MPI rank is masked to one local GPU.

exec 2>&1

world_size=${WORLD_SIZE:?WORLD_SIZE is not set}
rank=${RANK:?RANK is not set}
hostfile=${OMPI_MCA_orte_default_hostfile:-${PRTE_MCA_prte_default_hostfile:-/etc/mpi/hostfile}}
job_key=${METACAMP_JOB_ID:-${MASTER_ADDR:-metacamp}_${METACAMP_MPI_PORT:-29501}}
job_key=$(printf '%s' "$job_key" | tr -c '[:alnum:]_.-' '_')
ready_file=/tmp/conquest-${job_key}.ready
done_file=/tmp/conquest-${job_key}.done

if [[ "$world_size" != "2" || ( "$rank" != "0" && "$rank" != "1" ) ]]; then
  echo "This launcher requires WORLD_SIZE=2 and RANK=0/1." >&2
  exit 1
fi
[[ -r "$hostfile" ]] || { echo "MPI hostfile is missing: $hostfile" >&2; exit 1; }

package_dir=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
binary=${CONQUEST_BIN:-$package_dir/bin/Conquest}
case_dir=${CASE_DIR:-${METACAMP_CASE_DIR:-$package_dir/case}}
threads=${METACAMP_OMP_THREADS:-12}
cuda_backend=${METACAMP_CUDA_BACKEND:-direct}
gpus_per_node=${METACAMP_GPUS_PER_NODE:-8}
build_cuda=${METACAMP_BUILD_CUDA:-1}

[[ -f "$case_dir/Conquest_input" ]] || { echo "Conquest_input is missing in: $case_dir" >&2; exit 1; }
[[ -f "$case_dir/si_888.xtl" ]] || { echo "si_888.xtl is missing in: $case_dir" >&2; exit 1; }
[[ "$threads" =~ ^[0-9]+$ && "$threads" -gt 0 ]] || { echo "METACAMP_OMP_THREADS must be a positive integer." >&2; exit 1; }
[[ "$gpus_per_node" =~ ^[0-9]+$ && "$gpus_per_node" -gt 0 ]] || { echo "METACAMP_GPUS_PER_NODE must be positive." >&2; exit 1; }

hosts=$(awk 'NF && $1 !~ /^#/ && !seen[$1]++ {print $1}' "$hostfile")
host_count=$(printf '%s\n' "$hosts" | awk 'NF {n++} END {print n+0}')
[[ "$host_count" == "2" ]] || { echo "Expected two hosts in $hostfile, found $host_count." >&2; exit 1; }
worker_host=$(printf '%s\n' "$hosts" | awk 'NR==2 {print; exit}')

export OMPI_ALLOW_RUN_AS_ROOT=1 OMPI_ALLOW_RUN_AS_ROOT_CONFIRM=1
export OMP_NUM_THREADS="$threads" OMP_DYNAMIC=false OMP_MAX_ACTIVE_LEVELS=1
export OMP_PLACES="${OMP_PLACES:-cores}" OMP_PROC_BIND="${OMP_PROC_BIND:-close}"
export OMP_WAIT_POLICY="${OMP_WAIT_POLICY:-passive}" GOMP_SPINCOUNT="${GOMP_SPINCOUNT:-0}"

if [[ "$rank" == "1" ]]; then
  rm -f "$ready_file" "$done_file"
  touch "$ready_file"
  trap 'rm -f "$ready_file" "$done_file"' EXIT INT TERM
  while [[ ! -f "$done_file" ]]; do sleep 2; done
  exit 0
fi

if [[ "$cuda_backend" == direct && "$build_cuda" != 0 ]]; then
  echo "Building direct-cuBLAS CONQUEST backend on rank 0"
  USE_CLUSTER_MODULES=${USE_CLUSTER_MODULES:-0} \
    CUDA_ROOT="${CUDA_ROOT:-}" \
    "$package_dir/build_cuda_direct.sh"
fi
[[ -x "$binary" ]] || { echo "CONQUEST binary is missing or not executable: $binary" >&2; exit 1; }

ssh_args=(-o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5)
notify_worker() { ssh "${ssh_args[@]}" "$worker_host" "touch '$done_file'" >/dev/null 2>&1 || true; }
trap 'notify_worker' EXIT INT TERM

deadline=$(( $(date +%s) + ${METACAMP_READY_TIMEOUT:-120} ))
until ssh "${ssh_args[@]}" "$worker_host" "test -f '$ready_file'" >/dev/null 2>&1; do
  (( $(date +%s) < deadline )) || { echo "Timed out waiting for worker node: $worker_host" >&2; exit 1; }
  sleep 2
done

run_dir=${RUN_DIR:-$(mktemp -d /tmp/conquest-baseline.XXXXXX)}
mkdir -p "$run_dir"
cp -a "$case_dir/." "$run_dir/"
sed -i 's/^IO\.Coordinates[[:space:]].*/IO.Coordinates si_888.xtl/' "$run_dir/Conquest_input"
cd "$run_dir"
echo "Starting CONQUEST baseline: binary=$binary hosts=$hosts ranks=16 omp_threads=$OMP_NUM_THREADS"
echo "CUDA backend=$cuda_backend GPUs_per_node=$gpus_per_node"

cuda_wrapper="$run_dir/cuda_rank_exec.sh"
cat > "$cuda_wrapper" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
local_rank=${OMPI_COMM_WORLD_LOCAL_RANK:-0}
gpu_count=${METACAMP_GPUS_PER_NODE:-8}
if [[ ${METACAMP_RESPECT_CUDA_VISIBLE:-0} == 1 && -n ${CUDA_VISIBLE_DEVICES:-} ]]; then
  IFS=',' read -r -a visible_gpus <<< "$CUDA_VISIBLE_DEVICES"
  gpu=${visible_gpus[$((local_rank % ${#visible_gpus[@]}))]}
else
  gpu=$((local_rank % gpu_count))
fi
export CUDA_VISIBLE_DEVICES="$gpu"
exec "$@"
EOF
chmod +x "$cuda_wrapper"

launch_command=("$binary")
if [[ "$cuda_backend" == direct ]]; then
  launch_command=("$cuda_wrapper" "$binary")
fi

set +e
mpirun --allow-run-as-root \
  --hostfile "$hostfile" --map-by ppr:8:node --rank-by slot --bind-to none \
  --wdir "$run_dir" -np 16 \
  -x OMP_NUM_THREADS -x OMP_DYNAMIC -x OMP_MAX_ACTIVE_LEVELS -x METACAMP_GPUS_PER_NODE \
  -x OMP_PLACES -x OMP_PROC_BIND -x OMP_WAIT_POLICY -x GOMP_SPINCOUNT \
  "${launch_command[@]}" > conquest.out 2> conquest.err
rc=$?
set -e

if [[ -x "$package_dir/validate.sh" && -f conquest.out ]]; then
  "$package_dir/validate.sh" conquest.out | tee validation.txt || rc=$?
fi
if (( rc == 0 )) && [[ "$cuda_backend" == direct ]]; then
  if ! grep -Fq 'CONQUEST direct cuBLAS backend active' conquest.err; then
    echo "direct cuBLAS backend did not initialize" >&2
    rc=43
  fi
fi
exit "$rc"
