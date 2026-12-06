#!/usr/bin/env bash
set -euo pipefail

series=${1:?usage: bbr-source.sh SERIES bbrv1|bbrv3}
variant=${2:?usage: bbr-source.sh SERIES bbrv1|bbrv3}
source_file=net/ipv4/tcp_bbr.c
fail() { echo "BBR source verification: $*" >&2; exit 1; }

# Both variants must start from a checkout whose BBRv3 implementation is verified.
is_v3() { grep -Eq '^[[:space:]]*#[[:space:]]*define[[:space:]]+BBR_VERSION[[:space:]]+3([[:space:]]|$)' "$1"; }
is_v3 "$source_file" || fail 'expected BBRv3 in the XanMod checkout'

case "$variant" in
  bbrv3) printf 'BBR_PATCH=retained\n' >> "${GITHUB_ENV:-/dev/null}"; exit 0 ;;
  bbrv1) [[ "$series" == 6.18 || "$series" == 7.3 ]] || fail "BBRv1 is not supported for $series" ;;
  *) fail "unknown variant: $variant" ;;
esac

# On the two supported series, XanMod applies the complete stack in one commit.
# Only accept it if it is the last change to the BBR implementation. If upstream
# changes its patch layout, fail rather than reverting an unrelated commit.
[[ -z "$(git status --porcelain)" ]] || fail 'checkout is not clean'
patch=$(git log -1 --format=%H -- "$source_file")
[[ -n "$patch" ]] || fail 'BBRv3 patch not found'
subject=$(git show -s --format=%s "$patch")
pattern='^tcp_bbr: v3: update TCP '\''bbr'\'' congestion control module to BBRv3( \[v?[0-9]+\.[0-9]+\.[0-9]+\+\])?$'
[[ "$subject" =~ $pattern ]] || fail "not a recognized single BBRv3 patch: $subject"
[[ "$(git rev-list --parents -n 1 "$patch" | awk '{print NF}')" == 2 ]] || fail 'patch parent is missing or is not unique'
parent=$(git rev-parse "$patch^")
parent_file=$(mktemp)
trap 'rm -f -- "$parent_file"' EXIT
git show "$parent:$source_file" > "$parent_file"
if grep -Eq '^[[:space:]]*#[[:space:]]*define[[:space:]]+BBR_VERSION([[:space:]]|$)' "$parent_file"; then
  fail 'parent still defines a BBR version marker'
fi
grep -Eq 'static const int bbr_pacing_gain\[\]' "$parent_file" || fail 'parent does not resemble upstream BBRv1'
git revert --no-commit "$patch" || fail "cannot cleanly reverse $patch"
cmp -s "$parent_file" "$source_file" || fail 'reverted BBR source differs from the patch parent'
printf 'BBR_PATCH=%s\n' "$patch" >> "${GITHUB_ENV:-/dev/null}"
printf 'BBRv1: reversed %s (%s)\n' "$patch" "$subject"
