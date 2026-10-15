#!/usr/bin/env python3
"""Generate a compact knowledge-graph of the learnings base, or lint it.

python3 notes-graph.py          writes <base>/graph.json: every note (id, title,
                                summary, also_in = other indexes that list it)
                                plus note -> note links, the unindexed notes and
                                the broken links.
python3 notes-graph.py --check  writes nothing; prints a lint report of the base
                                and exits 1 when it finds anything.

NOTE: this is NOT Obsidian's .obsidian/graph.json (that's only view settings).
"""
import json
import os
import re
import shlex
import sys
from datetime import date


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


BASE = os.path.join(notes_root(), "Projects")

SKIP_NAMES = {"INDEX.md", "README.md"}
SKIP_DIRS = {"WorkLogs", ".git", ".obsidian", "node_modules"}

FENCE = re.compile(r"```.*?```", re.S)
INLINE_CODE = re.compile(r"`[^`\n]*`")
MD_LINK = re.compile(r"\]\(([^)\s]+?\.md)(?:#[^)]*)?\)")
WIKILINK = re.compile(r"\[\[([^\[\]\n]+?)\]\]")
INDEX_ITEM = re.compile(r"^- \[[^\]]+\]\(([^)]+?\.md)\)\s*[—–-]\s*(.+)$")
BULLET_SHAPE = re.compile(r"^- \[[^\]]+\]\([^)\s]+\.md\) — (.+)$")
SUMMARY_CAP = 120
HOOK_CAP = 80


def md_files(base):
    out = []
    for root, dirs, files in os.walk(base):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
        out += [os.path.join(root, f) for f in files if f.endswith(".md")]
    return sorted(out)


def title_of(path):
    try:
        with open(path, encoding="utf-8") as fh:
            for line in fh:
                if line.startswith("# "):
                    return line[2:].strip()
    except OSError:
        pass
    return os.path.splitext(os.path.basename(path))[0]


def rel(path):
    return os.path.relpath(path, BASE)


def folder_of(r):
    return os.path.dirname(r) or "."


def stem(name):
    name = os.path.basename(name.strip())
    return (name[:-3] if name.lower().endswith(".md") else name).lower()


def cap(text):
    return text if len(text) <= SUMMARY_CAP else text[:SUMMARY_CAP - 1].rstrip() + "…"


def read_indexes(index_paths):
    """Return {index relpath: [(lineno, line, under_h2), ...]} for every "- " line."""
    out = {}
    for p in index_paths:
        rows, under_h2 = [], False
        with open(p, encoding="utf-8", errors="replace") as fh:
            for n, raw in enumerate(fh, 1):
                line = raw.rstrip("\n")
                if line.startswith("## "):
                    under_h2 = True
                elif line.startswith("# "):
                    under_h2 = False
                elif line.startswith("- "):
                    rows.append((n, line, under_h2))
        out[rel(p)] = rows
    return out


def extract_links(text):
    text = INLINE_CODE.sub("", FENCE.sub("", text))
    return MD_LINK.findall(text), WIKILINK.findall(text)


def build():
    files = md_files(BASE)
    notes = [p for p in files if os.path.basename(p) not in SKIP_NAMES]
    note_ids = {rel(p) for p in notes}
    by_stem = {}
    for r in sorted(note_ids):
        by_stem.setdefault(stem(r), []).append(r)
    indexes = read_indexes([p for p in files if os.path.basename(p) == "INDEX.md"])

    hooks, indexed_in, bullets = {}, {}, []
    for idx, rows in indexes.items():
        idx_folder = folder_of(idx)
        for n, line, under_h2 in rows:
            m = INDEX_ITEM.match(line.strip())
            if not m:
                continue
            target = rel(os.path.normpath(os.path.join(BASE, idx_folder, m.group(1))))
            bullets.append((idx, n, target))
            hooks.setdefault(target, {})[idx_folder] = m.group(2).strip()
            indexed_in.setdefault(target, [])
            if idx_folder not in indexed_in[target]:
                indexed_in[target].append(idx_folder)

    def resolve_wiki(key, src):
        cands = by_stem.get(key, [])
        for c in cands:
            if folder_of(c) == folder_of(src):
                return c
        for c in cands:
            if folder_of(c) == "shared":
                return c
        return cands[0] if cands else None

    def resolve_md(link, src_path):
        if "://" in link:
            return None, True
        for base_dir in (os.path.dirname(src_path), BASE):
            t = os.path.normpath(os.path.join(base_dir, link))
            if os.path.exists(t):
                return rel(t), True
        return None, False

    nodes, edges, broken, unindexed, seen = [], [], [], [], set()
    for p in notes:
        r = rel(p)
        folder = folder_of(r)
        own = hooks.get(r, {})
        summary = own.get(folder) or next(iter(own.values()), "")
        node = {"id": r, "title": title_of(p), "summary": cap(summary)}
        also_in = sorted(f for f in indexed_in.get(r, []) if f != folder)
        if also_in:
            node["also_in"] = also_in
        if not indexed_in.get(r):
            unindexed.append(r)
        nodes.append(node)
        try:
            with open(p, encoding="utf-8", errors="replace") as fh:
                md, wiki = extract_links(fh.read())
        except OSError:
            continue
        targets = []
        for link in md:
            t, ok = resolve_md(link, p)
            if not ok:
                broken.append({"from": r, "link": link})
            elif t in note_ids:
                targets.append(t)
        for raw in wiki:
            key = stem(re.split(r"[|#]", raw, maxsplit=1)[0])
            if key in ("", "index", "readme"):
                continue
            t = resolve_wiki(key, r)
            if t:
                targets.append(t)
            else:
                broken.append({"from": r, "link": f"[[{raw}]]"})
        for t in targets:
            if t != r and (r, t) not in seen:
                seen.add((r, t))
                edges.append([r, t])

    linked = {e[0] for e in edges} | {e[1] for e in edges}
    unlinked = sorted(n["id"] for n in nodes if n["id"] not in linked)
    folders = {}
    for n in nodes:
        f = folder_of(n["id"])
        folders[f] = folders.get(f, 0) + 1

    graph = {
        "generated": date.today().isoformat(),
        "stats": {"notes": len(nodes), "edges": len(edges), "unlinked": len(unlinked)},
        "folders": dict(sorted(folders.items(), key=lambda kv: -kv[1])),
        "unindexed": unindexed,
        "broken": broken,
        "nodes": nodes,
        "edges": edges,
    }
    return graph, indexes, bullets


def check(graph, indexes, bullets):
    dupes, seen = [], set()
    for idx, n, t in bullets:
        if (idx, t) in seen:
            dupes.append(f"{idx}:{n}: {t}")
        seen.add((idx, t))
    shape, long_hooks = [], []
    for idx, rows in indexes.items():
        for n, line, under_h2 in rows:
            if not under_h2:
                continue
            m = BULLET_SHAPE.match(line.strip())
            if not m:
                shape.append(f"{idx}:{n}: {line[:100]}")
            elif len(m.group(1).strip()) > HOOK_CAP:
                long_hooks.append(f"{idx}:{n}:{len(m.group(1).strip())}")
    shared_headings = []
    shared_index = os.path.join(BASE, "shared", "INDEX.md")
    if os.path.exists(shared_index):
        with open(shared_index, encoding="utf-8", errors="replace") as fh:
            shared_headings = [l[3:].strip().lower() for l in fh if l.startswith("## ")]
    unknown_shared = []
    for idx in indexes:
        path = idx if os.path.isabs(idx) else os.path.join(BASE, idx)
        if os.path.basename(os.path.dirname(path)) == "shared" or not os.path.exists(path):
            continue
        with open(path, encoding="utf-8", errors="replace") as fh:
            for line in fh:
                if line.startswith("## "):
                    break
                if line.startswith("Shared sections:"):
                    for name in line[len("Shared sections:"):].split(";"):
                        name = name.strip()
                        if name and not any(name.lower() in h for h in shared_headings):
                            unknown_shared.append(f"{idx}: {name}")
    groups = [
        ("broken", "Broken links", [f"{b['from']}: {b['link']}" for b in graph["broken"]]),
        ("unindexed", "Notes with no index bullet", graph["unindexed"]),
        ("missing", "Index bullets pointing at a missing file",
         [f"{idx}:{n}: {t}" for idx, n, t in bullets if not os.path.exists(os.path.join(BASE, t))]),
        ("duplicate", "Same target bulleted twice in one index", dupes),
        ("shape", "Bullets not shaped '- [x](y.md) — hook'", shape),
        ("long-hook", f"Hooks longer than {HOOK_CAP} chars (file:line:length)", long_hooks),
        ("shared-sections", "'Shared sections:' names with no shared heading", unknown_shared),
    ]

    total = 0
    for _key, heading, items in groups:
        if not items:
            continue
        total += len(items)
        print(f"## {heading} ({len(items)})")
        for item in items:
            print(item)
        print()
    print(f"{total} findings (" + ", ".join(f"{k} {len(i)}" for k, _h, i in groups) + ")")
    return 1 if total else 0


def main(argv):
    graph, indexes, bullets = build()
    if "--check" in argv:
        return check(graph, indexes, bullets)
    out = os.path.join(BASE, "graph.json")
    with open(out, "w", encoding="utf-8") as fh:
        json.dump(graph, fh, separators=(",", ":"), ensure_ascii=False)
        fh.write("\n")
    s = graph["stats"]
    print(f"wrote {out}: {s['notes']} notes, {s['edges']} edges, "
          f"{s['unlinked']} unlinked, {len(graph['broken'])} broken")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
