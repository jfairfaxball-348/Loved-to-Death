#!/usr/bin/env bash
# Installs the whole toolchain. Safe to run again: every step is skipped once done.
# The Linux half is the script from BRIEF.md section 3. The Windows half does the
# same job from Git Bash, because the demo was actually built on John's Windows PC.
set -euo pipefail
V=4.8
T="$HOME/tools"
URL="https://github.com/godotengine/godot/releases/download/$V-stable"
TEMPLATES="templates/version.txt
templates/windows_release_x86_64.exe templates/windows_debug_x86_64.exe
templates/linux_release.x86_64 templates/linux_debug.x86_64"
mkdir -p "$T"

case "$(uname -s)" in
MINGW*|MSYS*|CYGWIN*)
  # `_sc_` puts Godot in self-contained mode, so its settings and templates live
  # beside it instead of in %APPDATA%.
  G="$T/godot-$V"; TPL="$G/editor_data/export_templates/$V.stable"
  mkdir -p "$G" "$TPL"; touch "$G/_sc_"
  if [ ! -f "$G/godot.exe" ]; then
    curl -fsSL --retry 5 -o "$G/godot.zip" "$URL/Godot_v$V-stable_win64.exe.zip"
    unzip -oq "$G/godot.zip" -d "$G"
    mv "$G/Godot_v$V-stable_win64.exe" "$G/godot.exe"
    mv "$G/Godot_v$V-stable_win64_console.exe" "$G/godot_console.exe"
    rm -f "$G/godot.zip"
  fi
  GODOT="$G/godot_console.exe"
  ;;
*)
  TPL="$HOME/.local/share/godot/export_templates/$V.stable"
  mkdir -p "$TPL"
  if [ ! -x "$T/godot" ]; then
    curl -fsSL -o "$T/godot.zip" "$URL/Godot_v$V-stable_linux.x86_64.zip"
    unzip -oq "$T/godot.zip" -d "$T"
    mv "$T/Godot_v$V-stable_linux.x86_64" "$T/godot"
  fi
  if ! command -v xvfb-run >/dev/null || ! ls /usr/share/vulkan/icd.d/lvp_icd* >/dev/null 2>&1; then
    apt-get update -qq && apt-get install -y -qq xvfb mesa-vulkan-drivers >/dev/null
  fi
  GODOT="$T/godot"
  ;;
esac

if [ ! -f "$TPL/windows_release_x86_64.exe" ] || [ ! -f "$TPL/linux_release.x86_64" ]; then
  curl -fsSL --retry 5 -C - -o "$T/templates.tpz" "$URL/Godot_v$V-stable_export_templates.tpz"   # 1.35 GB
  # shellcheck disable=SC2086
  unzip -ojq "$T/templates.tpz" $TEMPLATES -d "$TPL"
  rm -f "$T/templates.tpz"
fi

"$GODOT" --version
uv run --no-project --python 3.13 --with bpy==5.3.1 python -c "import bpy; print('Blender', bpy.app.version_string)"
echo SETUP OK
