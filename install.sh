#!/usr/bin/env bash
# usage: install.sh [--root PATH] [--work-root PATH] [--obsidian] [--no-hooks]
set -e

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
conf="$HOME/.config/remember/config"
today="$(date +%F)"

REMEMBER_ROOT="$HOME/Notes" REMEMBER_WORK_ROOT="$HOME/Work" REMEMBER_OBSIDIAN=0
[ -f "$conf" ] && . "$conf"
hooks=1
while [ $# -gt 0 ]; do
  case "$1" in
    --root) REMEMBER_ROOT="${2:?--root needs a path}"; shift ;;
    --work-root) REMEMBER_WORK_ROOT="${2?--work-root needs a path}"; shift ;;
    --obsidian) REMEMBER_OBSIDIAN=1 ;;
    --no-hooks) hooks=0 ;;
    *) echo "usage: install.sh [--root PATH] [--work-root PATH] [--obsidian] [--no-hooks]" >&2; exit 2 ;;
  esac
  shift
done

new_conf="$(printf 'REMEMBER_ROOT=%q\nREMEMBER_WORK_ROOT=%q\nREMEMBER_OBSIDIAN=%q\n' \
  "$REMEMBER_ROOT" "$REMEMBER_WORK_ROOT" "$REMEMBER_OBSIDIAN")"
if [ "$(cat "$conf" 2>/dev/null)" != "$new_conf" ]; then
  mkdir -p "$(dirname "$conf")"
  printf '%s\n' "$new_conf" > "$conf"
  echo "wrote $conf"
fi

base="$REMEMBER_ROOT/Projects"
mkdir -p "$base/shared"
for pair in "README.md:$base/README.md" "INDEX.md:$base/shared/INDEX.md"; do
  dest="${pair#*:}"
  if [ ! -e "$dest" ]; then
    cp "$repo/templates/${pair%%:*}" "$dest"
    echo "created $dest"
  fi
done

link() {
  if [ -L "$2" ] && [ "$(readlink "$2")" = "$1" ]; then
    return
  fi
  if [ -e "$2" ] && [ ! -L "$2" ]; then
    mv "$2" "$2.bak-$today"
    echo "backed up $2 to $2.bak-$today"
  fi
  mkdir -p "$(dirname "$2")"
  ln -sfn "$1" "$2"
  echo "linked $2 -> $1"
}

link "$repo/bin/remember" "$HOME/.local/bin/remember"
link "$repo/skill" "$HOME/.claude/skills/remember"

if [ "$hooks" = 1 ]; then
  for f in "$repo"/hooks/*.sh "$repo"/hooks/*.py; do
    link "$f" "$HOME/.claude/hooks/$(basename "$f")"
  done
  python3 - "$HOME/.claude/settings.json" "$HOME/.claude/hooks" "$today" <<'PY'
import json, os, shutil, sys
path, hooks_dir, today = sys.argv[1:]
settings = {}
if os.path.exists(path):
    with open(path, encoding="utf-8") as fh:
        settings = json.load(fh)
changed = False
for event, script in (("SessionStart", "notes-load.sh"), ("Stop", "notes-save-reminder.sh")):
    groups = settings.setdefault("hooks", {}).setdefault(event, [])
    commands = [h.get("command", "") for g in groups for h in g.get("hooks", [])]
    if not any(c.split(" ")[0].endswith("/" + script) for c in commands):
        groups.append({"hooks": [{"type": "command", "command": os.path.join(hooks_dir, script)}]})
        changed = True
if changed:
    if os.path.exists(path):
        shutil.copy2(path, f"{path}.bak-{today}")
        print(f"backed up {path} to {path}.bak-{today}")
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(settings, fh, indent=2)
        fh.write("\n")
    print(f"registered the SessionStart and Stop hooks in {path}")
PY
fi

if [ "$REMEMBER_OBSIDIAN" = 1 ] && [ ! -e "$REMEMBER_ROOT/.obsidian" ]; then
  mkdir -p "$REMEMBER_ROOT/.obsidian"
  printf '{\n  "useMarkdownLinks": false,\n  "newLinkFormat": "shortest"\n}\n' > "$REMEMBER_ROOT/.obsidian/app.json"
  printf '{\n  "file-explorer": true,\n  "global-search": true,\n  "switcher": true,\n  "graph": true,\n  "backlink": true,\n  "outgoing-link": true,\n  "page-preview": true,\n  "command-palette": true\n}\n' > "$REMEMBER_ROOT/.obsidian/core-plugins.json"
  echo "wrote an Obsidian vault config in $REMEMBER_ROOT/.obsidian"
fi

echo "remember is installed. Base: $base"
