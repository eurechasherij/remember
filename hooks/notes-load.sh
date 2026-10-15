#!/usr/bin/env bash
# SessionStart hook: inject the project learnings index + the shared index's
# section list into context. Stdout from a SessionStart hook becomes context, so
# this stays small on purpose: the shared index is ~65 KB and is read per
# section on demand via notes-search.sh --section, never loaded whole.

env_root="${REMEMBER_ROOT-}" env_work="${REMEMBER_WORK_ROOT-}" work_set="${REMEMBER_WORK_ROOT+1}"
REMEMBER_ROOT="$HOME/Notes" REMEMBER_WORK_ROOT="$HOME/Work"
[ -f "$HOME/.config/remember/config" ] && . "$HOME/.config/remember/config"
[ -n "$env_root" ] && REMEMBER_ROOT="$env_root"
[ -n "$work_set" ] && REMEMBER_WORK_ROOT="$env_work"

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NOTES="$REMEMBER_ROOT/Projects"
SEARCH="$here/notes-search.sh"

# Refresh the knowledge-graph map so it reflects the current notes (cheap).
python3 "$here/notes-graph.py" >/dev/null 2>&1
lint_report="$(python3 "$here/notes-graph.py" --check 2>/dev/null)" || { lint_total="${lint_report##*$'\n'}"; lint_findings="${lint_total%% *}"; }

# Detect the project folder from the working directory basename.
proj_dir="${CLAUDE_PROJECT_DIR:-$PWD}"
# In a git worktree under <repo>/.claude/worktrees/<name>, use the real repo
# name, not the worktree name, so learnings load for the project.
case "$proj_dir" in
  */.claude/worktrees/*) proj_dir="${proj_dir%%/.claude/worktrees/*}" ;;
esac
project="$(basename "$proj_dir")"

echo "# Learnings base (auto-loaded)"
echo "Base: $NOTES  |  This project: \`$project\`  →  $NOTES/$project/"
[ -n "$lint_findings" ] && echo "Notes lint: $lint_findings findings (run: python3 ${here/#$HOME/~}/notes-graph.py --check)"
echo

echo "## Shared index — sections"
if [ -f "$NOTES/shared/INDEX.md" ]; then
  bash "$SEARCH" --sections 2>/dev/null || echo "(could not read the shared index)"
else
  echo "(no shared index yet)"
fi
echo "Each section is one tool, framework or service. To see its notes: \`$SEARCH --section \"<name>\"\` (case-insensitive substring; \`--sections\` relists them). Do NOT cat the shared index — it is $(du -k "$NOTES/shared/INDEX.md" | cut -f1) KB."
echo

echo "## Project ($project) index — sections"
if [ -f "$NOTES/$project/INDEX.md" ]; then
  # Section names + note counts only. The full index is ~40 KB for a mature
  # project; read one section at a time with --section <name> -p <project>.
  awk -v proj="$project" '
    /^## /{ if (h) printf "- %s (%d notes)\n", h, n; h = substr($0, 4); n = 0; next }
    /^- \[/{ n++ }
    END { if (h) printf "- %s (%d notes)\n", h, n }
  ' "$NOTES/$project/INDEX.md"
  echo "To see the notes in a section: \`$SEARCH --section \"<name>\" -p $project\`. Do NOT cat the project index."
  # A "Shared sections: A; B; C" line above the first heading names the shared
  # sections this project uses; they are printed in full so the context is
  # there before the first step. Use the full heading: the match is a substring.
  shared_sections="$(sed -n '/^## /q; s/^Shared sections: *//p' "$NOTES/$project/INDEX.md")"
  if [ -n "$shared_sections" ]; then
    echo
    echo "## Shared sections this project uses (in full; edit the 'Shared sections:' line in $NOTES/$project/INDEX.md)"
    printf '%s\n' "$shared_sections" | tr ';' '\n' | sed 's/^ *//;s/ *$//' | while IFS= read -r name; do
      [ -n "$name" ] && bash "$SEARCH" --section "$name" 2>/dev/null
    done
  fi
  if grep -q '^## Consult first' "$NOTES/$project/INDEX.md"; then
    echo
    echo "## Consult first (open the note BEFORE the step)"
    awk '/^## Consult first/{p=1; next} /^## /{p=0} p && /^- \[/' "$NOTES/$project/INDEX.md"
  fi
else
  echo "(no folder for this project yet — create $NOTES/$project/ when you record a project-specific learning)"
fi
echo

echo "When recording a learning: reusable knowledge -> $NOTES/shared/ ; project-specific -> $NOTES/$project/ . Add a one-line pointer (<=80 chars after the dash) to that folder's INDEX.md, under the right \`##\` section."
echo
if [ -n "$REMEMBER_WORK_ROOT" ] && [[ "$proj_dir/" == "$REMEMBER_WORK_ROOT"/* ]]; then
  echo "Work log for this session: $REMEMBER_ROOT/WorkLogs/$project/$(date +%F).md — append one terse standup line per task (only for ${REMEMBER_WORK_ROOT/#$HOME/~}/ projects)."
  echo
fi
echo "BROAD VIEW (fast): $NOTES/graph.json (regenerated each session) holds every note with its summary, note-to-note links (\`edges\`), and \`unindexed\` / \`broken\` lists; \`also_in\` on a node = other indexes that point at it."
echo
echo "STUCK? Before debugging an error/bug/flaky test from scratch, search the base for prior knowledge:"
echo "  $SEARCH <keywords>            AND search (every term must match), ranked, top 15"
echo "  e.g. $SEARCH swr flaky test   |   $SEARCH --any lando pest   |   $SEARCH --section \"Pest\""
echo "It searches note files only (never the indexes), so hits are real notes. Read the matching file before reinventing a fix."
