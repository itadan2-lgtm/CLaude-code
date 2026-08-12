#!/usr/bin/env bash
#
# Install the pixel-art skill for Claude Code.
#
#   ./install.sh              symlink into ~/.claude/skills (updates with git pull)
#   ./install.sh --copy       copy instead, for machines without symlink support
#   ./install.sh --project    install into ./.claude/skills of the current project
#   ./install.sh --uninstall  remove it again
#
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="$REPO/skills/pixel-art"
TARGET_ROOT="$HOME/.claude/skills"
MODE="link"

while [ $# -gt 0 ]; do
  case "$1" in
    --copy)      MODE="copy" ;;
    --project)   TARGET_ROOT="$PWD/.claude/skills" ;;
    --uninstall) MODE="uninstall" ;;
    -h|--help)   sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)           echo "unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done

TARGET="$TARGET_ROOT/pixel-art"

if [ "$MODE" = "uninstall" ]; then
  if [ -e "$TARGET" ] || [ -L "$TARGET" ]; then
    rm -rf "$TARGET"
    echo "removed $TARGET"
  else
    echo "nothing installed at $TARGET"
  fi
  exit 0
fi

if [ ! -d "$SOURCE" ]; then
  echo "cannot find the skill at $SOURCE" >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "warning: python3 was not found on PATH; the renderer needs it" >&2
fi

mkdir -p "$TARGET_ROOT"
if [ -e "$TARGET" ] || [ -L "$TARGET" ]; then
  echo "replacing the existing install at $TARGET"
  rm -rf "$TARGET"
fi

if [ "$MODE" = "copy" ]; then
  cp -R "$SOURCE" "$TARGET"
  echo "copied the skill to $TARGET"
else
  ln -s "$SOURCE" "$TARGET"
  echo "linked $TARGET -> $SOURCE"
fi

echo
echo "Installed. Start a new Claude Code session and ask for pixel art, e.g."
echo "  \"draw me a 16x16 pixel art mushroom\""
echo
echo "Or use the tool directly:"
echo "  python3 $SOURCE/scripts/pixelart.py palettes"
