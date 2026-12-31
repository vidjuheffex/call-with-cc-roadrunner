"""Check the static artifact against the same public snapshot used to build it."""

import json
import os
import re
import struct
import subprocess
import tempfile
import sys
import xml.etree.ElementTree as ET
from datetime import datetime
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
        self.images = []
        self.meta = {}
        self.schema = None
        self.in_schema = False
        self.feed(file.read_text())
        self.close()

    def handle_starttag(self, tag, attrs):
        self.tags.append(tag)
        fields = dict(attrs)
        if tag == "img":
            self.images.append(fields)
            if fields["src"].startswith(self.prefix + "assets/prismic/"):
                assert int(fields["width"]) > 0 and int(fields["height"]) > 0
            if "srcset" in fields:
                assert fields["sizes"]
                for candidate in fields["srcset"].split(","):
                    url, width = candidate.split()
                    assert width.endswith("w") and int(width[:-1]) > 0
                    assert url.startswith(self.prefix)
                    assert (ROOT / url.removeprefix(self.prefix)).is_file()
        if tag == "script":
            self.in_schema = fields.get("type") == "application/ld+json"
        if tag == "link" and fields.get("type") == "application/atom+xml":
            assert fields["rel"] == "alternate"
            self.meta["feed"] = fields["href"]
        if tag == "meta":
            self.meta[fields.get("property") or fields.get("name")] = fields.get("content")
        if tag == "link" and fields.get("rel") == "canonical":
            self.meta["canonical"] = fields["href"]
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


    def handle_data(self, data):
        if self.in_schema:
            assert self.schema is None
            self.schema = json.loads(data)

    def handle_endtag(self, tag):
        if tag == "script":
            self.in_schema = False


def verify_discovery(posts, pages, origin):
    """Compare generated XML to the published revision and canonical HTML."""
    atom = "{http://www.w3.org/2005/Atom}"
    sm = "{http://www.sitemaps.org/schemas/sitemap/0.9}"
    feed = ET.parse(ROOT / "feed.xml").getroot()
    assert feed.tag == atom + "feed"
    assert feed.find(atom + "link[@rel='self']").get("href") == origin + "feed.xml"
    entries = feed.findall(atom + "entry")
    assert len(entries) == len(posts)
    urls = ET.parse(ROOT / "sitemap.xml").getroot().findall(sm + "url")
    locations = {item.findtext(sm + "loc"): item.findtext(sm + "lastmod") for item in urls}
    assert len(urls) == len(pages)
    assert set(locations) == {page.meta["canonical"] for page in pages.values()}
    assert f"Sitemap: {origin}sitemap.xml" in (ROOT / "robots.txt").read_text().splitlines()
    for entry, post in zip(entries, posts, strict=True):
        path = f"post/{post['uid']}/"
        page = pages[path + "index.html"]
        url = origin + path
        assert entry.findtext(atom + "id") == entry.find(atom + "link").get("href") == url
        assert entry.findtext(atom + "title") == page.schema["headline"] == page.meta["og:title"]
        assert entry.findtext(atom + "summary") == page.meta["description"]
        tags = [tag.get("term") for tag in entry.findall(atom + "category")]
        assert tags == page.schema["keywords"] == list(dict.fromkeys(post["tags"]))
        published = datetime.fromisoformat(post["first_publication_date"]).isoformat()
        modified = datetime.fromisoformat(post["last_publication_date"]).isoformat()
        assert entry.findtext(atom + "published") == page.schema["datePublished"] == published
        assert entry.findtext(atom + "updated") == page.schema["dateModified"] == locations[url] == modified
    assert feed.findtext(atom + "updated") == max(e.findtext(atom + "updated") for e in entries)


def verify(prefix):
    """Require complete coverage of every UID and film, and no server files."""
    rows = json.loads(Path(".cache/call-with-cc-post.json").read_text())
    assert rows and all(row["type"] == "post" for row in rows)
    posts = rows
    pages = {
        file.relative_to(ROOT).as_posix(): Page(file, prefix)
        for file in ROOT.rglob("*.html")
    }
    missing = pages.pop("404.html")
    assert missing.meta["robots"] == "noindex" and "canonical" not in missing.meta
    assert missing.schema is None and prefix in missing.links
    assert len(pages) == 3 + len(posts)
    assert "scheme/index.html" in pages
    assert all(prefix + "scheme" in page.links or prefix + "scheme/" in page.links for page in pages.values())
    origin = "https://www.call-with.cc/"
    verify_discovery(posts, pages, origin)
    images = set()
    for path, page in pages.items():
        meta = page.meta
        assert meta["feed"] == prefix + "feed.xml"
        schema = page.schema
        assert schema["@context"] == "https://schema.org"
        assert schema["url"] == meta["canonical"] and schema["image"] == meta["og:image"]
        assert schema["description"] == meta["description"]
        assert schema["author"]["name"] == meta["author"]
        assert schema["@type"] == (
            "BlogPosting" if path.startswith("post/") else
            "Blog" if path == "index.html" else "CollectionPage"
        )
        assert meta["og:url"] == meta["canonical"] == origin + path.removesuffix("index.html")
        assert meta["og:type"] == ("article" if path.startswith("post/") else "website")
        assert meta["description"] == meta["og:description"] == meta["twitter:description"]
        assert meta["description"] and meta["og:title"] == meta["twitter:title"]
        assert meta["twitter:card"] == "summary_large_image"
        url = meta["og:image"]
        assert url == meta["twitter:image"] and url.startswith(origin + "assets/social/")
        image = ROOT / url.removeprefix(origin)
        with image.open("rb") as stream:
            header = stream.read(24)
        assert header.startswith(b"\x89PNG") and struct.unpack(">II", header[16:]) == (1200, 630)
        images.add(image)
    assert images == set((ROOT / "assets/social").glob("*.png"))
    credits = pages["filmography/index.html"]
    stills = {
        prefix + str(path.relative_to(ROOT))
        for group in ("wb", "vfx")
        for path in (ROOT / "assets" / group).iterdir()
        if path.is_file()
    }
    assert stills <= credits.links
    assert not any(link.startswith(prefix + "assets/prismic/") for link in credits.links)
    assert credits.tags.count("h3") == len(stills)
    thumbs = [img for img in pages["index.html"].images if img.get("loading") == "lazy"]
    assert len(thumbs) == len(posts)
    for post, thumb in zip(posts, thumbs, strict=True):
        slug = post["uid"]
        data = post["data"]
        hero = (data.get("hero_image") or {}).get("url")
        cover = ROOT / "assets" / "covers" / f"{slug}.svg"
        assert cover.is_file() == (not hero), cover
        if not hero:
            assert prefix + f"assets/covers/{slug}.svg" in pages["index.html"].links
        link = f"post/{slug}/"
        assert prefix + link in pages["index.html"].links
        page = pages[link + "index.html"]
        assert page.tags.count("article") == 1
        if hero:
            media = {link for link in page.links if link.startswith(prefix + "assets/prismic/")}
            assert media and thumb["src"] not in media, slug
            assert thumb["src"].endswith(".webp") and int(thumb["width"]) <= 320
            assert page.images[0]["class"] == "hero"
            assert page.images[0]["fetchpriority"] == "high"
            for image in page.images[1:]:
                if image["src"].startswith(prefix + "assets/prismic/"):
                    assert image["loading"] == "lazy"
        videos = sum(
            block["text"].count('<video src="https://prismic-io.s3.amazonaws.com/call-with-cc/')
            for block in data["content"]
        )
        assert page.tags.count("video") == videos, slug
        assert page.tags.count("script") == 1  # Only the JSON-LD data block.
    for css in ROOT.rglob("*.css"):
        for asset in re.findall(r"""url\(['"]?(/[^)'"]+)""", css.read_text()):
            assert (
                asset.startswith(prefix)
                and (ROOT / asset.removeprefix(prefix)).is_file()
            ), asset
    assert not list(ROOT.rglob("*.py")) and not list(ROOT.rglob("*.json"))
    print(
        f"Verified feed, sitemap, robots.txt, 404, {len(pages)} pages, {len(posts)} articles and {len(stills)} productions."
    )


def check_cached_export(prefix):
    """Rebuild from the published snapshot and compare every exported byte."""
    with tempfile.TemporaryDirectory() as tmp:
        output = Path(tmp) / "site"
        subprocess.run(
            ["roadrunner", "export", "site.scm", "--base-path", prefix, "-o", str(output)],
            env={**os.environ, "PRISMIC_CACHED": "1"},
            check=True,
        )
        expected = {file.relative_to(ROOT) for file in ROOT.rglob("*") if file.is_file()}
        actual = {file.relative_to(output) for file in output.rglob("*") if file.is_file()}
        assert expected == actual, expected ^ actual
        for path in expected:
            assert (ROOT / path).read_bytes() == (output / path).read_bytes(), path
        print(f"Cached export matched all {len(expected)} files.")


if __name__ == "__main__":
    prefix = sys.argv[1].rstrip("/") + "/"
    if "--cached" in sys.argv:
        check_cached_export(prefix)
    else:
        verify(prefix)
