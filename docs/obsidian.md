# Using the base in Obsidian

Obsidian is optional. The hooks, the search and the lint work the same
without it. Obsidian adds a reading view, backlinks and a graph view.

## Open the base as a vault

1. Install with the flag, or run the installer again with it:

   ```
   ./install.sh --obsidian
   ```

   This writes `$REMEMBER_ROOT/.obsidian/app.json` and `core-plugins.json`
   only when `$REMEMBER_ROOT/.obsidian` does not exist yet. The config turns
   on the graph view, backlinks and outgoing links, and makes new links
   wikilinks.

2. In Obsidian, choose "Open folder as vault" and pick `$REMEMBER_ROOT` (the
   folder that holds `Projects/` and `WorkLogs/`).

You can skip step 1 and open the folder anyway. Obsidian then creates its own
default config.

## What works

- `[[note-name]]` links and relative `.md` links both resolve in Obsidian and
  in `graph.json`.
- The graph view shows the same note-to-note links that `remember links`
  reports.
- `.obsidian/` is skipped by the search and by `graph.json`.

## Things to know

- Obsidian writes its own `.obsidian/graph.json`. It only stores view
  settings. The remember map is `Projects/graph.json`.
- If you rename a note in Obsidian, it can update the link targets, but the
  link text in the index bullet keeps the old name. Run `remember check`
  after a rename.
