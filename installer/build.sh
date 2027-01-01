#!/bin/bash
# Runs a command in the container the setup is built in (Dockerfile), as this user, with its caches in ~/.cache/sg1-setup:  installer/build.sh COMMAND...
# installer/package.sh makes the packages with it.
set -e
here=$(cd "$(dirname "$0")/.." && pwd)
cache="${SG1_SETUP_CACHE:-$HOME/.cache/sg1-setup}"
mkdir -p "$cache"/{home,cargo,xwin}
docker image inspect sg1-setup >/dev/null 2>&1 || docker build -t sg1-setup "$here/installer"
exec docker run --rm -i -u "$(id -u):$(id -g)" --network "${SG1_NET:-bridge}" -v "$here:$here" -v "$cache:$cache" -w "$here/installer" \
	-e HOME="$cache/home" -e CARGO_HOME="$cache/cargo" -e XWIN_CACHE_DIR="$cache/xwin" -e XWIN_ACCEPT_LICENSE=1 -e APPIMAGE_EXTRACT_AND_RUN=1 ${SG1_ENV} sg1-setup "$@"
