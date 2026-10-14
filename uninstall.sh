#!/usr/bin/env bash
# Removes the links and hook entries that install.sh adds. Your notes and config stay.
set -e

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

for dest in "$HOME/.local/bin/remember" "$HOME/.claude/skills/remember" "$HOME"/.claude/hooks/notes-*; do
  if [ -L "$dest" ]; then
    case "$(readlink "$dest")" in
      "$repo"/*) rm "$dest"; echo "removed $dest" ;;
    esac
  fi
done

[ -f "$HOME/.claude/settings.json" ] && python3 - "$HOME/.claude/settings.json" "$HOME/.claude/hooks" <<'PY'
import json, os, sys
path, hooks_dir = sys.argv[1:]
with open(path, encoding="utf-8") as fh:
    settings = json.load(fh)
ours = {os.path.join(hooks_dir, s) for s in ("notes-load.sh", "notes-save-reminder.sh")}
events = settings.get("hooks", {})
changed = False
for event in ("SessionStart", "Stop"):
    groups = []
    for group in events.get(event, []):
        kept = [h for h in group.get("hooks", []) if h.get("command") not in ours]
        changed |= len(kept) != len(group.get("hooks", []))
        if kept:
            groups.append({**group, "hooks": kept})
    if groups:
        events[event] = groups
    elif event in events:
        del events[event]
if changed:
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(settings, fh, indent=2)
        fh.write("\n")
    print(f"removed the remember hook entries from {path}")
PY

echo "Left in place: your notes, $HOME/.config/remember/config and any *.bak-* backups."
