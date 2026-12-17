#!/bin/sh
# render-formula.sh <X.Y.Z> <SHA256SUMS> <basekick.rb.tmpl>: the Homebrew
# formula, on stdout, from the template and a release's SHA256SUMS (#613).
# Run by basekick-cli's publish workflow, in the job that writes the tap, on
# the published and signature-checked SHA256SUMS: the formula is the
# template's text and checked values only.
set -eu

[ "$#" -eq 3 ] || { echo "usage: $0 <X.Y.Z> <SHA256SUMS> <template>" >&2; exit 2; }
version=$1
sums=$2
tmpl=$3
case "$version" in "" | *[!0-9.]* | .* | *. | *..*) echo "not a version: $version" >&2; exit 2 ;; esac
[ "$(printf '%s' "$version" | tr -cd . | wc -c | tr -d ' ')" -eq 2 ] || { echo "not a version: $version" >&2; exit 2; }
[ "$(head -n 1 "$sums" | awk '{ print $1, $2, $3 }')" = "# basekick $version" ] || { echo "$sums isn't version $version's" >&2; exit 1; }

script="s/@VERSION@/$version/g"
for target in darwin_arm64 darwin_amd64 linux_arm64 linux_amd64; do
	sum=$(awk -v f="basekick_${version}_${target}.tar.gz" '$2 == f { print $1 }' "$sums")
	case "$sum" in "" | *[!0-9a-f]*) echo "$sums has no sum for $target" >&2; exit 1 ;; esac
	[ "${#sum}" -eq 64 ] || { echo "$sums has no sum for $target" >&2; exit 1; }
	script="$script;s/@SHA256_${target}@/$sum/g"
done
out=$(sed "$script" "$tmpl")
if printf '%s\n' "$out" | grep -q '@[A-Z0-9_a-z]*@'; then
	echo "a placeholder is left in the formula" >&2
	exit 1
fi
printf '%s\n' "$out"
