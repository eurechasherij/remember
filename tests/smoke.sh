#!/usr/bin/env bash
# Installs into a throwaway HOME, writes two notes, and runs every command once.
set -e

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp"
unset REMEMBER_ROOT REMEMBER_WORK_ROOT REMEMBER_OBSIDIAN NOTES_BASE CLAUDE_PROJECT_DIR
remember="$repo/bin/remember"
base="$tmp/Notes/Projects"

fail() { echo "FAIL: $*" >&2; exit 1; }
has() { printf '%s' "$1" | grep -qF -- "$2" || fail "expected '$2' in: $1"; }

"$repo/install.sh" --root "$tmp/Notes" --work-root "$tmp/Work" --obsidian >/dev/null
[ -f "$base/README.md" ] || fail "README.md not created"
[ -f "$base/shared/INDEX.md" ] || fail "shared/INDEX.md not created"
[ -L "$HOME/.claude/hooks/notes-load.sh" ] || fail "hook not linked"
[ -L "$HOME/.claude/skills/remember" ] || fail "skill not linked"
[ -f "$tmp/Notes/.obsidian/core-plugins.json" ] || fail "Obsidian config not written"
has "$(cat "$HOME/.claude/settings.json")" "$HOME/.claude/hooks/notes-save-reminder.sh"

snapshot() { ls -lR "$HOME" | grep -v ' graph.json$'; cat "$HOME/.claude/settings.json" "$HOME/.config/remember/config"; }
before="$(snapshot)"
second="$("$repo/install.sh")"
[ "$(snapshot)" = "$before" ] || fail "second install changed files"
[ "$second" = "remember is installed. Base: $base" ] || fail "second install did work: $second"

"$remember" new shared lando-pest >/dev/null
printf '# Lando and Pest\n\nRun pest inside lando, not on the host.\n' > "$base/shared/lando-pest.md"
printf -- '- [lando-pest.md](lando-pest.md) — run pest inside lando\n' >> "$base/shared/INDEX.md"
"$remember" new shared general-notes >/dev/null
printf '# General notes\n\nA second shared section.\n' > "$base/shared/general-notes.md"
printf -- '\n## General notes\n- [general-notes.md](general-notes.md) — a second section\n' >> "$base/shared/INDEX.md"
has "$("$remember" new demo deploy-steps)" "- [deploy-steps.md](deploy-steps.md) — "
printf '# Deploy steps\n\nRun the tests first, see [[lando-pest]].\n' > "$base/demo/deploy-steps.md"
cat "$repo/templates/consult-first.md" >> "$base/demo/INDEX.md"
python3 - "$base/demo/INDEX.md" <<'PY'
import sys; p=sys.argv[1]; s=open(p).read()
open(p,'w').write(s.replace('\n## ', '\nShared sections: General\n\n## ', 1))
PY
"$remember" new demo deploy-steps 2>/dev/null && fail "new overwrote an existing note"

has "$("$remember" search lando pest)" "1. shared/lando-pest.md"
has "$("$remember" sections)" "- General (1 note)"
has "$("$remember" section consult -p demo)" "deploy-steps.md"
has "$("$remember" graph)" "3 notes, 1 edges"
has "$("$remember" section General)" "## General (1 note)"
printf '%s' "$("$remember" section General)" | grep -q "General notes" && fail "exact section name did not win"
has "$("$remember" section eral)" "## General notes (1 note)"
sed -i '' 's/^Shared sections: General$/Shared sections: General; Nope/' "$base/demo/INDEX.md"
has "$("$remember" check || true)" "demo/INDEX.md: Nope"
sed -i '' 's/^Shared sections: General; Nope$/Shared sections: General/' "$base/demo/INDEX.md"
has "$("$remember" links lando-pest)" "- demo/deploy-steps.md"
"$remember" check >/dev/null || fail "check found problems: $("$remember" check)"

load="$(CLAUDE_PROJECT_DIR="$tmp/Work/demo" "$HOME/.claude/hooks/notes-load.sh")"
has "$load" "## Consult first"
has "$load" "Work log for this session: $tmp/Notes/WorkLogs/demo/"
has "$load" "- General (1 note)"
has "$load" "## Shared sections this project uses"
has "$load" "- [lando-pest.md](lando-pest.md) — run pest inside lando"
load="$(CLAUDE_PROJECT_DIR="$tmp/elsewhere" REMEMBER_WORK_ROOT= "$HOME/.claude/hooks/notes-load.sh")"
printf '%s' "$load" | grep -q "Work log" && fail "work log shown with an empty work root"

stop="$(echo '{}' | CLAUDE_PROJECT_DIR="$tmp/Work/demo" "$HOME/.claude/hooks/notes-save-reminder.sh")"
has "$stop" '"decision": "block"'
has "$stop" "WorkLogs/demo/"
[ -z "$(echo '{"stop_hook_active": true}' | "$HOME/.claude/hooks/notes-save-reminder.sh")" ] || fail "stop hook looped"

"$repo/uninstall.sh" >/dev/null
[ -e "$HOME/.claude/hooks/notes-load.sh" ] && fail "uninstall left a hook link"
grep -q notes- "$HOME/.claude/settings.json" && fail "uninstall left a settings entry"
[ -f "$base/shared/lando-pest.md" ] || fail "uninstall touched the notes"

echo "smoke: PASS"
