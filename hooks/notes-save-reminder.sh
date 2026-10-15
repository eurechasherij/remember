#!/usr/bin/env bash
# Stop hook: nudge to record the work log + any reusable learning, but only
# when the session did loggable work since the last nudge (file edits outside
# the notes base, git commit/push, PR creation, Linear mutations). A turn that
# only read, searched, or waited on an agent ends silently.
# Guards against loops via stop_hook_active so it never gets you stuck.

input="$(cat)"

# If we already fired this turn, let the session end.
if printf '%s' "$input" | grep -q '"stop_hook_active"[[:space:]]*:[[:space:]]*true'; then
  exit 0
fi

env_root="${REMEMBER_ROOT-}" env_work="${REMEMBER_WORK_ROOT-}" work_set="${REMEMBER_WORK_ROOT+1}"
REMEMBER_ROOT="$HOME/Notes" REMEMBER_WORK_ROOT="$HOME/Work"
[ -f "$HOME/.config/remember/config" ] && . "$HOME/.config/remember/config"
[ -n "$env_root" ] && REMEMBER_ROOT="$env_root"
[ -n "$work_set" ] && REMEMBER_WORK_ROOT="$env_work"

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NOTES="$REMEMBER_ROOT/Projects"
WORKLOGS="$REMEMBER_ROOT/WorkLogs"
WORKROOT="$REMEMBER_WORK_ROOT"
MARKERS="${TMPDIR:-/tmp}/notes-nudge"

# Did loggable work happen since the last nudge for this session?
# Prints "work" or "quiet"; on any failure prints "work" (old behaviour).
verdict="$(HOOK_INPUT="$input" python3 - "$MARKERS" "$REMEMBER_ROOT" <<'PY'
import json, os, re, sys
try:
    hook = json.loads(os.environ.get("HOOK_INPUT") or "{}")
    sid = hook.get("session_id") or "unknown"
    path = hook.get("transcript_path") or ""
    if not path or not os.path.exists(path):
        print("work"); sys.exit()
    markers = sys.argv[1]
    os.makedirs(markers, exist_ok=True)
    marker = os.path.join(markers, re.sub(r"[^A-Za-z0-9_-]", "_", sid))
    try:
        offset = int(open(marker).read().strip() or 0)
    except Exception:
        offset = 0
    size = os.path.getsize(path)
    if size < offset:
        offset = 0
    with open(path, "rb") as fh:
        fh.seek(offset)
        chunk = fh.read().decode("utf-8", "replace")
    open(marker, "w").write(str(size))

    NOTE_DIRS = (sys.argv[2].rstrip("/") + "/", "/.claude/projects/", "/memory/")
    EDIT_TOOLS = {"Edit", "Write", "MultiEdit", "NotebookEdit"}
    SHELL_WORK = re.compile(
        r"git commit|git push|gh pr (create|merge)|gh stack (submit|merge)"
        r"|issueCreate|issueUpdate|commentCreate|projectUpdate|linear-upload"
    )
    for line in chunk.splitlines():
        try:
            rec = json.loads(line)
        except Exception:
            continue
        if rec.get("type") != "assistant":
            continue
        content = (rec.get("message") or {}).get("content") or []
        if not isinstance(content, list):
            continue
        for block in content:
            if not isinstance(block, dict) or block.get("type") != "tool_use":
                continue
            name = block.get("name") or ""
            inp = block.get("input") or {}
            if name in EDIT_TOOLS:
                fp = str(inp.get("file_path") or inp.get("notebook_path") or "")
                if not any(d in fp for d in NOTE_DIRS):
                    print("work"); sys.exit()
            elif name == "Bash":
                if SHELL_WORK.search(str(inp.get("command") or "")):
                    print("work"); sys.exit()
            elif name.startswith("mcp__") and "linear" in name.lower():
                if re.search(r"create|update|comment|save|delete", name.lower()):
                    print("work"); sys.exit()
    print("quiet")
except Exception as exc:
    print("notes-save-reminder: %s" % exc, file=sys.stderr)
    print("work")
PY
)"

if [[ "$verdict" == "quiet" ]]; then
  exit 0
fi

proj_dir="${CLAUDE_PROJECT_DIR:-$PWD}"
# In a git worktree under <repo>/.claude/worktrees/<name>, use the real repo
# name, not the worktree name, so work logs and learnings group by project.
case "$proj_dir" in
  */.claude/worktrees/*) proj_dir="${proj_dir%%/.claude/worktrees/*}" ;;
esac
project="$(basename "$proj_dir")"
today="$(date +%F)"
worklog="$WORKLOGS/$project/$today.md"

# Work logs are only kept for projects under REMEMBER_WORK_ROOT. Learnings apply everywhere.
worklog_clause=""
if [ -n "$WORKROOT" ] && [[ "$proj_dir/" == "$WORKROOT"/* ]]; then
  worklog_clause="1) WORK LOG — append ONE short standup line per task to $worklog (create it if missing). Format: '<ticket or area>: <one or two short, complete English sentences in the user's own voice, as their standup>'. Load the antislop-copywriting skill first and write to its rules: proper sentences, not clipped fragments; no dashes; no comma-chained fragments; no status shorthand ('evidence commented', 'pass running'); no actorless passive ('it was adopted'). Under ~25 words. NO implementation detail, file paths, test counts, or PR numbers — those live in the PR or the learning note. Good: 'ABC-120: Moved the invoice import status polling to SWR and merged it.' Bad: 'ABC-120: SWR poller — reviewed, QA PASS, merged'. Only nest a sub-bullet if a task truly had two distinct deliverables. If today's file already has a line for this ticket, update that line instead of adding one.
"
fi

learn_clause="LEARNINGS — maintain the base before you add to it. (a) Did this session prove any note wrong or incomplete? Fix that note now: add a '## Update YYYY-MM-DD — label' section at the top, or mark the wrong part '> Superseded'. (b) Did it uncover a reusable or non-obvious learning (a fix, gotcha, recipe, or pattern)? Search first: ${here/#$HOME/~}/notes-search.sh <terms>. If a note on that topic exists, add to it; create a new file ONLY when nothing matches, then add a bullet to that folder's INDEX.md — '- [file.md](file.md) — hook', 80 chars or fewer after the dash, under the '##' section it belongs to (in shared/ a section is one tool, framework or service; add a new '##' heading named after it if none fits). (c) If the note is one an agent must read BEFORE a step (a command recipe, an environment trap), add a trigger bullet under '## Consult first' in the project INDEX, shaped '— before <step>: <what it saves you>'.
   WHERE: ask 'would this be true in a different repo?'. If it's about a language/framework/library/tool/service (SWR, React, Laravel, a CLI, an API's behavior) -> $NOTES/shared/, named after the package (not the project). If it's about THIS repo's code/schema/domain/wiring -> $NOTES/$project/. A general package truth found via this project is still shared — leave a pointer in the project INDEX naming the local instance. Default to shared when unsure; update an existing note rather than duplicating. See $NOTES/README.md."

if [[ -n "$worklog_clause" ]]; then
  reason="Before ending, two things:
${worklog_clause}2) $learn_clause
If there is genuinely nothing to log or save, just confirm and stop."
else
  reason="Before ending: $learn_clause
If there is nothing worth saving, just confirm and stop."
fi

python3 - "$reason" <<'PY'
import json, sys
print(json.dumps({"decision": "block", "reason": sys.argv[1]}))
PY
