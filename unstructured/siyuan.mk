# ==============================================================================
# M3D-C1 编译配置文件 (Makefile 片段)
# 核心功能：定义编译器选项、第三方库依赖路径及源码编译规则
# ==============================================================================

# 1. 基础编译选项 (Compiler Flags)
# -c: 只编译不链接
# -r8: 默认 REAL 类型设为 8 字节 (双精度)
# -implicitnone: 禁止隐式类型声明 (强制严格规范)
# -fpp: 开启 Fortran 预处理器
# -warn all: 显示所有警告
# -DUSEBLAS: 宏定义，使用 BLAS 库
# -DPETSC_VERSION=319: 宏定义，指定 PETSc 版本为 3.19
FOPTS = -c -r8 -implicitnone -fpp -warn all $(OPTS) -DUSEBLAS -DPETSC_VERSION=319
CCOPTS  = -c -DPETSC_VERSION=319

# 根据 OPT 变量决定编译模式 (Release 或 Debug)
ifeq ($(OPT), 1)
  # Release 模式：开启 -O2 优化，生成向量化报告
  FOPTS  := $(FOPTS) -O2 -qopt-report=0 -qopt-report-phase=vec
  CCOPTS := $(CCOPTS) -O
else
  # Debug 模式：开启全套运行时检查
  # -g: 调试信息; -check all: 数组越界/未初始化等检查; -traceback: 打印调用栈; -fpe=all: 浮点异常直接报错
  FOPTS := $(FOPTS) -g -check all -check noarg_temp_created -debug all -ftrapuv -traceback -fpe=all
  CCOPTS := $(CCOPTS) -g -check=uninit -debug all
endif

# 如果 PAR=1，定义宏以开启粒子模块 (kinetic pic version)
ifeq ($(PAR), 1)
  FOPTS := $(FOPTS) -DUSEPARTICLES
endif

# 2. 编译器设置 (使用 Intel MPI 封装)
CC = mpiicc
CPP = mpiicpc
F90 = mpiifort
F77 = mpiifort
LOADER = mpiifort
# 链接选项：确保 Fortran 链接时能找到 C++ 标准库
LDOPTS := $(LDOPTS) -cxxlib

# F90 编译选项：-gen-interfaces 生成模块接口文件，有助于发现调用错误
F90OPTS = $(F90FLAGS) $(FOPTS) -gen-interfaces
F77OPTS = $(F77FLAGS) $(FOPTS)

# 3. 网格自适应库 (PETSc & SCOREC) 基础路径
PETSC_VER=petsc-3.19.2
PETSC_DIR=/dssg/home/acct-inszy/inszy-wjd/$(PETSC_VER)
M3DC1_SCOREC_DIR=/dssg/home/acct-inszy/inszy-wjd/m3dc1/src/M3DC1-1.16/m3dc1_scorec

# 根据 COM 变量决定使用复数版还是实数版
ifeq ($(COM), 1)
  PETSC_ARCH=intel-complex
  M3DC1_SCOREC_LIB = -L$(M3DC1_SCOREC_DIR)/$(PETSC_ARCH)/lib -lm3dc1_scorec_complex 
else
  PETSC_ARCH=intel-real
  M3DC1_SCOREC_LIB = -L$(M3DC1_SCOREC_DIR)/$(PETSC_ARCH)/lib -lm3dc1_scorec
endif

# 4. PETSc 依赖的庞大外部库 (MUMPS, SuperLU, ParMETIS 等)
PETSC_WITH_EXTERNAL_LIB = -L${PETSC_DIR}/${PETSC_ARCH}/lib \
	-Wl,-rpath,/${PETSC_DIR}/${PETSC_ARCH}/lib \
	-L/dssg/home/acct-inszy/inszy-wjd/petsc-3.19.2/${PETSC_ARCH}/lib  \
	-lpetsc \
	-lcmumps -ldmumps -lsmumps -lzmumps -lmumps_common \
	-lpord -lsuperlu -lsuperlu_dist \
	-lscalapack -lflapack -lfblas -lzoltan -lX11 \
	-lparmetis -lmetis \
	-lz -lmpifort -lmpi -lrt -lpthread \
	-lifport -lifcoremt_pic -limf -lsvml -lm -lipgo -lirc -lgcc_s -lirc_s -lquadmath \
	-lstdc++ -ldl

# 5. SCOREC (网格/几何处理库) 路径
# v4.2.1
ifdef ADAPT
  SCOREC_BASE_DIR=/dssg/home/acct-inszy/inszy-wjd/scorec-core/
else
  SCOREC_BASE_DIR=/dssg/home/acct-inszy/inszy-wjd/scorec-core/
endif

SCOREC_UTIL_DIR=$(SCOREC_BASE_DIR)/bin

ifdef SCORECVER
  SCOREC_DIR=$(SCOREC_BASE_DIR)/$(SCORECVER)
else
  SCOREC_DIR=$(SCOREC_BASE_DIR)
endif

# Zoltan 库 (负载均衡/网格划分)
ZOLTAN_LIB=-L$(PETSC_DIR)/$(PETSC_ARCH)/lib -lzoltan

# 拼接 SCOREC 相关静态库 (使用 --start-group 解决循环依赖)
SCOREC_LIBS= -L$(SCOREC_DIR)/lib $(M3DC1_SCOREC_LIB) \
             -Wl,--start-group,-rpath,$(SCOREC_DIR)/lib -L$(SCOREC_DIR)/lib \
             -lpumi -lapf -lapf_zoltan -lgmi -llion -lma -lmds -lmth -lparma \
             -lpcu -lph -lsam -lspr -lcrv -Wl,--end-group

# 6. 数学与数据 I/O 库路径 (硬编码的集群路径)
FFTW3DIR=/dssg/opt/icelake/linux-centos8-icelake/intel-2021.4.0/fftw-3.3.10-arvm4qqjagjxaifbjvvz2tkyleb3zv3y
HDF5DIR=/dssg/opt/icelake/linux-centos8-icelake/intel-2021.4.0/hdf5-1.12.2-nxwmp3tddhreojgbib25ldc7wusvzf3m
NETCDF_C_DIR=/dssg/opt/icelake/linux-centos8-icelake/intel-2021.4.0/netcdf-c-4.8.1-5nmsfugfg7bybhzvuytzhqmqflmk6fww
NETCDFDIR=/dssg/opt/icelake/linux-centos8-icelake/intel-2021.4.0/netcdf-fortran-4.5.3-dhgmjzfadbsznwmvajhwivakp63erxae
GSL_ROOT_DIR=/dssg/opt/icelake/linux-centos8-icelake/intel-2021.4.0/gsl-2.7.1-363bjoc7gmwz4mpn2csc7paszwv5h2wk

# 7. 汇总所有链接库
LIBS = 	-L$(I_MPI_ROOT)/lib -lmpicxx\
	$(SCOREC_LIBS) \
        $(ZOLTAN_LIB) \
        $(PETSC_WITH_EXTERNAL_LIB) \
	-L$(FFTW3DIR)/lib -lfftw3 -lfftw3f_mpi -lfftw3_mpi \
	-L$(HDF5DIR)/lib -lhdf5 -lhdf5_fortran -lhdf5_hl -lhdf5_hl_fortran \
	-L$(GSL_ROOT_DIR)/lib -lgsl -lgslcblas 

# 汇总所有头文件包含路径 (用于查找 .mod 或 .h 文件)
INCLUDE = -I$(PETSC_DIR)/include \
        -I$(PETSC_DIR)/$(PETSC_ARCH)/include \
	-I$(SCOREC_DIR)/include \
        -I$(HDF5DIR)/include \
        -I$(GSL_ROOT_DIR)/include

# 仅在 ST=1 (通常代表仿星器版本) 时，链接 NetCDF 库并包含其头文件
ifeq ($(ST), 1)
  LIBS += -L$(NETCDFDIR)/lib -L$(NETCDF_C_DIR)/lib -lnetcdf -lnetcdff
  INCLUDE += -I$(NETCDFDIR)/include -I$(NETCDF_C_DIR)/include 
endif

# 8. 编译规则 (Pattern Rules)
# $< 代表依赖项(源文件)，$@ 代表目标项(.o文件)

# C 文件编译
%.o : %.c
	$(CC)  $(CCOPTS) $(INCLUDE) $< -o $@

# C++ 文件编译
%.o : %.cpp
	$(CPP) $(CCOPTS) $(INCLUDE) $< -o $@

# Fortran 77 文件编译 (.f 和 .F)
%.o: %.f
	$(F77) $(F77OPTS) $(INCLUDE) $< -o $@

%.o: %.F
	$(F77) $(F77OPTS) $(INCLUDE) $< -o $@

# Fortran 90 文件编译 (注意加了 -fpic 用于动态链接)
%.o: %.f90
	$(F90) $(F90OPTS) $(INCLUDE) -fpic $< -o $@