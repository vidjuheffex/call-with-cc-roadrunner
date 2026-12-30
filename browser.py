"""Exercise the exported site on an ordinary static HTTP server."""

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
            page = browser.new_page()
            errors = []
            page.on("pageerror", lambda error: errors.append(str(error)))
            page.on(
                "response", lambda r: errors.append(r.url) if r.status >= 400 else None
            )
            page.route(
                "https://prismic-io.s3.amazonaws.com/**", lambda route: route.abort()
            )
            for file in sorted(root.rglob("*.html")):
                url = origin + file.relative_to(root).as_posix().removesuffix(
                    "index.html"
                )
                page.goto(url)
                page.evaluate("document.fonts.ready")
                page.evaluate("""() => Promise.all([...document.images].map(img => {
                    img.loading = 'eager'; return img.decode();
                }))""")
                for width in (320, 390, 768, 1280):
                    page.set_viewport_size({"width": width, "height": 810})
                    assert page.evaluate(
                        "document.documentElement.scrollWidth <= innerWidth"
                    ), (url, width)
            page.goto(origin)
            page.get_by_role("button", name="Photography").click()
            expect(page.locator(".card:visible")).to_have_count(2)
            page.get_by_role("link", name="Search writing").click()
            page.get_by_role("searchbox").fill("wouldn't")
            expect(page.locator(".card:visible")).to_have_count(1)
            page.keyboard.press("Escape")
            page.get_by_role("link", name="Filmography").click()
            expect(page.locator("h1")).to_have_text("Filmography")
            studio = page.get_by_role("region", name="Warner Bros. Animation")
            expect(studio.locator("li img")).to_have_count(17)
            expect(studio.get_by_text("Senior Pipeline Engineer")).to_be_visible()
            page.get_by_role("link", name="Search writing").click()
            expect(page.get_by_role("searchbox")).to_be_focused()
            page.get_by_role("searchbox").fill("rollei")
            page.locator(".card:visible").click()
            expect(page.locator("article")).to_be_visible()
            browser.close()
            server.shutdown()
            assert not errors, errors
            print("Static browser checks passed.")


if __name__ == "__main__":
    check(sys.argv[1].rstrip("/"))
