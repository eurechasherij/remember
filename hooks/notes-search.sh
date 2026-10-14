#!/usr/bin/env bash
# Search the learnings base for known knowledge before debugging from scratch.
#
#   notes-search.sh <terms...>            AND search (every term), ranked, top 15
#   notes-search.sh --any <terms...>      OR search
#   notes-search.sh -n 25 <terms...>      more results
#   notes-search.sh --project myapp <terms...>   only shared/ + myapp/
#   notes-search.sh --sections            list the shared index sections
#   notes-search.sh --section laravel     print one section's bullets
#   notes-search.sh --section deploy -p myapp   same, from a project index
#   notes-search.sh --links lando         a note's summary + links in and out (graph.json)
#
# Notes only: INDEX.md, README.md and WorkLogs are never searched, so a hit is
# a real note and is not duplicated by its index bullet.

exec python3 "$(dirname "${BASH_SOURCE[0]}")/notes-search.py" "$@"
