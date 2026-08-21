# CONQUEST GPU status

This source tree is CONQUEST v1.5 with the order-N LNV solver. The repository
now includes optional CUDA/NVBLAS and direct-cuBLAS builds and a Slurm
launcher. The direct profile keeps the order-N LNV algorithm and routes the
two sparse-block DGEMM calls in `multiply_kernel_ompGemm` directly to cuBLAS.

## What is available

`src/ELPAModule.f90` contains an optional `Diag.ELPA_GPU` integration. That
path is used only when CONQUEST is built with a real ELPA library and the
input selects exact diagonalisation (`Diag.UseELPA T`). The official case
selects `DM.SolutionMethod ordern`, so ELPA is not on the execution path.

The order-N hot path is implemented by `matrix_product` and the
`multiply_kernel_ompGemm` Fortran/OpenMP kernels. Those kernels call BLAS
`dgemm`; the `cuda_nvblas` profile links NVIDIA NVBLAS and uses cuBLAS as a
drop-in backend. The `cuda_direct` profile uses a CUDA C wrapper with a
thread-local cuBLAS handle, stream, and reusable device buffers. The direct
path deliberately copies each packed sparse block to the assigned GPU, so it
is intended first for correctness and profiling; batching is the next required
optimization because individual Si SZ blocks are small.

## Current launcher

`start.sh` remains a generic two-node launcher for the existing CPU binary.
For the heuristic drop-in path use `build_cuda.sh` followed by
`CUDA_MODE=nvblas run_cuda.sbatch`. For source-level GPU calls use
`build_cuda_direct.sh` followed by `CUDA_MODE=direct run_cuda.sbatch`; one GPU
must be allocated per MPI task. In the `nvhpc-25.7-cuda12.9` image, use
`USE_CLUSTER_MODULES=0 CUDA_ROOT=/usr/local/cuda ./build_cuda_direct.sh`.

## Required work for true CUDA execution

For full H200 utilization beyond DGEMM offload, the sparse matrix product,
packing/scattering, FFT/grid operations, and their MPI staging need CUDA-aware
implementations. The result must be numerically validated against the current
order-N output. Enabling ELPA GPU alone would not satisfy this because it
changes to the diagonalisation route and does not accelerate the required LNV
calculation. `run_cuda.sbatch` fails the run if NVBLAS reports no intercepted
GEMM, so a CPU-only result is not silently presented as GPU-accelerated.

The direct profile implements the first CUDA kernel boundary, but the full
sparse product, packing/scattering, FFT/grid operations, and MPI staging are
still host-side. Its stdout must be validated against the CPU order-N result
before formal submission; the direct launcher also requires the cuBLAS backend
initialization message in `conquest.err`.
