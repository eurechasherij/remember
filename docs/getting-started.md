# Getting started

## Install

You need macOS or Linux, bash, Python 3 and Claude Code.

```
git clone <this repo> ~/remember
cd ~/remember
./install.sh --root ~/Notes --work-root ~/Work
```

Make sure `~/.local/bin` is on your `PATH`, then check:

```
remember sections
```

It prints the sections of the empty shared index (one section, `General`).

Run `tests/smoke.sh` if you want proof that every command works. It installs
into a throwaway home folder and removes it at the end.

## Your first base

The installer created:

```
~/Notes/Projects/README.md        the conventions; read it once
~/Notes/Projects/shared/INDEX.md  the shared index
```

Add your first note:

```
remember new shared git-rebase-autostash
```

This creates `~/Notes/Projects/shared/git-rebase-autostash.md` from the
template and prints a bullet. Write the note, then paste the bullet into
`shared/INDEX.md` under the right `##` section and replace the placeholder
with a hook of 80 characters or fewer.

For a note about one repo, use the repo's folder name:

```
remember new myapp deploy-steps
```

This also creates `myapp/INDEX.md` when it is missing. If the note is
something to read before a step, copy `templates/consult-first.md` to the top
of `myapp/INDEX.md` and point its bullet at your note.

Run `remember check` to confirm the bullets and links are right.

## The daily loop

1. **Start a session.** The hook prints the index sections and the project's
   Consult-first triggers. You do nothing.
2. **Work.** When the agent hits an error, it runs `remember search` before it
   debugs. Before a step listed under Consult first, it opens the note.
3. **End the turn.** If the turn changed something, the Stop hook asks the
   agent to fix wrong notes, add new learnings, and write the work log line.
   The agent does it and stops.

You read the base when you want to. Most days you only see the session-start
map and the agent's notes in your editor or in Obsidian.

## Steering phrases

You can ask the agent for base maintenance in plain words:

- "merge these two notes": the agent folds one note into the other, keeps the
  facts from both, removes the extra file and its bullet, and fixes links.
- "promote this note to the repo docs": the agent moves the knowledge into
  the repo's own documentation, so the whole team sees it, and leaves a short
  pointer note in the base.
- "add a consult-first trigger for this": the agent adds a
  `before <step>: <what it saves you>` bullet to the project's
  `## Consult first` section.

Before a large merge pass or a bulk index rewrite, back up the base first. See
the last section of the conventions file.
