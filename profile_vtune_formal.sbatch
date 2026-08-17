#!/usr/bin/env bash
#SBATCH -p amd_m9_768
#SBATCH -N 8
#SBATCH --exclusive
#SBATCH --ntasks-per-node=16
#SBATCH --cpus-per-task=8
#SBATCH -t 00:30:00
#SBATCH -J conquest_vtune_8n
#SBATCH -o %x-%j.log

set -euo pipefail

root=${ICE_ROOT:-$HOME/IceFerryLing}
binary=${CONQUEST_BIN:-$root/builds/gcc_z5_ompgemm_aocl_noduphls/bin/Conquest}
case_dir=${CASE_DIR:-$root/cases/BulkSiDoped4096}
run_dir=${RUN_DIR:-$root/profiles/vtune-s888-8n-$SLURM_JOB_ID}
vtune=/publicfs10/fs10-share/soft/share-soft/intel/2020/vtune_profiler_2020.3.0.612611/bin64/vtune
netlib_fftw=/publicfs10/fs10-share/soft/share-soft/fftw/fftw-3.3.10-openmpi410-gcc14.2.0/install/lib/libfftw3.so.3

test -x "$binary"
test -x "$vtune"
test ! -e "$run_dir"

mkdir -p "$run_dir/case"
cp -a "$case_dir/." "$run_dir/case/"
sed -i 's/^IO.Coordinates[[:space:]].*/IO.Coordinates si_888.xtl/' \
  "$run_dir/case/Conquest_input"

source /publicfs10/fs10-share/soft/share-soft/modules/module.sh
module purge
module load gcc/14.2.0
module load libxc/6.1.0-openmpi410-gcc14.2.0
module load aocl/5.1.0
module load scalapack/2.2.0-gcc-14.2
module load openmpi/4.1.8-gcc14.2.0

export LD_LIBRARY_PATH=/publicfs10/fs10-share/soft/share-soft/aocc/5.0.0/lib:${LD_LIBRARY_PATH:-}
export AOCL_ENABLE_INSTRUCTIONS=zen4
export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK
export OMP_PLACES=cores
export OMP_PROC_BIND=close
export OMP_DYNAMIC=false
export OMP_MAX_ACTIVE_LEVELS=1
export OMP_SCHEDULE=static
export OMP_STACKSIZE=128M
export BLIS_NUM_THREADS=1
export OPENBLAS_NUM_THREADS=1
export MKL_NUM_THREADS=1

cd "$run_dir/case"
srun --mpi=pmix --cpu-bind=cores --distribution=block:cyclic bash -c '
  if (( SLURM_PROCID == 0 )); then
    exec "'$vtune'" -collect hotspots \
      -knob sampling-mode=sw \
      -knob enable-stack-collection=true \
      -knob enable-characterization-insights=false \
      -result-dir "'$run_dir'/result" -- \
      env LD_PRELOAD="'$netlib_fftw'" "'$binary'"
  else
    exec env LD_PRELOAD="'$netlib_fftw'" "'$binary'"
  fi
' > "$run_dir/conquest.out" 2> "$run_dir/conquest.err"

"$vtune" -report hotspots -result-dir "$run_dir/result" \
  -format csv -csv-delimiter comma -report-output "$run_dir/hotspots.csv"
"$vtune" -report hotspots -result-dir "$run_dir/result" -group-by=module \
  -format csv -csv-delimiter comma -report-output "$run_dir/modules.csv"
"$vtune" -report hotspots -result-dir "$run_dir/result" -group-by=thread \
  -format csv -csv-delimiter comma -report-output "$run_dir/threads.csv"
"$vtune" -report summary -result-dir "$run_dir/result" \
  -report-output "$run_dir/summary.txt"

echo "VTune results: $run_dir"
