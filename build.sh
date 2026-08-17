#!/usr/bin/env bash
set -euo pipefail

package_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source_dir=$package_dir

patch_file="$package_dir/patches/remove_duplicate_hls.patch"
if ! patch -d "$source_dir" -p1 -R --dry-run < "$patch_file" >/dev/null 2>&1; then
  echo "Bundled source does not contain the expected Team13 patch" >&2
  exit 1
fi

cp "$package_dir/system.team13.make" "$source_dir/src/system/system.team13.make"
mkdir -p "$source_dir/bin"

source /publicfs10/fs10-share/soft/share-soft/modules/module.sh
module purge
module load gcc/14.2.0
module load libxc/6.1.0-openmpi410-gcc14.2.0
module load aocl/5.1.0
module load scalapack/2.2.0-gcc-14.2
module load openmpi/4.1.8-gcc14.2.0

cd "$source_dir/src"
make SYSTEM=team13 clean
make SYSTEM=team13 -j"${SLURM_CPUS_PER_TASK:-16}"

test -x "$source_dir/bin/Conquest"
sha256sum "$source_dir/bin/Conquest"
