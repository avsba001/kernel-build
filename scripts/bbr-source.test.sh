#!/usr/bin/env bash
set -euo pipefail
script=$(cd -- "$(dirname -- "$0")" && pwd)/bbr-source.sh
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
export GITHUB_ENV="$work/env.log"
# Keep the workflow output file outside this repository.
git init -q kernel
cd kernel
git config core.autocrlf false
git config user.email ci@example.invalid
git config user.name CI
mkdir -p net/ipv4 include/net
file=net/ipv4/tcp_bbr.c
printf 'static const int bbr_pacing_gain[] = { 1 };\n' > "$file"
printf 'original\n' > include/net/tcp.h
git add .
git commit -qm 'upstream BBRv1'
base=$(git rev-parse HEAD)
printf '#define BBR_VERSION\t3\n' > "$file"
printf 'modified\n' > include/net/tcp.h
git commit -qam "tcp_bbr: v3: update TCP 'bbr' congestion control module to BBRv3 [v6.18.66+]"
patch=$(git rev-parse HEAD)
printf 'unrelated\n' > README
git add README
git commit -qm 'XanMod release'
head=$(git rev-parse HEAD)

bash "$script" 6.12 bbrv3
git diff --exit-code HEAD
grep -Fx 'BBR_PATCH=retained' "$GITHUB_ENV"
if bash "$script" 6.12 bbrv1; then echo 'unsupported v1 was accepted'; exit 1; fi
for series in 6.18 7.3; do
  bash "$script" "$series" bbrv1
  git diff --exit-code "$base" -- "$file" include/net/tcp.h
  git diff --exit-code HEAD -- README
  grep -Fx "BBR_PATCH=$patch" "$GITHUB_ENV"
  git restore --source="$head" --staged --worktree -- "$file" include/net/tcp.h
done
printf 'follow-up patch\n' >> "$file"
git commit -qam 'unexpected BBR follow-up'
if bash "$script" 7.3 bbrv1; then echo 'unexpected BBR stack was accepted'; exit 1; fi
git diff --exit-code HEAD
