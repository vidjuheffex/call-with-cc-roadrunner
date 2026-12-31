"""Exercise the exported site on an ordinary static HTTP server."""

import json
import sys
import tempfile
import threading
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from playwright.sync_api import expect, sync_playwright


def check(base):
    """Check responsive layout, asset loading, search, filters and deep links."""
    with tempfile.TemporaryDirectory() as temp, sync_playwright() as pw:
        root = Path("dist").resolve()
        if base:
            mount = Path(temp) / base.strip("/")
            mount.parent.mkdir(parents=True, exist_ok=True)
            mount.symlink_to(root, target_is_directory=True)
        handler = partial(SimpleHTTPRequestHandler, directory=temp if base else root)
        with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
            threading.Thread(target=server.serve_forever, daemon=True).start()
            origin = f"http://127.0.0.1:{server.server_port}{base}/"
            browser = pw.chromium.launch()
            errors = []

            def open_page(*, scripts):
                """Run layout checks offline and enable scripts only for interaction tests."""
                page = browser.new_page(java_script_enabled=scripts)
                page.on("pageerror", lambda error: errors.append(str(error)))
                page.on("response", lambda r: errors.append(r.url) if r.status >= 400 else None)
                page.route(
                    "https://prismic-io.s3.amazonaws.com/**", lambda route: route.abort()
                )
                return page

            page = open_page(scripts=False)
            for file in sorted(root.rglob("*.html")):
                url = origin + file.relative_to(root).as_posix().removesuffix(
                    "index.html"
                )
                page.goto(url)
                if file == root / "scheme/index.html":
                    expect(page.locator("nav [aria-current]")).to_have_text("Scheme")
                    community = page.get_by_role("list", name="Community")
                    invite = community.get_by_role("link", name="Join the Scheme Discord")
                    expect(invite).to_have_attribute("href", "https://discord.gg/ZcTYrdx")
                    tools = page.get_by_role("list", name="Editor tools")
                    expect(tools.get_by_role("heading", name="Quiver")).to_be_visible()
                    repo_url = "https://github.com/vidjuheffex/quiver"
                    expect(tools.get_by_text("GitHub")).to_have_attribute("href", repo_url)
                    expect(tools.get_by_text("Demo")).to_have_attribute(
                        "href", repo_url + "/blob/main/docs/quiver-demo.gif"
                    )
                    for repo in ("ocotillo", "ocotillo-roadrunner", "ocotillo-css",
                                 "ocotillo-reactive", "ocotillo-bamboo", "ocotillo-shotgun"):
                        docs = repo + ("/docs/" if repo == "ocotillo" else "/")
                        expect(page.locator(f'main a[href="https://www.call-with.cc/{docs}"]')).to_have_count(1)
                        expect(page.locator(f'main a[href="https://github.com/vidjuheffex/{repo}"]')).to_have_count(1)
                if file.parent.parent == root / "post":
                    expect(page.locator("h1")).to_have_count(1)
                    assert page.evaluate("""() => [...document.querySelectorAll('article pre')].every(
                        pre => pre.closest('figure') && pre.firstElementChild.tagName === 'CODE'
                            && getComputedStyle(pre).overflowX === 'auto'
                    )"""), url
                    assert page.evaluate("""() => [...document.querySelectorAll('pre .k')].every(
                        token => getComputedStyle(token).color !== getComputedStyle(token.closest('code')).color
                    )"""), url
                page.evaluate("document.fonts.ready")
                page.evaluate("""() => Promise.all([...document.images].map(img => {
                    img.loading = 'eager'; return img.decode();
                }))""")
                # Resized images may round one dimension by a pixel.
                assert page.evaluate("""() => [...document.images].every(img => {
                    if (!img.src.includes('/assets/prismic/')) return true;
                    const width = Number(img.getAttribute('width'));
                    const height = Number(img.getAttribute('height'));
                    return width > 0 && height > 0 && Math.abs(
                        img.naturalHeight - img.naturalWidth * height / width
                    ) <= 2;
                })"""), url
                for width in (320, 390, 768, 1280):
                    page.set_viewport_size({"width": width, "height": 810})
                    assert page.evaluate(
                        "document.documentElement.scrollWidth <= innerWidth"
                    ), (url, width)
            page.close()
            page = open_page(scripts=True)
            page.set_viewport_size({"width": 390, "height": 844})
            page.goto(origin)
            assert page.evaluate("""() => [...document.querySelectorAll('.card img')].every(img =>
                !img.src.endsWith('.gif') && (!img.currentSrc || img.currentSrc === img.src)
            )""")
            page.set_viewport_size({"width": 1280, "height": 810})
            title = page.locator(".feature h1").inner_text()
            featured = page.locator(".card[data-featured]")
            expect(featured.locator("h3")).to_have_text(title)
            expect(featured).to_be_hidden()
            rows = json.loads(Path(".cache/call-with-cc-post.json").read_text())
            tags = {
                f"{base}/post/{row['uid']}/": list(dict.fromkeys(row["tags"]))
                for row in rows if row["type"] == "post"
            }
            names = sorted({tag for values in tags.values() for tag in values})
            buttons = page.locator(".filters button")
            assert buttons.all_text_contents() == ["All", *names]
            assert page.locator(".feature .tag").all_text_contents() == next(iter(tags.values()))
            cards = page.locator(".card")
            for card in cards.all():
                assert card.locator(".tag").all_text_contents() == tags[card.get_attribute("href")]
            for index, tag in enumerate(names, 1):
                buttons.nth(index).click()
                visible = page.locator(".card:visible").evaluate_all(
                    "items => items.map(item => item.getAttribute('href'))"
                )
                assert visible == [url for url, values in tags.items() if tag in values], tag
            if names:
                buttons.first.click()
            page.get_by_role("link", name="Search writing").click()
            page.get_by_role("searchbox").fill(title)
            expect(featured).to_be_visible()
            page.keyboard.press("Escape")
            page.get_by_role("link", name="Filmography").click()
            expect(page.locator("h1")).to_have_text("Filmography")
            studio = page.get_by_role("region", name="Warner Bros. Animation")
            expect(studio.locator("li img")).to_have_count(17)
            expect(studio.get_by_text("Senior Pipeline Engineer")).to_be_visible()
            page.get_by_role("link", name="Search writing").click()
            expect(page.get_by_role("searchbox")).to_be_focused()
            page.get_by_role("searchbox").fill(title)
            page.locator(".card[data-featured]").click()
            expect(page.locator("article")).to_be_visible()
            assert page.locator(".story .tag").all_text_contents() == next(iter(tags.values()))
            browser.close()
            server.shutdown()
            assert not errors, errors
            print("Static browser checks passed.")


if __name__ == "__main__":
    check(sys.argv[1].rstrip("/"))
