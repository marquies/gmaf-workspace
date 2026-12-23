#!/usr/bin/env bash
# Brings everything up to date in one go:
#   1. git pull --ff-only in the workspace itself (new tasks, new repos.txt entries)
#   2. clone any repo the manifest lists that is not cloned yet
#   3. update every cloned repo (update-repos.sh): move it to the manifest's
#      semester branch where that applies, then git pull --ff-only
# Keeps going when one repo fails and exits 1 at the end if any did.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Everything runs from main, so bash has read the whole file before step 1
# can replace it on disk. Steps 2 and 3 start the freshly pulled scripts.
main() {
    local root status=0
    root="$(cd "${SCRIPT_DIR}/.." && pwd)"

    echo "== gmaf-workspace"
    if ! git -C "${root}" rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1; then
        echo "   no upstream branch, skipping (not on a tracking branch)"
    elif ! git -C "${root}" pull --ff-only; then
        echo "   !! could not update the workspace; continuing with the current scripts"
        status=1
    fi

    echo ""
    bash "${SCRIPT_DIR}/clone-all.sh" || status=1

    echo ""
    bash "${SCRIPT_DIR}/update-repos.sh" || status=1

    echo ""
    if [ "${status}" -eq 0 ]; then
        echo "Everything is up to date."
    else
        echo "Some updates failed, see the '!!' lines above."
        echo "Usually local commits or changes are in the way: 'mise run status' shows them."
    fi
    return "${status}"
}

main "$@"
exit $?
