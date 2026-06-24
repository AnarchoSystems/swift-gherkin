#!/usr/bin/env bash
set -euo pipefail

# Pinned upstream reference to keep testdata updates reproducible.
GHERKIN_TAG="v41.0.0"
UPSTREAM_REPO="https://github.com/cucumber/gherkin.git"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CACHE_DIR="${ROOT_DIR}/.cache/gherkin-upstream"
TARGET_DIR="${ROOT_DIR}/testdata"

if ! command -v git >/dev/null 2>&1; then
  echo "error: git is required" >&2
  exit 1
fi

rm -rf "${CACHE_DIR}"
mkdir -p "$(dirname "${CACHE_DIR}")"

echo "Cloning ${UPSTREAM_REPO} at tag ${GHERKIN_TAG} (sparse checkout)..."
git clone --depth 1 --branch "${GHERKIN_TAG}" --filter=blob:none --sparse "${UPSTREAM_REPO}" "${CACHE_DIR}"

git -C "${CACHE_DIR}" sparse-checkout set --no-cone testdata

if [[ ! -d "${CACHE_DIR}/testdata" ]]; then
  echo "error: upstream testdata folder not found for tag ${GHERKIN_TAG}" >&2
  rm -rf "${CACHE_DIR}"
  exit 1
fi

rm -rf "${TARGET_DIR}"
mkdir -p "${TARGET_DIR}"
cp -R "${CACHE_DIR}/testdata/." "${TARGET_DIR}/"

rm -rf "${CACHE_DIR}"

echo "Refreshed ${TARGET_DIR} from ${UPSTREAM_REPO}@${GHERKIN_TAG}"
