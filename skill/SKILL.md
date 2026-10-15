---
name: remember
description: Use the learnings base (a folder of Markdown notes shared across all sessions). Use it before debugging any error, bug, flaky test or blocker; before a step that the project index lists under "Consult first"; and at the end of a task to record or correct what you learned.
---

# remember: the learnings base

The learnings base is a folder of plain Markdown notes at `$REMEMBER_ROOT/Projects`
(the path is in `~/.config/remember/config`). It holds what earlier sessions
learned. The session-start hook already printed the section names of the
shared index (one section per tool, framework or service) and of this
project's index, the shared sections this project names on its
`Shared sections:` line in full, plus this project's `## Consult first`
bullets.

## 1. Search before you debug

Before you debug an error, a bug, a flaky test or any blocker, search first:

```
remember search <keywords>
```

The search uses AND and ranks the results. When no note has every term, it
falls back to OR and says so. Read the matching note and apply the known fix
before you invent a new one. To browse instead of search:

```
remember sections                     # shared index sections
remember section "<name>"             # one section's bullets
remember section "<name>" -p <project>
remember links <note>                 # what a note links to, and what links to it
```

Never print a whole `INDEX.md` into the session. Read one section at a time.

## 2. Consult first

If this project's index has a `## Consult first` section, each bullet names a
step. Open that note BEFORE you start the step, not after it fails.

## 3. Record and maintain after

When a task is done, maintain the base before you add to it:

1. If the session proved a note wrong or incomplete, fix that note. Add a
   section `## Update YYYY-MM-DD — label` directly under the title. Mark a
   wrong older part with `> Superseded — see the update above.`
2. If you learned something reusable, search for the topic first. Add to the
   note you find. Create a new note only when nothing matches:

   ```
   remember new shared <slug>        # true in any repo (a tool, a library, a service)
   remember new <project> <slug>     # true only in this repo
   ```

   Then add the bullet it prints to that folder's `INDEX.md`, under the right
   `##` section. In `shared/` a section is one tool, framework or service;
   add a new `##` heading named after it when none exists. The hook after the
   dash is 80 characters or fewer.
3. If an agent must read the note before a step, add a trigger bullet under
   `## Consult first` in the project index:
   `- [note.md](note.md) — before <step>: <what it saves you>`.

To choose the folder, ask: "would this be true in a different repo?" Yes means
`shared/`. No means the project folder. When you are not sure, choose
`shared/`.

Run `remember check` after you edit index files. It reports broken links,
notes with no index bullet, and bullets with the wrong shape.

## Work logs

For projects under `REMEMBER_WORK_ROOT`, the Stop hook asks for one standup
line per task in `$REMEMBER_ROOT/WorkLogs/<project>/YYYY-MM-DD.md`. Follow the
format the hook gives.
