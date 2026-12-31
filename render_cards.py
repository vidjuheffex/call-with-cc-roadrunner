"""Rasterize trusted SXML templates offline in one Chromium session per build."""

import hashlib
import json
import re
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright


def render(page, markup, output):
    """Fit the headline after web fonts load and freeze animated demos."""
    page.set_content(markup)
    page.evaluate(r"""async () => {
        await document.fonts.ready;
        for (const image of [...document.images]) {
            await image.decode();
            const animated = /\.gif$/i.test(image.src);
            if (animated) {
                const frame = await createImageBitmap(await (await fetch(image.src)).blob());
                const canvas = document.createElement('canvas');
                canvas.width = frame.width;
                canvas.height = frame.height;
                canvas.getContext('2d').drawImage(frame, 0, 0);
                image.src = canvas.toDataURL();
            }
            // Keep wide screenshots, logos and captions readable at card size.
            if (animated || image.src.includes('/assets/prismic/') &&
                (image.naturalWidth > image.naturalHeight * 1.2 || image.naturalWidth < 520)) {
                const backdrop = image.cloneNode();
                backdrop.className = 'backdrop';
                image.before(backdrop);
                await backdrop.decode();
                image.className = 'demo';
                await image.decode();
            }
        }
        const title = document.querySelector('h1');
        for (let size = 84; size >= 20; size -= 2) {
            title.style.fontSize = size + 'px';
            if (title.parentElement.offsetHeight <= 350 && title.scrollWidth <= title.clientWidth) return;
        }
        throw Error('Oversized title: ' + title.innerText);
    }""")
    data = page.screenshot()
    temp = Path(".cache") / output.name
    temp.write_bytes(data)
    temp.replace(output)


def main(cards):
    """Return immutable image URLs in the same order as the input cards."""
    directory = Path("assets/social")
    directory.mkdir(exist_ok=True)
    style = Path("social.css").read_text()
    assets = {url: Path(url[1:]) for url in re.findall(r"url\((.*?)\)", style)}
    base = hashlib.sha256(Path(__file__).read_bytes() + style.encode())
    for font in assets.values():
        base.update(font.read_bytes())
    jobs = {}
    urls = []
    for card in cards:
        digest = base.copy()
        digest.update(card.encode())
        for url in re.findall(r'<img src="([^"]+)"', card):
            if not url.startswith(("/assets/", "/.cache/journal.svg")) or ".." in Path(url).parts:
                raise ValueError(url)
            assets[url] = Path(url[1:])
            digest.update(assets[url].read_bytes())
        output = directory / (digest.hexdigest()[:24] + ".png")
        urls.append("/" + output.as_posix())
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
                render(page, markup, output)
            browser.close()
    for file in directory.glob("*.png"):
        if re.fullmatch("[a-f0-9]{24}", file.stem) and "/" + file.as_posix() not in urls:
            file.unlink()
    return urls


if __name__ == "__main__":
    json.dump(main(json.load(sys.stdin)), sys.stdout)
