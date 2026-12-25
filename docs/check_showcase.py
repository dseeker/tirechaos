#!/usr/bin/env python3
"""Check relative links and GitHub heading anchors in the player-facing docs.

Does not probe external links or run the game. For runtime testing see
../godot/tests/run_campaign_qa.py and ../godot/WEB-DEPLOYMENT.md.
"""
from pathlib import Path
import re
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[1]
DOCS = ("README.md", "docs/PLAYING.md", "docs/screenshots/README.md", "ROADMAP.md", "godot/NEXT-GEN-CAREER.md", "godot/README.md")
LINK = re.compile(r"\]\(([^\s)]+)\)")


def anchors(path):
    seen = {}
    result = set()
    for heading in re.findall(r"^#{1,6}\s+(.+?)\s*#*\s*$", path.read_text(), re.M):
        slug = re.sub(r"[^\w\- ]", "", heading.lower()).replace(" ", "-")
        n = seen.get(slug, 0)
        seen[slug] = n + 1
        result.add(f"{slug}-{n}" if n else slug)
    return result


def main():
    errors = []
    checked = 0
    for document in DOCS:
        src = ROOT / document
        for url in LINK.findall(src.read_text()):
            v = urlsplit(url)
            if v.scheme or v.netloc:
                continue
            checked += 1
            dst = (src.parent / unquote(v.path)).resolve() if v.path else src
            if not dst.is_relative_to(ROOT) or not dst.exists():
                errors.append(f"{document}: missing or out-of-tree target {url}")
            elif v.fragment and dst.suffix.lower() == ".md" and unquote(v.fragment) not in anchors(dst):
                errors.append(f"{document}: missing heading {url}")
    print(f"Checked {checked} relative Markdown links in {len(DOCS)} documents")
    for err in errors:
        print(err)
    if errors:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
