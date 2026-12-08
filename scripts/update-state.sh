#!/usr/bin/env bash
set -euo pipefail

MODE="${1:?Usage: $0 publish|security}"
BASELINE=locks/mtproxy/published
mkdir -p "$BASELINE" security

case "$MODE" in
    publish)
        cp artifacts/build.fingerprint artifacts/build-inputs.sha256 "$BASELINE/"
        cp artifacts/build-info/build-packages.lock "$BASELINE/"
        cp artifacts/security/runtime-packages.lock artifacts/security/static-packages.lock "$BASELINE/"
        cp artifacts/published/mtproxy.digest artifacts/published/release.json "$BASELINE/"
        cp artifacts/release/sources.lock "$BASELINE/"
        cp artifacts/versions.json versions.json
        ;;
    security)
        test -s "$BASELINE/release.json"
        cmp artifacts/security/runtime-packages.lock "$BASELINE/runtime-packages.lock"
        cmp artifacts/security/static-packages.lock "$BASELINE/static-packages.lock"
        ;;
    *) echo "Invalid mode: $MODE" >&2; exit 1;;
esac
# The scan was performed on exactly the image that the release identifies.
# The publish job restores a verified image and the security job pulls by digest.
EXPECTED="$(jq -er '.image_id' "$BASELINE/release.json")"
ACTUAL="$(jq -er '.image_id' artifacts/security/summary.json)"
test "$EXPECTED" = "$ACTUAL"
REF="$(jq -er '.image_ref' "$BASELINE/release.json")"
PIN="${REF%:*}@$(cat "$BASELINE/mtproxy.digest")"
jq --arg pin "$PIN" '.image_ref = $pin' artifacts/security/summary.json > security/summary.json
jq --arg pin "$PIN" '.summary.image_ref = $pin' artifacts/security/cve.json > security/cve.json
if [[ "$MODE" == publish ]]; then
    python3 scripts/update-readme.py --artifacts artifacts --run-id "$GITHUB_RUN_ID"
else
    python3 scripts/update-readme.py
fi

if [[ "${GITHUB_EVENT_NAME:-}" == schedule ]]; then
    jq -n --argjson checked_at "$(date -u +%s)" \
        --arg run_id "$GITHUB_RUN_ID" '{checked_at: $checked_at, run_id: $run_id}' \
        > locks/mtproxy/last-check.json
fi

git add versions.json locks/mtproxy security README.md docs/build.md docs/sources.md
if git diff --cached --quiet; then
    echo "No state changes"
    exit 0
fi
# Never force-push, and never overwrite concurrent user edits.
git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
git commit -m "ci: update MTProxy ${MODE} state"
git push origin HEAD:main
