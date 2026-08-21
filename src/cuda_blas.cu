#include <cuda_runtime.h>
#include <cublas_v2.h>

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <atomic>

struct conquest_cuda_context {
  cublasHandle_t handle;
  cudaStream_t stream;
  double *a;
  double *b;
  double *c;
  size_t a_capacity;
  size_t b_capacity;
  size_t c_capacity;
  bool ready;
};

static thread_local conquest_cuda_context context = {};
static std::atomic<bool> announced(false);

static void cuda_check(cudaError_t status, const char *where) {
  if (status != cudaSuccess) {
    std::fprintf(stderr, "CONQUEST CUDA error at %s: %s\n", where,
                 cudaGetErrorString(status));
    std::abort();
  }
}

static void cublas_check(cublasStatus_t status, const char *where) {
  if (status != CUBLAS_STATUS_SUCCESS) {
    std::fprintf(stderr, "CONQUEST cuBLAS error at %s: %d\n", where,
                 static_cast<int>(status));
    std::abort();
  }
}

static void reserve_buffer(double **buffer, size_t *capacity, size_t elements) {
  if (elements <= *capacity) return;
  if (*buffer != nullptr) cuda_check(cudaFree(*buffer), "cudaFree");
  cuda_check(cudaMalloc(reinterpret_cast<void **>(buffer), elements * sizeof(double)),
             "cudaMalloc");
  *capacity = elements;
}

static void initialise_context() {
  if (context.ready) return;
  cuda_check(cudaSetDevice(0), "cudaSetDevice");
  cublas_check(cublasCreate(&context.handle), "cublasCreate");
  cuda_check(cudaStreamCreateWithFlags(&context.stream, cudaStreamNonBlocking),
             "cudaStreamCreate");
  cublas_check(cublasSetStream(context.handle, context.stream), "cublasSetStream");
  if (!announced.exchange(true)) {
    std::fprintf(stderr, "CONQUEST direct cuBLAS backend active on CUDA device 0\n");
  }
  context.ready = true;
}

extern "C" void conquest_cuda_dgemm(int m, int n, int k, double alpha,
                                     const double *a, int lda,
                                     const double *b, int ldb, double beta,
                                     double *c, int ldc) {
  if (m <= 0 || n <= 0 || k <= 0) return;
  initialise_context();

  const size_t a_elements = static_cast<size_t>(lda) * static_cast<size_t>(k);
  const size_t b_elements = static_cast<size_t>(ldb) * static_cast<size_t>(n);
  const size_t c_elements = static_cast<size_t>(ldc) * static_cast<size_t>(n);
  reserve_buffer(&context.a, &context.a_capacity, a_elements);
  reserve_buffer(&context.b, &context.b_capacity, b_elements);
  reserve_buffer(&context.c, &context.c_capacity, c_elements);

  cuda_check(cudaMemcpyAsync(context.a, a, a_elements * sizeof(double),
                             cudaMemcpyHostToDevice, context.stream), "copy A");
  cuda_check(cudaMemcpyAsync(context.b, b, b_elements * sizeof(double),
                             cudaMemcpyHostToDevice, context.stream), "copy B");
  cuda_check(cudaMemcpyAsync(context.c, c, c_elements * sizeof(double),
                             cudaMemcpyHostToDevice, context.stream), "copy C");
  cublas_check(cublasDgemm(context.handle, CUBLAS_OP_N, CUBLAS_OP_N,
                           m, n, k, &alpha, context.a, lda, context.b, ldb,
                           &beta, context.c, ldc), "cublasDgemm");
  cuda_check(cudaMemcpyAsync(c, context.c, c_elements * sizeof(double),
                             cudaMemcpyDeviceToHost, context.stream), "copy result");
  cuda_check(cudaStreamSynchronize(context.stream), "cudaStreamSynchronize");
}
