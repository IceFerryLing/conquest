# VTune hotspot analysis

Date: 2026-07-26

## Post-profile outcome

The latest complete result is `379.677 s` (job `4068666`) and passed both the
local validator and official validation. The profile-guided communication
work added one-partition receive lookahead with active `MPI_Test` progress,
then forced OpenMPI's pairwise `MPI_Alltoallv`. The final step creates one
FFTW plan per OpenMP thread and executes independent one-dimensional columns
concurrently. Its exact metrics and hashes are recorded in `RESULTS.md`.

No VTune collection has been run on the final binary. The newest raw profile
remains job `4006542`, so its absolute hotspot times describe the pre-lookahead
binary; it remains valid evidence for why matrix receive wait and FFT
`MPI_Alltoallv` were selected.

## Accepted bindex-cache plus block4 profile

- Slurm job: `4006542` (`COMPLETED`)
- Date: `2026-07-21`
- Case and placement: `si_888`, 8 exclusive nodes, 16 MPI ranks/node x
  8 OpenMP threads, `--distribution=block:cyclic`
- Binary SHA256:
  `23dc5daa4cdd36a7b4cd9d33a01d1c153a36fc58171f5104867920a2642bd33f`
- CONQUEST runtime: `753.882 s` under VTune software sampling
- Raw result: `~/IceFerryLing/profiles/vtune-bicache-block4-s888-8n-4006542`

The dominant sampled costs are still communication: `ucp_worker_progress`
used `407.089 CPU-s`, `Mquest_get -> MPI_Waitall` used `218.751 CPU-s`, and
FFT-path `MPI_Alltoallv` used `154.224 CPU-s`. Send completion in
`mat_mult -> MPI_Wait` was much smaller at `12.311 CPU-s`.

The main local multiply costs were `m_kern_min` at `61.823 CPU-s` and
`m_kern_max` at `43.202 CPU-s`; the two principal BLIS kernels used another
`75.277 CPU-s`. OpenMP spin was only `38.829 CPU-s` of `1009.830 CPU-s`, so
binding and dynamic scheduling are not the next priority. Compared with the
older b-rem profile on a different node set, `Mquest_get -> MPI_Waitall`
fell from `291.901` to `218.751 CPU-s`, and `m_kern_max` fell from `62.472`
to `43.202 CPU-s`. These cross-node values establish hotspot direction, not
a paired speedup measurement.

## Accepted Irecv profile

- Slurm job: `3963754` (`COMPLETED`)
- Case and placement: `si_888`, 8 exclusive nodes, 16 MPI ranks/node x
  8 OpenMP threads, `--distribution=block:cyclic`
- CONQUEST runtime: `564.258 s`
- VTune elapsed / sampled CPU time: `566.124 s` / `930.250 CPU-s`
- Raw result: `~/IceFerryLing/profiles/vtune-s888-8n-3963754/result`

This profile includes the accepted parallel receive change: index and matrix
data receives are posted together with `MPI_Irecv` and completed by
`MPI_Waitall`. `ucp_worker_progress` remains the largest hotspot at
`257.185 CPU-s`, followed by `m_kern_max` (`90.617 CPU-s`) and `m_kern_min`
(`77.848 CPU-s`). BLIS accounts for `103.615 CPU-s`, OpenMPI `libopen-pal`
for `102.472 CPU-s`, and OpenMP spin time is `34.205 CPU-s`.

Compared with the previous passive-wait profile, UCX progress fell from
`510.888 CPU-s` to `257.185 CPU-s`; as a share of sampled CPU time it fell
from 43.4% to 27.6%. Testing `pml_ucx_progress_iterations=1` on the same node
set produced `564.121 s`, which did not beat the accepted `563.657 s` and was
rejected. The remaining UCX time is therefore primarily communication wait,
not removable empty polling.

After changing matrix data sends to `MPI_Isend`, job `3964433` profiled the
new `536.135 s` accepted source. On a slower cross-domain node set it ran in
`600.133 s`; the useful call-stack result is that `Mquest_get -> MPI_Waitall`
still accounts for `144.613 CPU-s`, while `MPI_Alltoallv` accounts for
`96.211 CPU-s`. The end-of-multiply scalar `MPI_Wait` path accounts for only
`13.607 CPU-s`, so batching those waits is not the next priority. This points
to reducing rank/message count or overlapping partition receives with matrix
work.

Job `3968505` profiled the accepted `530.168 s` workspace-reuse binary on a
slow cross-domain node set. The instrumented runtime was `994.687 s` and
sampled CPU time was `1291.940 CPU-s`. `m_kern_max` fell to `63.215 CPU-s`
from `90.256 CPU-s` in job `3964433`, confirming that retaining same-sized
`tempa`/`tempc` buffers removed about 30% of that hotspot. `memset` fell to
`9.625 CPU-s`. Communication now dominates: `ucp_worker_progress` consumed
`565.836 CPU-s`, `opal_timer_linux_get_cycles_sys_timer` `131.296 CPU-s`, and
`opal_progress` `83.762 CPU-s`. Raw result:
`~/IceFerryLing/profiles/vtune-s888-8n-3968505`.

## Profile configuration

- Slurm job: `3137397` (`COMPLETED`, `00:11:30`)
- Case: `si_444.xtl` debugging system, with the physical and solver settings
  otherwise unchanged
- Resources: 1 node, 8 MPI ranks, 8 OpenMP threads per rank
- Sampled process: MPI local rank 0 and all of its OpenMP threads
- Collector: VTune 2020.3 user-mode `hotspots`, 10 ms sampling with stacks
- CONQUEST runtime: `665.712 s`
- Raw result: `~/IceFerryLing/profiles/vtune-s444-3137397/result`

VTune 2020 does not recognize the EPYC 9755 CPU, so this profile intentionally
uses software sampling. Function time and OpenMP synchronization data are
usable; hardware-event and microarchitecture metrics are not.

## Accepted-layout follow-up profile

- Slurm job: `3139178` (`COMPLETED`, `00:09:15`)
- Placement: one exclusive node, 8 MPI ranks x 8 OpenMP threads,
  `--distribution=block:cyclic`
- CONQUEST runtime: `532.408 s`
- VTune elapsed / sampled CPU time: `533.144 s` / `1935.200 CPU-s`
- Raw result: `~/IceFerryLing/profiles/vtune-s444-3139178/result`

Compared with the original `block:block` profile, cyclic placement reduced
elapsed time by 20.0%, sampled CPU time by 17.1%, and spin time from
`595.312` to `387.556 CPU-s` (34.9%). OpenMP imbalance or serial spinning fell
from `577.771` to `383.936 CPU-s`, and UCX CPU time fell from `78.556` to
`32.891 CPU-s`. This confirms that the accepted topology change reduced both
thread waiting and communication/progress overhead rather than merely moving
the sampled rank to a faster core.

The remaining largest hotspots are `m_kern_max` (`285.383 CPU-s`),
`m_kern_min` (`261.127 CPU-s`), OpenMP work-share completion
(`227.844 CPU-s`), BLIS (`315.546 CPU-s` total), and `memset` plus `memcpy`
(`184.239 CPU-s`). Notably, `m_kern_min` increased from `227.166 CPU-s` even
as the overall run became faster, making its per-neighbour workspace and
packing path the next isolated source-level target.

## Formal 8-node profile

- Slurm job: `3214094` (`COMPLETED`, `00:16:55`)
- Case and placement: `si_888`, 8 exclusive nodes, 16 MPI ranks/node x
  8 OpenMP threads, `--distribution=block:cyclic`
- Sampled process: global MPI rank 0 and its OpenMP threads
- CONQUEST runtime: `994.582 s`
- VTune elapsed / sampled CPU time: `995.604 s` / `1556.330 CPU-s`
- Raw result: `~/IceFerryLing/profiles/vtune-s888-8n-3214094/result`

At formal scale the sampled rank is communication-bound. UCX consumed
`597.097 CPU-s` and Open MPI's `libopen-pal` consumed another
`203.532 CPU-s`, while CONQUEST code and BLIS consumed `238.373` and
`98.152 CPU-s` respectively. Call-stack attribution placed `321.884 CPU-s`
under `MPI_Barrier`; `314.545 CPU-s` of that barrier was called by
`Mquest_start_send` after it had already posted all synchronous non-blocking
sends. This is the next isolated optimization target. The all-to-all FFT
paths were visible but substantially smaller than this matrix-product
barrier.

After removing that MPI barrier, job `3264371` profiled the new accepted
source at formal scale. CONQUEST runtime fell to `553.969 s` on that node set.
The dominant sampled cost moved to OpenMP workers spinning in the `mat_mult`
team barrier (`430.798 CPU-s`) while the master thread waited in
`Mquest_get -> MPI_Recv` (`144.424 CPU-s`). This materially different waiting
pattern justified retesting passive OpenMP waiting. With
`OMP_WAIT_POLICY=passive` and `GOMP_SPINCOUNT=0`, formal job `3277174` ran in
`584.150 s`, passed the official dry run, and was accepted.

Replacing the two matrix-product `MPI_Issend` calls with `MPI_Isend` was then
tested with the accepted passive-wait setup. Formal job `3293268` regressed to
`810.462 s` and was rejected.

Changing only the smaller index-message send to `MPI_Isend`, while retaining
`MPI_Issend` for matrix data, avoided that regression. Formal job `3334268`
ran in `570.032 s`, passed the official dry run, and was accepted.

## Main findings

The sampled rank accumulated `2334.300 CPU-s`, of which only `1738.978 CPU-s`
was effective work. Spin time was `595.312 CPU-s` (25.5%), almost entirely
OpenMP imbalance or serial spinning (`577.771 CPU-s`).

| Hot area | CPU time | Share of sampled CPU time |
| --- | ---: | ---: |
| OpenMP work-share/barrier functions | 581.2 s | 24.9% |
| `m_kern_max` | 350.4 s | 15.0% |
| `m_kern_min` | 227.2 s | 9.7% |
| AOCL BLIS | 333.4 s | 14.3% |
| `memset` + `memcpy` | 182.3 s | 7.8% |
| UCX/OpenMPI progress | about 132 s | about 5.7% |
| FFT data rearrangement + FFTW | about 111 s | about 4.8% |

The main thread performed `625.4 CPU-s` of effective work. Individual OpenMP
workers performed only `147.8-177.9 CPU-s` and spun for `61.3-91.3 CPU-s`.
This is strong evidence that the serial partition setup in `mat_mult` and the
per-partition `omp do` work distribution dominate scalability.

Call-stack attribution also placed `78.6 CPU-s` of `memset` under
`m_kern_max`. Its `tempa`, `tempb`, and `tempc` arrays are cleared before loops
that fully overwrite the used elements; `tempc` is also passed to DGEMM with
`beta=0`.

## Optimization order

1. A/B test `OMP_SCHEDULE=dynamic,1` and `guided,1` against `static` on the
   official 4096-atom case. This is the lowest-risk response to the measured
   work-share imbalance. Keep only results that pass the official dry run.
2. Remove the redundant explicit barrier after `m_kern_max/min`. Both kernels
   already end their `omp do` with an implicit barrier. The more expensive
   barrier before each kernel must remain until partition setup is redesigned.
3. Remove redundant `tempa = 0`, `tempb = 0`, and `tempc = 0` in
   `m_kern_max`, then verify bit-level behavior and the official stress check.
   All DGEMM input elements up to `sofar` are overwritten, and DGEMM does not
   read `tempc` when `beta=0`.
4. Reuse thread-private `tempb/tempc` workspaces in `m_kern_min` instead of
   allocating and freeing them for every `i` neighbor. This is lower impact
   than the first three items but straightforward and semantics-preserving.
5. For the largest potential gain, pipeline or double-buffer the partition
   setup in `mat_mult`. Currently only the master thread performs allocation,
   prefetch, index construction, and communication completion while all other
   threads wait at the barrier. Flattening work across `(partition, i)` pairs
   or preparing partition `k+1` while computing `k` addresses the measured
   serial bottleneck directly.
6. After OpenMP work is balanced, specialize packing/scattering in
   `m_kern_max/min`. Copies account for 7.8% of CPU time and the two kernels'
   own code costs more than BLIS. Precomputed pack maps or a small-block path
   can reduce repeated neighbor scans and copies while retaining the accepted
   `ompGemm` solver setup.

FFTW replacement is not the first priority: FFTW itself is only about 2% of
sampled CPU time, and prior AOCL FFT experiments failed the official stress
tolerance. MPI tuning should be revisited with an 8-node profile after the
single-node OpenMP bottleneck is reduced, because the current debug profile
cannot represent the formal case's inter-node communication ratio.

## Iterative follow-up

Each low-risk hotspot response was isolated before combining changes. Debug
comparisons used `si_444`; ambiguous comparisons were rerun as paired jobs on
the same node.

| Experiment | Result | Decision |
| --- | --- | --- |
| `dynamic,1` / `guided,1` | lateDM 22 / 21 when static reached 30 | reject |
| retain buffers with `prend1 = nd1` | did not finish first 50 lateDM iterations by the `571.066 s` baseline runtime | reject |
| buffer reuse plus redundant-zero removal | lateDM 21 when static reached 30 | reject |
| remove the second barrier | paired lateDM 18 when baseline reached 20 | reject |
| 16 ranks x 4 threads vs 8 x 8 | `467.341 s` vs `646.536 s` on one node | promising locally, rejected after formal MPI scaling test |
| 12 ranks x 5 threads vs 8 x 8 | `610.792 s` vs `719.233 s` on one node | promising locally, rejected after formal MPI scaling test |
| passive OpenMP waiting | `621.464 s` vs `667.905 s` paired | promising locally, rejected after formal scaling test |
| dual-socket cyclic placement | `546.435 s` vs `553.231 s` sequentially on one full node | promoted to formal test |
| reuse `m_kern_min` workspaces per partition | `547.365 s` vs `529.897 s`; reverse order `539.014 s` vs `535.547 s` | reject; slower in both orders |
| remove redundant `m_kern_max` zero fills only | `513.146 s` vs `538.087 s`; reverse order `504.794 s` vs `521.723 s`; formal `1065.480 s` | reject; regressed at 8-node scale |

The topology experiments show why the formal case must remain the final
decision point: adding MPI ranks reduces the single-node OpenMP bottleneck but
loses that gain to communication at 8-node scale.

The accepted optimization reserves each complete dual-socket node while still
running only 16 ranks x 8 threads (128 working cores per node). Slurm
`block:cyclic` placement spreads those ranks over both sockets, increasing the
available memory/cache resources without changing the solver, rank count, or
thread count. The formal result was `999.119 s`, passed the official dry run,
and was accepted on 2026-07-18.
