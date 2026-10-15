# remember

A plain Markdown learnings base for Claude Code: each session starts with a
short map of what earlier sessions learned, and reads the rest on demand.

- **Plain files.** Notes are Markdown in a folder you own. No database, no
  embeddings, no server. Python 3 standard library and bash only.
- **Small at session start.** The SessionStart hook prints index section
  names, the project's "Consult first" triggers and a short how-to, about 2,000
  tokens, plus the shared sections the project asks for in full. Notes are read only when a search or a section points at them.
- **Ranked search.** `remember search` uses AND over note files, ranks the
  hits, and falls back to OR when nothing has every term.
- **Shared and per-project knowledge.** A `shared/` folder for truths about
  tools and libraries, one folder per project for truths about one repo.
- **A nudge at the end of the turn.** The Stop hook asks the agent to fix
  notes that turned out wrong, record new learnings, and (for work projects)
  write one standup line.
- **A lint and a link graph.** `remember check` finds broken links and
  unindexed notes. `graph.json` maps every note and its links.
- **Obsidian if you want it.** The base opens as an Obsidian vault, but
  nothing needs Obsidian.

## Installation

```
git clone <this repo> ~/remember
cd ~/remember
./install.sh --root ~/Notes --work-root ~/Work
```

Options:

| Option | Meaning |
| --- | --- |
| `--root PATH` | Where the base lives. Notes go in `PATH/Projects`, work logs in `PATH/WorkLogs`. Default `~/Notes`. |
| `--work-root PATH` | Work logs are kept only for projects under this folder. Pass `""` to turn work logs off. Default `~/Work`. |
| `--obsidian` | Write a minimal Obsidian vault config in the root, only if none exists. |
| `--no-hooks` | Do not link the hook scripts or register the hooks. |

The installer writes `~/.config/remember/config`, creates the base from
`templates/` (it never overwrites a file), links the scripts into
`~/.claude/hooks/`, links `remember` into `~/.local/bin/`, links the skill into
`~/.claude/skills/remember`, and adds the two hooks to
`~/.claude/settings.json`. A real file that is in the way is renamed to
`<name>.bak-<date>` first. You can run it again: a second run changes nothing.
`./uninstall.sh` removes the links and the two hook entries. It leaves your
notes and the config alone.

**Plugin route (untested).** The repo also has `.claude-plugin/plugin.json`
and `hooks/hooks.json`, so it can be added as a Claude Code plugin that
registers the two hooks. This route has not been tested. `install.sh` is the
tested route.

## How it works

```
$REMEMBER_ROOT/
  Projects/
    README.md          the conventions
    graph.json         every note, its summary and its links
    shared/            true in any repo
      INDEX.md
      swr-polling.md
    myapp/             true only in the myapp repo
      INDEX.md         may start with a "## Consult first" section
      deploy-steps.md
  WorkLogs/
    myapp/2026-10-14.md
```

- At **session start**, `notes-load.sh` rebuilds `graph.json`, runs the lint,
  and prints the section names of the shared index (one section per tool,
  framework or service) and the project index, the shared sections the project
  names on its `Shared sections:` line in full, the project's `## Consult
  first` bullets, and a short how-to. The project is the
  basename of the working directory.
- **During the session**, the agent runs `remember search` before it debugs,
  and opens a Consult-first note before the step it names.
- At the **end of a turn** that changed files, committed or pushed,
  `notes-save-reminder.sh` blocks once and asks the agent to maintain the base
  and write the work log line. A turn that only read or searched ends quietly.

## Everyday workflow

```
remember search lando pest              # find what is already known
remember sections                       # shared index: sections and counts
remember section "Testing" -p myapp     # one section of a project index
remember links swr-polling              # a note's links in and out
remember new shared vite-env-vars        # a new note from the template
remember check                          # lint the base
remember graph                          # rebuild graph.json by hand
```

You can steer the agent in plain words: "merge these two notes", "promote this
note to the repo docs", "add a consult-first trigger for this".

## Learn more

- [Getting started](docs/getting-started.md): install, a first base, the daily loop.
- [Architecture](docs/architecture.md): what loads when, the maps, the lint.
- [Obsidian](docs/obsidian.md): open the base as a vault.
- [Base conventions](templates/README.md): the rules the notes follow.
- [Agent skill](skill/SKILL.md): what the agent is told to do.

## License

MIT. See [LICENSE](LICENSE).
