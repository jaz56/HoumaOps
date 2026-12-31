#!/usr/bin/env bash
# Tells Argo CD what to deploy: commits the manifests, with the new image tag, to the `deploy`
# branch. Run by CI on main. It pushes to `deploy` only, never to main, and never with --force.
# Reads two variables:
#   GITHUB_SHA       the commit to deploy, which is also the tag of the images
#   COMMIT_MESSAGE   UNTRUSTED text (it contains the PR title). It is only compared:
#                    never executed, never printed, never copied into the new commit.
set -euo pipefail

if ! [[ $GITHUB_SHA =~ ^[0-9a-f]{40}$ ]]; then
  echo "FAIL GITHUB_SHA is not a commit SHA"
  exit 1
fi

# An old run, started again or finished late, must not replace a newer version.
main=$(git ls-remote origin refs/heads/main | cut -f1)
if [ "$main" != "$GITHUB_SHA" ]; then
  echo "SKIP main has moved on: the run of its newest commit will deploy"
  exit 0
fi

# GitHub's merge commit: "Merge pull request #1 from ...", an empty line, then the PR title.
mapfile -t lines <<< "$COMMIT_MESSAGE"
title=${lines[0]}
if [[ $title == "Merge pull request #"* ]]; then title=${lines[2]:-}; fi
hotfix=false
if [[ $title == "[hotfix]"* ]]; then hotfix=true; fi # in quotes: plain text, not a pattern

# In a temporary folder, so the current one is not touched.
repo=$PWD
tmp=$(mktemp -d)
trap 'cd "$repo"; git worktree remove --force "$tmp/deploy" 2>/dev/null || true; rm -rf "$tmp"' EXIT
if [ -n "$(git ls-remote origin refs/heads/deploy)" ]; then
  git fetch --quiet --depth 1 origin refs/heads/deploy
  git worktree add --quiet --detach "$tmp/deploy" FETCH_HEAD
else
  git worktree add --quiet --orphan -b deploy "$tmp/deploy" # the first time: an empty branch
fi
cd "$tmp/deploy"

# Only what Argo CD needs. The rest of the repo stays on main.
git rm -r --quiet --ignore-unmatch .
git checkout "$GITHUB_SHA" -- k8s backend/kustomization.yaml backend/schema.sql
sed -i "s/newTag: .*/newTag: $GITHUB_SHA/" k8s/overlays/local/kustomization.yaml
sed -i "/name: HOTFIX/{n;s/value: .*/value: \"$hotfix\"/}" k8s/overlays/local/gate.yaml

# If these files change one day, fail here instead of deploying the wrong thing.
[ "$(grep -c "newTag: $GITHUB_SHA$" k8s/overlays/local/kustomization.yaml)" = 2 ]
[ "$(grep -A1 'name: HOTFIX' k8s/overlays/local/gate.yaml | grep -c "value: \"$hotfix\"$")" = 1 ]

git add --all
if [ -n "$(git ls-remote origin refs/heads/deploy)" ] && git diff --cached --quiet; then
  echo "SKIP already on deploy"
  exit 0
fi
git -c user.name='github-actions[bot]' \
  -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
  commit --quiet -m "Deploy $GITHUB_SHA (hotfix: $hotfix)"
git push --quiet origin HEAD:refs/heads/deploy
echo "ok   deploy now points to $GITHUB_SHA (hotfix: $hotfix)"
