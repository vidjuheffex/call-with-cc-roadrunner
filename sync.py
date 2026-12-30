"""Snapshot only published Prismic documents and their public images."""

import hashlib
import json
import re
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import urlsplit

import httpx

from covers import generate

API = "https://call-with-cc.cdn.prismic.io/api/v2"
CACHE = Path(".cache")
MEDIA = Path("assets/prismic")
IMAGE = re.compile(r"!\[([^\]]*)\]\((https://images\.prismic\.io/[^)]+)\)")
VIDEO = re.compile(
    r'<video src="(https://prismic-io\.s3\.amazonaws\.com/call-with-cc/[\w.-]+\.mp4)\s*" controls loop muted></video>'
)


def text(blocks):
    """Flatten the title and role fields provided by Prismic rich text."""
    return " ".join(block["text"] for block in blocks).strip()


def documents(client):
    """Use one public master ref across all pages to avoid mixing revisions."""
    master = next(
        ref["ref"]
        for ref in client.get(API).raise_for_status().json()["refs"]
        if ref["isMasterRef"]
    )
    rows = []
    page = 1
    while True:
        params = {
            "ref": master,
            "pageSize": 100,
            "page": page,
            "orderings": "[document.first_publication_date desc]",
        }
        payload = (
            client.get(API + "/documents/search", params=params)
            .raise_for_status()
            .json()
        )
        rows.extend(payload["results"])
        if page >= payload["total_pages"]:
            return rows
        page += 1


def snapshot(client, rows):
    """Normalize public fields. Keep Markdown separate from allowlisted video URLs."""
    images = {}

    def image(url, width=1440):
        if not url:
            return ""
        parsed = urlsplit(url)
        if parsed.scheme != "https" or parsed.netloc != "images.prismic.io":
            raise ValueError(f"Unexpected image host: {parsed.netloc}")
        animated = parsed.path.lower().endswith(".gif")
        remote = httpx.URL(url).copy_merge_params(
            {"fm": "gif"}
            if animated
            else {"w": width, "fit": "max", "fm": "webp", "q": 85}
        )
        name = hashlib.sha256(str(remote).encode()).hexdigest()[:20] + (
            ".gif" if animated else ".webp"
        )
        images[name] = remote
        return "/assets/prismic/" + name

    posts, films = [], []
    for row in rows:
        data = row["data"]
        if row["type"] == "production":
            cover = data.get("cover") or {}
            films.append(
                {
                    "title": text(data["title"]),
                    "image": image(cover.get("url"), 960),
                    "alt": cover.get("alt") or "",
                    "roles": [text(item["role"]) for item in data["roles"]],
                }
            )
        elif row["type"] == "post":
            uid = row["uid"]
            if not re.fullmatch(r"[\w-][\w.-]*", uid):
                raise ValueError(f"Invalid post UID: {uid}")
            hero = data.get("hero_image") or {}
            source = "\n\n".join(item["text"] for item in data["content"])
            local = IMAGE.sub(lambda m: f"![{m[1]}]({image(m[2])})", source)
            blocks = VIDEO.split(local)
            posts.append(
                {
                    "uid": uid,
                    "title": text(data["title"]),
                    "date": row["first_publication_date"][:10],
                    "hero": image(hero.get("url")),
                    "alt": hero.get("alt") or "",
                    "blocks": blocks,
                    "original": hero.get("url") or "",
                }
            )
    if not posts or not films or len({row["uid"] for row in posts}) != len(posts):
        raise ValueError("Missing collection or duplicate post UID")

    def download(item):
        name, url = item
        path = CACHE / name
        if not path.exists():
            response = client.get(url).raise_for_status()
            if not response.headers.get("content-type", "").startswith("image/"):
                raise ValueError(f"Invalid image: {name}")
            temp = path.with_suffix(".part")
            temp.write_bytes(response.content)
            temp.replace(path)
        return path

    CACHE.mkdir(exist_ok=True)
    MEDIA.mkdir(exist_ok=True)
    with ThreadPoolExecutor(6) as pool:
        files = list(pool.map(download, images.items()))
    for path in files:
        target = MEDIA / path.name
        if not target.exists():
            target.write_bytes(path.read_bytes())
    generate(posts)
    with tempfile.NamedTemporaryFile(mode="w", dir=CACHE, delete=False) as file:
        json.dump({"posts": posts, "films": films}, file, ensure_ascii=False)
    Path(file.name).replace(CACHE / "catalog.json")
    for path in MEDIA.iterdir():
        if (
            re.fullmatch(r"[a-f0-9]{20}\.(gif|webp)", path.name)
            and path.name not in images
        ):
            path.unlink()
    print(f"{len(posts)} posts, {len(films)} productions, {len(images)} images")


if __name__ == "__main__":
    with httpx.Client(timeout=60, transport=httpx.HTTPTransport(retries=3)) as client:
        snapshot(client, documents(client))
