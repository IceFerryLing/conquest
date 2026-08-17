# CONQUEST order-N optimization model

This document describes the `BulkSiDoped4096` path only. All proposed changes
preserve the fixed `si_888.xtl` system, `GridCutoff=400`, order-N LNV solver,
`L_range=20`, and `LTolerance=1e-8`.

## Accepted reference

- Runtime: 311.786 s, Slurm job 4130720
- Layout: 8 nodes, 16 MPI ranks/node, 8 OpenMP threads/rank
- Nodes: `wqd10nbc13c[01,03-05,08-09,11,18]`, exclusive allocation
- Binary SHA256: `493013403388f3519621c10e3984084e0858aeb9caadf6679c09826f2a339da8`
- Iterations: McWeeny 21, earlyDM 2, lateDM 33
- Final residual: `0.810527E-08`

## Active call chain

```text
FindMinDM
  InitMcW -> McWMin
  earlyDM
    correct_electron_number
    lineMinL
    LNV_matrix_multiply
  lateDM
    tangent trial and first gradient
    GR-Pulay combination
    exact electron-number correction
    LNV construction of K
    get_electronic_density
    get_H_matrix
    second gradient and convergence test
```

`matrix_product` is the dominant distributed sparse operation. For the flags
used by lateDM, `LNV_matrix_multiply` has the following product DAG:

```text
LS = L*S                                                   1
M3:  LH=L*H; HLS=transpose(LH)*S; B=A*transpose(LS)       +3
phi: SLS=transpose(LS)*S; SLSLS=SLS*transpose(LS)         +2
K:   LSL=LS*L; LSLSL=LSL*LS                              +2
T*M3*T and T*phi*T                                        +4
```

The full `M3+phi+K/energy` evaluation therefore costs eight sparse products,
or twelve including the two tensor transformations. A normal exact electron
number correction costs two phi evaluations and two tensor transformations,
approximately ten products after removal of debug-only final evaluations.

## Proven equivalent reductions

The first lateDM gradient is used only to populate GR-Pulay history. Its
`energy1_tot` is overwritten after the Pulay point and Hamiltonian update.
Changing this call from `doE` to `dontE` leaves `M3`, `phi`, and `electrons`
unchanged and avoids the two K products on every lateDM iteration.

After the Pulay point has been corrected, the mixed-L/SC path constructs K,
then updates density and H, then calls the full LNV DAG. The L-only values
`LS`, `transpose(LS)`, `phi`, and K remain valid across density/H construction.
A dedicated H-only evaluator can reuse them and calculate only `LH`, `HLS`,
`B`, M3, and `trace(H*K)`, reducing the post-H evaluation from eight products
to three. Because phi must be built before the H update, the net saving is
three products per lateDM iteration.

These reductions alone are insufficient: even an optimistic 20% reduction of
the lateDM sparse products cannot credibly reduce 379.677 s below 200 s.

## Algorithmic route to below 200 seconds

The failed one-evaluation Pulay experiment updated H on every iteration while
retaining residual history. It reached 69 iterations and plateaued near
`7e-8`. Those history vectors are gradients of different Hamiltonians, so the
Pulay Gram matrix no longer represents one local minimization problem.

The next solver must use Hamiltonian epochs:

1. Freeze H for three or four inner L iterations.
2. Keep Pulay/L-BFGS history only inside the current H epoch.
3. Use one new gradient evaluation per inner iteration.
4. Use the existing projected gradient to remain tangent to the electron
   number manifold.
5. Apply a cheap first-order retraction during inner iterations.
6. At the epoch boundary, perform the existing exact cubic electron-number
   correction, construct K, update density/H, clear history, and recompute the
   exact projected residual.
7. Permit convergence only immediately after an H update and exact correction.

The first-order retraction is

```text
L <- L + (N_target - N(L)) / <phi, S^-1 phi S^-1> * S^-1 phi S^-1
```

It reuses `phi` and its tensor transform from the gradient evaluation. It is
not a replacement for the exact cubic correction at an epoch boundary.

## Product budget

The target budget is expressed in sparse products because topology changes
wall time but not this count.

| Component | Reference upper bound | Target |
| --- | ---: | ---: |
| McWeeny and earlyDM | about 181 | at most 70 |
| 24 cheap fixed-H inner steps | n/a | 24 x 10 = 240 |
| 8 exact epoch boundaries | n/a | 8 x 22 = 176 |
| Final exact verification | n/a | 12 |
| Total | about 1,933 | at most 498 |

At the accepted reference, 1,933 products plus grid/H work fit in 379.677 s.
The target removes roughly 74% of sparse products and reduces density/H
updates from 33 to at most 8. Allowing 55-70 s for initialization, FFT/grid,
forces, and output yields a modelled range of roughly 145-190 s. This is the
first current design with a credible margin below 200 s; it is a model, not a
measured claim.

The offline implementation is deliberately staged:

- `src/DMMinModule.f90`: equivalent `dontE` reduction only.
- `experiments/DMMinModule_cheaptrial_cached.f90`: original two-stage
  GR-Pulay with the tangent-trial correction removed and H-only cache reuse.
- `experiments/DMMinModule_epoch_oneeval_v1.f90`: conservative one-evaluation
  Pulay, four L steps per H epoch, exact electron retraction on every step.
- `experiments/DMMinModule_epoch_retract_v2.f90`: four-step H epochs with a
  first-order inner retraction and exact retraction only at epoch boundaries.
- `experiments/DMMinModule_epoch_retract_v3.f90`: v2 plus deferred inner-step
  K/energy construction when the caller sets `record=.false.`; the last exact
  epoch energy continues to drive the bounded step model.
- `experiments/mult_module_cached_lnv.f90`: the H-only LNV evaluator shared by
  all cached variants.

The v1 cost is about 22 products per inner step. The implemented v2 still
computes inner-step energy and therefore costs about 12, not 10, products per
cheap step. With the existing McWeeny initialization its provisional budget is
approximately `181 + 24*12 + 8*22 + 12 = 657` products. Reaching the 498-product
target requires both reusing boundary energy to remove the two inner K products
and removing earlyDM after a sufficiently good initialization. This distinction
is important: v2 is the conservative correctness screen, while v3 plus
`AtomMove.SkipEarlyDM T` is the approximately 500-product target design.

## Measured screening status

The Hamiltonian-epoch variants did not validate the sub-200 model. v3
plateaued around `8e-7` before reset/divergence, and the consistent-Anderson v4
oscillated after every H update. Both were cancelled after about two minutes on
one node and must not be promoted.

The conservative `DMMinModule_cheaptrial_cached.f90` variant completed
`si_444` in `227.486 s` on `wqd10nbc13c04`. The previously cited `231.622 s`
reference was actually run on `wqd10nbd06c14`, so it was not a valid paired
speed comparison. The candidate converged to `0.966822E-08` with
valid-looking energy and stress, which was sufficient only to justify a full
correctness screen.

Full validation disproved that screen: the cheap-trial variant ran `si_888` in
`320.116 s`, but its stress failed the official dry run. A stricter internal
residual threshold ran in `362.048 s` and failed the same stress check. The
failure is therefore caused by the changed Pulay trajectory, not insufficient
iteration depth.

`DMMinModule_exacttrial_cached.f90` restores the original exact correction at
the tangent trial and the original convergence threshold, while retaining the
H-only cache and unused-energy elimination. A same-allocation `si_444` pair on
`wqd10nbc13c16` measured `232.027 s` for the baseline and `205.767 s` for the
candidate, an `11.32%` gain. Its stress shift was `1.66e-4 GPa`; it requires a
full `si_888` official dry run before promotion. That full run completed in
`369.498 s` with residual `0.811586E-08` and stress `-9.5501302 GPa`; the
official dry run passed and the result was formally accepted on 2026-07-31.

The trace-cycle follow-up removed two sparse products from each cubic
electron-number correction and completed the formal case in `323.888 s`.
The current accepted version then uses the linear correction only for the
first tangent trial, while preserving the exact correction at the final Pulay
point. It completed in `311.786 s`; the official dry run passed before formal
submission. Both formal runs used the same eight-node `wqd10nbc13` placement.

A later attempt projected `T*M3` against `T*phi` before the common right
multiply by `T`. This saves one sparse product per projected gradient in dense
algebra. On the same-node `si_444` pair (job `4131017`) it improved runtime
from `200.183 s` to `193.193 s`, but shifted stress by `2.66e-3 GPa`.
Intermediate range truncation therefore invalidates this trace reassociation
for the submitted numerical path. The stronger approximation
`T*phi*T = 6*(L-L*S*L)` is not promoted without a separate correctness proof.

## Initialization follow-up

The 4096-atom geometry is an 8x8x8 silicon supercell with one substitutional P
atom. A runtime periodic initializer may extract representative Si-Si H/S
blocks, solve the small Bloch generalized eigenproblems on the supercell k
mesh, inverse transform K, truncate it to `L_range=20`, and apply a local
electron correction around P. This could remove the 21 McWeeny iterations and
earlyDM, but it is independent of the Hamiltonian-epoch solver and should not
be implemented until the epoch solver is numerically sound.

## Correctness gates

- No convergence check on an approximate-retraction or stale-H point.
- Exact final electron-number correction and residual recomputation.
- McWeeny idempotency, DFT energy, force, stress, and electron count must stay
  within validator tolerances.
- Pulay/L-BFGS history is discarded whenever H changes.
- Any residual increase above 2x the last exact residual restores the last
  epoch-boundary L and falls back to one exact mixed-L/SC iteration.
- No formal submission unless a full `si_888` dry run passes and runtime is
  lower than 379.677 s.

## Correctly paired one-cycle GR-Pulay screen

The first one-evaluation prototype was not a valid implementation of the
single-cycle construction in Bowler and Gillan: it stored `F(L)=L+step*G`
while retaining the residual evaluated at `L`.  The resulting Pulay history
therefore paired every density matrix with the preceding point's residual.

`DMMinModule_onecycle_grpulay_v2.f90` fixes that ordering.  It evaluates the
new direction after exact electron-number correction and an H update, stores
that new point with its own projected residual, and only then forms the Pulay
optimum.  A Pulay-linear residual can trigger an exact verification but can
never declare convergence by itself.

The corrected method converged on `si_444`, but required 50 iterations plus a
24-iteration lateDM restart.  Job `4132900` on `wqd10nbc13c04` completed in
`225.719 s`, versus the same-node accepted-path reference of `200.183 s`.
The exact final residual was `0.933069E-08`, but stress was
`-9.62374696 GPa`, about `2e-3 GPa` away from the accepted numerical path.
This branch is rejected for both performance and validator risk and must not
be promoted to `si_888`.

The remaining algorithmic work must preserve the accepted operation order.
The next candidate is a paired sparse product for the two transforms
`tempM3*T -> SM3` and `tempPhi*T -> Sphi`.  It retains each output's original
partition accumulation order while sharing the immutable `T` communication,
index decoding, and partition traversal.

## Paired SpGEMM outcome

Opposite-order tests of the paired product showed only `0.42-0.98%` lower
runtime per lateDM iteration.  The deeper cluster-wise variant, which also
shared packed B blocks inside `m_kern_max/min`, increased per-iteration time by
`2.23%`; the second temporary A/C working set increased cache pressure more
than the saved packing was worth.  Neither version is promoted to `si_888`.

The default Hilbert decomposition is not the missing large gain for this
case.  With 4096 atoms and 128 ranks, automatic partitioning selects 8x8x8
partitions.  The regular silicon supercell therefore places eight atoms per
partition and four partitions, or 32 atoms, on each rank.  The single P atom
has the same number of support functions as Si.  A cost-weighted partitioner
could account for neighbour and communication work, but the geometry leaves
little rank imbalance to recover and changing partition order risks a larger
floating-point trajectory shift.

Validated immutable-B cache v3 was the final formal-scale screen because it
removes repeated communication of fixed matrix values without changing sparse
products.  It passed the local validator on `si_888` but took `361.381 s` on
the available eight-node c11 placement, versus the accepted `311.786 s` on
c13.  It was not submitted.  No further jobs were started.
