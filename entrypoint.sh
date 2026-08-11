#!/usr/bin/env bash

. /lib.subr

set -euo pipefail

set_homedir /var/db/rabbitmq

create_user

if [[ "$1" == rabbitmq* ]] && [ "$(id -u)" = '0' ]; then
    if [ "$1" = 'rabbitmq-server' ]; then
        change_owner "${RABBITMQ_DATA_DIR}"
        change_owner "/usr/local/etc/rabbitmq"
        change_owner "/var/log/rabbitmq"
    fi

    exec su-exec noroot "$BASH_SOURCE" "$@"
fi

if [ -z "${RABBITMQ_HOME:-}" ]; then
    for RABBITMQ_HOME in /usr/local/lib/rabbitmq_server-*; do
        break
    done
fi

if [ ! -d "${RABBITMQ_HOME}" ]; then
    err "Invalid RABBITMQ_HOME: ${RABBITMQ_HOME}"
fi

export RABBITMQ_HOME

if [ -z "${ERLANG_INSTALL_PATH_PREFIX:-}" ]; then
    for ERLANG_INSTALL_PATH_PREFIX in /usr/local/lib/erlang*; do
        break
    done
fi

if [ ! -d "${ERLANG_INSTALL_PATH_PREFIX}" ]; then
    err "Invalid ERLANG_INSTALL_PATH_PREFIX: ${ERLANG_INSTALL_PATH_PREFIX}"
fi

# require precise OTP version in case multiple erlangs are installed
export PATH="${ERLANG_INSTALL_PATH_PREFIX}/bin:${PATH}"

export RABBITMQ_LOG_BASE="${RABBITMQ_LOG_BASE:-/var/log/rabbitmq}"
export RABBITMQ_PID_FILE="${RABBITMQ_PID_FILE:-/var/run/rabbitmq/rabbitmq.pid}"

if [ -f "/usr/local/etc/rabbitmq/rabbitmq-env.conf" ]; then
    . "/usr/local/etc/rabbitmq/rabbitmq-env.conf"
fi

# Prevent conflicts with amqp_client and rabbit_common applications that
# may be installed in ERL_LIBS.
unset ERL_LIBS

deprecatedEnvVars=(
    RABBITMQ_DEFAULT_PASS_FILE
    RABBITMQ_DEFAULT_USER_FILE
    RABBITMQ_MANAGEMENT_SSL_CACERTFILE
    RABBITMQ_MANAGEMENT_SSL_CERTFILE
    RABBITMQ_MANAGEMENT_SSL_DEPTH
    RABBITMQ_MANAGEMENT_SSL_FAIL_IF_NO_PEER_CERT
    RABBITMQ_MANAGEMENT_SSL_KEYFILE
    RABBITMQ_MANAGEMENT_SSL_VERIFY
    RABBITMQ_SSL_CACERTFILE
    RABBITMQ_SSL_CERTFILE
    RABBITMQ_SSL_DEPTH
    RABBITMQ_SSL_FAIL_IF_NO_PEER_CERT
    RABBITMQ_SSL_KEYFILE
    RABBITMQ_SSL_VERIFY
    RABBITMQ_VM_MEMORY_HIGH_WATERMARK
)
hasOldEnv=
for old in "${deprecatedEnvVars[@]}"; do
    if [ -n "${!old:-}" ]; then
        echo >&2 "error: $old is set but deprecated"
        hasOldEnv=1
    fi
done
if [ -n "$hasOldEnv" ]; then
    err 'error: deprecated environment variables detected'
    err
    err 'Please use a configuration file instead; visit https://www.rabbitmq.com/configure.html to learn more'
    err
    exit 1
fi

# if long and short hostnames are not the same, use long hostnames
if [ -z "${RABBITMQ_USE_LONGNAME:-}" ] && [ "$(hostname)" != "$(hostname -s)" ]; then
    : "${RABBITMQ_USE_LONGNAME:=true}"
fi

exec "$@"
