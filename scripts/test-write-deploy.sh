#!/usr/bin/env bash
# Tests write-deploy.sh against a temporary copy of the repo. Nothing leaves this computer.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@localhost
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@localhost

# "origin" is a bare repo with the current files, committed or not. "work" is what CI checks out.
git init --quiet --bare "$tmp/origin"
git init --quiet -b main "$tmp/work"
cp -r "$root/k8s" "$root/backend" "$root/scripts" "$tmp/work"
cd "$tmp/work"
git remote add origin "$tmp/origin"

check() { # name, expected, actual
  if [ "$2" != "$3" ]; then
    echo "FAIL $1: expected '$2', got '$3'"
    exit 1
  fi
  echo "ok   $1"
}
merge() { # a new commit on main, then the script, like CI after a merge. $1 is its message.
  git add backend k8s scripts
  git commit --quiet --allow-empty -m "test"
  git push --quiet origin main
  run "$(git rev-parse HEAD)" "$1"
}
run() { GITHUB_SHA=$1 COMMIT_MESSAGE=$2 scripts/write-deploy.sh > "$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }; }
deployed() { git -C "$tmp/origin" show "deploy:$1"; }
tags() { deployed k8s/overlays/local/kustomization.yaml | sed -n 's/.*newTag: //p' | sort -u; }
hotfix() { deployed k8s/overlays/local/gate.yaml | grep -A1 'name: HOTFIX' | sed -n 's/.*value: //p'; }
pr() { printf 'Merge pull request #1 from someone/branch\n\n%s' "$1"; }

merge "$(pr 'A normal change')"
first=$(git rev-parse HEAD)
check "1st run: both tags are the new commit" "$first" "$(tags)"
check "1st run: the gate is on" '"false"' "$(hotfix)"
check "only the manifests are on deploy" "backend k8s" \
  "$(git -C "$tmp/origin" ls-tree --name-only deploy | xargs)"

merge "$(pr '[hotfix] Repair the API')"
check "[hotfix] at the start: override" '"true"' "$(hotfix)"
check "[hotfix]: the new commit" "$(git rev-parse HEAD)" "$(tags)"

merge "$(pr 'Next change')"
check "next normal change: the gate is on again" '"false"' "$(hotfix)"
check "the history of deploy is kept" 3 "$(git -C "$tmp/origin" rev-list --count deploy)"

merge "[hotfix] Squashed (#2)"
check "[hotfix] with a squash merge: override" '"true"' "$(hotfix)"

merge "$(pr 'Explain the [hotfix] word')"
check "[hotfix] in the middle: no override" '"false"' "$(hotfix)"
merge "$(pr 'h')"
check "one letter of the word: no override" '"false"' "$(hotfix)"
merge "$(pr 'Title'; printf '\n[hotfix] on another line')"
check "[hotfix] on another line: no override" '"false"' "$(hotfix)"

# Untrusted text. If any of it were executed, the file "pwned" would exist.
evil="\"; touch $tmp/pwned; ' \$(touch $tmp/pwned) \`touch $tmp/pwned\` && touch $tmp/pwned #"
for title in "$evil" "[hotfix] $evil"; do
  merge "$(pr "$title")"
  check "hostile title: not executed" no "$([ -e "$tmp/pwned" ] && echo yes || echo no)"
  check "hostile title: the new commit" "$(git rev-parse HEAD)" "$(tags)"
  check "hostile title: not in the log" 0 "$(grep -c touch "$tmp/log" || true)"
  check "hostile title: not on deploy" 0 "$(git -C "$tmp/origin" log -1 -p --format=%B deploy | grep -c pwned || true)"
done
check "hostile title with [hotfix]: override" '"true"' "$(hotfix)"

before=$(git -C "$tmp/origin" rev-parse deploy)
run "$first" "$(pr '[hotfix] An old run started again')"
check "old run: deploy does not move" "$before" "$(git -C "$tmp/origin" rev-parse deploy)"
run "$(git rev-parse HEAD)" "$(pr "[hotfix] $evil")"
check "same run twice: nothing new" "$before" "$(git -C "$tmp/origin" rev-parse deploy)"
check "main never written by the script" "$(git rev-parse HEAD)" "$(git -C "$tmp/origin" rev-parse main)"
