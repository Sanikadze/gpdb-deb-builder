#!/usr/bin/env bash
set -euo pipefail

# Default versions
GP_VERSION="6.28.10"
YEZZEY_VERSION="1.8.3-fix"
YPROXY_VERSION="1.6.3"
PXF_VERSION="release-6.10.1"
WALG_VERSION="3.0.7"
YAGP_HOOKS_VERSION="yagp-0.0.2"

# Function to display usage
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Сборка Greenplum Database 6 и компонентов в DEB пакеты

OPTIONS:
    --gp VERSION        Версия Greenplum Database (по умолчанию: ${GP_VERSION})
    --yezzey VERSION    Версия Yezzey (по умолчанию: ${YEZZEY_VERSION})
    --yproxy VERSION    Версия YProxy (по умолчанию: ${YPROXY_VERSION})
    --pxf VERSION       Версия PXF (по умолчанию: ${PXF_VERSION})
    --walg VERSION      Версия WAL-G (по умолчанию: ${WALG_VERSION})
    --yagp-hooks VERSION Версия yagp_hooks_collector (по умолчанию: ${YAGP_HOOKS_VERSION})
    -h, --help          Показать эту справку

ПРИМЕРЫ:
    # Сборка с дефолтными версиями
    $0

    # Сборка с кастомной версией GP
    $0 --gp 6.29.0

    # Сборка с несколькими кастомными версиями
    $0 --gp 6.28.10 --yezzey 1.8.4 --yproxy 1.7.0

    # Сборка всех компонентов с кастомными версиями
    $0 --gp 6.29.0 --yezzey 1.8.4 --yproxy 1.7.0 --pxf release-6.11.0 --walg 3.1.0 --yagp-hooks yagp-0.0.2
EOF
    exit 0
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --gp)
            GP_VERSION="$2"
            shift 2
            ;;
        --yezzey)
            YEZZEY_VERSION="$2"
            shift 2
            ;;
        --yproxy)
            YPROXY_VERSION="$2"
            shift 2
            ;;
        --pxf)
            PXF_VERSION="$2"
            shift 2
            ;;
        --walg)
            WALG_VERSION="$2"
            shift 2
            ;;
        --yagp-hooks)
            YAGP_HOOKS_VERSION="$2"
            shift 2
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo "Ошибка: Неизвестный параметр: $1"
            echo "Используйте --help для справки"
            exit 1
            ;;
    esac
done

# Image names
BASE_IMAGE_TAG="build_gp_ubu_22.04"
BUILD_IMAGE_TAG="build_gp_${GP_VERSION}_ubu_22.04:one"

# Paths
REPO_DIR="$(pwd)/gpdb-devops"
BUILD22_DIR="${REPO_DIR}/images/docker/gpdb/build/22.04"
TMP_BUILD_DIR="$(pwd)"
OUT_DIR="$(pwd)/out"
DEB_NAME="greenplum-db-6_${GP_VERSION}-1_amd64.deb"
DEB_OUT_PATH="${OUT_DIR}/${DEB_NAME}"

mkdir -p "${OUT_DIR}"
mkdir -p "${TMP_BUILD_DIR}"

echo "GP_VERSION=${GP_VERSION}, YEZZEY_VERSION=${YEZZEY_VERSION}, YPROXY_VERSION=${YPROXY_VERSION}, PXF_VERSION=${PXF_VERSION}, WALG_VERSION=${WALG_VERSION}, YAGP_HOOKS_VERSION=${YAGP_HOOKS_VERSION}"
echo "Repo dir: ${REPO_DIR}"
echo "Output dir: ${OUT_DIR}"

# 1) clone gpdb-devops if not exists
if [ ! -d "${REPO_DIR}" ]; then
  echo "Cloning gpdb-devops into ${REPO_DIR}..."
  git clone https://github.com/open-gpdb/gpdb-devops.git "${REPO_DIR}"
else
  echo "gpdb-devops already exists in ${REPO_DIR}, skipping clone."
fi

# 2) build base image from images/docker/gpdb/build/22.04
if [ ! -d "${BUILD22_DIR}" ]; then
  echo "Error: expected directory ${BUILD22_DIR} not found. Exiting."
  exit 1
fi

echo "Building base image ${BASE_IMAGE_TAG} from ${BUILD22_DIR} ..."
docker build \
  --build-arg GP_VERSION="${GP_VERSION}" \
  --build-arg YEZZEY_VERSION="${YEZZEY_VERSION}" \
  -t "${BASE_IMAGE_TAG}" "${BUILD22_DIR}"


echo "Building GP DEB image ${BUILD_IMAGE_TAG} from ${TMP_BUILD_DIR} ..."
docker build \
  --build-arg GP_VERSION="${GP_VERSION}" \
  --build-arg YEZZEY_VERSION="${YEZZEY_VERSION}" \
  --build-arg YPROXY_VERSION="${YPROXY_VERSION}" \
  --build-arg PXF_VERSION="${PXF_VERSION}" \
  --build-arg WALG_VERSION="${WALG_VERSION}" \
  --build-arg YAGP_HOOKS_VERSION="${YAGP_HOOKS_VERSION}" \
  -t "${BUILD_IMAGE_TAG}" "${TMP_BUILD_DIR}"