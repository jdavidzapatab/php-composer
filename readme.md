## Container Images for PHP and Composer

This repository provides lightweight, hardened multi-architecture (`linux/amd64` and `linux/arm64`) container images for PHP and Composer (`davidzapata/php-composer`).

### Available PHP Versions
- **8.6** (`latest`) — Active support until Dec 2028 (security until Dec 2030)
- **8.5** — Active support until Dec 2027 (security until Dec 2029)
- **8.4** — Active support until Dec 2026 (security until Dec 2028)
- **8.2** — Security fixes only (EOL Dec 31, 2026)
- **5.6** — Legacy support (includes `mcrypt` and Composer `2.2`). **Warning:** PHP 5.6 and Alpine 3.8 are End-of-Life; provided strictly for legacy maintenance, not new workloads.

### Included Tools & Extensions
- **Composer**: `2.x` for PHP 8.x (`2.2` for PHP 5.6)
- **Git**: Included for Composer VCS repositories and `--prefer-source`
- **PHP Extensions (active by default)**: `intl` (with full ICU locale data), `gd`, `zip`, `bcmath`, `pdo_mysql`, `pdo_pgsql`, `soap`, `redis`, `pcntl`, `mongodb`, `sockets` (plus `mcrypt` on PHP 5.6)
- **Xdebug** (PHP 8.x): Installed, **disabled by default** for faster Composer runs and minimal production attack surface (see [Enabling Xdebug](#enabling-xdebug) below)
- **Non-root user**: Runs as `nonroot` (UID/GID `65532`)

---

## Why Multi-Stage Alpine? (Security & Architecture Decision)

Previously, PHP 8.x images were based on Docker Hardened Images (`dhi.io/php:<ver>-dev`, Debian). We migrated to a **two-stage Alpine build** (`docker.io/library/php:<ver>-cli-alpine` builder → clean `docker.io/library/alpine:3.24` runtime) in favor of security, portability, and image size:

- **Minimal CVE & Attack Surface**: Using a clean `alpine:3.24` runtime stage with `apk upgrade` and only `scanelf`-discovered shared libraries reduces installed OS packages by ~60%+ and eliminates compilers, C headers, `/usr/src/php.tar.xz`, `php-cgi`, and `phpdbg` from the final image—achieving **0 fixable CVEs** in Trivy scans on actively supported versions.
- **~83% Smaller Footprint**: Final images drop from ~786 MB (Debian `-dev`) down to **124–131 MB** even with `ext-intl` (full ICU data) and `git` included (and legacy `5.6` drops from 117 MB to **87.6 MB**).
- **No Registry Lock-In / Podman-First**: Works out of the box with rootless **Podman** (and Docker) without requiring proprietary `dhi.io` authentication or Personal Access Tokens.
- **True `amd64` + `arm64` Parity**: Runtime shared library dependencies and extension directories are discovered automatically at build time with zero architecture-specific workarounds.

### Migration Notes (for existing users of the previous Debian-based images)
If you extend `davidzapata/php-composer` in a downstream `Dockerfile` or automation script:
- **Package manager**: Use `apk add --no-cache <pkg>` instead of `apt-get`.
- **Shell**: Default shell is `/bin/sh` (BusyBox `ash`), not `bash`.
- **PHP config directory**: Standard `/usr/local/etc/php/conf.d/` (instead of `/opt/php-8.x/etc/php/conf.d/`).
- **C library**: Alpine uses `musl` instead of `glibc` (pure PHP/Composer projects are unaffected, and `gnu-libiconv-libs` + `icu-data-full` are included; pre-compiled glibc-only third-party binaries require musl builds).
- **Port**: Exposed port is `8000` (unprivileged port compatible with rootless Podman and `USER nonroot`).

---

## Pull from Docker Hub

```bash
podman pull docker.io/davidzapata/php-composer:8.6
podman pull docker.io/davidzapata/php-composer:8.5
podman pull docker.io/davidzapata/php-composer:8.4
podman pull docker.io/davidzapata/php-composer:8.2
podman pull docker.io/davidzapata/php-composer:5.6
podman pull docker.io/davidzapata/php-composer:latest
```

---

## Usage (Podman & Docker)

> **Rootless Podman tip:** Pass `--userns=keep-id` when mounting your project directory so Composer can write `vendor/` and `composer.lock` with your host user permissions.

### Running Composer
```bash
# PHP 8.6 (latest) with Podman
podman run --rm --userns=keep-id -v "$(pwd):/var/www" docker.io/davidzapata/php-composer:8.6 composer install

# PHP 5.6 (legacy)
podman run --rm --userns=keep-id -v "$(pwd):/var/www" docker.io/davidzapata/php-composer:5.6 composer install
```

### Creating a Laravel Project
```bash
podman run --rm --userns=keep-id -v "$(pwd):/var/www" docker.io/davidzapata/php-composer:8.6 \
  composer create-project --prefer-dist laravel/laravel blog
```

### Running the PHP Built-in Server
```bash
podman run --rm --userns=keep-id -p 8000:8000 -v "$(pwd):/var/www" docker.io/davidzapata/php-composer:8.6 \
  php -S 0.0.0.0:8000 -t public
```

### Enabling Xdebug
Xdebug is compiled and installed in all PHP 8.x images, but disabled by default (`docker-php-ext-xdebug.ini.disabled`) so Composer runs at full speed.

- **One-off runtime opt-in (works as `nonroot`):**
  ```bash
  podman run --rm --userns=keep-id -v "$(pwd):/var/www" docker.io/davidzapata/php-composer:8.6 \
    php -dzend_extension=xdebug -dxdebug.mode=debug vendor/bin/phpunit
  ```
- **Enabled permanently in a derived image:**
  ```dockerfile
  FROM docker.io/davidzapata/php-composer:8.6
  USER root
  RUN mv /usr/local/etc/php/conf.d/docker-php-ext-xdebug.ini.disabled \
         /usr/local/etc/php/conf.d/docker-php-ext-xdebug.ini
  USER nonroot
  ```

---

## Local Build & CVE Scanning with Podman

### Quick Build, Functional Test, and Trivy Scan
Use the included helper script to build locally with Podman, verify PHP/Composer/Git/extensions/Xdebug opt-in, report image sizes, and scan for CVEs with [Trivy](https://trivy.dev/):

```bash
# Build, test, and scan all PHP versions
./scripts/build-and-scan.sh

# Build, test, and scan specific versions
./scripts/build-and-scan.sh 8.6 8.5
```

### Manual Local Build & Trivy Scan
```bash
# Build locally for your host architecture
podman build -t localhost/php-composer:8.6 8.6/

# Scan the local Podman image with Trivy
PODMAN_SOCK="$(podman machine inspect --format '{{.ConnectionInfo.PodmanSocket.Path}}')"
trivy image --image-src podman --podman-host "$PODMAN_SOCK" --ignore-unfixed localhost/php-composer:8.6
```

### Multi-Architecture Build & Push (`linux/amd64` + `linux/arm64`)
```bash
podman login docker.io

# Example for PHP 8.6
podman manifest create davidzapata/php-composer:8.6
podman build --platform linux/amd64,linux/arm64 --manifest davidzapata/php-composer:8.6 8.6/
podman manifest push davidzapata/php-composer:8.6 docker://docker.io/davidzapata/php-composer:8.6
podman manifest push davidzapata/php-composer:8.6 docker://docker.io/davidzapata/php-composer:latest
```

---

## GitHub Actions CI/CD

The workflow in [`.github/workflows/docker-publish.yml`](.github/workflows/docker-publish.yml) runs on pushes to `main`, pull requests, and manual triggers:
1. Builds each PHP version (`5.6`, `8.2`, `8.4`, `8.5`, `8.6`).
2. Runs functional checks (`php -v`, `composer --version`, `git --version`, non-root user, all required extensions, `ext-intl` locale test, and Xdebug disabled/opt-in check).
3. Scans each image with **Trivy** (`ignore-unfixed: true`, blocking pushes on fixable vulnerabilities for supported `8.x` versions).
4. Publishes multi-platform images (`linux/amd64`, `linux/arm64`) with SBOM and SLSA provenance to Docker Hub.

### Required Repository Secrets
- `DOCKERHUB_USERNAME`: Docker Hub username
- `DOCKERHUB_TOKEN`: Docker Hub Personal Access Token (PAT) with push permissions

---

## Using as a Base Image

```dockerfile
FROM docker.io/davidzapata/php-composer:8.6

# Install additional Alpine packages if needed:
# USER root
# RUN apk add --no-cache <package>
# USER nonroot
```
