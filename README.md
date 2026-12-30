# call-with.cc

Julian Herrera’s writing and filmography. Roadrunner renders static HTML from
published Prismic documents. The index adds optional search and topic filters.
Articles and the filmography need no browser JavaScript.

## Local development

Install uv. The lockfile pins Roadrunner 0.2.0 from PyPI.

Run `make dev` and open [the local site](http://127.0.0.1:4173/).
It fetches the public master revision and caches images by URL.
To work offline after the first sync, run
`uv run --locked roadrunner dev site.scm --port 4173`.

- `sync.py` reads posts and productions, normalizes the existing video embeds
  and downloads images. No Prismic credentials are required.
- `site.scm` holds the page templates, article topics and links.
  Published UIDs are preserved, including punctuation.
- `editorial.sld` defines typography, responsive grids, spacing and code styles.
- `covers.py` draws a stable SVG only for posts without a hero image. Regenerate offline with
  `uv run --locked python covers.py` after changing the artwork.
- `assets/fonts/` contains Newsreader and DM Sans with their OFL licenses.

## Static export

```sh
make build BASE_PATH=/call-with-cc-roadrunner/
uv run --with playwright playwright install chromium
make check BASE_PATH=/call-with-cc-roadrunner/
```

The build validates every internal link, stylesheet asset, article UID and
production count. Chromium also tests mobile and desktop layouts, image
decoding, filtering, search and deep links. The two original videos stream
from Prismic's S3 host. The test skips downloading the video files.

## Publishing

The Pages workflow runs manually. Use **Actions → Publish call-with.cc** and
select **Run workflow** on main. Each run pulls
the latest published content and uploads only `dist/`. Republish after
changes in Prismic. The static site does not implement draft previews,
Next.js API endpoints or Vercel analytics.

GitHub Pages is configured for the public project path
`/call-with-cc-roadrunner/`. For a future custom domain at the root, switch
the workflow's BASE_PATH to `/` before rebuilding. No custom domain or DNS
changes are part of this migration.
