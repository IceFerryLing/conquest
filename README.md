# CONQUEST 225.262 s 代码快照与优化说明

## 仓库简介

本仓库是 MetaCamp 2026 HPC 大赛初赛 CONQUEST 赛题的性能优化代码归档，基于
CONQUEST v1.5，面向 4096 原子掺杂硅体系的 order-N DFT 计算。仓库保留了完整
Fortran 源码、GCC/AOCL 编译配置、Slurm 运行脚本、结果校验脚本，以及性能分析和
优化过程说明，可用于复现构建环境、分析程序热点和研究大规模科学计算的并行优化。

优化工作主要围绕分布式稀疏矩阵乘法、MPI 通信等待、OpenMP 负载均衡、FFTW
线程并行、三分量 FFT 批处理、LibXC 网格循环和 NUMA 亲和性展开。历史测试在 8 个
普通 AMD M9 节点上取得了 `225.262 s` 的运行时间，相比 `1487.338 s` 初始基线
实现了约 `6.60x` 的整体加速。

本仓库同时保留版本边界和合规说明。225 s 快照包含一项涉及 LNV 调用控制标志的
历史改动，按照组委会后续发布的规则存在审核风险，因此本仓库主要用于代码归档、
性能分析和优化方法说明，不应在未完成规则审核的情况下直接作为正式提交版本。

本目录整理自 Git 分支 `conquest-final-225s`，源版本为：

```text
commit: ef35a8e398add71fefa9f7d9728ee39892f39ec9
result: 225.262 s
job:    4188317
```

目录保留了该版本的完整 CONQUEST v1.5 源码、编译配置、构建脚本、运行脚本、
校验脚本和性能分析资料。历史实验源码、编译产物、运行 stdout、PDF 和调试输出未
复制到本目录，避免把最终代码和被淘汰的候选方案混在一起。

> **合规提示**
>
> 225 s 快照是历史性能实验版本，不等同于当前确认可提交的合规版本。它在
> `src/DMMinModule.f90` 中把一次 `LNV_matrix_multiply` 调用的能量计算标志从
> `doE` 改为 `dontE`，并按输出级别省略电子数修正后的复算。组委会后来明确禁止
> 修改 LNV 求解路径，因此该版本存在明确的审核风险。当前确认保留原始 LNV 路径
> 的版本是 `conquest-final-compliant-379s`，commit `b8a85ca9f88105688df56038e7d9c1505df7a580`。

## 1. CONQUEST 是什么

CONQUEST（Concurrent Order-N Quantum Electronic Structure）是一套面向大规模
材料体系的第一性原理电子结构计算程序。它使用 Fortran 编写，支持 MPI/OpenMP
混合并行，并可连接 BLAS、LAPACK、ScaLAPACK、FFTW 和 LibXC。

程序解决的是 Kohn-Sham 密度泛函理论（DFT）问题。传统 Kohn-Sham 方法通常需要
对哈密顿矩阵对角化，计算量约随原子数的三次方增长。CONQUEST 除了常规对角化外，
还提供 order-N 路径：利用绝缘体或半导体密度矩阵在实空间中快速衰减的性质，只
保留给定截断半径内的矩阵元素，使计算量在大体系中近似随原子数线性增长。

本题使用的是 CONQUEST v1.5 的 order-N LNV 路径，体系为 4096 原子的掺杂硅：
4095 个 Si 原子和 1 个 P 原子。

## 2. 计算原理

### 2.1 DFT 与局域基组

DFT 用电子密度 `rho(r)` 描述多电子体系。CONQUEST 使用局域 PAO support
functions 展开电子态，将连续问题转化为稀疏矩阵运算。主要矩阵包括：

- `H`：哈密顿矩阵；
- `S`：非正交基组的重叠矩阵；
- `L`：辅助密度矩阵；
- `K`：物理密度矩阵。

能量、电子数、电子密度和力最终都可由这些矩阵及其乘积得到。局域基组和有限
`L_range` 使矩阵只保存相邻原子间的块，因此矩阵乘法采用分布式稀疏算法，而不是
把完整矩阵复制到每个 MPI rank。

### 2.2 LNV 密度矩阵最小化

Li-Nunes-Vanderbilt（LNV）方法通过 McWeeny 净化多项式从辅助矩阵 `L` 构造
密度矩阵。对非正交基组，可将核心关系写成：

```text
K = 3 L S L - 2 L S L S L
```

程序在保持电子数约束的同时最小化总能量。正式调用链大致为：

```text
FindMinDM
  -> InitMcW / McWMin
  -> earlyDM
  -> lateDM (GR-Pulay)
       -> LNV_matrix_multiply
       -> correct_electron_number
       -> matrix_product
       -> get_electronic_density
       -> get_H_matrix
```

`lateDM` 中一次梯度求值会构造 `LS`、`LH`、`HLS`、`phi`、`K` 等中间矩阵。
这些量又会触发多次分布式稀疏矩阵乘法，因此 LNV 调用次数和每次调用要求构造的
输出直接影响运行时间。

### 2.3 三维 FFT 与实空间网格

本题积分网格为 `768 x 768 x 768`。每个 MPI rank 保存局部网格区域，三维 FFT
按 x、y、z 三个方向执行一维列变换。方向切换时必须重新分布数据，形成：

```text
局部数据 -> pack -> MPI_Alltoallv -> unpack -> 一维 FFT
```

因此 FFT 的成本不仅来自 FFTW，还来自缓冲区分配、数据打包和跨 rank 全交换。

### 2.4 稀疏矩阵的 MPI/OpenMP 并行

原子和空间 partition 分布在不同 MPI ranks。计算 `C=A*B` 时，每个 rank 需要：

1. 获取远端 partition 的索引和矩阵数据；
2. 将小矩阵块打包为适合 DGEMM 的连续工作区；
3. 调用 BLAS 完成局部块乘法；
4. 将结果累加回 CONQUEST 的稀疏存储；
5. 在 partition 边界完成必要同步。

MPI 决定节点间通信，OpenMP 负责 rank 内邻居和网格循环，AOCL BLIS/FLAME 负责
局部稠密块计算。三层并行是否匹配 CPU、NUMA 和网络拓扑，是本题性能的关键。

## 3. 正式计算约束

225 s 运行使用的物理输入为：

| 项目 | 设置 |
|---|---|
| 坐标文件 | `si_888.xtl` |
| 原子数 | 4096 |
| 计算类型 | `AtomMove.TypeOfRun static` |
| 积分网格 | `Grid.GridCutoff 400`，输出为 `768^3` |
| 密度矩阵方法 | `DM.SolutionMethod ordern` |
| 截断半径 | `DM.L_range 20.0` |
| LNV 容差 | `minE.LTolerance 1e-8` |
| 最大 L 迭代数 | 50 |
| 泛函 | GGA PBE96 |
| 基组 | Si/P SZ PAO |

源码包不包含赛题输入。运行时必须通过 `CASE_DIR` 指向组委会提供的
`BulkSiDoped4096` 目录。

## 4. 性能分析

早期 VTune profile 显示，时间主要消耗在以下部分：

| 热点 | 主要原因 |
|---|---|
| MPI/UCX progress 与等待 | rank 间数据到达时间不一致，全局同步放大慢 rank |
| `m_kern_max/min` | 稀疏索引解析、小块打包、结果散射和工作区管理 |
| BLIS DGEMM | 局部稠密块乘法 |
| OpenMP barrier | partition 准备由少量线程完成，其他线程等待 |
| `memcpy/memset` | 高频缓冲区清零、复制、分配和释放 |
| FFT 重排 | 三个方向之间的 pack、Alltoallv 和 unpack |
| LibXC/H 网格循环 | `768^3` 网格上的逐点泛函和势能计算 |

优化遵循两个原则：一是减少不产生新数学结果的管理和通信开销；二是把可独立的
循环交给 OpenMP，同时保留固定输入、矩阵截断和收敛容差。

## 5. 优化总览

下表区分了从早期基线逐步继承的优化，以及 225 s 快照相对合规 379 s 版本新增的
代码。阶段时间来自不同日期的正式或筛选作业，节点拓扑并不完全相同，不能把每一行
都视作严格单变量加速比。

| 优化方向 | 原实现 | 优化后 | 原理 | 主要文件 |
|---|---|---|---|---|
| 编译工具链 | 通用 GCC/BLAS 配置 | GCC 14.2、`-O3 -march=znver5`、AOCL | 使用目标 CPU 指令和优化数学库 | `system.team13.make` |
| MPI 发送同步 | 发送后全局 barrier | 删除无必要 barrier，采用异步收发 | 减少快 rank 等待慢 rank | `src/comms_module.f90` |
| 远端接收 | 串行接收索引与数值 | 预投递 `MPI_Irecv`，统一等待 | 让网络传输更早开始 | `src/multiply_module.f90` |
| 稀疏索引 | 每次解析相同结构 | 缓存索引和 partition 元数据 | 减少整数运算和小消息 | `src/matrix_comms_module.f90` |
| 工作区 | 反复分配、清零 | 复用容量，删除完全覆盖前的清零 | 减少 allocator 和内存带宽 | `src/multiply_kernel_ompGemm.f90` |
| 重复 HLS | 连续执行两次相同乘法 | 删除第二次覆盖性计算 | 公共子表达式消除 | `src/mult_module.f90`、`patches/` |
| FFTW plan | 多线程共享或串行列变换 | 每线程独立 plan，并行列 FFT | 消除 plan 竞争并利用核心 | `src/fft_fftw3.f90` |
| FFT 缓冲区 | 每次重排分配 | `save` 持久缓冲区 | 降低高频分配开销 | `src/fft_module.f90` |
| FFT 缩放 | FFT 后单独扫数组 | 缩放融合进下一次 pack | 少一次内存读写和并行区 | `src/fft_module.f90` |
| 三分量 FFT | x/y/z 梯度分别通信 | `fft3_batch3` 合并三分量交换 | 三次小 Alltoallv 变为一次大交换 | `src/fft_module.f90`、`src/XC_LibXC_v5_module.f90` |
| XC 网格循环 | 串行逐点计算 | OpenMP reduction | 并行利用 256 核并保持归约语义 | `src/XC_LibXC_v5_module.f90` |
| H 作用于基函数 | 串行 block/atom 循环 | block 级 OpenMP + point SIMD | 连续网格数据并行处理 | `src/H_matrix_module.f90` |
| LNV tangent 能量 | 试探点同时构造能量 | `doE -> dontE` | 跳过后续未读取的能量相关工作 | `src/DMMinModule.f90` |
| 运行布局 | 16 ranks x 8 threads | 16 ranks x 16 threads、guided | 使用整节点并改善不均衡尾部 | `run.sbatch` |

### 5.1 225 s 与合规 379 s 版本的精确差异

上表包含整个调优过程。若只比较 commit `ef35a8e` 与合规版本 commit `b8a85ca`，
实际改动为 8 个 Fortran 文件、运行脚本和编译配置，共增加 476 行、删除 115 行：

| 文件 | 225 s 相对 379 s 的增量 | 是否进入最终执行路径 |
|---|---|---|
| `src/DMMinModule.f90` | tangent trial 不计算能量；低输出级别不再为日志复算电子数 | 是，但涉及 LNV 路径，存在规则风险 |
| `src/fft_module.f90` | 持久工作区、缩放与 pack 融合、实数端点融合、三场批量 FFT | 是 |
| `src/fft_fftw3.f90` | 扩展线程私有 FFTW plan 和执行接口 | 是 |
| `src/generic_comms.f90` | 为实数数组增加 `MPI_Alltoallv` 包装 | 是，由批量 FFT 使用 |
| `src/XC_LibXC_v5_module.f90` | GGA 网格 OpenMP 化，并将三个梯度场改为批量 FFT | 是 |
| `src/H_matrix_module.f90` | H 网格 block 并行和连续 point 循环 SIMD | 是 |
| `src/multiply_kernel_ompGemm_m.f90` | 在长计算循环中调用 `MPI_Test` 推进通信 | 否，最终配置选择 `ompGemm` |
| `system.team13.make` | BLIS 从动态库改为静态链接 | 是 |
| `run.sbatch` | 每 rank 8 线程改为 16 线程，`static` 改为 `guided,1`，补充运行库和排除节点 | 是 |

因此，删除通信 barrier、异步接收、稀疏索引缓存、工作区复用和重复 HLS 消除等
优化是从 379 s 版本继承的公共基础；它们不是 225 s 相对 379 s 的新增项。225 s
阶段的主要新增收益来自 FFT/网格路径、线程布局和静态 BLIS，另有一项高风险 LNV
改动。这个边界同时解释了“完整优化路径”和“两个最终快照之间的代码差异”。

## 6. 关键优化的前后对比

### 6.1 删除矩阵通信后的全局同步

原路径在所有发送发布后执行全局 barrier。即使某个 rank 已准备好自己的数据，也要
等待全体 rank 到达同步点：

```text
post sends
MPI_Barrier
receive partition
compute partition
```

优化后移除该 barrier，并尽早发布远端接收：

```text
post sends
post Irecv(index, values)
wait only for the partition currently needed
compute partition
post the next receive
```

这没有改变发送的数据和矩阵累加顺序，只把全局等待改为点对点依赖等待。该方向在
历史正式规模测试中带来了最明显的单项收益之一。

### 6.2 接收缓冲与 partition 元数据复用

原实现进入 partition 后才申请索引、`b_rem` 和转换数组。优化后的
`partition_buffer` 为每个需要处理的 partition 保存：

```text
part_array
ibpart_rem
b_rem
MPI requests
message tag / source rank / lengths
```

程序先建立 `kpart -> buffer` 映射，再在主循环中复用。这样减少了重复分配，也允许
提前接收下一 partition。相同稀疏结构的索引缓存进一步避免重复传输和重建。

### 6.3 稀疏小块转为 DGEMM

CONQUEST 的邻居矩阵块很小，直接在多层循环中逐元素相乘会产生大量分支和地址
计算。`ompGemm` 路径先把有效邻居块打包到连续 `tempb/tempc`，再调用 BLIS
`dgemm`：

```text
sparse blocks -> contiguous panels -> DGEMM -> scatter to sparse C
```

连续面板提高了缓存命中率，也让 BLIS 使用 Zen 向量内核。工作区复用和删除冗余
清零减少了 DGEMM 前后的非计算开销。

需要注意，最终编译配置是 `MULT_KERN = ompGemm`。目录中虽然保留
`multiply_kernel_ompGemm_m.f90`，但它不是该二进制选择的内核，因此其中的
`MPI_Test` 代码不能算作 225 s 最终运行的有效优化。

### 6.4 每线程独立 FFTW plan

FFTW plan 与变换长度相关。原始并行化若让多个线程共享同一 plan，可能出现执行
竞争或数值不稳定。优化后初始化阶段为每个 OpenMP thread 创建正向和反向 plan：

```fortran
planx_for(thread)
planx_rev(thread)
plany_for(thread)
plany_rev(thread)
planz_for(thread)
planz_rev(thread)
```

执行阶段使用 `omp_get_thread_num()` 选择线程私有 plan，每个线程处理独立 FFT 列。
它既避免 plan 共享，也把大量独立的一维 FFT 分配到多个核心。

### 6.5 FFT 缩放与格式转换融合

合规 379 s 路径在每个方向 FFT 后单独遍历 `cdata` 做归一化。225 s 快照增加
`defer_scale`：中间方向先不单独缩放，在下一次 pack 时执行：

```fortran
send(pack(i)) = cdata(i) * scale
```

首尾的数据类型转换也融合进第一次和最后一次重排：

```text
real -> complex + pack + exchange
complex -> real + scale + pack + exchange
```

数学上的缩放因子不变，但减少了完整数组扫描、临时写回和 OpenMP 同步次数。由于
浮点运算位置发生变化，结果末位可能与未融合版本不同，必须用能量和应力校验。

### 6.6 三个梯度方向批量 FFT

PBE 梯度需要 x、y、z 三个分量。原实现分别调用三次 `fft3`：

```text
FFT(grad_x)
FFT(grad_y)
FFT(grad_z)
```

`fft3_batch3` 将三个场按相同 partition 映射一起打包，把每个方向切换中的三次
`MPI_Alltoallv` 合并为一次三倍长度的交换：

```text
pack [x,y,z] -> one Alltoallv -> unpack [x,y,z]
```

一维 FFT 数量不变，减少的是 MPI collective 启动次数、消息元数据和多次遍历
pack/unpack 索引的开销。这是通用的多场批处理方法，不依赖 `si_888` 的原子坐标。

### 6.7 LibXC 网格并行

GGA 泛函在每个网格点计算局部密度、梯度、能量和势。网格点之间相互独立，只有
总能量和应力需要归约。优化后采用：

```fortran
!$omp parallel do ... reduction(+:xc_energy,x_energy_acc,XC_GGA_stress)
```

线程处理互不重叠的网格区间，最后合并标量和 3x3 应力。与简单地让多个线程写同一
累加变量相比，OpenMP reduction 避免数据竞争。

### 6.8 H 网格作用并行化

原实现用串行计数器跨 block、atom、orbital 和 point 递增。串行计数器会阻止外层
并行。优化后根据 block 起始位置直接计算数组下标：

```text
block_begin = (ibegin_blk_orb(nb)-1) * n_pts_in_block
index = block_begin + orbital*n_pts_in_block + point
```

每个 block 的输出区间互不重叠，因此可以在 block 层使用 OpenMP，并在连续 point
循环上使用 SIMD。该重写消除了共享计数器依赖，保持每个网格元素的乘法公式不变。

### 6.9 LNV tangent trial 的 `dontE`

225 s 快照在 lateDM 的第一次试探点评估中由：

```fortran
call LNV_matrix_multiply(..., dophi, doE, ...)
energy1_tot = spin_factor * sum(energy1)
```

改为：

```fortran
call LNV_matrix_multiply(..., dophi, dontE, ...)
```

理由是该试探点主要用于生成 GR-Pulay 梯度和历史，`energy1_tot` 随后会被最终 Pulay
点的精确能量覆盖。这样可避免构造当次不读取的能量相关中间量。

从程序优化角度，这是死结果消除；从赛题审核角度，它改变了传给
`LNV_matrix_multiply` 的控制标志和实际调用路径。组委会已明确禁止修改 LNV 求解
路径，所以该项不能视为当前安全的正式提交优化。README 保留说明是为了准确解释
225 s 代码，而不是为其合规性背书。

### 6.10 MPI/OpenMP/NUMA 布局

225 s 作业使用 8 个独占节点，每节点 16 MPI ranks，每 rank 16 OpenMP threads：

```text
8 nodes x 16 ranks/node x 16 threads/rank = 2048 threads
```

关键设置包括：

- `--distribution=block:cyclic`：将 ranks 交错放到双 socket；
- `--cpu-bind=cores`、`--mem-bind=local`：保持线程和内存 NUMA 局部；
- `OMP_PROC_BIND=close`：rank 内线程使用相邻核心；
- `OMP_WAIT_POLICY=passive`、`GOMP_SPINCOUNT=0`：通信等待时减少空转；
- `OMP_SCHEDULE=guided,1`：长任务先分大块，尾部逐渐缩小，缓解邻居数不均衡；
- BLIS/OpenBLAS/MKL 线程数固定为 1，避免与 CONQUEST OpenMP 嵌套超订阅；
- `UCX_RNDV_THRESH=8192`、`UCX_ZCOPY_THRESH=4096`：调整中等消息传输协议；
- pairwise `MPI_Alltoallv`：降低 FFT 全交换在该网络拓扑上的拥塞。

节点拓扑会显著影响运行时间。225.262 s 使用
`wqd10nbc13c[11-18]`，同一二进制在 `wqd10nbc13c[03-10]` 复现为
225.956 s，相差 0.31%。

## 7. 性能演进

| 阶段 | 时间 | 相对上一阶段 | 主要变化 |
|---|---:|---:|---|
| 初始基线 | 1487.338 s | - | 基础 GCC/OpenMPI 配置 |
| 全节点与拓扑布局 | 999.119 s | -32.8% | exclusive、双 socket cyclic |
| 删除矩阵发送后 barrier | 811.531 s | -18.8% | 消除全局同步 |
| passive OpenMP 等待 | 584.150 s | -28.0% | 降低自旋占用 |
| 异步收发 | 535.613 s | -8.3% | `Isend/Irecv/Waitall` |
| 工作区与稀疏索引优化 | 491.149 s | -8.3% | 缓冲、索引和小块打包 |
| UCX 参数与节点组合 | 453.890 s | -7.6% | 通信阈值和拓扑 |
| lookahead / pairwise Alltoallv | 428.828 s | -5.5% | 通信和计算重叠 |
| FFT 每线程 plan | 379.677 s | -11.5% | 列 FFT 并行和缓冲复用 |
| 中间 LNV 实验阶段 | 369.498-311.786 s | - | 历史算法候选，存在规则风险 |
| 批量 FFT、网格并行和最终布局 | **225.262 s** | -27.8%（相对 311.786 s） | 225 s 快照 |

相对 1487.338 s 基线，225.262 s 的表观总加速为 6.60 倍，运行时间下降
84.85%。由于各阶段节点和代码组合不同，这张表用于说明优化路径，不应据此计算每个
源码改动的独立贡献。

最终运行记录：

| 指标 | 结果 |
|---|---:|
| Runtime | 225.262 s |
| lateDM | 33 iterations，residual `0.811448E-08` |
| DFT energy | `-17194.093380864935170 Ha` |
| Electrons | `16385.029998` |
| Maximum force | `0.00531990 Ha/a0` |
| Force residual | `0.00035948 Ha/a0` |
| Stress | `-9.55013380 -9.55013519 -9.55013522 GPa` |
| Binary SHA256 | `0c7ae78280581dbc3e02ef9007791ca2ceb036c7d85b256635e42fed16a0acb0` |

## 8. 目录结构

```text
conquest-225s/
  README.md                    本说明
  src/                         CONQUEST v1.5 完整源码
  patches/                     已应用源码修改的补丁记录
  system.team13.make           GCC/AOCL/FFTW/LibXC/ScaLAPACK 配置
  build.sh                     计算节点编译入口
  run.sbatch                   8 节点正式测例运行脚本
  validate.sh                  stdout 数值和配置检查
  ALGORITHM_OPTIMIZATION.md    历史算法分析
  RESULTS.md                   历史测试结果
  VTUNE.md                     profile 记录
  profile_vtune*.sbatch        profile 脚本
  LICENSE-CONQUEST             上游许可证
```

本次整理对分支文件仅做两项打包修复：

1. `build.sh` 在编译前创建 `bin/`，避免空目录无法被 Git 保存导致 `make` 把
   `bin` 当成普通文件；
2. `run.sbatch` 为 UCX 和 OpenMPI collective 参数增加与 225 s 运行一致的默认值，
   同时允许调用方通过环境变量覆盖。

Fortran 源码保持 commit `ef35a8e` 的内容不变。

## 9. 编译

在 BSCC M9 计算节点执行：

```bash
cd conquest-225s
sbatch -p amd_m9_768 -N1 -n1 --cpus-per-task=16 \
  -t 00:30:00 -J build_conquest ./build.sh
```

脚本加载 GCC 14.2、OpenMPI 4.1.8、AOCL 5.1、LibXC 6.1 和 ScaLAPACK 2.2，
最终生成：

```text
conquest-225s/bin/Conquest
```

历史二进制包含编译时间信息，重新编译后的文件 SHA256 不一定与报告值相同；需要
通过完整数值输出判断正确性，不能只依赖二进制哈希。

## 10. 运行

```bash
cd conquest-225s
CASE_DIR=$HOME/IceFerryLing/cases/BulkSiDoped4096 \
RUN_DIR=$HOME/IceFerryLing/reproduced/conquest-225-$SLURM_JOB_ID \
  sbatch ./run.sbatch
```

脚本会复制正式输入到独立运行目录，强制使用 `si_888.xtl`，并显式排除公告中的
1.5 TB 特殊节点：

```text
wqd10nba04c[01-20]
wqd10nbn05c[01-20]
wqd10nbn10c[01-13]
wqd10nbn11c[01-13]
```

不要修改 `Conquest_input`、坐标、species、赝势、网格、`L_range`、容差、迭代数
或电子数。不要手工编辑、拼接 stdout。

## 11. 结果校验

运行结束后执行：

```bash
./validate.sh "$RUN_DIR/conquest.out"
```

脚本检查：

- stdout 只包含一次完整结果；
- static calculation；
- `768^3` 积分网格；
- order-N LNV 和 `L_range=20`；
- `LTolerance=1e-8`、最大迭代数 50；
- `ompGemm` 内核；
- lateDM 残差、能量、电子数和三方向应力。

本地 validator 只能证明输出满足已知数值范围，不能替代组委会对源码和求解路径的
规则审核。

## 12. 版本边界与已知问题

1. **225 s 版本存在 LNV 路径审核风险。** `DMMinModule.f90` 的 `doE -> dontE`
   明确改变了当次 LNV 调用执行的工作，按组委会后续解释不应作为当前正式提交。
2. **旧报告中的 H-only evaluator 不在本快照最终源码中。** 本目录
   `src/mult_module.f90` 没有 `LNV_matrix_multiply_H_only`。该方法只存在于历史
   experiments，不能写成 225 s 二进制的有效组成。
3. **`ompGemm_m` 的主动 MPI progress 不在最终编译路径。** 最终使用
   `MULT_KERN=ompGemm`，不是 `ompGemm_m`。
4. **阶段时间不是严格单变量实验。** 节点机箱、CPU 频率、MPI 网络状态和源码组合
   都会造成差异，可靠判断需要同一 allocation 内的顺序 A/B。
5. **225 s 结果通过过当时的数值 validator，不代表通过后续规则审核。** 如用于
   学习和性能分析，应保留该说明；如用于比赛正式提交，应改用合规 379 s 版本。

## 13. 总结

这套优化的主要经验不是单纯提高编译优化级别，而是针对不同层次的瓶颈分别处理：

- 用异步通信、缓冲复用和拓扑布局降低 MPI 等待；
- 用连续小块和 AOCL DGEMM 提高局部稀疏乘法效率；
- 用线程私有 FFTW plan、持久缓冲和批量三分量交换降低 FFT 成本；
- 用 OpenMP reduction、block 下标重写和 SIMD 并行网格计算；
- 用完整 validator 约束每次优化后的残差、能量、电子数、力和应力。

225 s 快照展示了这些工程优化组合后的性能上限，同时也说明数值通过不等于规则
合规。源码优化必须同时满足性能、数值结果和赛题规定三项条件。
