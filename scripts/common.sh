#!/usr/bin/env bash
# Shared helpers for the gmaf-workspace scripts.
set -euo pipefail

WORKSPACE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# mise.toml sets these; mise.maintainer.toml points them at the private repos.
# The fallbacks keep the scripts working when run outside mise.
REPOS_FILE="${GMAF_MANIFEST:-${WORKSPACE_ROOT}/repos.txt}"
REPOS_DIR="${GMAF_REPOS_DIR:-${WORKSPACE_ROOT}/repos}"
UI_REPO="${GMAF_UI_REPO:-gmaf-mvr-ui-public}"

# Reads repos.txt and emits "name|url|kind|branch|description" lines,
# skipping blank lines and comments.
iter_repos() {
    grep -vE '^\s*(#|$)' "${REPOS_FILE}"
}

# A Python 3 interpreter: the first that actually runs. Outside mise, the
# python/python3 on a Windows PATH is often the Microsoft Store stub, which
# exits non-zero instead of running anything.
if [ -z "${PYTHON:-}" ]; then
    for candidate in python python3; do
        if "${candidate}" -c 'import sys; sys.exit(sys.version_info[0] != 3)' >/dev/null 2>&1; then
            PYTHON="${candidate}"
            break
        fi
    done
    PYTHON="${PYTHON:-python3}"
fi

# Keeps local tool state out of a checkout's git status without touching its
# tracked .gitignore: adds each pattern to .git/info/exclude once.
LOCAL_STATE_PATTERNS=(".desloppify/")
exclude_local_state() {
    local exclude pattern
    exclude="$(git -C "$1" rev-parse --git-path info/exclude)" || return 0
    case "${exclude}" in /*|?:*) ;; *) exclude="$1/${exclude}" ;; esac
    mkdir -p "$(dirname "${exclude}")"
    for pattern in "${LOCAL_STATE_PATTERNS[@]}"; do
        grep -qxF "${pattern}" "${exclude}" 2>/dev/null || printf '%s\n' "${pattern}" >> "${exclude}"
    done
}
