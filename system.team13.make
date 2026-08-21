FC = mpif90

OMPFLAGS = -fopenmp
OMP_DUMMY =

XC_LIBRARY = LibXC_v5
XC_ROOT = /publicfs10/fs10-share/soft/share-soft/libxc/libxc-6.1.0/install
XC_LIB = -L$(XC_ROOT)/lib -lxcf03 -lxc
XC_COMPFLAGS = -I$(XC_ROOT)/include

AOCL_ROOT = /publicfs10/fs10-share/soft/share-soft/aocl/5.1.0/aocc
AOCC_ROOT = /publicfs10/fs10-share/soft/share-soft/aocc/5.0.0
FFT_ROOT = $(AOCL_ROOT)
FFT_LIB = $(AOCL_ROOT)/lib/libfftw3.so
FFT_OBJ = fft_fftw3.o

ELPA_LIB =
ELPA_INC =

SCALAPACK_ROOT = /publicfs10/fs10-share/soft/share-soft/scalapack/2.2.0-gcc-14.2
SCALAPACK = $(SCALAPACK_ROOT)/lib/libscalapack.so
BLAS = $(AOCL_ROOT)/lib/libflame.so $(AOCL_ROOT)/lib/libblis.a

LIBS = $(FFT_LIB) $(ELPA_LIB) $(XC_LIB) $(SCALAPACK) $(BLAS) -lgfortran -lm -lpthread -ldl

COMPFLAGS = -O3 -march=znver5 -mtune=znver5 -fallow-argument-mismatch -cpp $(OMPFLAGS) $(XC_COMPFLAGS) $(ELPA_INC) -I$(AOCL_ROOT)/include
LINKFLAGS = $(OMPFLAGS) -Wl,-rpath,$(AOCL_ROOT)/lib -Wl,-rpath,$(AOCC_ROOT)/lib -Wl,-rpath,$(XC_ROOT)/lib -Wl,-rpath,$(SCALAPACK_ROOT)/lib

MULT_KERN = ompGemm
DIAG_DUMMY =
ELPA_DUMMY = DUMMY
