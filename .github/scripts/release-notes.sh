#!/usr/bin/env bash
# Write the notes of a chart release: what changed, and the images the chart deploys.
# A stable release lists the changes since the previous stable one; a dev release, since the
# previous release of any kind, and is marked as a pre-release.
#
# Usage: release-notes.sh publish <tag> <chart-dir> <dev|stable>   (DRY_RUN=1 only prints the notes)
#        release-notes.sh previous-tag <tag> <dev|stable>          (tags on stdin, newest first)
set -euo pipefail

repo="miggo-io/miggo-helm-charts"
here="$(cd "$(dirname "$0")" && pwd)"

# The chart is already published when this runs, so a problem here warns and never fails the release.
warn() { echo "::warning::$*" >&2; }

previous_tag() {
  local tag="$1" kind="$2"
  if [ "$kind" = stable ]; then
    { grep -E '^miggo-[0-9]+\.[0-9]+\.[0-9]+$' || true; echo "$tag"; } |
      sort -uV | awk -v tag="$tag" '$0 == tag { print prev } { prev = $0 }'
  else
    # The newest release listed after the tag, or the newest of all when the tag is not listed.
    awk -v tag="$tag" '$0 == tag { prev = ""; next } /^miggo-[0-9]/ && prev == "" { prev = $0 } END { if (prev != "") print prev }'
  fi
}

# Published releases, newest first.
list_tags() {
  gh api --paginate "repos/$repo/releases?per_page=100" \
    --jq '.[] | select(.draft | not) | "\(.published_at) \(.tag_name)"' | sort -r | cut -d' ' -f2
}

change_list() {
  local tag="$1" kind="$2" tags previous
  tags="$(list_tags)" || return 1
  previous="$(previous_tag "$tag" "$kind" <<<"$tags")"
  [ -n "$previous" ] || return 0
  gh api "repos/$repo/releases/generate-notes" -f "tag_name=$tag" -f "previous_tag_name=$previous" --jq .body
}

publish() {
  local tag="$1" chart_dir="$2" kind="$3" notes changes images body args=()
  if changes="$(change_list "$tag" "$kind")"; then
    notes="$(printf 'A Helm chart for Miggo\n\n%s' "$changes")"
  else
    # Keep the notes the release was created with, without an images table from an earlier run.
    warn "$tag: could not list the changes, keeping the current notes"
    notes="$(gh release view "$tag" -R "$repo" --json body --jq .body)" || notes=""
    notes="${notes%%<!-- BUNDLED_IMAGES_START -->*}"
  fi
  images="$("$here/bundled-images-notes.sh" "$chart_dir")" || { warn "$tag: could not list the images"; images=""; }
  body="$(printf '%s\n\n%s' "$notes" "$images")"

  if [ "${DRY_RUN:-}" = 1 ]; then
    printf '%s\n' "$body"
    return
  fi

  [ -z "$notes" ] || args+=(--notes-file -)
  [ "$kind" = stable ] || args+=(--prerelease)
  if [ "${#args[@]}" -gt 0 ]; then
    printf '%s\n' "$body" | gh release edit "$tag" -R "$repo" "${args[@]}" || warn "$tag: could not update the release"
  fi
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then printf '%s\n' "$body" >>"$GITHUB_STEP_SUMMARY"; fi
}

command="${1:-}"
kind="${!#}"
case "$command:$#:$kind" in
  publish:4:dev | publish:4:stable) publish "$2" "$3" "$4" ;;
  previous-tag:3:dev | previous-tag:3:stable) previous_tag "$2" "$3" ;;
  *) echo "usage: $0 publish <tag> <chart-dir> <dev|stable> | previous-tag <tag> <dev|stable>" >&2; exit 2 ;;
esac
