"""Check the static artifact against the same public snapshot used to build it."""

import json
import re
import sys
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlsplit

ROOT = Path("dist")


class Page(HTMLParser):
    """Check URLs as they appear in the deployed files, including project prefixes."""

    def __init__(self, file, prefix):
        super().__init__()
        self.file = file
        self.prefix = prefix
        self.links = set()
        self.tags = []
        self.feed(file.read_text())
        self.close()

    def handle_starttag(self, tag, attrs):
        self.tags.append(tag)
        for key, value in attrs:
            if key not in {"href", "src"} or not value or not value.startswith("/"):
                continue
            path = unquote(urlsplit(value).path)
            assert path.startswith(self.prefix), (self.file, path)
            self.links.add(path)
            dest = ROOT / path.removeprefix(self.prefix)
            if dest.is_dir():
                dest /= "index.html"
            assert dest.is_file(), (self.file, dest)


def verify(prefix):
    """Require complete coverage of every UID and film, and no server files."""
    catalog = json.loads(Path(".cache/catalog.json").read_text())
    posts, films = catalog["posts"], catalog["films"]
    pages = {
        file.relative_to(ROOT).as_posix(): Page(file, prefix)
        for file in ROOT.rglob("*.html")
    }
    assert len(pages) == 2 + len(posts)
    credits = pages["filmography/index.html"]
    stills = {prefix + str(path.relative_to(ROOT)) for path in (ROOT / "assets/wb").glob("*.jpg")}
    assert len(stills) == 17 and stills <= credits.links
    assert credits.tags.count("h3") == len(films) + len(stills)
    for post in posts:
        slug, blocks = post["uid"], post["blocks"]
        cover = ROOT / "assets" / "covers" / f"{slug}.svg"
        assert cover.is_file() == (not post["hero"]), cover
        expected = post["hero"] or f"/assets/covers/{slug}.svg"
        assert prefix + expected.lstrip("/") in pages["index.html"].links, slug
        link = f"post/{slug}/"
        assert prefix + link in pages["index.html"].links
        page = pages[link + "index.html"]
        assert page.tags.count("article") == 1
        assert page.tags.count("video") == len(blocks) // 2
        assert "script" not in page.tags
    for css in ROOT.rglob("*.css"):
        for asset in re.findall(r"""url\(['"]?(/[^)'"]+)""", css.read_text()):
            assert (
                asset.startswith(prefix)
                and (ROOT / asset.removeprefix(prefix)).is_file()
            ), asset
    assert not list(ROOT.rglob("*.py")) and not list(ROOT.rglob("*.json"))
    print(
        f"Verified {len(pages)} pages, {len(posts)} articles and {len(films) + len(stills)} productions."
    )


if __name__ == "__main__":
    verify(sys.argv[1].rstrip("/") + "/")
