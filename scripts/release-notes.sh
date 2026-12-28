#!/bin/bash
# Print the release notes for a version.
#
# The Install paragraph follows the signing that actually happened, so a signed
# re-cut is generated instead of edited:
#   - SIGN_IDENTITY and NOTARY_PROFILE  → signed and notarized
#   - SIGN_IDENTITY only                → signed, not notarized
#   - neither                           → unsigned, with the first-launch steps
#
# The changelog is the commit subjects since the previous tag, grouped.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-$("$PROJECT_DIR/scripts/version.sh")}"
cd "$PROJECT_DIR"

if [[ -n "${SIGN_IDENTITY:-}" && -n "${NOTARY_PROFILE:-}" ]]; then
    INSTALL="Signed with a Developer ID certificate and notarized, so it opens on first launch."
elif [[ -n "${SIGN_IDENTITY:-}" ]]; then
    INSTALL="Signed with a Developer ID certificate but not notarized. macOS may still hold the first launch; see \`UNSIGNED_INSTALL.md\`."
else
    INSTALL="**Unsigned.** The build was not signed with a Developer ID, so macOS holds the first launch. \`UNSIGNED_INSTALL.md\` in the repository has the steps: right-click the app ▸ Open, or System Settings ▸ Privacy & Security ▸ Open Anyway."
fi

features=()
fixes=()
documentation=()
internal=()

PREVIOUS_TAG="$(git describe --tags --abbrev=0 --match '[0-9]*' 2>/dev/null || true)"
if [[ -n "$PREVIOUS_TAG" ]]; then
    RANGE="${PREVIOUS_TAG}..HEAD"
else
    RANGE="HEAD"
fi

while IFS= read -r subject; do
    [[ -z "$subject" ]] && continue
    case "$subject" in
        chore\(release\)*) continue ;;
    esac
    body="$subject"
    if [[ "$subject" == *": "* ]]; then
        body="${subject#*: }"
    fi
    case "$subject" in
        feat*) features+=("$body") ;;
        fix*) fixes+=("$body") ;;
        docs*) documentation+=("$body") ;;
        *) internal+=("$body") ;;
    esac
done <<EOF
$(git log --format=%s --no-merges "$RANGE")
EOF

cat <<EOF
Requirements: macOS 14 or newer.

## Install

$INSTALL

## What changed
EOF

if [[ ${#features[@]} -gt 0 ]]; then
    printf '\n### Features\n\n'
    printf -- '- %s\n' "${features[@]}"
fi
if [[ ${#fixes[@]} -gt 0 ]]; then
    printf '\n### Fixes\n\n'
    printf -- '- %s\n' "${fixes[@]}"
fi
if [[ ${#documentation[@]} -gt 0 ]]; then
    printf '\n### Documentation\n\n'
    printf -- '- %s\n' "${documentation[@]}"
fi
if [[ ${#internal[@]} -gt 0 ]]; then
    printf '\n### Internal\n\n'
    printf -- '- %s\n' "${internal[@]}"
fi
