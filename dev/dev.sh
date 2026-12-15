#!/bin/bash
set -e

# Load workspace specific environment variables.
. /etc/profile.d/00-workspace-env.sh

if [ "${XDEBUG_ENABLE:-Off}" = "On" ]; then
    XDEBUG_QUIET=1 /usr/local/bin/xdebug on
fi

if [ "$#" -eq 0 ] && command -v supervisord >/dev/null 2>&1; then
    # Supervisor reopens the log descriptors; relay through a pipe owned by edge.
    exec > >(cat) 2>&1
fi

exec /launch.sh "$@"
