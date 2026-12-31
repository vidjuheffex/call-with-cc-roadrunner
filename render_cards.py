"""Rasterize trusted SXML templates offline in one Chromium session per build."""

import hashlib
import json
import re
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright


def render(page, markup, script, output):
    """Capture the template once its layout has settled."""
    page.set_content(markup)
    page.evaluate(script)
    data = page.screenshot()
    temp = Path(".cache") / output.name
    temp.write_bytes(data)
    temp.replace(output)


def main(cards):
    """Return immutable image URLs keyed by canonical page path."""
    directory = Path("assets/social")
    directory.mkdir(exist_ok=True)
    style = Path("social.css").read_text()
    script = Path("social.js").read_text()
    assets = {url: Path(url[1:]) for url in re.findall(r"url\((.*?)\)", style)}
    base = hashlib.sha256(Path(__file__).read_bytes() + style.encode() + script.encode())
    for font in assets.values():
        base.update(font.read_bytes())
    jobs = {}
    urls = {}
    for key, card in cards.items():
        digest = base.copy()
        digest.update(card.encode())
        for url in re.findall(r'<img src="([^"]+)"', card):
            if not url.startswith(("/assets/", "/.cache/")) or ".." in Path(url).parts:
                raise ValueError(url)
            assets[url] = Path(url[1:])
            digest.update(assets[url].read_bytes())
        output = directory / (digest.hexdigest()[:24] + ".png")
        urls[key] = "/" + output.as_posix()
        if not output.exists():
            jobs[output] = f"<!doctype html><style>{style}</style>{card}"

    origin = "http://cards.local"

    def serve(route):
        """Allow only the local files referenced by the templates."""
        url = route.request.url.removeprefix(origin)
        if url == "/":
            route.fulfill(content_type="text/html", body="<!doctype html>")
        elif url in assets:
            route.fulfill(path=assets[url])
        else:
            route.abort()

    if jobs:
        with sync_playwright() as engine:
            browser = engine.chromium.launch()
            page = browser.new_page(viewport={"width": 1200, "height": 630})
            page.route("**/*", serve)
            page.goto(origin)
            for output, markup in jobs.items():
                render(page, markup, script, output)
            browser.close()
    for file in directory.glob("*.png"):
        if re.fullmatch("[a-f0-9]{24}", file.stem) and "/" + file.as_posix() not in urls.values():
            file.unlink()
    return urls


if __name__ == "__main__":
    json.dump(main(json.load(sys.stdin)), sys.stdout)
