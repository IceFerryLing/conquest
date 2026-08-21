#!/usr/bin/env bash
# Submit with one GPU per MPI task, for example:
#   sbatch --nodes=1 --ntasks-per-node=16 --cpus-per-task=8 \
#          --gpus-per-task=1 run_cuda.sbatch
# The script is intentionally independent of a particular GPU partition name.
# Pass --partition=<your CUDA partition> to sbatch.
#SBATCH --exclusive
#SBATCH --ntasks-per-node=16
#SBATCH --cpus-per-task=8
#SBATCH --gpus-per-task=1
#SBATCH -t 01:00:00
#SBATCH -J conquest_cuda_nvblas
#SBATCH -o %x-%j.log

set -euo pipefail

package_dir=${PACKAGE_DIR:-${SLURM_SUBMIT_DIR:?Submit from the conquest directory}}
binary=${CONQUEST_BIN:-$package_dir/bin/Conquest}
case_dir=${CASE_DIR:?Set CASE_DIR to BulkSiDoped4096}
cuda_root=${CUDA_ROOT:-${CUDA_HOME:-/usr/local/cuda}}
cuda_mode=${CUDA_MODE:-nvblas}
run_dir=${RUN_DIR:-$package_dir/run-cuda-${SLURM_JOB_ID:-manual}}

case "$cuda_mode" in
  direct|nvblas) ;;
  *) echo "CUDA_MODE must be direct or nvblas" >&2; exit 1 ;;
esac

[[ -x "$binary" ]] || { echo "missing executable: $binary" >&2; exit 1; }
[[ -f "$case_dir/Conquest_input" && -f "$case_dir/si_888.xtl" ]] || {
  echo "CASE_DIR must contain Conquest_input and si_888.xtl" >&2
  exit 1
}
nvblas_lib=$(compgen -G "$cuda_root/lib64/libnvblas.so*" | head -n1 || true)
if [[ "$cuda_mode" == nvblas ]]; then
  cpu_blas_so=${NVBLAS_CPU_BLAS_LIB:?Set NVBLAS_CPU_BLAS_LIB to the absolute CPU BLAS .so}
  [[ -n "$nvblas_lib" ]] || { echo "missing NVBLAS below $cuda_root/lib64" >&2; exit 1; }
  [[ -f "$cpu_blas_so" ]] || { echo "missing CPU BLAS library: $cpu_blas_so" >&2; exit 1; }
fi
command -v nvidia-smi >/dev/null || { echo "nvidia-smi is required" >&2; exit 1; }
nvidia-smi -L >/dev/null

mkdir -p "$run_dir"
cp -a "$case_dir/." "$run_dir/"
sed -i 's/^IO\.Coordinates[[:space:]].*/IO.Coordinates si_888.xtl/' "$run_dir/Conquest_input"

if [[ "$cuda_mode" == nvblas ]]; then
  cat > "$run_dir/nvblas.conf" <<EOF
# Generated for this CONQUEST run; one visible GPU is assigned to each task.
NVBLAS_LOGFILE $run_dir/nvblas.log
NVBLAS_CPU_BLAS_LIB $cpu_blas_so
NVBLAS_GPU_LIST 0
NVBLAS_TILE_DIM ${NVBLAS_TILE_DIM:-128}
EOF
  if [[ ${NVBLAS_TRACE:-1} == 1 ]]; then
    printf '%s\n' 'NVBLAS_TRACE_LOG_ENABLED' >> "$run_dir/nvblas.conf"
  fi
  chmod 600 "$run_dir/nvblas.conf"
fi

export CUDA_VISIBLE_DEVICES=${CUDA_VISIBLE_DEVICES:-0}
export CUDA_HOME="$cuda_root"
export LD_LIBRARY_PATH="$cuda_root/lib64:${LD_LIBRARY_PATH:-}"
if [[ "$cuda_mode" == nvblas ]]; then
  export NVBLAS_CONFIG_FILE="$run_dir/nvblas.conf"
  export LD_PRELOAD="$nvblas_lib${LD_PRELOAD:+:$LD_PRELOAD}"
else
  export CONQUEST_CUDA_GEMM=${CONQUEST_CUDA_GEMM:-1}
fi
export OMP_NUM_THREADS=${OMP_NUM_THREADS:-${SLURM_CPUS_PER_TASK:-8}}
export OMP_PLACES=${OMP_PLACES:-cores}
export OMP_PROC_BIND=${OMP_PROC_BIND:-close}
export OMP_DYNAMIC=false
export OMP_MAX_ACTIVE_LEVELS=1
export OMP_SCHEDULE=${OMP_SCHEDULE:-guided,1}

cd "$run_dir"
echo "Starting CUDA-accelerated CONQUEST via $cuda_mode"
echo "binary=$binary"
echo "cuda_root=$cuda_root"
if [[ "$cuda_mode" == nvblas ]]; then
  echo "nvblas=$nvblas_lib"
  echo "cpu_blas=$cpu_blas_so"
else
  echo "backend=direct cuBLAS DGEMM"
fi
echo "tasks=$SLURM_NTASKS cpus_per_task=$SLURM_CPUS_PER_TASK"

set +e
srun --mpi=pmix --gpu-bind=single:1 --cpu-bind=cores \
  "$binary" > conquest.out 2> conquest.err
rc=$?
set -e

if (( rc == 0 )) && [[ "$cuda_mode" == nvblas ]] && [[ ${NVBLAS_TRACE:-1} == 1 ]]; then
  if ! grep -Eiq 'dgemm|gemm' "$run_dir/nvblas.log" 2>/dev/null; then
    echo "NVBLAS did not report an intercepted GEMM; refusing to call this GPU-accelerated" >&2
    rc=42
  fi
fi
if (( rc == 0 )) && [[ "$cuda_mode" == direct ]]; then
  if ! grep -Fq 'CONQUEST direct cuBLAS backend active' "$run_dir/conquest.err" 2>/dev/null; then
    echo "The direct cuBLAS backend did not initialize; refusing to call this GPU-accelerated" >&2
    rc=43
  fi
fi
if (( rc == 0 )) && [[ -x "$package_dir/validate.sh" ]]; then
  "$package_dir/validate.sh" conquest.out | tee validation.txt || rc=$?
fi
exit "$rc"
