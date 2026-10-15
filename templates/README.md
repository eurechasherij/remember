# Learnings base

Durable knowledge for Claude Code sessions, across all your projects. Plain
Markdown files, one note per topic.

## Layout

- `shared/` holds knowledge that is true in any repo: a library's behaviour, a
  tool fix, a testing trap.
- `<project>/` holds knowledge about one repo. The folder name is the basename
  of the project's working directory (for example `myapp/`).
- `graph.json` is a map of every note and its links. The session-start hook
  rebuilds it.
- `../WorkLogs/<project>/YYYY-MM-DD.md` holds one short standup line per task,
  only for projects under your work root.

## How each folder works

Each folder has an `INDEX.md`: one bullet per note, grouped under `##` topic
sections. The detail lives in the note files, which you read on demand. In
`shared/`, a section is one tool, framework or service (`## Xero`,
`## Lua & Luau`, `## LLM, RAG & speech`), never a mix of stacks, so a session
can read only the contexts it uses.

At session start the hook prints only the section names and note counts of
the shared index and the project index, plus the project's `## Consult first`
bullets. A project index may carry a `Shared sections: A; B; C` line above
its first heading; the hook then prints those shared sections in full, so a
project gets its stacks' notes at session start. Read any other section when
you need it:

```
remember sections                  # shared index: section names and counts
remember section "Testing"         # the bullets of one section
remember section deploy -p myapp   # the same, from a project index
```

Do not print a whole index into a session. A mature index is large.

## Searching

`remember search <terms...>` uses AND: a note matches only when every term
appears in its file name, title, index hook or body. If no note has every
term, it falls back to OR and says so. Results are ranked (file name and title
first, then headings, then body) and capped at 15 (`-n N` changes the cap).
It reads note files only, never `INDEX.md`, `README.md` or `WorkLogs/`, so
each hit is a real note. `--project <name>` limits the search to `shared/`
and that project.

`remember links <note>` prints a note's summary, the notes it links to and the
notes that link to it. `remember check` lints the base.

## Where does a learning go?

Ask one question: **would this still be true in a different repo?**

- **Yes: it is about a language, framework, library, tool or service.** Put it
  in `shared/`. Name the file after the package or tool (`swr-polling.md`),
  not after the project where you found it.
- **No: it is about this repo's code, schema, domain or wiring.** Put it in
  `<project>/`.

A general truth that you found inside one project is still shared. Write the
note in `shared/`, then add a one-line pointer in the project's `INDEX.md`
that names the local case. When you are not sure, choose `shared/`.

Examples:

- "SWR: stop a poll by setting the key to null" goes to `shared/swr-polling.md`.
- "Flaky SWR tests need a fresh cache provider per test" goes to
  `shared/testing-swr.md`.
- "In myapp, the invoice rounding rule lives in `InvoiceTotals`" goes to
  `myapp/`.

## Conventions

### Index bullets

- Add a bullet to the right `INDEX.md` every time you add a note.
- The shape is `- [file.md](file.md) — hook`. The separator is an em dash
  with one space on each side. The hook is 80 characters or fewer. It is a
  hook, not a summary: it tells a reader whether to open the file.
- Put the bullet under the `##` section it belongs to. If no section fits,
  add a new `##` heading.

### Note files

- The first line is the title, written as a `# ` heading. Search and
  `graph.json` both read it.
- **Updates go at the top.** When new knowledge changes a note, add a section
  `## Update YYYY-MM-DD — label` directly under the title, newest first. Do
  not rewrite the original text.
- If an update makes an older section wrong, keep that section and put this
  line under its heading:

  ```
  > Superseded — see the update above.
  ```

- Link related notes with `[[note-name]]` or a relative `.md` link.

### Maintain before you add (consult, build, update)

A note is the current truth about its topic. It is not a diary. In each
session:

1. **Consult.** Before a step with a known trap, open the note that the
   project index lists under `## Consult first`. The session-start hook prints
   that section. When a note turns out to be something an agent must read
   first, add a trigger bullet there: `— before <step>: <what it saves you>`.
2. **Build.** Do the work.
3. **Update.** If the work proved a note wrong or incomplete, fix that note
   (an update section at the top, `> Superseded` on the wrong part). Create a
   new file only when a search finds nothing on the topic. A base that only
   grows holds first impressions, not maintained knowledge.

### One note per topic

- Search first (`remember search <topic>`) and add to the note you find. A
  second file on the same topic splits the knowledge: a reader who finds one
  file never learns about the other.
- A new sibling file is right only when the topic is different, not when it
  is the same topic from a new angle.

### Before a mass rewrite, back up first

The base is a plain folder. If it is not a git repo, there is no undo. Before
a bulk rewrite of the index files or a large merge pass, take a snapshot:

```
tar -czf ~/notes-backup-$(date +%F-%H%M).tar.gz -C "$REMEMBER_ROOT" Projects
```

An index bullet is sometimes the only place a fact is written down. Check
that the fact lives in a note before you delete its bullet.
