# OpenFOAM 2.1.x for aarch64 (Podroid / Android). Derived from konradmalik/openfoam211-docker,
# trimmed: no ParaView/Qt, no PyFoam, no scotch (they are slow or break on ARM and are not needed for ddtFoam).
FROM ubuntu:16.04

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

# build; log kept so a failure can be inspected: podman run ... tail /opt/build.log
RUN cd $WM_PROJECT_DIR && (./Allwmake > /opt/build.log 2>&1; tail -30 /opt/build.log; \
    test -f $FOAM_APPBIN/simpleFoam || (echo "BUILD FAILED"; exit 1))

SHELL ["/bin/sh", "-c"]
CMD ["/bin/bash", "--rcfile", "/etc/bash.bashrc"]
