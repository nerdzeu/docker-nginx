#!/usr/bin/env bash
# The test of a built image, before the release pushes it. Also runnable locally:
#
#   docker build -t docker-nginx-local . && ci/image-test.sh docker-nginx-local
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
image=${1:?usage: ci/image-test.sh IMAGE}

step() { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }

# As nerdzeu/docker runs it: conf.d mounted, the perl module loaded; the upstreams
# (the services of docker-compose.yml) mapped to localhost.
step "conf.d: nginx -t, and the nerdz group ($image)"
hosts=()
for service in php api media camo apidoc; do
    hosts+=(--add-host "$service:127.0.0.1")
done
docker run --rm "${hosts[@]}" -v "$PWD/conf.d:/etc/nginx/conf.d:ro" "$image" sh -euc '
nginx -t -g "load_module /etc/nginx/modules/ngx_http_perl_module.so;"
id -nG nginx | grep -qw nerdz || { echo "nginx is not in the nerdz group"; exit 1; }
'
echo "ok"

# A service recreated with a new address is reached without restarting nginx (upstreams.conf):
# in a Docker network, as in docker-compose.yml, api answers "one" at 172.30.99.10, then is
# recreated at 172.30.99.20 answering "two". The other services don't exist: nginx starts anyway.
step "upstreams: a recreated service is followed, without a restart ($image)"
net="nginx-test-$$"
work=$(mktemp -d)
cleanup() {
    docker rm -f "$net-nginx" "$net-api" >/dev/null 2>&1 || true
    docker network rm "$net" >/dev/null 2>&1 || true
    rm -rf "$work"
}
trap cleanup EXIT
docker network create --subnet 172.30.99.0/24 "$net" >/dev/null
backend() { # name answer ip
    mkdir -p "$work/$2"
    printf 'server { listen 8080; location / { default_type text/plain; return 200 "%s"; } }\n' "$2" >"$work/$2/backend.conf"
    docker run -d --name "$net-$1" --network "$net" --network-alias "$1" --ip "$3" \
        -v "$work/$2:/etc/nginx/conf.d:ro" "$image" >/dev/null
}
backend api one 172.30.99.10
docker run -d --name "$net-nginx" --network "$net" -p 127.0.0.1::80 \
    -v "$PWD/conf.d:/etc/nginx/conf.d:ro" "$image" \
    nginx -g 'daemon off; load_module /etc/nginx/modules/ngx_http_perl_module.so;' >/dev/null
port=$(docker port "$net-nginx" 80/tcp | head -1 | sed 's/.*://')
api() { curl -s --max-time 5 -H 'Host: api.nerdz.eu' "http://127.0.0.1:$port/v1/me" || true; }
expect() { # answer seconds
    local got=""
    for _ in $(seq "$2"); do
        got=$(api)
        [[ $got == "$1" ]] && return 0
        sleep 1
    done
    echo "api answered '$got', not '$1'"
    docker logs --tail 20 "$net-nginx"
    exit 1
}
expect one 10
docker rm -f "$net-api" >/dev/null
backend api two 172.30.99.20
# the answer of the DNS lasts 10 s (valid=10s)
expect two 30
echo "ok"
