#!/usr/bin/env bash
set -euo pipefail

package_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
source_dir=${CONQUEST_SOURCE_DIR:-$package_dir}
cuda_root=${CUDA_ROOT:-${CUDA_HOME:-}}

if [[ ${USE_CLUSTER_MODULES:-1} == 1 && -r /publicfs10/fs10-share/soft/share-soft/modules/module.sh ]]; then
  source /publicfs10/fs10-share/soft/share-soft/modules/module.sh
  module purge
  module load gcc/14.2.0
  module load libxc/6.1.0-openmpi410-gcc14.2.0
  module load fftw/3.3.10-openmpi410-gcc14.2.0
  module load scalapack/2.2.0-gcc-14.2
  module load lapack/3.5.0-gcc-14.2
  module load openmpi/4.1.8-gcc14.2.0
  if [[ -n ${CUDA_MODULE:-} ]]; then module load "$CUDA_MODULE"; fi
fi

if [[ -z "$cuda_root" ]]; then
  nvcc_path=$(command -v nvcc || true)
  if [[ -n "$nvcc_path" ]]; then
    cuda_root=$(cd -- "$(dirname -- "$nvcc_path")/.." && pwd -P)
  else
    cuda_root=/usr/local/cuda
  fi
fi

command -v mpif90 >/dev/null || { echo "mpif90 is required" >&2; exit 1; }
command -v nvcc >/dev/null || { echo "nvcc is required for direct CUDA backend" >&2; exit 1; }
compgen -G "$cuda_root/lib64/libcublas.so*" > /dev/null || {
  echo "libcublas.so was not found below $cuda_root/lib64" >&2
  exit 1
}

mkdir -p "$source_dir/bin"
makefile="$source_dir/src/system/system.cuda_direct.make"
if [[ ! -f "$makefile" && "$source_dir" != "$package_dir" ]]; then
  mkdir -p "$source_dir/src/system"
  cp "$package_dir/src/system/system.cuda_direct.make" "$makefile"
fi
[[ -f "$makefile" ]] || { echo "missing CUDA makefile: $makefile" >&2; exit 1; }

fcflags_extra=${FCFLAGS_EXTRA:--fallow-argument-mismatch}
archflags=${ARCHFLAGS:--march=native -mtune=native}
ompflags=${OMPFLAGS:--fopenmp}
cppflags=${FORTRAN_CPPFLAGS:--cpp}
fortran_runtime=${FORTRAN_RUNTIME:--lgfortran}
if mpif90 -show 2>&1 | grep -Eiq 'nvfortran|pgfortran'; then
  fcflags_extra=${FCFLAGS_EXTRA:-}
  archflags=${ARCHFLAGS:-}
  ompflags=${OMPFLAGS:--mp}
  cppflags=${FORTRAN_CPPFLAGS:--Mpreprocess}
  fortran_runtime=${FORTRAN_RUNTIME:-}
fi

cd "$source_dir/src"
make SYSTEM=cuda_direct clean
make SYSTEM=cuda_direct -j"${SLURM_CPUS_PER_TASK:-16}" \
  CUDA_ROOT="$cuda_root" FCFLAGS_EXTRA="$fcflags_extra" \
  ARCHFLAGS="$archflags" OMPFLAGS="$ompflags" \
  FORTRAN_CPPFLAGS="$cppflags" FORTRAN_RUNTIME="$fortran_runtime"

test -x "$source_dir/bin/Conquest"
echo "Direct cuBLAS CONQUEST binary: $source_dir/bin/Conquest"
sha256sum "$source_dir/bin/Conquest"
