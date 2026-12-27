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

# The files that are there but private are not served, on any host of the site; the others are
step "conf.d: the private files"
work=$(mktemp -d)
name="nginx-private-$$"
cleanup() {
    docker rm -f "$name" >/dev/null 2>&1 || true
    rm -rf "$work"
}
trap cleanup EXIT
private=(config.json config.json.bak config.json.bak-20261219 config.json~ .config.json.swp composer.lock .gitignore)
for host in www mobile static; do
    mkdir -p "$work/$host.nerdz.eu"
    for file in "${private[@]}" public.txt; do echo "$file" >"$work/$host.nerdz.eu/$file"; done
done
chmod -R a+rX "$work"
docker run -d --name "$name" "${hosts[@]}" -p 127.0.0.1::80 -v "$work:/srv/http:ro" -v "$PWD/conf.d:/etc/nginx/conf.d:ro" "$image" \
    nginx -g "daemon off; load_module /etc/nginx/modules/ngx_http_perl_module.so;" >/dev/null
port=$(docker port "$name" 80/tcp | head -1 | sed 's/.*://')
get() { curl -s --max-time 5 "${@:3}" -H "Host: $1.nerdz.eu" "http://127.0.0.1:$port/$2" || true; }
for _ in $(seq 20); do [[ $(get www public.txt) == public.txt ]] && break; sleep 0.5; done
for host in www mobile; do
    [[ $(get "$host" public.txt) == public.txt ]] || { echo "$host does not serve a public file"; exit 1; }
done
for host in www mobile static; do
    for file in "${private[@]}"; do
        [[ $(get "$host" "$file") != "$file" ]] || { echo "$host serves $file"; exit 1; }
    done
done
echo "ok"

# Dockerfile best practices, without building (images are built only on release)
step "Dockerfile: trivy config"
ci/trivy-config.sh
