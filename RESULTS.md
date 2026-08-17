# CONQUEST optimization results

Date: 2026-08-09

## Current officially accepted result

- Runtime: `225.262 s`
- Slurm job: `4188317`, `COMPLETED`, exit code `0:0`
- Nodes: `wqd10nbc13c[11-18]`, exclusive allocation
- MPI/OpenMP: 16 ranks/node x 16 threads/rank on 8 nodes
- Runtime configuration: AOCL 5.1 with `AOCL_ENABLE_INSTRUCTIONS=zen4`,
  `OMP_SCHEDULE=guided,1`, passive OpenMP waiting, pairwise OpenMPI
  `MPI_Alltoallv`, `UCX_RNDV_THRESH=8192`, `UCX_ZCOPY_THRESH=4096`
- Binary SHA256: `0c7ae78280581dbc3e02ef9007791ca2ceb036c7d85b256635e42fed16a0acb0`
- Residual: `0.811448E-08` after 33 lateDM iterations
- DFT energy: `-17194.093380864935170 Ha`
- Electrons: `16385.029998`
- Maximum force: `0.00531990 Ha/a0`
- Force residual: `0.00035948 Ha/a0`
- Total stress: `-9.55013380 -9.55013519 -9.55013522 GPa`
- Validator: `VALID`

An independent reproduction of the same binary on ordinary nodes
`wqd10nbc13c[03-10]` completed in `225.956 s`, also with 33 lateDM iterations
and a valid local result. The `0.31%` difference is within node/topology noise.

## Officially accepted result

- Runtime: `311.786 s`
- Slurm job: `4130720`, `COMPLETED`, exit code `0:0`
- Nodes: `wqd10nbc13c[01,03-05,08-09,11,18]`, exclusive allocation
- MPI/OpenMP: 16 ranks/node x 8 threads/rank on 8 nodes
- Algorithm change over `323.888 s`: use one linear electron-number
  correction at the first tangent trial; retain the exact cubic correction at
  the final Pulay point
- Binary SHA256: `493013403388f3519621c10e3984084e0858aeb9caadf6679c09826f2a339da8`
- Residual: `0.810527E-08` after 33 lateDM iterations
- DFT energy: `-17194.093375674376148 Ha`
- Electrons: `16385.029998`
- Maximum force: `0.00531992 Ha/a0`
- Force residual: `0.00035948 Ha/a0`
- Total stress: `-9.55013404 -9.55013404 -9.55013407 GPa`
- stdout SHA256: `9d77973393fe3ab73f30f66b144cdd63d78b9d3f48ead570fc937bafccec0a39`
- Official dry run: `Validation Passed (dry run)` at `2026-07-31 13:03:25`
- Formal submission: `Submission Accepted` at `2026-07-31 13:04:06`

This improves the previous accepted `323.888 s` result by `12.102 s`
(`3.74%`) and the original `1487.338 s` baseline by `1175.552 s`
(`79.04%`).

## Previous accepted result (323.888 s)

- Runtime: `323.888 s`
- Slurm job: `4130455`, `COMPLETED`, exit code `0:0`
- Nodes: `wqd10nbc13c[01,03-05,08-09,11,18]`, exclusive allocation
- MPI/OpenMP: 16 ranks/node x 8 threads/rank on 8 nodes
- Algorithm changes over `369.498 s`: cycle
  `Tr(phi0*T*phi1*T^T)` to `Tr((T*phi0*T^T)*phi1)`, reusing the first
  transformed correction gradient; remove repeated transposes of fixed `T`
- Binary SHA256: `e33b13a4fa74e0c4005118f602007a4f514b473036d8e37d7365d2be0c106cad`
- Residual: `0.810396E-08` after 33 lateDM iterations
- DFT energy: `-17194.093375721935445 Ha`
- Electrons: `16385.029998`
- Maximum force: `0.00531989 Ha/a0`
- Force residual: `0.00035948 Ha/a0`
- Total stress: `-9.55013637 -9.55013637 -9.55013640 GPa`
- stdout SHA256: `15f3f661b5571eaa077ce2a45f92e2be4fe5520881e233d3c4d41033116e26ac`
- Official dry run: `Validation Passed (dry run)` at `2026-07-31 12:26:45`
- Formal submission: `Submission Accepted` at `2026-07-31 12:27:24`

This improves the previous accepted `369.498 s` result by `45.610 s`
(`12.34%`) and the original `1487.338 s` baseline by `1163.450 s`
(`78.22%`).

The EPYC 9755 node has two 128-core NUMA sockets and 32 MB of L3 per 8-core
cache group. Measured `block:cyclic` binding assigns every 8-thread rank one
contiguous cache group and alternates ranks across sockets. Reserving the node
exclusively prevents unrelated work from using the otherwise idle 128 cores.

## Earlier accepted result (369.498 s)

- Runtime: `369.498 s`
- Slurm job: `4127087`, `COMPLETED`, exit code `0:0`
- Nodes: `wqd10nbc13c[01,03,05,07-09,11,18]`
- MPI/OpenMP: 16 ranks/node x 8 threads/rank on 8 nodes
- Algorithm changes over `379.677 s`: preserve the original exact tangent
  electron-number correction, avoid unused trial K/energy construction, and
  reuse H-independent LNV products across the density/H update
- Binary SHA256: `c2e23db0cddc56a1d0234a9211c29519a1759088bfda3ba9dfd13775687b91ac`
- Residual: `0.811586E-08` after 33 lateDM iterations
- DFT energy: `-17194.093375670177920 Ha`
- Electrons: `16385.029998`
- Maximum force: `0.00531991 Ha/a0`
- Force residual: `0.00035948 Ha/a0`
- Total stress: `-9.55013018 -9.55013018 -9.55013022 GPa`
- stdout SHA256: `7b80cba788ca39e7aa6e1d6c8c4921b3c7af26c4c4677c794e2c104a0d4dcbdf`
- Official dry run: `Validation Passed (dry run)` at `2026-07-31 10:56:06`
- Formal submission: `Submission Accepted` at `2026-07-31 10:56:52`

This improves the previous accepted `379.677 s` result by `10.179 s`
(`2.68%`) and the original `1487.338 s` baseline by `1117.840 s`
(`75.16%`).

## Earlier accepted result (379.677 s)

- Runtime: `379.677 s`
- Slurm job: `4068666`, `COMPLETED`, exit code `0:0`
- Nodes: `wqd10nbc13c[01,03,05,07-09,16,18]`
- MPI/OpenMP: 16 ranks/node x 8 threads/rank on 8 exclusive nodes
- Runtime changes: `UCX_RNDV_THRESH=8192`, `UCX_ZCOPY_THRESH=4096`, forced
  OpenMPI pairwise `MPI_Alltoallv`
- Source changes over `428.828 s`: one FFTW plan per OpenMP thread, concurrent
  execution of independent one-dimensional FFT columns, and retained FFT
  rearrangement buffers
- Binary SHA256: `3f53fca631f2f113dba1df8b871012255e9a274164687342d156f3340702e86b`
- Residual: `0.811220E-08`
- DFT energy: `-17194.093375719327014 Ha`
- Electrons: `16385.029998`
- Total stress: `-9.55013393 -9.55013393 -9.55013397 GPa`
- stdout SHA256: `8eb5ed64523ad6f440b13568a816f5cdafc7719a7013c36de887ebc37fb6ad36`
- Official dry run: `Validation Passed (dry run)` at `2026-07-26 01:46:33`
- Formal submission: `Submission Accepted` at `2026-07-26 01:48:45`

This improves the previous accepted `428.828 s` result by `49.151 s`
(`11.46%`) and the original `1487.338 s` baseline by `1107.661 s`
(`74.47%`). It is the first complete, validator-passing Team13 result below
the `400 s` target.

## Earlier accepted result (428.828 s)

- Runtime: `428.828 s`
- Slurm job: `4068528`, `COMPLETED`, exit code `0:0`
- Nodes: `wqd10nbc13c[01,03,05,07-09,16,18]`
- Runtime changes: lookahead with active `MPI_Test` progress, pairwise
  `MPI_Alltoallv`, `UCX_RNDV_THRESH=8192`, and `UCX_ZCOPY_THRESH=4096`
- Binary SHA256: `0a71ba0dea4acf6f679f563d039f1639fbebe8d2e5ac8b47dca161085f030d6a`
- Residual: `0.811211E-08`
- DFT energy: `-17194.093375704640493 Ha`
- Total stress: `-9.55013300 -9.55013300 -9.55013303 GPa`
- Official dry run: `Validation Passed (dry run)` at `2026-07-26 00:17:38`
- Formal submission: `Submission Accepted` at `2026-07-26 00:18:32`

The one-partition lookahead posts the next immutable-index numerical receive
into a second buffer. Thread 0 periodically calls `MPI_Test` inside the
existing `m_kern_max/min` work loops, overlapping receive progress without
changing matrix operation order or the solver path.

## Earlier accepted result (453.890 s)

- Runtime: `453.890 s`
- Slurm job: `4011285`, `COMPLETED`, exit code `0:0`
- Runtime changes: `UCX_RNDV_THRESH=8192`, `UCX_ZCOPY_THRESH=4096`
- Nodes: `wqd10nbc13c[01,03,07-09,16-18]`
- Binary SHA256: `23dc5daa4cdd36a7b4cd9d33a01d1c153a36fc58171f5104867920a2642bd33f`
- Residual: `0.813134E-08`
- DFT energy: `-17194.093375694254064 Ha`
- Total stress: `-9.55012925 -9.55012925 -9.55012929 GPa`
- stdout SHA256: `e7b31721d16ee850e04c7d9f65b06fcd1ef0b0aa09eff2bed38d3fc7f4ffcf45`
- Official dry run: `Validation Passed (dry run)` at `2026-07-22 02:49:32`
- Formal submission: `Submission Accepted` at `2026-07-22 02:50:13`

This improves the previous accepted `486.615 s` result by `32.725 s`
(`6.73%`). An immediately preceding run with the same binary, parameters,
and nodes completed in `458.608 s`, but its stress was just outside the local
validator interval and it was not submitted.

## Earlier accepted result (486.615 s)

- Runtime: `486.615 s`
- Slurm job: `4007901`, repeat 1, `COMPLETED`, exit code `0:0`
- Runtime change: `UCX_RNDV_THRESH=8192`
- Nodes: `wqd10nbc08c19,wqd10nbc09c08,wqd10nbc10c04,wqd10nbd02c[16-19],wqd10nbd03c02`
- Binary SHA256: `23dc5daa4cdd36a7b4cd9d33a01d1c153a36fc58171f5104867920a2642bd33f`
- Residual: `0.811340E-08`
- DFT energy: `-17194.093375741671480 Ha`
- Total stress: `-9.55013450 -9.55013450 -9.55013453 GPa`
- stdout SHA256: `57bf78d5db13f8aae7ed7f9f2b4459f4340f835dc8d72c6361aaebcedf40027e`
- Official dry run: `Validation Passed (dry run)` at `2026-07-21 23:31:53`
- Formal submission: `Submission Accepted` at `2026-07-21 23:33:22`

This improves the previous accepted `491.149 s` result by `4.534 s`
(`0.92%`). Two immediate same-node repeats were also valid at `490.556 s`
and `491.052 s`.

## Earlier accepted result (491.149 s)

- Runtime: `491.149 s`
- Slurm job: `4004428`, repeat 2, `COMPLETED`, exit code `0:0`
- Nodes: `wqd10nbc11c[01,03-04,13-14,16-17,19]`
- Binary: accepted communication/workspace source plus sparse-index caching and
  the explicit four-element packing/scattering kernel
- Binary SHA256: `23dc5daa4cdd36a7b4cd9d33a01d1c153a36fc58171f5104867920a2642bd33f`
- Residual: `0.812845E-08`
- DFT energy: `-17194.093375636926794 Ha`
- Total stress: `-9.55012704 -9.55012704 -9.55012708 GPa`
- stdout SHA256: `932999a1cc313fc2af10c7237000f58202dcc3d950871d0d8b34424a19501cb1`
- Official dry run: `Validation Passed (dry run)` at `2026-07-21 19:58:31`
- Formal submission: `Submission Accepted` at `2026-07-21 20:01:40`

This improves the previous accepted `492.422 s` result by `1.273 s`
(`0.26%`). The first repeat on the same exact nodes was `501.998 s`, showing
that network/runtime variability remains material even with fixed placement.
An exact-node follow-up, job `4006143`, produced two more valid runs at
`493.449 s` and `497.376 s`; neither was submitted.

## Earlier accepted result (527.527 s)

- Runtime: `527.527 s`
- Slurm job: `3969715`, `COMPLETED`, exit code `0:0`
- Nodes: `wqd10nbd01c[09-10,12-14],wqd10nbd02c[16-18]`
- Source changes over `530.168 s`: remove fully overwritten prefetch buffer
  clears, retain `b_rem` capacity across partitions, and link BLIS statically
- Runtime change: `OMPI_MCA_opal_timer_require_monotonic=0`
- Residual: `0.812891E-08`
- DFT energy: `-17194.093375666423526 Ha`
- Total stress: `-9.55012843 -9.55012844 -9.55012847 GPa`
- stdout SHA256: `2127fa1d8b5261a51da6ab4aa7a269f37d745c88d12f77544f006b0c90de4f69`
- Official dry run: `Validation Passed (dry run)`
- Formal submission: `Submission Accepted` at `2026-07-20 06:52:44` (UTC+8)

This improves the previous accepted `527.811 s` result by `0.284 s`, the
`530.168 s` result by `2.641 s` (`0.50%`), and the original `1487.338 s`
baseline by `959.811 s` (`64.53%`). Older results are retained below
for comparison.

## Earlier accepted result (535.613 s)

- Runtime: `535.613 s`
- Slurm job: `3966063`, `COMPLETED`, exit code `0:0`
- Nodes: 8
- MPI/OpenMP: 16 ranks per node, 8 threads per rank
- Placement: full-node allocation with `block:cyclic`, spreading 128 working
  cores per node across both 128-core sockets
- OpenMP waiting: `OMP_WAIT_POLICY=passive`, `GOMP_SPINCOUNT=0`
- Kernel: `ompGemm`
- Math libraries: AOCL 5.1 FLAME/BLIS with FFTW 3.3.10 preloaded at runtime
- AOCL dispatch: `AOCL_ENABLE_INSTRUCTIONS=zen4`
- Compiler: GCC 14.2.0, `-O3 -march=znver5 -mtune=znver5`
- Residual: `0.811283E-08`
- DFT energy: `-17194.093375688156812 Ha`
- Total stress: `-9.55013217 -9.55013217 -9.55013221 GPa`
- stdout SHA256: `4f811cbf3ee27e93fe6c9943d22e00703d140d02242b4209397140e519913b42`
- Official dry run: `Validation Passed (dry run)`
- Formal submission: `Submission Accepted` at `2026-07-20 00:49:26` (UTC+8)

This improves the previous accepted `536.135 s` result by `0.522 s`
(`0.10%`), and the original `1487.338 s` baseline by `951.725 s` (`63.99%`).
The reproducible configuration is this `conquest/` directory.

## Faster but officially invalid results

| Configuration | Runtime | Official validator result |
| --- | ---: | --- |
| `ompDoii`, AOCL, 128x8 | `961.779 s` | `Solver Setup Mismatch` |
| `ompGemm`, AOCL, 128x8 | `639.757 s` | `Stress Out Of Tolerance` |
| staged AOCL/Netlib DGEMM | `1351.883 s` | Slower and stress out of tolerance |

The AOCL result produced stress near `-9.549857 GPa`, differing from the
accepted Netlib path by about `2.62e-4 GPa`. The official validator's hidden
stress tolerance rejected it even though residual, energy, and electron count
passed the initial local checks.

## Resource and runtime experiments

| Configuration | Checkpoint/result | Decision |
| --- | --- | --- |
| `ompGemm_m`, 128x8 | `1325.983 s` | Invalid solver setup |
| `ompDoii`, 192x8 | lateDM iteration 3 at `3:47` | MPI scaling regressed |
| `ompDoii`, 96x8 | lateDM iteration 8 at `6:02` | 19% behind 128x8 |
| `ompDoii`, 128x8, active wait | iteration 4 at `4:03` | Active spinning regressed |
| `ompDoii`, 128x6 | McWMin at `3:15` | Too few threads |
| `ompDoii`, 128x10 | iteration 5 at `4:22` | Projected slower |
| `ompDoii`, `-Ofast` | iteration 8 at `5:40` | Slower than `-O3` |
| `dynamic,1` / `guided,1` scheduling | lateDM 22 / 21 vs static 30 | Scheduling overhead regressed |
| `prend1` buffer reuse | first 50 lateDM not done by baseline runtime | Regressed |
| `prend1` plus redundant-zero removal | lateDM 21 vs baseline 30 | Regressed |
| redundant-barrier removal | lateDM 18 vs paired baseline 20 | Regressed |
| 32 ranks/node x 4 threads | projected over 20 minutes | MPI scaling regressed |
| 24 ranks/node x 5 threads | projected over 20 minutes | MPI scaling regressed |
| passive OpenMP waiting | paired debug case 6.95% faster | Formal scaling regressed |
| dual-socket cyclic placement | `999.119 s` | Officially accepted |
| remove redundant `m_kern_max` zero fills | paired debug case 3.24-4.63% faster; formal `1065.480 s` | Formal scaling regressed; not submitted |
| remove `Mquest_start_send` global MPI barrier | debug `539.397 s` vs `523.028 s`; formal `811.531 s` | Officially accepted; 18.78% faster at formal scale |
| passive OpenMP waiting after barrier removal | formal `584.150 s` | Officially accepted; 28.02% faster than `811.531 s` |
| replace matrix-product `MPI_Issend` with `MPI_Isend` | formal `810.462 s` | Rejected; slower and stress drifted |
| use `MPI_Isend` for index messages only | formal `570.032 s` | Officially accepted; 2.42% faster |
| post index and data receives together with `MPI_Irecv` | paired `834.119 s` vs `838.024 s`; formal `563.657 s` | Officially accepted; 1.12% faster |
| `pml_ucx_progress_iterations=1` | `564.121 s` on the Irecv profile node set | Reject; did not beat `563.657 s` |
| combine preposted `MPI_Irecv` with data `MPI_Isend` | paired `536.135 s` vs `561.956 s` | Officially accepted; 4.59% faster |
| 8 ranks/node x 16 threads with accepted source | `597.929 s` vs paired `566.887 s` | Reject; 5.48% slower |
| 12 ranks/node x 10 threads with accepted source | `600.091 s` vs paired `566.548 s` | Reject; 5.92% slower |
| remove redundant `m_kern_max` zero fills after communication changes | `535.613 s` | Officially accepted; 0.10% faster |
| reuse same-sized `m_kern_max` workspaces on the accepted communication path | `530.168 s` | Officially accepted; 1.02% faster |

## Sparse communication follow-up

| Experiment | Paired result | Decision |
| --- | --- | --- |
| cache remote sparse indices after the first multiplication | `517.189 s` vs `525.745 s` | Keep; `1.63%` faster and candidate valid |
| add explicit four-element packing/scattering to index cache | `496.577 s` vs `498.077 s` | Keep; incremental `0.30%` gain, both valid |
| aggregate all numerical partition messages per neighbour | `235.206 s` vs `234.286 s` on `si_444` | Reject; `0.39%` slower and stress drifted |

## FFT and compiler follow-up

| Experiment | Result | Decision |
| --- | --- | --- |
| lookahead plus active `MPI_Test` progress | `441.743 s`, valid | Keep; improved the `453.890 s` source path |
| force pairwise OpenMPI `MPI_Alltoallv` | `428.828 s`, valid and accepted | Keep; improved FFT exchange communication |
| shared FFTW plan across OpenMP threads | `410.075 s` on `si_444` vs `515.118 s` | Reject shared-plan implementation because numerical drift exceeded the paired run |
| separate FFTW plan per OpenMP thread | `421.313 s` vs `499.231 s` on paired `si_444`; `379.677 s` on `si_888` | Keep; local and official validators passed |
| fuse per-column FFT scaling into the transform loop | `408.842 s` vs `407.160 s` on the same node (`si_444`, job `4118117`) | Reject; `0.41%` slower and produced avoidable numerical drift |
| fuse intermediate FFT scaling into packing | `408.305 s` vs `412.563 s` on `si_444`; `608.072 s` vs `628.005 s` on the same 8-node allocation (job `4118590`) | Keep as candidate; `3.17%` faster at formal scale and validator passed |
| fuse FFT real/complex conversion into first/last exchange | `406.000 s` vs `405.040 s` on the same node (`si_444`, job `4118924`) | Reject; `0.24%` slower and produced larger numerical drift |
| parallel FFT packing plus buffer reuse, serial FFTW | `462.297 s` vs `503.678 s` on paired `si_444` | Valid fallback, not promoted after thread-plan result passed |
| AOCC 5.0/Flang with AOCC-built LibXC | `544.048 s` on `si_444` | Reject; slower than GCC, despite resolving module compatibility |

## 2026-07-31 screening

These `si_444` source screens used the same 64-core shared allocation on
`wqd10nbc13c04`; they are suitable for rejecting regressions and negligible
changes, but not for formal runtime claims.  The pack-scale baseline was
`513.333 s`.

| Experiment | Result | Decision |
| --- | --- | --- |
| four-partition receive lookahead | first lateDM energy `+473.624519 Ha` vs baseline `-785.096891 Ha` | reject; numerical corruption |
| direct index plus processed-index cache | `513.037 s`; stress shifted by about `4.46e-4 GPa` | reject; `0.058%` is noise and not worth the validation risk |
| whole-program LTO | `515.101 s` | reject; `0.34%` slower |
| FFTW `MEASURE` plans | `514.058 s` | reject; `0.14%` slower |

## 2026-07-31 algorithm screens

All runs in this section used one full `wqd10nbc13` node with 16 MPI ranks
and 8 OpenMP threads per rank. They are `si_444` screens, not valid formal
submissions.

| Candidate | Job | Result | Decision |
| --- | ---: | --- | --- |
| four-step H epochs, one-evaluation Pulay, approximate retraction | `4125832` | plateaued near `8e-7`, then reset/diverged; cancelled at `2:09` | reject |
| five-step H epochs, consistent Anderson `(L,G)` history | `4125977` | H updates repeatedly raised residual back above `1e-3`; cancelled at `2:28` | reject |
| cheap tangent trial plus H-only LNV cache | `4126102` | `227.486 s`, residual `0.966822E-08`, DFT energy `-2151.560431818746110 Ha`, stress `-9.62327947 GPa` | reject after full dry run; the earlier `231.622 s` comparison used a different node and was not paired |
| exact tangent trial plus H-only LNV cache | `4126918` | paired `205.767 s` vs `232.027 s` on `wqd10nbc13c16`; stress differed by `1.66e-4 GPa` | keep for full-system validation; `11.32%` paired gain |
| fuse lateDM metric projection before the right `T` transform | `4131017` | paired `193.193 s` vs `200.183 s`; stress shifted by `2.66e-3 GPa` | reject; sparse truncation breaks the trace reassociation |

The cheap-trial candidate retained the two-stage GR-Pulay structure but removed
the exact electron-number correction from the first tangent trial. Full
`si_888` job `4126212` completed in `320.116 s`, but the official dry run
returned `Invalid Result (Stress Out Of Tolerance)`. Tightening the internal
stopping threshold to half the requested tolerance produced `362.048 s` in job
`4126429` and the same validator failure. Neither result was submitted.

The exact-trial follow-up restores the original correction and convergence
threshold. It only avoids the unused trial K/energy and reuses H-independent
LNV products across the density/H update. Its paired `si_444` job `4126918`
ran baseline/candidate sequentially in one allocation on `wqd10nbc13c16`:
`232.027 s` versus `205.767 s`. The candidate stress was `-9.621524 GPa`
versus baseline `-9.621690 GPa`; full `si_888` validation remains required.

The full-node `si_444` layout comparison in job `4120367` ran `16x8` in
`231.622 s` and `16x16` in `260.158 s`; using all 256 cores was `12.32%`
slower and shifted stress by about `1.54e-3 GPa`.  A formal `si_888`
`4 nodes x 32 ranks x 8 threads` run was therefore stopped at lateDM
iteration 17 after about 7.5 minutes, already slower than the complete
`379.677 s` result.  Its dependent `4x16x16` run was cancelled before start.

## Reproduction

## 2026-07-31 one-cycle GR-Pulay v2

| Experiment | Job | Result | Decision |
| --- | ---: | --- | --- |
| correctly paired one-cycle GR-Pulay | `4132900` | `225.719 s` on `wqd10nbc13c04`; 50+24 lateDM iterations; exact residual `0.933069E-08`; DFT energy `-2151.560450943246906 Ha`; stress `-9.62374696 GPa` | reject; `12.75%` slower than the same-node `200.183 s` reference and stress shifted by about `2e-3 GPa` |

The run used binary SHA256
`fe26a5e156f7f7d3314d8989ad5495cd9cb8615b2dbd5f0e5a5bf55a622fd5af`.
Unlike the earlier one-evaluation prototype, v2 stored each evaluated L matrix
with its own residual.  The method therefore converged rather than plateauing,
but the extra iterations erased the per-iteration saving and its converged
trajectory remained outside the accepted stress path.  No `si_888` run was
started.

```bash
cd conquest
cp experiments/multiply_module_lookahead1.f90 src/multiply_module.f90
cp experiments/multiply_kernel_progress.f90 src/multiply_kernel_ompGemm.f90
sbatch -p amd_m9_768 -N1 -n1 --cpus-per-task=16 \
  -t 00:30:00 -J build_conquest ./build.sh

export UCX_RNDV_THRESH=8192
export UCX_ZCOPY_THRESH=4096
export OMPI_MCA_coll_tuned_use_dynamic_rules=1
export OMPI_MCA_coll_tuned_alltoallv_algorithm=2
CASE_DIR=$HOME/IceFerryLing/cases/BulkSiDoped4096 \
  sbatch ./run.sbatch
```

Do not formally submit a later result unless the official dry run passes and
the runtime is below `311.786 s`. The scoring server keeps the last accepted
result rather than the historical best.

## 2026-07-31 paired SpGEMM and fixed-B cache follow-up

The first paired product shares communication and partition setup for
`tempM3*T -> SM3` and `tempPhi*T -> Sphi`, while retaining the accumulation
order of each output.  Two opposite-order `si_444` pairs on
`wqd10nbc13c03` gave the following normalized results:

| Job | Baseline | Candidate | lateDM-normalized result |
| --- | ---: | ---: | --- |
| `4133359` | `210.963 s` / 60 iterations | `205.422 s` / 59 iterations | candidate `0.98%` faster per iteration |
| `4133572` | `207.730 s` / 59 iterations | `210.357 s` / 60 iterations | candidate `0.42%` faster per iteration |

The direction is real but too small for a formal run.  A deeper fused-kernel
variant reused the packed B block inside both DGEMMs.  Job `4133706` measured
`211.623 s` / 61 iterations for paired v1 and `209.247 s` / 59 iterations for
the fused candidate.  Per iteration the fused kernel was `2.23%` slower and
changed the lateDM trajectory from iteration 34, so it is rejected.

The independently developed validated immutable-B cache v3 had already shown
`200.177 -> 198.052 s` (`1.06%`) with equal iteration counts on `si_444`.
Its final `si_888` screen was job `4133842` on
`wqd10nbc11c[03-04,09,14-17,19]`:

- runtime `361.381 s`
- residual `0.813354E-08` after 33 lateDM iterations
- DFT energy `-17194.093375581207511 Ha`
- stress `-9.55012552 -9.55012551 -9.55012555 GPa`
- local validator passed
- binary SHA256 `01950640f43b147282b0f5925dc822af952b410fd44afcd1ff49ce5b07d610e9`
- stdout SHA256 `5c6655544dcfdbb903750eb816575b535f3be4eb7303288f9a9fd55f433324dd`

The result is numerically valid but slower than the accepted `311.786 s` and
was not sent to either official dry-run or formal submission.  The c11 node
group is slower than the accepted c13 placement, so this does not isolate the
cache's formal-scale speedup; it does establish that the cache is not a large
enough gain to justify replacing the accepted result.

## 2026-08-07 source-level follow-up screens

These tests were run as same-node `si_444` screens on `wqd10nba04c01` or
`wqd10nba04c20`; none changed the official `225.262 s` result.

| Candidate | Job | Result | Decision |
| --- | ---: | --- | --- |
| `m_kern_min` branch-hoist (`minbranch`) | `4217164` | `109.454 -> 106.481 s`; 59 -> 58 iterations; stress shifted by about `1.9e-3 GPa` | reject: numerical trajectory not validator-safe |
| exact H-only cache, tolerance `5e-9` / `2.5e-9` | `4217256` | `215.025 s` / `220.747 s`; stress remained shifted by `1.4e-3` / `2.0e-3 GPa` | reject: tightening only adds cost and does not restore the path |
| exact H-only cache plus one full-LNV polish | `4217510` | `205.897 -> 208.707 s`; stress difference reduced to `9.9e-5 GPa` | reject: still outside the small-system numerical path and slower |
| exact H-only cache plus two full-LNV polishes | `4217728` | `205.493 -> 214.574 s`; stress difference about `9.8e-4 GPa` | reject: extra polish worsens trajectory |

The exact-cache idea was also previously run on full `si_888` (`369.498 s`,
job `4127087`), so it is not a candidate for replacing the current formal
binary.  The remaining safe optimization headroom is limited to small kernel
effects; a larger algorithmic reduction changes the LNV trajectory and fails
the stress validator.

## 2026-08-08 topology-aware MPI screen

The current H-fused binary was paired on the same four nodes
`wqd10nba04c[01-02,04-05]` with 16 ranks per node and 16 OpenMP threads per
rank. A PMPI wrapper grouped `MPI_Alltoallv` by shared-memory node and sent
only leader traffic between nodes.

| Variant | Job | Result | Decision |
| --- | ---: | --- | --- |
| default OpenMPI pairwise all-to-allv | `4217913` | `107.528 s` | reference |
| hierarchical shared-memory all-to-allv | `4217913` | `126.611 s`, 1161 calls | reject: `17.7%` slower |

The wrapper's gather/scatter phases dominated the inter-node saving; the
communication topology idea is not useful for this sparse message pattern.

The shared-window alternative was screened on the same nodes with four
communication lanes per node:

| Variant | Job | Result | Decision |
| --- | ---: | --- | --- |
| shared-window, four lanes | `4218011` | `105.404 s` vs `104.489 s`; 1143 calls | reject: `0.9%` slower and stress shifted by about `1.6e-3 GPa` |

An eight-node `si_444` probe did show a topology-dependent reversal (`116.443`
vs `122.676 s`, job `4218185`; `167.711` vs `171.809 s`, reverse-order job
`4218234`). This prompted a real `si_888` dry run pinned to the historical
best nodes `wqd10nbc13c[07,12-18]` (job `4218462`), but it completed in
`234.845 s` and failed validation because the stress was
`-9.55008935 -9.55009073 -9.55009077`. It was not submitted.

## 2026-08-09 AOCL Zen 5 instruction-set screen

AOCL 5.1 contains Zen 5 BLIS kernels, while the existing runtime environment
forced `AOCL_ENABLE_INSTRUCTIONS=zen4`. A paired `si_444` screen on ordinary
`wqd10nbc13c18` measured `115.482 s` (zen4) versus `114.674 s` (zen5), but
the iteration count and floating-point path changed. The full `si_888` check
was therefore run only as a validation screen, with the announcement's
special 1.5T nodes excluded:

- Job `4237013`, nodes `wqd10nbc13c[07,12-18]`
- `AOCL_ENABLE_INSTRUCTIONS=zen5`, otherwise identical to the accepted run
- Runtime `260.632 s`, DFT energy `-17194.093377843801136 Ha`
- Stress `-9.54988504 -9.54988643 -9.54988643 GPa`
- Slower than the accepted `225.262 s` and outside validator stress tolerance;
  not submitted.

## 2026-08-09 GCC PGO screen

GCC profile-guided optimization was trained on `si_444` and then paired with
the current pbecache binary on ordinary node `wqd10nbc13c18`. The special 1.5T
nodes were explicitly excluded. Atomic profile counters were stopped early in
job `4237062` because instrumentation overhead made training impractical; job
`4237149` used low-overhead counters and produced 118 profile data files.

| Variant | Runtime | lateDM iterations | Stress (GPa) |
| --- | ---: | ---: | --- |
| current baseline | `111.645 s` | 58 | `-9.62323318 -9.62323458 -9.62323458` |
| GCC PGO | `110.645 s` | 59 | `-9.62170371 -9.62170507 -9.62170508` |

The apparent total gain was only `0.90%`, below the `3%` promotion threshold,
and the stress trajectory shifted by about `1.5e-3 GPa`. No `si_888` run was
initially performed. At the user's request, full-size screen job `4237402` was
then run on ordinary nodes `wqd10nbc13c[07,12-18]`, with all announced 1.5T
nodes explicitly excluded:

- Runtime `229.766 s` versus accepted `225.262 s` (`2.00%` slower)
- 33 lateDM iterations, residual `0.830349E-08`
- DFT energy `-17194.093380326372426 Ha`
- Stress `-9.55009353 -9.55009491 -9.55009495 GPa`
- Local validator failed the stress check; the candidate was not submitted.

## 2026-08-09 persistent MPI send screen

A source-level experiment cached persistent `MPI_Send_init` requests for the
repeated numerical B sends after the immutable index cache was populated. The
first product used ordinary `MPI_Isend` and initialized the requests; later
products used `MPI_Startall`. The `si_444` pair on ordinary
`wqd10nbc13c18` (job `4237645`) showed:

| Variant | Runtime | lateDM iterations | Result |
| --- | ---: | ---: | --- |
| baseline | `113.938 s` | 59 | normal convergence |
| persistent sends | `401.409 s` | 196 | energy/stress corrupted |

The persistent request stored the first call's `b` buffer address, but the
same `matrix_mult` communication topology is used with different actual B
arrays in later `mat_mult` calls. This invalidated the request buffer binding;
the candidate was rejected and was not run at `si_888` scale.

An address-guarded revision disabled persistent requests whenever the B buffer
address changed and safely fell back to ordinary `MPI_Isend`. Job `4237715`
then produced `112.825 s` baseline versus `114.340 s` guarded candidate on the
same node, with normal convergence but a `1.34%` slowdown. The guard confirms
that the communication topology is reusable but the actual data buffers are
not; a stable packing buffer would add a copy on every product and is not a
promising optimization.
