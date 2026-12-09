#!/bin/sh
# Installs the agentic-workflow template into the current git repository.
#
#   curl -fsSL https://raw.githubusercontent.com/VitekDobrovsky/agentic-workflow/HEAD/install.sh | sh
#   curl -fsSL .../install.sh | sh -s -- --force    # overwrite existing files
#
# Existing files are skipped unless --force is given. The installed template
# commit is written to .claude/workflow/sync-point for /update-workflow.

set -eu

REPO="VitekDobrovsky/agentic-workflow"
SYNC_POINT=".claude/workflow/sync-point"

force=0
for arg in "$@"; do
	case "$arg" in
		--force) force=1 ;;
		*) echo "Unknown argument: $arg" >&2; exit 2 ;;
	esac
done

fail() {
	echo "Error: $1" >&2
	exit 1
}

for cmd in git curl tar mktemp; do
	command -v "$cmd" >/dev/null 2>&1 || fail "'$cmd' is required but not installed."
done

top=$(git rev-parse --show-toplevel 2>/dev/null) || fail "not inside a git repository. Run 'git init' first."
[ "$(cd "$top" && pwd -P)" = "$(pwd -P)" ] || fail "run the installer from the repository root: $top"

if [ -e .claude/workflow/RULES.md ] && [ "$force" -eq 0 ]; then
	fail "the workflow is already installed. Use /update-workflow in Claude Code to pull template changes."
fi

sha=$(git ls-remote "https://github.com/$REPO.git" HEAD | cut -f1)
[ -n "$sha" ] || fail "could not resolve the latest commit of $REPO."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM

echo "Downloading $REPO@$(echo "$sha" | cut -c1-7)..."
curl -fsSL "https://codeload.github.com/$REPO/tar.gz/$sha" | tar -xzf - -C "$tmp" --strip-components=1 \
	|| fail "download failed."

installed=0
skipped=""
files=$(cd "$tmp" && find . -type f | sed 's|^\./||' | sort)
for f in $files; do
	if [ -e "$f" ] && [ "$force" -eq 0 ]; then
		skipped="$skipped  $f
"
		continue
	fi
	mkdir -p "$(dirname "$f")"
	cp "$tmp/$f" "$f"
	installed=$((installed + 1))
done

mkdir -p "$(dirname "$SYNC_POINT")"
echo "$sha" > "$SYNC_POINT"

echo "Installed $installed files, template commit $sha."
if [ -n "$skipped" ]; then
	echo "Skipped existing files (template versions were not copied):"
	printf '%s' "$skipped"
fi
echo
echo "Next: in Claude Code run /setup-workflow <project name>"
