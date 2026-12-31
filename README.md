# call-with.cc

Julian Herrera’s writing and filmography. Roadrunner renders static HTML from
published Prismic posts. The index adds optional search and topic filters.
Articles and the filmography need no browser JavaScript.

## Where to start

Open [site.scm](site.scm) and search for `define-page (index)` near the bottom.
The homepage maps `card` over the posts. Follow `card` up to see one preview,
then read `layout` for the shared page shell. The next two routes after the
homepage render an article and the filmography.

| To change | Start here |
| --- | --- |
| What appears in a post | [Prismic fetch](content/prismic.sld) → [read-post](content/journal.sld) → the article route in [site.scm](site.scm) |
| How a post looks | [Styles](styles/editorial.sld), [headlines](components/headlines.sld), [code blocks](components/reading.sld) and [fallback covers](components/covers.sld) |
| Search and topic filters | [Archive interactions](assets/archive.js) and the homepage markup in [site.scm](site.scm) |
| Filmography | [Credits](content/credits.sld). The CSVs in `reference/` are for lookup only. |
| Feeds and sharing | [Site metadata](publishing/metadata.sld) and [social cards](publishing/social.sld) |

Scheme imports mirror paths. For example, `(content journal)` loads
`content/journal.sld`. The image and cache helpers live in `media/`.
The [Makefile](Makefile) runs the Scheme tests in `tests/` and the Python
checks in `scripts/`. Roadrunner writes the finished site to `dist/`.

## Local development

Install uv and run `uv run --locked playwright install chromium` once. The lockfile pins Roadrunner 0.2.0 from PyPI.

Run `make dev` and open [the local site](http://127.0.0.1:4173/).
The Scheme app loads published Prismic posts once at startup. The first
development run populates the cache. Later reloads use that revision and local
images, so you can edit offline. Run `make build` to refresh, then restart the
dev server. A direct `uv run --locked roadrunner export site.scm -o dist`
also fetches the latest published revision. No credentials are needed.

- `content/prismic.sld` uses Ocotillo fetch with a single public master ref across
  pages. It caches the raw posts in `.cache/call-with-cc-post.json`.
- `content/journal.sld` downloads post images to `assets/prismic/`. Git ignores this
  cache. The static export includes the files so readers load them locally.
  Prismic supplies 320px still thumbnails and 800px alternatives for wider
  images. The full article retains GIF animation. The first build downloads
  the variants and later builds reuse them.
- `media/image-size.sld` reads WebP and GIF canvas sizes from local headers. HTML
  reserves that space before each image arrives. Article photos below the
  hero load lazily. Wide archive cards select a larger still on desktop.
- `content/credits.sld` lists film credits in display order. Stills live in
  `assets/wb/` and `assets/vfx/`. These are versioned with the site.
  The source CSVs are reference material only.
- `components/covers.sld` generates stable SVG prints for posts without hero images.
- `site.scm` holds page templates and archive filters.
- `components/reading.sld` preserves Roadrunner’s build-time Pygments tokens and adds
  language captions around code. Use a fenced language such as `scheme`,
  `python` or `js`. Use `text` or omit the language for plain output.
  Article highlighting works with JavaScript disabled.
- `styles/editorial.sld` defines typography, responsive grids, spacing and code styles.
- `assets/fonts/` contains Newsreader and DM Sans with their OFL licenses.

Scheme owns content processing, asset selection and caching. See the
[Python import audit](interop.md) for the remaining host dependencies and
the bundled Ocotillo libraries used in their place.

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
paragraph. Images, headings
and code blocks are skipped. A post without prose gets no summary.
Automatic previews aim for 210 characters in the feature and 145 in the
archive, allowing up to 30 extra characters to finish a sentence. Longer
openings break at a word boundary. The archive uses Prismic dimensions to
give wide images and larger landscape animations a full column. Other
images sit beside the text at their original proportions.
Stories flow down each column in publication order.

## Static export

```sh
make build
make check
```

The build validates every internal link, stylesheet asset, article UID and
production count. Chromium also tests mobile and desktop layouts, image
decoding, filtering, search and deep links. The two original videos stream
from Prismic's S3 host. The test skips downloading the video files.

## Feeds and discovery

The footer and HTML alternate link point to `/feed.xml`, an Atom feed with
article summaries in first-publication order. Each post keeps its canonical
URL as its ID across edits. The feed update time tracks the latest edit.
`publishing/metadata.sld` also generates `/sitemap.xml`, `/robots.txt`, and JSON-LD.
The sitemap lists the homepage, filmography and published articles.

Roadrunner exports ordinary GET responses directly. Configure the static
host to serve `/404.html` with a 404 status for missing paths. Its links
work from nested URLs, and the page is excluded from indexing.

## Link previews

`publishing/social.sld` builds the Open Graph and X metadata and the SXML for each
1200 × 630 card. Canonical and image URLs always use https://www.call-with.cc/.
`scripts/render_cards.py` uses local Chromium, bundled fonts, and cached artwork.
The renderer only runs Chromium when cards change. Generated PNGs live in
`assets/social/` and ship with the static export. Cards are keyed by page path.
Every image fits inside its frame without cropping. Filmography takes the
first still from each credits section. `publishing/social.js` fits headlines and freezes
GIFs in the build browser. Restart development after changing card CSS,
JavaScript or the renderer.

## Publishing

Every push to `main` builds and deploys the site. For Prismic-only updates,
open **Actions → Publish call-with.cc** and select **Run workflow** on
`main`. Each run fetches the latest published posts and uploads only
`dist/`. The static site does not implement draft previews,
Next.js API endpoints or Vercel analytics.

GitHub Pages uses `www.call-with.cc` as its custom domain. The build uses
the default root path `/`. To test a project subpath locally, run
`make check BASE_PATH=/call-with-cc-roadrunner/`.
