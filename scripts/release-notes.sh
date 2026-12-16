#!/usr/bin/env bash
# Writes the GitHub Release notes of one package DAR to stdout: the package
# entries of the release section in CHANGELOG.md, the main package ID, and a
# link to the DAR. The release workflow calls it after `dpm build --all`.
#
# Usage: scripts/release-notes.sh <package-name> <version> <dar> <repository>
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

[ "$#" -eq 4 ] || {
	echo "usage: scripts/release-notes.sh <package-name> <version> <dar> <repository>" >&2
	exit 1
}
name="$1"
version="$2"
dar="$3"
repository="$4"

fail() {
	printf 'release-notes: %s\n' "$*" >&2
	exit 1
}

[ -f "$dar" ] || fail "missing $dar"

# The package subsection of the first CHANGELOG.md release section whose
# heading contains the version. Entry headings move up one level. Wrapped
# lines join into one line, because GitHub renders each newline in release
# notes as a line break.
changes="$(awk -v name="$name" -v version="$version" '
	function flush() {
		if (buf != "") print buf
		buf = ""
	}
	/^## / {
		in_release = ($0 !~ /^## Unreleased/ && index($0, " " version) > 0)
		in_package = 0
		if (found && !in_release) exit
		next
	}
	/^### / {
		flush()
		in_package = in_release && ($0 == "### `" name "`")
		if (in_package) found = 1
		next
	}
	!in_package { next }
	/^[[:space:]]*$/ { flush(); print ""; next }
	/^#### / { flush(); sub(/^#### /, "### "); print; next }
	/^[[:space:]]*([-*]|[0-9]+\.) / { flush(); buf = $0; next }
	{
		line = $0
		sub(/^[[:space:]]+/, "", line)
		buf = (buf == "") ? $0 : buf " " line
	}
	END { flush() }
' "$ROOT/CHANGELOG.md" | cat -s | sed -e '/./,$!d')"
[ -n "$changes" ] || fail "CHANGELOG.md has no \`$name\` entry in a release section for $version"

main_id="$(dpm damlc inspect-dar --json "$dar" 2>/dev/null | jq -r '.main_package_id')"
[ -n "$main_id" ] && [ "$main_id" != null ] || fail "cannot read the main package ID of $dar"

dar_name="$(basename "$dar")"

cat <<EOF
$changes

### Package

- Package ID: \`$main_id\`
- DAR: [\`$dar_name\`](https://github.com/$repository/releases/download/$name-$version/$dar_name)
EOF
