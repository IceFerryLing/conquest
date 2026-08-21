FC = mpif90

CUDA_ROOT ?= /usr/local/cuda
CUDA_F90_OBJS = cuda_blas_module.o
CUDA_C_OBJS = cuda_blas.o
NVCC = nvcc
NVCCFLAGS = -O3 -arch=sm_90
OMPFLAGS ?= -fopenmp
FORTRAN_CPPFLAGS ?= -cpp
FCFLAGS_EXTRA ?= -fallow-argument-mismatch
ARCHFLAGS ?= -march=native -mtune=native
FORTRAN_RUNTIME ?= -lgfortran

OMP_DUMMY =
XC_LIBRARY = LibXC_v5
XC_ROOT ?= /publicfs10/fs10-share/soft/share-soft/libxc/libxc-6.1.0/install
XC_LIB = -L$(XC_ROOT)/lib -lxcf03 -lxc
XC_COMPFLAGS = -I$(XC_ROOT)/include

FFT_ROOT ?= /publicfs10/fs10-share/soft/share-soft/fftw/fftw-3.3.10-openmpi410-gcc14.2.0/install
FFT_LIB = -L$(FFT_ROOT)/lib -lfftw3
FFT_OBJ = fft_fftw3.o

SCALAPACK_ROOT ?= /publicfs10/fs10-share/soft/share-soft/scalapack/2.2.0-gcc-14.2
LAPACK_ROOT ?= /publicfs10/fs10-share/soft/share-soft/lapack/lapack-3.5.0
SCALAPACK = -L$(SCALAPACK_ROOT)/lib -lscalapack
BLAS ?= -lblas
CUDA_LIBS = -L$(CUDA_ROOT)/lib64 -lcublas -lcudart

LIBS = $(FFT_LIB) $(ELPA_LIB) $(XC_LIB) $(SCALAPACK) $(BLAS) $(CUDA_LIBS) \
       $(FORTRAN_RUNTIME) -lstdc++ -lm -lpthread -ldl

COMPFLAGS = -O3 $(ARCHFLAGS) $(FORTRAN_CPPFLAGS) -DCONQUEST_USE_CUDA \
            $(FCFLAGS_EXTRA) $(OMPFLAGS) $(XC_COMPFLAGS) $(ELPA_INC) \
            -I$(FFT_ROOT)/include
LINKFLAGS = $(OMPFLAGS) -Wl,-rpath,$(CUDA_ROOT)/lib64 \
            -Wl,-rpath,$(FFT_ROOT)/lib -Wl,-rpath,$(XC_ROOT)/lib \
            -Wl,-rpath,$(SCALAPACK_ROOT)/lib

MULT_KERN = ompGemm
DIAG_DUMMY =
ELPA_DUMMY = DUMMY
