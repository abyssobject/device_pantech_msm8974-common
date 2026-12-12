#!/bin/bash
# Changes to LineageOS 23.2 projects that the Pantech MSM8974 phones need, as patches:
#   patches/<project path>/NNNN-*.patch   (e.g. patches/system/core/0001-....patch)
#
# Run from anywhere inside the Android source tree (after repo sync, before building):
#   device/pantech/<device>/patches/apply-patches.sh           report: applied / MISSING per patch
#   device/pantech/<device>/patches/apply-patches.sh --apply   apply the missing ones in order
#                                                              (git am; stops at the first conflict)
# The script of the device runs this one with "--with <its patches directory>": the common patches
# come first, then the device's. Called by itself it handles the common patches only.
# A patch counts as applied when it reverses cleanly or a commit with its subject is in the
# project's recent history (a later patch of the same project may have changed its lines).
P=$(cd "$(dirname "$0")" && pwd)
TOP=$(cd "$P/../../../.." && pwd)
[ -d "$TOP/.repo" ] || [ -f "$TOP/build/envsetup.sh" ] || { echo "not inside an Android tree: $TOP"; exit 1; }
SETS=("$P")
if [ "$1" = --with ]; then SETS+=("$(cd "$2" && pwd)"); shift 2; fi
missing=0
for P in "${SETS[@]}"; do
cd "$P" || exit 1
echo "== ${P#"$TOP"/}"
for p in $(find . -name '*.patch' | sed 's|^\./||' | sort); do
	proj=$(dirname "$p")
	d="$TOP/$proj"
	if [ ! -e "$d/.git" ]; then
		echo "NO PROJECT  $p"; missing=$((missing + 1)); continue
	fi
	subject=$(awk '/^Subject: /{s=$0; f=1; next} f && /^ /{s=s $0; next} f{exit} END{print s}' "$P/$p" |
		sed -e 's/^Subject: //' -e 's/^\[PATCH[^]]*\] //')
	if git -C "$d" apply --reverse --check "$P/$p" 2> /dev/null; then
		echo "applied    $p"
	elif [ -n "$subject" ] && git -C "$d" log --format=%s -n 400 | grep -Fxq "$subject"; then
		echo "applied    $p  [by commit subject]"
	elif [ "$1" = --apply ]; then
		if git -C "$d" -c user.name=ef60 -c user.email=ef60@localhost am -q --committer-date-is-author-date "$P/$p"; then
			echo "APPLIED    $p"
		else
			git -C "$d" am --abort 2> /dev/null
			echo "CONFLICT   $p (git am aborted, project unchanged)"; exit 1
		fi
	else
		echo "MISSING    $p"; missing=$((missing + 1))
	fi
done
done
echo "RESULT EF60_PATCHES missing=$missing"
[ $missing -eq 0 ]
