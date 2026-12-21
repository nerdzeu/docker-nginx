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
