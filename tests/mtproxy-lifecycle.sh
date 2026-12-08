#!/usr/bin/env bash

set -euo pipefail

IMAGE="${1:?Usage: $0 IMAGE}"

TEST_ID="${GITHUB_RUN_ID:-$$}-${GITHUB_RUN_ATTEMPT:-1}"

CONTAINER="mtproxy-lifecycle-${TEST_ID}"
NETWORK="mtproxy-test-${TEST_ID}"

TMP_DIR="$(mktemp -d)"

STATS_PORT=8888
CLIENT_PORT=2398

STATIC_RUNTIME_TEST="${STATIC_RUNTIME_TEST:-false}"
DNS_CONTAINER="${CONTAINER}-dns"
BACKEND_HOST="127.0.0.1"

if [[ "$STATIC_RUNTIME_TEST" == "true" ]]; then
    BACKEND_HOST="backend.test"
fi

EXPECTED_COMMIT="$(jq -er \
    '.applications["mtproxy"].commit' \
    versions.json)"

die() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

cleanup() {
    local rc=$?

    if [[ "$rc" -ne 0 ]]; then
        echo "===== CONTAINER DIAGNOSTICS ====="
        docker logs --tail 100 "$CONTAINER" 2>&1 || true
        docker inspect \
            --format '{{json .State}}' \
            "$CONTAINER" 2>/dev/null || true
    fi

    docker rm -f "$CONTAINER" >/dev/null 2>&1 || true
    docker rm -f "$DNS_CONTAINER" >/dev/null 2>&1 || true
    docker network rm "$NETWORK" >/dev/null 2>&1 || true

    rm -rf -- "$TMP_DIR"
}

trap cleanup EXIT

echo "===== PREPARE TEST CONFIGURATION ====="

openssl rand 128 > "$TMP_DIR/proxy-secret"

CLIENT_SECRET="$(openssl rand -hex 16)"

cat > "$TMP_DIR/proxy-multi.conf" <<CONFIG
min_connections 1;
max_connections 1;
default 1;
proxy_for 1 ${BACKEND_HOST}:19999;
CONFIG

chmod 0755 "$TMP_DIR"

chmod 0444 \
    "$TMP_DIR/proxy-secret" \
    "$TMP_DIR/proxy-multi.conf"

echo "PASS: Test configuration"

echo "===== CREATE ISOLATED NETWORK ====="

docker network create \
    --driver bridge \
    --internal \
    "$NETWORK" >/dev/null

echo "PASS: Isolated network"

if [[ "$STATIC_RUNTIME_TEST" == "true" ]]; then
    DNS_IMAGE="$(jq -er '.images.debian | .repository + ":" + .tag + "@" + .digest' versions.json)"

    docker run --detach \
        --name "$DNS_CONTAINER" \
        --network "$NETWORK" \
        --network-alias "$BACKEND_HOST" \
        --read-only \
        --cap-drop=ALL \
        --user 65532:65532 \
        --security-opt=no-new-privileges:true \
        "$DNS_IMAGE" sleep 300 >/dev/null
fi

echo "===== CONTAINER STARTUP ====="

docker run \
    --detach \
    --name "$CONTAINER" \
    --network "$NETWORK" \
    --read-only \
    --cap-drop=ALL \
    --security-opt=no-new-privileges:true \
    --user 65532:65532 \
    --mount "type=bind,source=${TMP_DIR},target=/etc/mtproxy,readonly" \
    "$IMAGE" \
    -p "$STATS_PORT" \
    -H "$CLIENT_PORT" \
    -S "$CLIENT_SECRET" \
    -M 0 \
    --http-stats \
    --aes-pwd /etc/mtproxy/proxy-secret \
    /etc/mtproxy/proxy-multi.conf

get_pid() {
    docker inspect \
        --format '{{.State.Pid}}' \
        "$CONTAINER"
}

wait_for_stats() {
    local pid

    for ((i = 1; i <= 30; i++)); do

        [[ "$(docker inspect \
            --format '{{.State.Running}}' \
            "$CONTAINER")" == "true" ]] ||
            die "Container stopped unexpectedly"

        pid="$(get_pid)"

        if sudo nsenter \
            --target "$pid" \
            --net \
            -- curl \
                --noproxy '*' \
                --fail \
                --silent \
                --max-time 1 \
                "http://127.0.0.1:${STATS_PORT}/stats" \
                > "$TMP_DIR/stats.txt" 2>/dev/null
        then
            if grep -q '^version[[:space:]]' \
                "$TMP_DIR/stats.txt"; then
                return 0
            fi
        fi

        sleep 1
    done

    die "Statistics endpoint is not available"
}

verify_running() {

    echo "===== STATISTICS ENDPOINT ====="

    wait_for_stats

    grep '^version[[:space:]]' "$TMP_DIR/stats.txt"

    grep '^version[[:space:]]' "$TMP_DIR/stats.txt" |
        grep -F "$EXPECTED_COMMIT" >/dev/null ||
        die "Unexpected upstream commit"

    awk -F '\t' '
        $1 == "config_auth_clusters" && $2 == 1 { ok = 1 }
        END { exit !ok }
    ' "$TMP_DIR/stats.txt" ||
        die "Test configuration not loaded"

    echo "PASS: Statistics endpoint"

    echo "===== RUNTIME SECURITY ====="

    PID="$(get_pid)"

    sudo cat "/proc/${PID}/status" > "$TMP_DIR/process-status"

    grep -E \
        '^(Uid|Gid|CapInh|CapPrm|CapEff|CapBnd|CapAmb|NoNewPrivs|Seccomp):' \
        "$TMP_DIR/process-status"

    awk '
        /^Uid:/ && $2 == 65532 && $3 == 65532 &&
                  $4 == 65532 && $5 == 65532 { uid = 1 }

        /^Gid:/ && $2 == 65532 && $3 == 65532 &&
                  $4 == 65532 && $5 == 65532 { gid = 1 }

        /^CapEff:/ && $2 ~ /^0+$/ { capeff = 1 }
        /^CapPrm:/ && $2 ~ /^0+$/ { capprm = 1 }
        /^CapBnd:/ && $2 ~ /^0+$/ { capbnd = 1 }
        /^CapInh:/ && $2 ~ /^0+$/ { capinh = 1 }
        /^CapAmb:/ && $2 ~ /^0+$/ { capamb = 1 }

        /^NoNewPrivs:/ && $2 == 1 { nnp = 1 }
        /^Seccomp:/ && $2 == 2 { seccomp = 1 }

        END {
            exit !(uid && gid && capeff && capprm &&
                   capbnd && capinh && capamb && nnp && seccomp)
        }
    ' "$TMP_DIR/process-status" ||
        die "Runtime security requirements not satisfied"

    test "$(docker inspect \
        --format '{{.HostConfig.ReadonlyRootfs}}' \
        "$CONTAINER")" = "true" ||
        die "Root filesystem is writable"

    echo "PASS: Runtime security"

    if [[ "$STATIC_RUNTIME_TEST" == "true" ]]; then
        echo "===== STATIC RUNTIME MEMORY MAP ====="

        sudo cat "/proc/${PID}/maps" > "$TMP_DIR/process-maps"

        cat "$TMP_DIR/process-maps"

        if grep -E '/[^[:space:]]*\.so(\.[^[:space:]]*)?([[:space:]]|$)' "$TMP_DIR/process-maps"; then
            die "Unexpected shared library loaded"
        fi

        echo "PASS: No shared libraries mapped"
        echo "PASS: DNS backend configuration loaded"
    fi

    echo "===== CLIENT LISTENER ====="

    LISTENER="$(sudo nsenter \
        --target "$PID" \
        --net \
        -- ss -H -ltn "sport = :${CLIENT_PORT}")"

    test -n "$LISTENER" ||
        die "Client port is not listening"

    printf '%s\n' "$LISTENER"

    echo "PASS: Client listener"
}

verify_shutdown() {

    echo "===== GRACEFUL SHUTDOWN ====="

    START_MS="$(date +%s%3N)"

    docker stop --time 10 "$CONTAINER" >/dev/null

    END_MS="$(date +%s%3N)"

    EXIT_CODE="$(docker inspect \
        --format '{{.State.ExitCode}}' \
        "$CONTAINER")"

    printf 'Shutdown time: %s ms\n' \
        "$((END_MS - START_MS))"

    printf 'Exit code: %s\n' "$EXIT_CODE"

    test "$EXIT_CODE" -eq 0 ||
        die "Unexpected shutdown exit code"

    echo "PASS: Graceful shutdown"
}

verify_running

verify_shutdown

echo "===== CONTAINER RESTART ====="

docker start "$CONTAINER" >/dev/null

verify_running

echo "PASS: Container restart"

verify_shutdown

echo "===== LIFECYCLE TEST RESULT ====="
echo "PASS"
