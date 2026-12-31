# call-with.cc

Julian Herrera’s writing and filmography. Roadrunner renders static HTML from
published Prismic documents. The index adds optional search and topic filters.
Articles and the filmography need no browser JavaScript.

## Local development

Install uv. The lockfile pins Roadrunner 0.2.0 from PyPI.

Run `make dev` and open [the local site](http://127.0.0.1:4173/).
The Scheme app loads published Prismic documents once at startup. The first
development run populates the cache. Later reloads use that revision and local
images, so you can edit offline. Run `make build` to refresh, then restart the
dev server. A direct `uv run --locked roadrunner export site.scm -o dist`
also fetches the latest published revision. No credentials are needed.

- `prismic.sld` uses Ocotillo fetch with a single public master ref across
  pages. It caches the raw documents in `.cache/call-with-cc.json`.
- `journal.sld` adapts posts and films, downloads images to `assets/prismic/`,
  and applies the curated stills in `vfx-sources.csv`.
- `covers.sld` generates stable SVG prints for posts without hero images.
- `site.scm` holds page templates, topics and studio credits.
- `editorial.sld` defines typography, responsive grids, spacing and code styles.
- `assets/fonts/` contains Newsreader and DM Sans with their OFL licenses.

The Scheme libraries use Ocotillo's Python interop for standard utilities
including paths, URL encoding, regular expressions and seeded randomness.
Python scripts verify the export and test the site in Chromium.

## Archive tags

Assign document tags to posts in Prismic. Each label appears in the order
you set, and the archive builds an alphabetical filter for every distinct
tag. A post can match several filters but appears once per result. Untagged
posts remain in All and title search. Rebuild to pick up published edits.

## Featuring an essay

The latest first-publication date wins. Use the Prismic post's Rich Text
`title` field to italicize or bold words. Enable those marks in the field
settings if necessary. The homepage and article show the marks. Cards,
search and browser titles use plain text.

For a custom summary, add an optional Key Text or Rich Text field with API ID
`excerpt` to the post model. Leave it blank to use the first nonempty Markdown
paragraph, shortened to 210 characters at a word boundary. Images, headings
and code blocks are skipped. A post without prose gets no summary.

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
