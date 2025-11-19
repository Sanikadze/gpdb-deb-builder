# Building Greenplum Database 6 into DEB Packages

A project for automated building of Greenplum Database 6 (open-gpdb) and related components into DEB packages for Ubuntu 22.04.

## Description

This project builds the following components::

- **Greenplum Database 6** - the main DBMS
- **Yezzey** - an extension for working with object storage
- **YProxy** - пa proxy for interacting with Yandex Cloud Object Storage
- **PXF (Platform Extension Framework)** - a framework for federated queries
- **WAL-G** - a tool for backup and recovery

## Quick Start

### Help

```bash
./build_opengpdb6_deb.sh --help
```

### Build with default versions

```bash
./build_opengpdb6_deb.sh
```

Default versions::
- `--gp`: `6.28.10` (Greenplum Database)
- `--yezzey`: `1.8.3-fix` (Yezzey)
- `--yproxy`: `1.6.3` (YProxy)
- `--pxf`: `release-6.10.1` (PXF)
- `--walg`: `3.0.7` (WAL-G)
- `--yagp-hooks`: `yagp-0.0.2` (yagp_hooks_collector)

### Build with custom versions

```bash
./build_opengpdb6_deb.sh [OPTIONS]
```

#### Examples:

Build a specific Greenplum version:
```bash
./build_opengpdb6_deb.sh --gp 6.29.0
```

Order of flags does not matter::
```bash
./build_opengpdb6_deb.sh --walg 3.1.0 --gp 6.29.0 --pxf release-6.11.0
```

## Готовые пакеты

After a successful build, the `./out/` directory will contain:

- `greenplum-db-6_${GP_VERSION}-1_amd64.deb` - main GPDB package
- `pxf-gp6-${PXF_VERSION}-1_amd64.deb` - PXF package


## Build Configuration

### GPDB build options

The following build options are set in the Dockerfile:

```
--with-perl
--with-python
--with-libxml
--enable-mapreduce
--with-gssapi
--with-extra-version=-oss
--with-ldap
--with-pam
--with-openssl
--disable-pxf
--enable-ic-proxy
--with-zstd
--with-ossp-uuid
--enable-orafce
--enable-orca
--with-pythonsrc-ext
--with-uuid=e2fs
```

### Additional components

- **Yezzey**: built as a contrib module in `gpcontrib/yezzey`
- **YProxy**: built from a separate repository, binaries copied to `$GPHOME/bin/`
- **WAL-G**: prebuilt Ubuntu 22.04 binary downloaded from GitHub releases
- **PXF**: built from source using Maven and Java 11

## Environment Variables in the Image

```bash
GPHOME=/usr/local/greenplum-db-${GP_VERSION}
PXF_HOME=/usr/local/pxf-gp6
JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64
```

## Размещение компонентов

После установки:
- Greenplum: `/usr/local/greenplum-db-${GP_VERSION}/`
- Symlink: `/usr/local/greenplum-db -> /usr/local/greenplum-db-${GP_VERSION}`
- PXF: `/usr/local/pxf-gp6/`
- WAL-G: `/usr/local/greenplum-db-${GP_VERSION}/bin/wal-g`
- YProxy: `/usr/local/greenplum-db-${GP_VERSION}/bin/yproxy*`


# Ссылки

- [Greenplum Database](https://github.com/greenplum-db/gpdb)
- [Open GPDB](https://github.com/open-gpdb/gpdb)
- [Yezzey](https://github.com/open-gpdb/yezzey)
- [YProxy](https://github.com/open-gpdb/yproxy)
- [PXF](https://github.com/greenplum-db/pxf)
- [WAL-G](https://github.com/wal-g/wal-g)
- [yagp_hooks_collector](https://github.com/open-gpdb/yagp_hooks_collector)

