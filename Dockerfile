# OpenFOAM 2.1.x for aarch64. Targets: dev (full, for compiling solvers) and runtime (slim).
# OpenFOAM 2.1.x for aarch64 (Podroid / Android). Derived from konradmalik/openfoam211-docker,
# trimmed: no ParaView/Qt, no PyFoam, no scotch (they are slow or break on ARM and are not needed for ddtFoam).
FROM ubuntu:16.04 AS dev

ENV LANG=C.UTF-8 DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends --fix-missing \
    build-essential binutils-dev flex bison zlib1g-dev gnuplot \
    libreadline-dev libncurses5-dev libxt-dev libopenmpi-dev openmpi-bin \
    libboost-system-dev libboost-thread-dev libgmp-dev libmpfr-dev \
    gcc-4.7 g++-4.7 ca-certificates wget make cmake nano git unzip \
    && rm -rf /var/lib/apt/lists/*

SHELL ["/bin/bash", "-c"]

# keep jobs <= 4 if the VM has ~4 GB RAM
ARG WM_NCOMPPROCS=4
ARG FOAM_INST_DIR=/opt/OpenFOAM
ENV WM_NCOMPPROCS=${WM_NCOMPPROCS} \
    FOAM_INST_DIR=${FOAM_INST_DIR} \
    WM_MPLIB=SYSTEMOPENMPI \
    WM_COMPILER=Gcc47

RUN mkdir -p $FOAM_INST_DIR && cd $FOAM_INST_DIR \
    && git clone --depth 1 https://github.com/OpenFOAM/OpenFOAM-2.1.x.git \
    && git clone --depth 1 https://github.com/OpenFOAM/ThirdParty-2.1.x.git \
    && cd OpenFOAM-2.1.x \
    # --- ARM64: treat aarch64 as linux64 and drop the x86-only -m64 flag
    && sed -i 's/x86_64)/x86_64|aarch64)/' etc/config/settings.sh \
    && sed -i "s/'-m64 -fPIC'/'-fPIC'/; s/'-m64'/''/" etc/config/settings.sh \
    && grep -rl -- '-m64' wmake/rules/linux64Gcc47 | xargs sed -i 's/-m64//g' \
    # --- pick gcc-4.7
    && sed -i 's/gcc/gcc-4.7/' wmake/rules/linux64Gcc47/c \
    && sed -i 's/g++/g++-4.7/' wmake/rules/linux64Gcc47/c++ \
    && echo "export WM_CC='gcc-4.7'" >> etc/bashrc \
    && echo "export WM_CXX='g++-4.7'" >> etc/bashrc \
    && sed -i "s/WM_COMPILER=Gcc/WM_COMPILER=$WM_COMPILER/" etc/bashrc \
    && sed -i "s/WM_MPLIB=OPENMPI/WM_MPLIB=$WM_MPLIB/" etc/bashrc \
    && echo "source $FOAM_INST_DIR/OpenFOAM-2.1.x/etc/bashrc" >> /etc/bash.bashrc \
    && echo "export FOAM_SIGFPE=" >> /etc/bash.bashrc \
    # --- newer flex compatibility
    && find src applications -name "*.L" -type f | xargs sed -i -e 's=\(YY\_FLEX\_SUBMINOR\_VERSION\)=YY_FLEX_MINOR_VERSION < 6 \&\& \1='

SHELL ["/bin/bash", "--rcfile", "/etc/bash.bashrc", "-ci"]

# build, then clean in the SAME layer (a later RUN would not make the image smaller)
RUN cd $WM_PROJECT_DIR && (./Allwmake > /opt/build.log 2>&1; tail -30 /opt/build.log; \
    test -f $FOAM_APPBIN/simpleFoam || (echo "BUILD FAILED"; exit 1)) \
    && find $FOAM_INST_DIR -name .git -prune -exec rm -rf {} + \
    && find $WM_PROJECT_DIR/src $WM_PROJECT_DIR/applications -type d -path "*/Make/$WM_OPTIONS" -prune -exec rm -rf {} + \
    && rm -rf $WM_PROJECT_DIR/tutorials $WM_PROJECT_DIR/doc /opt/build.log \
    && (find $WM_PROJECT_DIR/platforms/$WM_OPTIONS -type f -exec strip --strip-unneeded {} + 2>/dev/null || true)

SHELL ["/bin/sh", "-c"]
CMD ["/bin/bash", "--rcfile", "/etc/bash.bashrc"]


# ---------------------------------------------------------------------------
# stage 2: runtime image = only what is needed to RUN OpenFOAM (no compilers, headers, sources)
# ---------------------------------------------------------------------------
FROM ubuntu:16.04 AS runtime
ENV LANG=C.UTF-8 DEBIAN_FRONTEND=noninteractive \
    FOAM_INST_DIR=/opt/OpenFOAM WM_MPLIB=SYSTEMOPENMPI WM_COMPILER=Gcc47 USER=root

RUN apt-get update && apt-get install -y --no-install-recommends \
    openmpi-bin libreadline6 libncurses5 zlib1g libgmp10 libmpfr4 \
    libboost-system1.58.0 libboost-thread1.58.0 libstdc++6 sed nano ca-certificates \
    && rm -rf /var/lib/apt/lists/*

COPY --from=dev /opt/OpenFOAM/OpenFOAM-2.1.x/etc       /opt/OpenFOAM/OpenFOAM-2.1.x/etc
COPY --from=dev /opt/OpenFOAM/OpenFOAM-2.1.x/bin       /opt/OpenFOAM/OpenFOAM-2.1.x/bin
COPY --from=dev /opt/OpenFOAM/OpenFOAM-2.1.x/platforms /opt/OpenFOAM/OpenFOAM-2.1.x/platforms
RUN echo "source /opt/OpenFOAM/OpenFOAM-2.1.x/etc/bashrc" >> /etc/bash.bashrc \
    && echo "export FOAM_SIGFPE=" >> /etc/bash.bashrc

# build fails here if a shared library is missing in the slim image
RUN bash -c 'source /opt/OpenFOAM/OpenFOAM-2.1.x/etc/bashrc && simpleFoam -help | head -n 3 \
    && ! (ldd $FOAM_APPBIN/* $FOAM_LIBBIN/*.so 2>/dev/null | grep "not found")'

CMD ["/bin/bash", "--rcfile", "/etc/bash.bashrc"]
