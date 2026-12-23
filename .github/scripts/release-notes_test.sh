#!/usr/bin/env bash
# Tests for release-notes.sh. No network: gh is a stub. Usage: release-notes_test.sh
# shellcheck disable=SC2016 # literal $ and backticks are test data
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
script="$here/release-notes.sh"
chart="$here/../../charts/miggo"
failed=0

check() { # name, expected, actual
  if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: expected '$2', got '$3'"; failed=1; fi
}
contains() { # name, needle, haystack
  case "$3" in *"$2"*) echo "ok   $1" ;; *) echo "FAIL $1: '$2' missing"; failed=1 ;; esac
}
lacks() { # name, needle, haystack
  case "$3" in *"$2"*) echo "FAIL $1: unexpected '$2'"; failed=1 ;; *) echo "ok   $1" ;; esac
}

# Newest first, as the releases are listed.
tags='miggo-0.0.250-v26.1219.1.93e75eb3
miggo-0.0.250-v26.1205.1.8f8f65da
miggo-0.0.250
miggo-0.0.249-v26.1202.1.8e52cbe9
miggo-0.0.249
miggo-0.0.247
miggo-0.0.165-a092c0e
miggo-dev-0.0.165-d38f3e4
miggo-0.0.100
miggo-0.0.99
miggo-0.0.9
k8s-integration-0.0.56'
previous() { "$script" previous-tag "$1" "$2" <<<"$tags"; }

check "stable skips the dev releases before it" miggo-0.0.249 "$(previous miggo-0.0.250 stable)"
check "stable not listed yet" miggo-0.0.250 "$(previous miggo-0.0.251 stable)"
check "stable over a skipped version" miggo-0.0.247 "$(previous miggo-0.0.249 stable)"
check "stable orders by version, not text" miggo-0.0.99 "$(previous miggo-0.0.100 stable)"
check "stable never picks a newer version" miggo-0.0.9 "$(previous miggo-0.0.99 stable)"
check "first stable has none" "" "$(previous miggo-0.0.9 stable)"
check "dev after dev" miggo-0.0.250-v26.1205.1.8f8f65da "$(previous miggo-0.0.250-v26.1219.1.93e75eb3 dev)"
check "dev after stable" miggo-0.0.250 "$(previous miggo-0.0.250-v26.1205.1.8f8f65da dev)"
check "dev not listed yet" miggo-0.0.250-v26.1219.1.93e75eb3 "$(previous miggo-0.0.250-v26.1224.1.abc1234 dev)"

tmp="$(mktemp -d)"
trap 'rm -rf "${tmp:?}"' EXIT
cat >"$tmp/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"$STUB_DIR/calls"
case "$*" in
  *generate-notes*)
    [ -z "${STUB_NOTES_FAIL:-}" ] || exit 1
    printf '%s\n' "## What's Changed" '* fix: keep `$HOME` and "quotes" & \n as they are' ;;
  *per_page*) [ -z "${STUB_LIST_FAIL:-}" ] || exit 1; printf '%s\n' "$STUB_RELEASES" ;;
  "release view"*) [ -z "${STUB_VIEW_FAIL:-}" ] || exit 1
    printf '%s\n' 'original notes' '<!-- BUNDLED_IMAGES_START -->' 'old table' ;;
  "release edit"*) [ -z "${STUB_EDIT_FAIL:-}" ] || exit 1; cat >"$STUB_DIR/body" ;;
esac
STUB
chmod +x "$tmp/gh"
releases='2026-12-03T11:37:50Z miggo-0.0.250
2026-12-02T16:07:04Z miggo-0.0.249-v26.1202.1.8e52cbe9
2026-11-29T07:09:31Z miggo-0.0.249'
publish() { # tag, kind, [VAR=value...]
  local tag="$1" kind="$2"; shift 2
  rm -f "$tmp/calls" "$tmp/body"
  out="$(env PATH="$tmp:$PATH" STUB_DIR="$tmp" STUB_RELEASES="$releases" "$@" "$script" publish "$tag" "$chart" "$kind" 2>&1)"
  status=$?
  calls="$(cat "$tmp/calls" 2>/dev/null)"; body="$(cat "$tmp/body" 2>/dev/null)"
}

publish miggo-0.0.250 stable
check "stable publish succeeds" 0 "$status"
contains "stable compares with the previous stable" "previous_tag_name=miggo-0.0.249 " "$calls "
contains "stable body has the change list, unaltered" '* fix: keep `$HOME` and "quotes" & \n as they are' "$body"
contains "stable body has the images" "| miggo-watch |" "$body"
lacks "stable is not a pre-release" "--prerelease" "$calls"

publish miggo-0.0.250-v26.1205.1.8f8f65da dev
contains "dev compares with the newest release" "previous_tag_name=miggo-0.0.250 " "$calls "
contains "dev body has the images" "| miggo-watch |" "$body"
contains "dev is a pre-release" "--prerelease" "$calls"

publish miggo-0.0.250 stable STUB_NOTES_FAIL=1
check "a failed change list does not fail the release" 0 "$status"
contains "a failed change list warns" "::warning::" "$out"
contains "a failed change list keeps the current notes" "original notes" "$body"
lacks "the images table is not repeated" "old table" "$body"
contains "the images are still written" "| miggo-watch |" "$body"

publish miggo-0.0.250-v26.1205.1.8f8f65da dev STUB_NOTES_FAIL=1 STUB_VIEW_FAIL=1
check "unreadable notes do not fail the release" 0 "$status"
lacks "unreadable notes are not overwritten" "--notes-file" "$calls"
contains "a dev release is still marked" "--prerelease" "$calls"

publish miggo-0.0.250 stable STUB_NOTES_FAIL=1 STUB_VIEW_FAIL=1
check "unreadable stable notes do not fail the release" 0 "$status"
lacks "unreadable stable notes are left alone" "release edit" "$calls"

publish miggo-0.0.250 stable STUB_LIST_FAIL=1
check "a failed release listing does not fail the release" 0 "$status"
contains "a failed release listing warns" "::warning::" "$out"
lacks "no change list against a guessed release" "generate-notes" "$calls"

publish miggo-0.0.250-v26.1205.1.8f8f65da dev STUB_EDIT_FAIL=1
check "a failed edit does not fail the release" 0 "$status"
contains "a failed edit warns" "::warning::" "$out"

publish miggo-0.0.250 stable DRY_RUN=1
lacks "a dry run edits nothing" "release edit" "$calls"
contains "a dry run prints the body" "| miggo-watch |" "$out"

publish miggo-0.0.250 stable DRY_RUN=0
contains "DRY_RUN=0 publishes" "release edit" "$calls"

exit "$failed"
