#!/usr/bin/env bash
set -euo pipefail

# Build, functionally test, and Trivy-scan php-composer images locally with Podman.
# Usage:
#   ./scripts/build-and-scan.sh                 # Build & verify all versions (8.6 8.5 8.4 8.2 5.6)
#   ./scripts/build-and-scan.sh 8.6 8.5         # Build & verify specific versions
#   PUSH_MANIFEST=1 ./scripts/build-and-scan.sh 8.6  # Multi-arch (amd64 + arm64) manifest build

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE_NAME="${IMAGE_NAME:-localhost/php-composer}"
OUT_DIR="${REPO_ROOT}/.agentoutput"
mkdir -p "${OUT_DIR}"

if [ "$#" -gt 0 ]; then
    VERSIONS=("$@")
else
    VERSIONS=("8.6" "8.5" "8.4" "8.2" "5.6")
fi

PODMAN_SOCK=""
if command -v podman >/dev/null 2>&1; then
    PODMAN_SOCK="$(podman machine inspect --format '{{.ConnectionInfo.PodmanSocket.Path}}' 2>/dev/null || true)"
fi

scan_image() {
    local image="$1"
    local ver="$2"
    local report="${OUT_DIR}/trivy-${ver}.txt"

    if ! command -v trivy >/dev/null 2>&1; then
        echo "  [WARN] trivy not found; skipping CVE scan."
        return 0
    fi

    local trivy_args=(image --image-src podman --scanners vuln --severity UNKNOWN,LOW,MEDIUM,HIGH,CRITICAL)
    if [ -n "${PODMAN_SOCK}" ] && [ -S "${PODMAN_SOCK}" ]; then
        trivy_args+=(--podman-host "${PODMAN_SOCK}")
    fi

    if [ "${ver}" = "5.6" ]; then
        echo "  [INFO] Scanning legacy EOL 5.6 (informational only; Alpine 3.8 is EOL)..."
        trivy "${trivy_args[@]}" "${image}" > "${report}" 2>&1 || true
    else
        echo "  [INFO] Scanning ${image} with Trivy (failing on fixable CVEs)..."
        trivy "${trivy_args[@]}" --ignore-unfixed --exit-code 1 "${image}" > "${report}" 2>&1
    fi
    grep -E 'Target|Total:|alpine' "${report}" | tail -n 10 || true
    echo "  Full report saved to: ${report}"
}

test_image() {
    local image="$1"
    local ver="$2"

    echo "  [TEST] PHP, Composer, Git, and non-root user..."
    podman run --rm "${image}" php -v | head -n 1
    podman run --rm "${image}" composer --version | head -n 1
    podman run --rm "${image}" git --version
    local uid
    uid="$(podman run --rm "${image}" id -u)"
    if [ "${uid}" = "0" ]; then
        echo "  [FAIL] Container is running as root!"
        return 1
    fi
    echo "  [OK] Running as non-root UID ${uid}"

    # Verify /var/www is clean (no leaked Dockerfile)
    if podman run --rm "${image}" test -e /var/www/Dockerfile; then
        echo "  [FAIL] /var/www/Dockerfile leaked into image!"
        return 1
    fi

    # Verify required extensions
    local mods
    mods="$(podman run --rm "${image}" php -m)"
    local required_exts=(intl gd zip bcmath pdo_mysql pdo_pgsql soap redis pcntl mongodb sockets)
    if [ "${ver}" = "5.6" ]; then
        required_exts+=(mcrypt)
    fi

    for ext in "${required_exts[@]}"; do
        if ! printf '%s\n' "${mods}" | grep -qx "${ext}"; then
            echo "  [FAIL] Missing extension: ${ext}"
            return 1
        fi
    done
    echo "  [OK] All required extensions loaded: ${required_exts[*]}"

    # Verify ext-intl full locale formatting (e.g., es_CO)
    local formatted
    formatted="$(podman run --rm "${image}" php -r 'echo (new NumberFormatter("es_CO", NumberFormatter::CURRENCY))->formatCurrency(1234.5, "COP");')"
    echo "  [OK] ext-intl es_CO sample: ${formatted}"

    # Verify Xdebug is disabled by default and loadable on demand for PHP 8.x
    if [ "${ver}" != "5.6" ]; then
        if printf '%s\n' "${mods}" | grep -qi xdebug; then
            echo "  [FAIL] Xdebug should be disabled by default!"
            return 1
        fi
        if ! podman run --rm "${image}" php -dzend_extension=xdebug -m | grep -qi xdebug; then
            echo "  [FAIL] Xdebug runtime opt-in (-dzend_extension=xdebug) failed!"
            return 1
        fi
        echo "  [OK] Xdebug disabled by default & runtime opt-in verified"
    fi
}

for ver in "${VERSIONS[@]}"; do
    echo "============================================================"
    echo "Building PHP ${ver} (${REPO_ROOT}/${ver})"
    echo "============================================================"

    tag="${IMAGE_NAME}:${ver}"

    if [ "${PUSH_MANIFEST:-0}" = "1" ]; then
        podman manifest rm "${tag}" 2>/dev/null || true
        podman manifest create "${tag}"
        podman build --platform linux/amd64,linux/arm64 --manifest "${tag}" "${REPO_ROOT}/${ver}"
        echo "  [OK] Built multi-arch manifest ${tag} (push with: podman manifest push ${tag} docker://docker.io/davidzapata/php-composer:${ver})"
    else
        podman build -t "${tag}" "${REPO_ROOT}/${ver}"
        test_image "${tag}" "${ver}"
        scan_image "${tag}" "${ver}"
    fi
done

echo "============================================================"
echo "Local Image Sizes"
echo "============================================================"
podman images --format "table {{.Repository}}:{{.Tag}}\t{{.Size}}" | grep -E "REPOSITORY|${IMAGE_NAME}" || true
