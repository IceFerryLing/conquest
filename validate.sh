#!/usr/bin/env bash
set -euo pipefail

output=${1:?Usage: validate.sh CONQUEST_STDOUT}
test -f "$output" || { echo "Missing output: $output" >&2; exit 1; }

require() {
  grep -Eq "$1" "$output" || {
    echo "Validation failed: missing $2" >&2
    exit 1
  }
}

test "$(grep -c 'Total run time was:' "$output")" -eq 1 || {
  echo "Validation failed: expected exactly one result" >&2
  exit 1
}

require 'Job to be run: static calculation' 'static calculation'
require 'Integration grid size:[[:space:]]+768 x[[:space:]]+768 x[[:space:]]+768' '768^3 grid'
require 'O\(N\) tolerance:[[:space:]]+0\.00000001' '1e-8 O(N) tolerance'
require 'O\(N\) iterations:[[:space:]]+50' '50 L iterations'
require 'Solving for the K matrix using order N with LNV' 'order-N LNV solver'
require 'Using the ompGemm matrix multiplication kernel' 'officially accepted ompGemm kernel'
require 'Density Matrix range[[:space:]]+=[[:space:]]+20\.0000' 'L range 20'
require 'lateDM: reached residual' 'converged lateDM result'

residual=$(sed -n 's/.*lateDM: reached residual of[[:space:]]*\([-+0-9.Ee]*\).*/\1/p' "$output" | tail -n 1)
energy=$(sed -n 's/.*DFT total energy[[:space:]]*=[[:space:]]*\([-+0-9.Ee]*\).*/\1/p' "$output" | tail -n 1)
electrons=$(sed -n 's/.*Number of electrons[[:space:]]*=[[:space:]]*\([-+0-9.Ee]*\).*/\1/p' "$output" | tail -n 1)
stress=$(sed -n 's/.*force: Total stress:[[:space:]]*\([-+0-9.Ee]*\)[[:space:]]*\([-+0-9.Ee]*\)[[:space:]]*\([-+0-9.Ee]*\).*/\1 \2 \3/p' "$output" | tail -n 1)
runtime=$(sed -n 's/.*Total run time was:[[:space:]]*\([-+0-9.Ee]*\).*/\1/p' "$output" | tail -n 1)

awk -v x="$residual" 'BEGIN { if (x == "" || x + 0 > 1.0e-8) exit 1 }' || {
  echo "Validation failed: residual=$residual" >&2
  exit 1
}
awk -v x="$energy" 'BEGIN { ref=-17194.09337523803; d=x-ref; if (d<0) d=-d; if (x=="" || d>1.0e-5) exit 1 }' || {
  echo "Validation failed: energy=$energy" >&2
  exit 1
}
awk -v x="$electrons" 'BEGIN { ref=16385.029998; d=x-ref; if (d<0) d=-d; if (x=="" || d>1.0e-5) exit 1 }' || {
  echo "Validation failed: electrons=$electrons" >&2
  exit 1
}
awk -v values="$stress" 'BEGIN { n=split(values,a," "); ref=-9.55012592; if(n!=3) exit 1; for(i=1;i<=3;i++){d=a[i]-ref;if(d<0)d=-d;if(d>1.0e-5)exit 1} }' || {
  echo "Validation failed: stress=$stress" >&2
  exit 1
}

echo "VALID residual=$residual energy=$energy electrons=$electrons stress=[$stress] runtime=$runtime"
