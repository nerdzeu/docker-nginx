#!/usr/bin/env bash
# The checks the CI runs, also runnable locally (needs Docker). Exits non-zero on the first failure.
#
#   ci/check.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

step() { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }

step "Dockerfile: hadolint (errors)"
docker run --rm -i hadolint/hadolint:v2.17.0 hadolint --failure-threshold error - < Dockerfile
echo "ok"

# the nginx of the image this Dockerfile builds on
image=$(awk 'toupper($1) == "FROM" { print $2; exit }' Dockerfile)

# As nerdzeu/docker runs it: conf.d mounted, the perl module loaded (perl_set).
# nginx resolves the upstreams when it loads the configuration: the services of
# docker-compose.yml, mapped to localhost here.
step "conf.d: nginx -t ($image)"
hosts=()
for service in php api media camo apidoc; do
    hosts+=(--add-host "$service:127.0.0.1")
done
docker run --rm "${hosts[@]}" -v "$PWD/conf.d:/etc/nginx/conf.d:ro" "$image" \
    nginx -t -g "load_module /etc/nginx/modules/ngx_http_perl_module.so;"

# Dockerfile best practices, without building (images are built only on release)
step "Dockerfile: trivy config"
ci/trivy-config.sh
