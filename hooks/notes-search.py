#!/usr/bin/env python3
"""Ranked search over the learnings base, plus index-section browsing.

Entry point for humans/agents is notes-search.sh (same directory); this file
holds the logic.

Search:  AND over all terms (a note matches when EVERY term appears in its
filename, title or body), ranked, top 15 by default. Falls back to OR when AND
finds nothing. INDEX.md / README.md / WorkLogs are never searched, so a hit is
always a real note and is never duplicated by its index bullet.

Sections: an INDEX.md is a list of "## Section" headings with "- [file](file)
 — hook" bullets under them. --sections lists the headings with counts,
--section <name> prints the bullets of the matching heading(s). An index with
no "##" headings is treated as one section named "All".

Links: --links <note> prints a note's summary and its note -> note links in
both directions, read from graph.json (written by notes-graph.py).
"""

import json
import os
import re
import shlex
import sys


def notes_root():
    """REMEMBER_ROOT from the environment, else ~/.config/remember/config, else ~/Notes."""
    root = os.environ.get("REMEMBER_ROOT")
    if not root:
        root = "~/Notes"
        try:
            with open(os.path.expanduser("~/.config/remember/config"), encoding="utf-8") as fh:
                for line in fh:
                    key, _, value = line.strip().partition("=")
                    if key == "REMEMBER_ROOT":
                        root = (shlex.split(value) or [""])[0] or root
        except OSError:
            pass
    return os.path.expanduser(os.path.expandvars(root))


BASE = os.environ.get("NOTES_BASE") or os.path.join(notes_root(), "Projects")
GRAPH = os.path.join(BASE, "graph.json")

SKIP_NAMES = {"INDEX.md", "README.md"}
SKIP_DIRS = {"WorkLogs", ".git", ".obsidian", "node_modules"}

BULLET = re.compile(r"^- \[([^\]]+)\]\(([^)]+)\)\s*[—–-]\s*(.*)$")
H2 = re.compile(r"^##\s+(.+?)\s*$")


def plural(n, word):
    return f"{n} {word}" if n == 1 else f"{n} {word}s"


DEFAULT_LIMIT = 15
BODY_CAP = 20
EARLY_LINES = 15


def usage(msg=None):
    if msg:
        print(f"notes-search: {msg}", file=sys.stderr)
    print(
        "usage: notes-search.sh [-n N] [--any] [--project NAME] <terms...>\n"
        "       notes-search.sh --sections [-p NAME]\n"
        "       notes-search.sh --section <name> [-p NAME]\n"
        "       notes-search.sh --links <note>\n"
        "\n"
        "  <terms...>        AND search (every term must appear); ranked results\n"
        "  --any             OR search instead of AND\n"
        "  -n N              max results (default 15)\n"
        "  --project NAME    search only shared/ + NAME/\n"
        "  --sections        list the sections of an index with note counts\n"
        "  --section <name>  print one section's bullets: the exact name if one matches,\n"
        "                    else every section whose name contains it\n"
        "  -p NAME           which index --section(s) reads (default: shared)\n"
        "  --links <note>    a note's summary, what it links to and what links to it\n"
        "                    (<note> = base-relative id or bare basename)",
        file=sys.stderr,
    )
    return 2


# ---------------------------------------------------------------- index parsing


def read_index(folder):
    """Return (path, [(section_name, [bullet_line, ...]), ...])."""
    path = os.path.join(BASE, folder, "INDEX.md")
    if not os.path.isfile(path):
        return path, None
    sections = []
    current = None
    with open(path, encoding="utf-8", errors="replace") as fh:
        for raw in fh:
            line = raw.rstrip("\n")
            m = H2.match(line)
            if m:
                current = (m.group(1), [])
                sections.append(current)
                continue
            if line.startswith("- "):
                if current is None:
                    current = ("All", [])
                    sections.append(current)
                current[1].append(line)
    return path, sections


def cmd_sections(folder):
    path, sections = read_index(folder)
    if sections is None:
        print(f"(no index at {path})")
        return 0
    if not sections:
        print(f"(index {path} has no bullets)")
        return 0
    for name, bullets in sections:
        print(f"- {name} ({plural(len(bullets), 'note')})")
    total = sum(len(b) for _, b in sections)
    print(f"{plural(len(sections), 'section')}, {plural(total, 'note')} in {folder}/INDEX.md")
    return 0


def cmd_section(folder, query):
    path, sections = read_index(folder)
    if sections is None:
        print(f"(no index at {path})")
        return 0
    q = query.lower()
    exact = [s for s in sections if s[0].lower() == q]
    hits = exact or [s for s in sections if q in s[0].lower()]
    if not hits:
        print(f"No section matching '{query}' in {folder}/INDEX.md. Sections:")
        for name, bullets in sections:
            print(f"- {name} ({plural(len(bullets), 'note')})")
        return 0
    for name, bullets in hits:
        print(f"## {name} ({plural(len(bullets), 'note')}) — {folder}/")
        for b in bullets:
            print(b)
        print()
    return 0


# ---------------------------------------------------------------- summaries


def load_summaries():
    """note relpath -> one-line hook. graph.json first, INDEX files as fallback."""
    summaries = {}
    try:
        with open(GRAPH, encoding="utf-8") as fh:
            graph = json.load(fh)
        for node in graph.get("nodes", []):
            if node.get("summary"):
                summaries[node["id"]] = node["summary"]
    except (OSError, ValueError, KeyError):
        pass
    if summaries:
        return summaries
    for root, dirs, files in os.walk(BASE):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
        if "INDEX.md" not in files:
            continue
        idx = os.path.join(root, "INDEX.md")
        with open(idx, encoding="utf-8", errors="replace") as fh:
            for line in fh:
                m = BULLET.match(line.strip())
                if m:
                    target = os.path.normpath(os.path.join(root, m.group(2)))
                    summaries[os.path.relpath(target, BASE)] = m.group(3).strip()
    return summaries


# ---------------------------------------------------------------- search


def note_files(project):
    roots = []
    if project:
        for folder in ("shared", project):
            p = os.path.join(BASE, folder)
            if os.path.isdir(p):
                roots.append(p)
        if not roots:
            roots = [BASE]
    else:
        roots = [BASE]
    out = []
    for base in roots:
        for root, dirs, files in os.walk(base):
            dirs[:] = [d for d in dirs if d not in SKIP_DIRS and not d.startswith(".")]
            for f in files:
                if f.endswith(".md") and f not in SKIP_NAMES:
                    out.append(os.path.join(root, f))
    return sorted(set(out))


def scan(path, terms, summary=""):
    """Read a file once; return a dict (rel, title, score, matched, line) or None."""
    try:
        with open(path, encoding="utf-8", errors="replace") as fh:
            lines = fh.read().split("\n")
    except OSError:
        return None

    rel = os.path.relpath(path, BASE)
    name = os.path.basename(path).lower()
    title = ""
    headings = []
    for line in lines:
        if not title and line.startswith("# "):
            title = line[2:].strip()
        elif line.startswith("## "):
            headings.append(line[3:].strip())
    heading_blob = " ".join(headings).lower()
    title_l = title.lower()
    summary_l = summary.lower()

    score = 0
    matched = set()
    first_line = {}
    lowered = [line.lower() for line in lines]

    for term in terms:
        hit = False
        if term in name or term in title_l:
            score += 10
            hit = True
        if term in heading_blob:
            score += 3
            hit = True
        if term in summary_l:
            score += 5
            hit = True
        occurrences = 0
        for i, line in enumerate(lowered):
            c = line.count(term)
            if c:
                occurrences += c
                if term not in first_line:
                    first_line[term] = i
        if occurrences:
            score += min(occurrences, BODY_CAP)
            hit = True
        if hit:
            matched.add(term)

    if not matched:
        return None

    for term in matched:
        if first_line.get(term, 10**9) < EARLY_LINES:
            score += 2

    best_i, best_hits = None, 0
    for skip_headings in (True, False):
        for i, line in enumerate(lowered):
            if not line.strip():
                continue
            if skip_headings and line.startswith("#"):
                continue
            hits = sum(1 for t in matched if t in line)
            if hits > best_hits:
                best_i, best_hits = i, hits
                if hits == len(matched):
                    break
        if best_i is not None:
            break

    best_line = None
    if best_i is not None:
        text = " ".join(lines[best_i].split())
        if len(text) > 140:
            text = text[:137] + "..."
        best_line = (best_i + 1, text)

    return {
        "rel": rel,
        "title": title or os.path.splitext(os.path.basename(path))[0],
        "score": score,
        "matched": matched,
        "line": best_line,
    }


def cmd_search(terms, project, require_all, limit):
    terms = [t.lower() for t in terms]
    summaries = load_summaries()
    scanned = [
        r
        for r in (
            scan(p, terms, summaries.get(os.path.relpath(p, BASE), ""))
            for p in note_files(project)
        )
        if r
    ]

    mode = "AND"
    results = scanned
    if require_all:
        results = [r for r in scanned if len(r["matched"]) == len(terms)]
        if not results and scanned:
            mode = "OR (fallback)"
            results = scanned
    else:
        mode = "OR"

    results.sort(key=lambda r: (-r["score"], r["rel"]))

    scope = f"shared/ + {project}/" if project else "whole base"
    print(f"Search: {' '.join(terms)}  [{mode}, {scope}]")
    if mode == "OR (fallback)":
        print("No note contains every term — showing notes matching ANY term.")
    print()

    if not results:
        print("No notes matched. Try broader terms, or this may be new knowledge worth recording.")
        return 0

    shown = results[:limit]
    for i, r in enumerate(shown, 1):
        print(f"{i}. {r['rel']} — {r['title']}")
        summary = summaries.get(r["rel"])
        if summary:
            print(f"   {summary}")
        if r["line"]:
            print(f"   L{r['line'][0]}: {r['line'][1]}")
    print()
    print(f"{plural(len(results), 'note')} matched (showing {len(shown)})")
    return 0


# ---------------------------------------------------------------- links


def cmd_links(query):
    try:
        with open(GRAPH, encoding="utf-8") as fh:
            graph = json.load(fh)
    except (OSError, ValueError):
        print(f"(no readable graph at {GRAPH}; run notes-graph.py)")
        return 1
    nodes = {n["id"]: n for n in graph.get("nodes", [])}
    q = query[:-3] if query.endswith(".md") else query
    base = lambda i: os.path.splitext(os.path.basename(i))[0].lower()
    hits = [i for i in nodes if i in (query, q + ".md")] or [
        i for i in nodes if base(i) == os.path.basename(q).lower()
    ]
    if len(hits) != 1:
        close = hits or sorted(i for i in nodes if os.path.basename(q).lower() in base(i))
        print(f"No single note matches '{query}'." + (" Closest:" if close else ""))
        for i in close[:20]:
            print(f"- {i} — {nodes[i]['title']}")
        return 1
    nid = hits[0]
    node = nodes[nid]
    edges = graph.get("edges", [])
    print(f"{nid} — {node['title']}")
    if node.get("summary"):
        print(f"   {node['summary']}")
    for label, ids in (
        ("Links to:", sorted({t for f, t in edges if f == nid})),
        ("Linked from:", sorted({f for f, t in edges if t == nid})),
    ):
        print(label)
        for i in ids:
            print(f"- {i} — {nodes[i]['title'] if i in nodes else '?'}")
        if not ids:
            print("- (none)")
    return 0


# ---------------------------------------------------------------- args


def main(argv):
    terms = []
    project = None
    index_folder = None
    section = None
    list_sections = False
    require_all = True
    limit = DEFAULT_LIMIT

    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "--any":
            require_all = False
        elif a == "--sections":
            list_sections = True
        elif a == "--section":
            i += 1
            if i >= len(argv):
                return usage("--section needs a name")
            section = argv[i]
        elif a == "--links":
            i += 1
            if i >= len(argv):
                return usage("--links needs a note")
            return cmd_links(argv[i])
        elif a in ("-p", "--project"):
            i += 1
            if i >= len(argv):
                return usage(f"{a} needs a project name")
            project = argv[i]
            index_folder = argv[i]
        elif a == "-n":
            i += 1
            if i >= len(argv) or not argv[i].isdigit():
                return usage("-n needs a number")
            limit = max(1, int(argv[i]))
        elif a in ("-h", "--help"):
            return usage()
        elif a.startswith("-"):
            return usage(f"unknown option {a}")
        else:
            terms.append(a)
        i += 1

    if list_sections or section is not None:
        folder = index_folder or "shared"
        if section is not None:
            return cmd_section(folder, section)
        return cmd_sections(folder)

    if not terms:
        return usage("no search terms")
    return cmd_search(terms, project, require_all, limit)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
