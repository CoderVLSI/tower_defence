#!/bin/sh
# tools/sheet.sh OUT.png a.glb [b.glb ...]   (absolute or cwd-relative paths)
set -e
d=$(cd "$(dirname "$0")" && pwd); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
printf 'config_version=5\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' > "$t/project.godot"
cp "$d/contact_sheet.gd" "$t/"
args=""; for f in "$@"; do args="$args $(realpath -m "$f")"; done
timeout 90 xvfb-run -a godot --path "$t" --audio-driver Dummy -s contact_sheet.gd -- $args 2>&1 | grep -vE "^$|Godot Engine|OpenGL"
