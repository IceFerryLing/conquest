module cuda_blas_module

  use iso_c_binding, only: c_double, c_int
  implicit none

  logical, save :: initialised = .false.
  logical, save :: enabled = .true.

  interface
     subroutine conquest_cuda_dgemm(m, n, k, alpha, a, lda, b, ldb, beta, c, ldc) &
          bind(C, name="conquest_cuda_dgemm")
       import c_double, c_int
       integer(c_int), value :: m, n, k, lda, ldb, ldc
       real(c_double), value :: alpha, beta
       real(c_double), intent(in) :: a(*), b(*)
       real(c_double), intent(inout) :: c(*)
     end subroutine conquest_cuda_dgemm
  end interface

contains

  subroutine initialise_cuda_backend
    character(len=16) :: value
    integer :: status

    if (initialised) return
!$omp critical(conquest_cuda_initialise)
    if (.not. initialised) then
       value = ""
       call get_environment_variable("CONQUEST_CUDA_GEMM", value, status=status)
       if (status == 0) then
          enabled = trim(value) /= "0" .and. trim(value) /= "false" .and. trim(value) /= "F"
       end if
       initialised = .true.
    end if
!$omp end critical(conquest_cuda_initialise)
  end subroutine initialise_cuda_backend

  subroutine conquest_dgemm(m, n, k, alpha, a, lda, b, ldb, beta, c, ldc)
    integer, intent(in) :: m, n, k, lda, ldb, ldc
    real(c_double), intent(in) :: alpha, beta
    real(c_double), intent(in) :: a(*), b(*)
    real(c_double), intent(inout) :: c(*)
    external :: dgemm

    call initialise_cuda_backend
    if (enabled) then
       call conquest_cuda_dgemm(int(m,c_int), int(n,c_int), int(k,c_int), alpha, &
            a, int(lda,c_int), b, int(ldb,c_int), beta, c, int(ldc,c_int))
    else
       call dgemm('n', 'n', m, n, k, alpha, a, lda, b, ldb, beta, c, ldc)
    end if
  end subroutine conquest_dgemm

end module cuda_blas_module
