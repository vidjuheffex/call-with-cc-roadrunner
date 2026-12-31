"""Rasterize trusted SXML templates offline in one Chromium session per build."""

import json
import sys
from pathlib import Path
from tempfile import NamedTemporaryFile

from playwright.sync_api import sync_playwright


def render(page, markup, script, output):
    """Capture the template once its layout has settled."""
    page.set_content(markup)
    page.evaluate(script)
    data = page.screenshot()
    with NamedTemporaryFile(dir=".cache", delete_on_close=False) as temp:
        temp.write(data)
        temp.close()
        Path(temp.name).replace(output)


def main(fonts, jobs):
    """Render the supplied batch using only assets from the local manifest."""
    style = Path("publishing/social.css").read_text()
    script = Path("publishing/social.js").read_text()
    urls = set(fonts)
    for _, _, images in jobs:
        urls.update(images)
    assets = {}
    for url in urls:
        if not url.startswith(("/assets/", "/.cache/")) or ".." in Path(url).parts:
            raise ValueError(url)
        assets[url] = Path(url[1:])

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

    with sync_playwright() as engine:
        browser = engine.chromium.launch()
        page = browser.new_page(viewport={"width": 1200, "height": 630})
        page.route("**/*", serve)
        page.goto(origin)
        for url, markup, _ in jobs:
            output = Path("assets/social") / Path(url).name
            render(page, f"<!doctype html><style>{style}</style>{markup}", script, output)
        browser.close()


if __name__ == "__main__":
    main(*json.load(sys.stdin))
