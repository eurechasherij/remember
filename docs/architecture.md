# Architecture

remember is five hook scripts and a small CLI around a folder of Markdown
files. This page
describes how the folder is split, what reaches the model and when, and the
maps that let an agent find a note without reading the whole base.

## Partitions

The base lives at `$REMEMBER_ROOT` (set in `~/.config/remember/config`).

| Folder | Holds | Example |
| --- | --- | --- |
| `Projects/shared/` | Truths about a language, framework, tool or service. True in any repo. | `shared/swr-polling.md` |
| `Projects/<project>/` | Truths about one repo: its code, schema, domain, wiring. The folder name is the basename of the working directory. | `myapp/invoice-rounding.md` |
| `WorkLogs/<project>/` | One file per day, one standup line per task. Only for projects under `REMEMBER_WORK_ROOT`. | `WorkLogs/myapp/2026-10-14.md` |

The test that decides between the first two: "would this still be true in a
different repo?" When the answer is not clear, the note goes to `shared/`.

In a git worktree under `<repo>/.claude/worktrees/<name>`, the hooks use the
main repo's name, so notes and work logs group by project, not by worktree.

## What loads at session start

`hooks/notes-load.sh` runs as the SessionStart hook. Its output becomes part
of the model's context, so it stays small: about 2,000 tokens for a mature project with 80 shared sections, less for a new one, plus the shared sections the project names (about 500 tokens per 20 notes). It prints:

1. The base path and the detected project name.
2. The lint result, as one line, only when there are findings.
3. The section names of the shared index, with note counts. A shared
   section is one tool, framework or service, never a mix of stacks.
4. The section names of the project index, with note counts.
5. The shared sections named on the project index's `Shared sections: A; B`
   line, in full, when the line exists.
6. The project's `## Consult first` bullets, in full.
7. Where to record a learning, and (for work projects) today's work log path.
8. How to search.

It does not print any note, any full index, or `graph.json`.

## What loads on demand

Everything else. The agent reaches a note in one of three ways:

- `remember search <terms>` (or `notes-search.sh`): AND search over note
  files, ranked. File name and title hits count most, then the index hook,
  then headings, then body hits. It never reads `INDEX.md`, `README.md` or
  `WorkLogs/`, so every hit is a real note.
- `remember section <name> [-p project]`: the bullets of one index section.
  An exact name wins; otherwise every section whose name contains it prints.
- `remember links <note>`: a note's summary and its links in both directions.

There are no embeddings, no vector store and no retrieval step that runs on
its own. The agent decides when to look, and the files are read as they are.

## The maps

Three structures point at notes:

- **Index bullets.** Each folder has an `INDEX.md`: `##` sections, one bullet
  per note. The hook after the dash is 80 characters or fewer, so a section
  reads fast. In `shared/` each section is one tool, framework or service.
- **Shared sections.** An optional `Shared sections: A; B; C` line above the
  first heading of a project index. The hook prints those shared sections in
  full at session start. Use full headings: the match is a substring.
- **Consult first.** An optional first section in a project index. Each
  bullet is a trigger, `before <step>: <what it saves you>`. These bullets
  are the only ones printed in full at session start, because they must be
  read before the step, not after it fails.
- **graph.json.** `hooks/notes-graph.py` writes `Projects/graph.json` at each
  session start. It lists every note (id, title, summary from its index
  bullet, and `also_in` when another folder's index points at it), the
  note-to-note links (`edges`, from `[[wikilinks]]` and relative `.md` links),
  the `unindexed` notes and the `broken` links. It is not Obsidian's
  `.obsidian/graph.json`, which only stores view settings.

## The lint

`remember check` (`notes-graph.py --check`) writes nothing. It reports:

- broken links,
- notes with no index bullet,
- index bullets that point at a missing file,
- the same note bulleted twice in one index,
- bullets that do not have the `- [file.md](file.md) — hook` shape,
- hooks longer than 80 characters,
- `Shared sections:` names that match no shared heading.

It exits 1 when it finds anything. The session-start hook shows the count.

## The Stop hook

`hooks/notes-save-reminder.sh` runs when a turn ends. It reads the part of the
session transcript written since its last run. If the turn edited files
outside the base, committed, pushed, opened or merged a pull request, or
changed a Linear issue, it blocks the stop once and asks the agent to:

1. write the work log line (only for projects under `REMEMBER_WORK_ROOT`),
2. fix any note the session proved wrong, then record new learnings, searching
   first and adding to an existing note when one matches.

A turn that only read, searched or waited ends without a prompt. The hook
never blocks twice in a row.

## Configuration

One file, `~/.config/remember/config`, with shell `KEY=value` lines. An
environment variable with the same name overrides the file.

| Key | Default | Meaning |
| --- | --- | --- |
| `REMEMBER_ROOT` | `$HOME/Notes` | The base root. |
| `REMEMBER_WORK_ROOT` | `$HOME/Work` | Work logs only for projects under it. Empty turns work logs off. |
| `REMEMBER_OBSIDIAN` | `0` | `1` makes `install.sh` write a vault config. |

## Obsidian

The base is valid as an Obsidian vault: notes link with `[[wikilinks]]` and
relative links, and both scripts skip `.obsidian/`. Obsidian is optional.
See [obsidian.md](obsidian.md).
