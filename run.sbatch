#!/usr/bin/env bash
#SBATCH -p amd_m9_768
#SBATCH -N 8
#SBATCH --exclusive
#SBATCH --ntasks-per-node=16
#SBATCH --cpus-per-task=16
#SBATCH -t 01:00:00
#SBATCH -J conquest_team13_best
#SBATCH -o %x-%j.log

set -euo pipefail

package_dir=${PACKAGE_DIR:-${SLURM_SUBMIT_DIR:?Submit this script from the conquest directory}}
case_dir=${CASE_DIR:?Set CASE_DIR to the official BulkSiDoped4096 directory}
binary=${CONQUEST_BIN:-$package_dir/bin/Conquest}
run_dir=${RUN_DIR:-$HOME/IceFerryLing/reproduced/conquest-225.262-$SLURM_JOB_ID}

test -x "$binary"
test -f "$case_dir/Conquest_input"
test -f "$case_dir/si_888.xtl"
test ! -e "$run_dir"

mkdir -p "$run_dir"
cp -a "$case_dir/." "$run_dir/"
sed -i 's/^IO.Coordinates[[:space:]].*/IO.Coordinates si_888.xtl/' "$run_dir/Conquest_input"

source /publicfs10/fs10-share/soft/share-soft/modules/module.sh
module purge
module load gcc/14.2.0
module load libxc/6.1.0-openmpi410-gcc14.2.0
module load aocl/5.1.0
module load scalapack/2.2.0-gcc-14.2
module load openmpi/4.1.8-gcc14.2.0

export LD_LIBRARY_PATH=/publicfs10/fs10-share/soft/share-soft/aocc/5.0.0/lib:${LD_LIBRARY_PATH:-}
export LD_PRELOAD=/publicfs10/fs10-share/soft/share-soft/fftw/fftw-3.3.10-openmpi410-gcc14.2.0/install/lib/libfftw3.so.3
export AOCL_ENABLE_INSTRUCTIONS=zen4
export UCX_RNDV_THRESH=${UCX_RNDV_THRESH:-8192}
export UCX_ZCOPY_THRESH=${UCX_ZCOPY_THRESH:-4096}
export OMPI_MCA_coll_tuned_use_dynamic_rules=${OMPI_MCA_coll_tuned_use_dynamic_rules:-1}
export OMPI_MCA_coll_tuned_alltoallv_algorithm=${OMPI_MCA_coll_tuned_alltoallv_algorithm:-2}
export OMPI_MCA_coll_han_priority=${OMPI_MCA_coll_han_priority:-100}
export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK
export OMP_PLACES=cores
export OMP_PROC_BIND=close
export OMP_DYNAMIC=false
export OMP_MAX_ACTIVE_LEVELS=1
export OMP_SCHEDULE=guided,1
export OMP_STACKSIZE=128M
export OMP_WAIT_POLICY=passive
export GOMP_SPINCOUNT=0
export OPENBLAS_NUM_THREADS=1
export BLIS_NUM_THREADS=1
export MKL_NUM_THREADS=1

{
  echo "binary=$binary"
  sha256sum "$binary"
  echo "case_dir=$case_dir"
  echo "nodes=$SLURM_NNODES"
  echo "tasks=$SLURM_NTASKS"
  echo "cpus_per_task=$SLURM_CPUS_PER_TASK"
  echo "distribution=block:cyclic"
  echo "allocation_cpus=$SLURM_JOB_CPUS_PER_NODE"
  echo "started=$(date --iso-8601=seconds)"
  module list 2>&1
  env | grep -E '^(AOCL_|LD_PRELOAD|OMP_|GOMP_|BLIS_|OPENBLAS_|MKL_)' | sort
} > "$run_dir/run-metadata.txt"

cd "$run_dir"
set +e
srun --mpi=pmix --cpu-bind=cores --mem-bind=local --distribution=block:cyclic \
  -x 'wqd10nba04c[01-20],wqd10nbn05c[01-20],wqd10nbn10c[01-13],wqd10nbn11c[01-13]' \
  "$binary" > conquest.out 2> conquest.err
rc=$?
set -e

{
  echo "finished=$(date --iso-8601=seconds)"
  echo "exit_code=$rc"
} >> run-metadata.txt

if (( rc == 0 )); then
  "$package_dir/validate.sh" conquest.out | tee validation.txt
fi
exit "$rc"
