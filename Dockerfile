FROM build_gp_ubu_22.04

ARG HOME_DIR=/root
ARG DEBIAN_FRONTEND=noninteractive
ARG GP_VERSION=6.28.10
ARG YEZZEY_VERSION=1.8.3-fix
ARG YPROXY_VERSION=1.6.3
ARG GO_VERSION=1.23.11
ARG PXF_VERSION=release-6.10.1
ARG WALG_VERSION=3.0.7
ARG YAGP_HOOKS_VERSION=yagp-0.0.2

ENV TZ=UTC \
    LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8 \
    GP_VERSION=${GP_VERSION} \
    YEZZEY_VERSION=${YEZZEY_VERSION} \
    YPROXY_VERSION=${YPROXY_VERSION} \
    WALG_VERSION=${WALG_VERSION} \
    GO_VERSION=${GO_VERSION} \
    PXF_VERSION=${PXF_VERSION} \
    YAGP_HOOKS_VERSION=${YAGP_HOOKS_VERSION} \
    SRC_DIR=${HOME_DIR}/gpdb-devops/gpdb_${GP_VERSION} \
    BUILD_DESTINATION=/usr/local/greenplum-db-${GP_VERSION}

USER root

RUN apt-get update && apt-get install -y --no-install-recommends \
    libossp-uuid-dev \
    libgpgme-dev \
    libgpgme11 \
    libpstreams-dev \
    dpkg-dev \
    debhelper \
    devscripts \
    lintian \
    build-essential \
    ragel \
    bison \
    flex \
    wget \
    maven \
    openjdk-11-jdk \
    openjdk-11-jre \
    protobuf-compiler \
    libprotobuf-dev \
    && rm -rf /var/lib/apt/lists/*

RUN wget https://go.dev/dl/go${GO_VERSION}.linux-amd64.tar.gz && \
    tar -C /usr/local -xzf go${GO_VERSION}.linux-amd64.tar.gz && \
    rm go${GO_VERSION}.linux-amd64.tar.gz

ENV PATH=/usr/local/go/bin:${HOME_DIR}/go/bin:${PATH}

#USER gpadmin

WORKDIR ${HOME_DIR}/

RUN git clone https://github.com/open-gpdb/gpdb-devops.git ${HOME_DIR}/gpdb-devops

# Clone GPDB sources for requested version
RUN git clone -b ${GP_VERSION} https://github.com/open-gpdb/gpdb.git ${SRC_DIR}

# Optional contribs 
RUN cd ${SRC_DIR}/gpcontrib && \
    git clone -b ${YEZZEY_VERSION} https://github.com/open-gpdb/yezzey.git yezzey && \
    sed -i '/^trusted/d' ${SRC_DIR}/gpcontrib/yezzey/yezzey.control

ENV ENABLE_DEBUG=false \
    ENABLE_PROFILING=false \
    CONFIGURE_EXTRA_OPTS="--with-perl --with-python --with-libxml --enable-mapreduce --with-gssapi --with-extra-version=-oss --with-ldap --with-pam --with-openssl --disable-pxf --enable-ic-proxy --with-zstd --with-ossp-uuid --enable-orafce --enable-orca --with-pythonsrc-ext --with-uuid=e2fs"

# Configure and build
RUN cd ${SRC_DIR} && \
    cp ${HOME_DIR}/gpdb-devops/build_automation/gpdb/scripts/* ./ && \
    ./configure-gpdb.sh 2>&1 | tee configure.log && \
    ./build-gpdb.sh 2>&1 | tee build.log && \
    ln -s ${BUILD_DESTINATION} /usr/local/greenplum-db && \
    ln -s /usr/lib/x86_64-linux-gnu/libssl.so.3 /usr/lib/x86_64-linux-gnu/libssl.so.1.1 || true && \
    ln -s /usr/lib/x86_64-linux-gnu/libcrypto.so.3 /usr/lib/x86_64-linux-gnu/libcrypto.so.1.1 || true && \
    chmod ugo+x ${BUILD_DESTINATION}/greenplum_path.sh && \
    rsync -aH --links --info=progress2 /usr/local/lib/ ${BUILD_DESTINATION}/lib/ && \
    pip2 install --target=${BUILD_DESTINATION}/lib/python --upgrade --force-reinstall PyYAML==3.11

# Build WAL-G )))
RUN wget https://github.com/wal-g/wal-g/releases/download/v${WALG_VERSION}/wal-g-gp-ubuntu-22.04-amd64 -O  ${BUILD_DESTINATION}/bin/wal-g && \
    chmod +x ${BUILD_DESTINATION}/bin/wal-g 

# Build yproxy
RUN cd ${SRC_DIR} && \
    git clone -b ${YPROXY_VERSION} https://github.com/open-gpdb/yproxy.git && \
    cd ${SRC_DIR}/yproxy && \
    make -j$(nproc) && \
    cp devbin/* ${BUILD_DESTINATION}/bin/

# Build yagp_hooks_collector
RUN cd ${SRC_DIR} && \
    git clone -b ${YAGP_HOOKS_VERSION} https://github.com/open-gpdb/yagp_hooks_collector.git && \
    cd ${SRC_DIR}/yagp_hooks_collector && \
    export PATH=${BUILD_DESTINATION}/bin:${PATH} && \
    make install PG_CONFIG=${BUILD_DESTINATION}/bin/pg_config

# Build PXF
ENV GPHOME=${BUILD_DESTINATION} \
    PYTHONPATH=${BUILD_DESTINATION}/lib/python \
    LD_LIBRARY_PATH=${BUILD_DESTINATION}/lib \
    PATH=${BUILD_DESTINATION}/bin:/usr/local/go/bin:${HOME_DIR}/go/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64 \
    PXF_HOME=/usr/local/pxf-gp6 \
    PXF_BASE=/data1/pxf-base

RUN cd ${SRC_DIR} && \
    git clone -b ${PXF_VERSION}  https://github.com/open-gpdb/pxf.git ${SRC_DIR}/pxf-${PXF_VERSION}_open-gpdb  && \
    cd ${SRC_DIR}/pxf-${PXF_VERSION}_open-gpdb  && \
    make -j$(nproc) && make install


# Create gpdb deb package
RUN mkdir -p ${HOME_DIR}/gpdb-pkg/usr/local && \
    rsync -aH --links ${BUILD_DESTINATION}/ ${HOME_DIR}/gpdb-pkg/usr/local/greenplum-db-${GP_VERSION}/ && \
    mkdir -p ${HOME_DIR}/gpdb-pkg/DEBIAN && \
    printf "Package: greenplum-db-6\nVersion: ${GP_VERSION}\nArchitecture: amd64\nMaintainer: Greenplum Release Engineering <release@greenplum.org>\nInstalled-Size: 89785\nDepends: curl, cgroup-tools, iputils-ping, krb5-multidev, less, libapr1, libbz2-1.0, libcurl4, libcurl3-gnutls, libevent-2.1-7, libreadline8, libxml2, libyaml-0-2, libldap-2.5-0, libzstd1, libcgroup1, libssl3, libpam0g, locales, net-tools, openssh-client, openssh-server, openssl, python2.7, python2.7-dev, python-lockfile, python-paramiko, python-psutil, python-yaml, python-pip, python-behave, python-ldap, python-mock, python-parse, rsync, wget, zlib1g, libmdblocales1 (>= 25~), mdb-locales (>= 25~), libuv1\nSection: database\nDescription: Greenplum Database OSS\n Greenplum Database is an advanced, fully featured, open source data platform.\n It provides powerful and rapid analytics on petabyte scale data volumes.\n Uniquely geared toward big data analytics, GPDB is powered by an advanced optimizer.\n" > ${HOME_DIR}/gpdb-pkg/DEBIAN/control && \
    dpkg-deb --build ${HOME_DIR}/gpdb-pkg ${HOME_DIR}/greenplum-db-6_${GP_VERSION}-1_amd64.deb


# Create pxf deb package 
RUN PXF_DEB_VERSION=$(echo "${PXF_VERSION}" | sed 's/release-//') && \
    mkdir -p /tmp/pxf-gp6-${PXF_DEB_VERSION}/usr/local/pxf-gp6/ /tmp/pxf-gp6-${PXF_DEB_VERSION}/DEBIAN && \
    cp -a ${PXF_HOME}/. /tmp/pxf-gp6-${PXF_DEB_VERSION}/usr/local/pxf-gp6/ && \
    printf "Package: greenplum-pxf-6\nVersion: ${PXF_DEB_VERSION}-1\nSection: database\nPriority: optional\nArchitecture: amd64\nDepends: openjdk-11-jre | java11-runtime, greenplum-db-6, curl, libcurl3-gnutls, libcurl4\nMaintainer: Greenplum Release Engineering <release@greenplum.org>\nDescription: Greenplum PXF 6 OSS\n The Greenplum Platform Extension Framework (PXF) provides parallel,\n high throughput data access and federated queries across heterogeneous\n data sources via built-in connectors for Greenplum Database.\n" > /tmp/pxf-gp6-${PXF_DEB_VERSION}/DEBIAN/control && \
    printf "pxf-gp6 (${PXF_DEB_VERSION}-1) unstable; urgency=medium\n\n  * Initial release of PXF ${PXF_VERSION} for Greenplum 6\n\n -- Greenplum Release Engineering <release@greenplum.org>  $(date -R)\n" > /tmp/pxf-gp6-${PXF_DEB_VERSION}/DEBIAN/changelog && \
    printf "10\n" > /tmp/pxf-gp6-${PXF_DEB_VERSION}/DEBIAN/compat && \
    printf "usr/local/pxf-gp6/* usr/local/pxf-gp6/\n" > /tmp/pxf-gp6-${PXF_DEB_VERSION}/DEBIAN/pxf-gp6.install && \
    printf "#!/usr/bin/make -f\n%%:\n\tdh \$@\n\n" > /tmp/pxf-gp6-${PXF_DEB_VERSION}/DEBIAN/rules && \
    chmod +x /tmp/pxf-gp6-${PXF_DEB_VERSION}/DEBIAN/rules && \
    cd /tmp && \
    dpkg-deb --build pxf-gp6-${PXF_DEB_VERSION} /tmp/pxf-gp6-${PXF_DEB_VERSION}-1_amd64.deb


RUN mkdir -p ${HOME_DIR}/build-artifacts && \
    #
    if [ -f "${HOME_DIR}/greenplum-db-6_${GP_VERSION}-1_amd64.deb" ]; then \
      cp -v "${HOME_DIR}/greenplum-db-6_${GP_VERSION}-1_amd64.deb" "${HOME_DIR}/build-artifacts/"; \
    fi && \
    #
    for f in /tmp/*.deb; do \
      [ -e "$f" ] || continue; \
      cp -v "$f" "${HOME_DIR}/build-artifacts/"; \
    done

CMD ["bash"]