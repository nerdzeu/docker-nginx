# nerdzeu/docker-nginx

This repo is part of the docker environment for nerdz (`nerdzeu/docker`): nginx with the perl
module, and its configuration (`conf.d`, mounted by nerdzeu/docker).

## Checks

- `ci/check.sh`, on every pull request: hadolint and `trivy config` (the Dockerfile, not built), and `nginx -t` on conf.d in the base image.
- `ci/image-test.sh IMAGE`: `nginx -t` on conf.d in the built image, and nginx in the nerdz group.
- `ci/scan.sh IMAGE`: trivy, the image's vulnerabilities; fails on a CRITICAL one that has a fix.

All need Docker and run locally too. `.trivyignore` lists the accepted findings, each with its reason.

## Release

Push a tag `vX.Y.Z`: the Release workflow builds the image (with the latest base image and Debian's
updates), runs `ci/image-test.sh` and `ci/scan.sh`, then pushes `nerdzeu/docker-nginx:X.Y.Z` and `latest`.
It refuses a version already on Docker Hub. Then bump the tag in nerdzeu/docker's `docker-compose.yml`.
