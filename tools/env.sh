# Source this: paths shared by the setup script, the checks and the build.
V=4.8
export TOOLS="$HOME/tools"
case "$(uname -s)" in
MINGW*|MSYS*|CYGWIN*)
  export GODOT="$TOOLS/godot-$V/godot_console.exe"
  # uv's default folders are under %APPDATA%, which a packaged app can't write to normally.
  export UV_PYTHON_INSTALL_DIR="$(cygpath -m "$TOOLS")/uv-python" UV_CACHE_DIR="$(cygpath -m "$TOOLS")/uv-cache"
  ;;
*) export GODOT="$TOOLS/godot" ;;
esac
blender_py() { uv run --no-project --python 3.13 --with bpy==5.3.1 python "$@"; }
