#!/usr/bin/env bash
# git pull --ff-only in every cloned repo, after moving a checkout to the
# branch the manifest names when that branch is a semester branch.
#
# A checkout is moved only from master or another semester/* branch, so a
# student's own branch stays where it is, and only with no uncommitted
# changes. Commits made on the old branch stay on it. Keeps going when one
# repo fails and exits 1 at the end if any did.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./common.sh
source "${SCRIPT_DIR}/common.sh"

status=0
while IFS='|' read -r name url kind branch desc; do
    dest="${REPOS_DIR}/${name}"
    if [ ! -d "${dest}/.git" ]; then
        echo "== ${name}: not cloned yet, skipping (run 'mise run clone' first)"
        continue
    fi
    echo "== ${name}"
    current="$(git -C "${dest}" branch --show-current)"
    case "${branch}:${current}" in
        semester/*:master|semester/*:semester/*)
            if [ "${current}" != "${branch}" ]; then
                if [ -n "$(git -C "${dest}" status --porcelain --untracked-files=no)" ]; then
                    echo "   !! uncommitted changes on ${current}; commit or stash them to move to ${branch}"
                    status=1
                    continue
                fi
                echo "   moving from ${current} to ${branch}"
                if ! git -C "${dest}" fetch origin "${branch}" || ! git -C "${dest}" switch "${branch}"; then
                    echo "   !! could not switch ${name} to ${branch}"
                    status=1
                    continue
                fi
            fi
            ;;
    esac
    if ! git -C "${dest}" pull --ff-only; then
        echo "   !! git pull failed in ${name}"
        status=1
    fi
done < <(iter_repos)

exit "${status}"
