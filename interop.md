# Scheme and host dependencies

This inventory covers application imports, including calls through
`(ocotillo python)`, and the three Python programs. It targets the locked
Ocotillo Scheme 0.16.6 release. A Scheme interface can still use native
code inside Ocotillo.

## Application logic

| Former Python use | Current implementation |
| --- | --- |
| `textwrap.shorten`, `re.match`, `re.sub`, string methods | `components/headlines.sld` uses SRFI 13 and 14 for Unicode trimming, splitting and word boundaries. Scheme selects the sentence ending. |
| `re.split`, `re.fullmatch` and string methods | `content/journal.sld` uses SRFI 115 for media captures, UID validation and generated filenames. SRFI 13 and 152 handle joins, tests and splitting. |
| `urllib.parse.quote`, `urlsplit`, `parse_qsl`, `urlencode`, `builtins.dict` | SRFI 275 URI, path and encoding utilities plus SRFI 14 and 152. The journal preserves parameter order, replaces transforms and handles form-style plus signs. |
| `pathlib.Path`, `os.listdir`, `uuid.uuid4` | R7RS ports and files with SRFI 170 directories, temporary files and same-directory rename. |
| `datetime.datetime`, `str.replace` | `publishing/metadata.sld` uses SRFI 19 dates and SRFI 152 JSON-LD escaping. |
| `random.Random` | `components/covers.sld` uses an independent SRFI 27 source seeded from each UID. The stream is repeatable with the pinned implementation. |
| `str.format` in artwork | SRFI 48 formats SVG values with one decimal place. |
| Card planning with `re`, `pathlib` and `hashlib` | `publishing/social.sld` keeps source image paths with each card, finds font references with SRFI 115 and batches cache misses using SRFI 180. `media/asset-cache.sld` centralizes digests and pruning for all generated assets. |

## Asset fingerprints

`media/asset-cache.sld` implements [FNV-1a-128](https://www.rfc-editor.org/rfc/rfc9923.html)
with exact integers and SRFI 151. It consumes UTF-8 text or streams files
in 64 KiB chunks. Prismic filenames use the first 20 hexadecimal digits
of the transformed URL fingerprint. Social cards use 24 digits derived
from the markup, artwork, fonts, renderer, stylesheet and browser script.
The cache requires repeatable names across processes. These non-cryptographic
fingerprints are for cache invalidation only.

The bundled hash-table routines can vary by process. Akku's
[hashing package](https://akkuscm.org/packages/hashing/) targets R6RS.
The local Chibi SHA-2 implementation's bytevector dependency failed to
compile with the pinned Ocotillo release.

## Remaining application imports

| Location | Reason |
| --- | --- |
| `publishing/social.sld` — `subprocess.run`, `sys.executable`, `builtins.str` | Run the browser adapter in the same environment with a checked exit status and a UTF-8 JSON manifest. SRFI 170 supplies filesystem operations but no equivalent process runner here. |
| `scripts/render_cards.py` — `playwright.sync_api`, `json`, `sys`, `pathlib.Path`, `tempfile.NamedTemporaryFile` | Read the Scheme manifest, map approved local requests, capture Chromium screenshots and publish each PNG atomically. SRFI 180 and 170 cover JSON and files on the Scheme side. |

The remaining Ocotillo interop forms handle method calls, keyword arguments
and value conversion at these boundaries. Cache hits skip the renderer.

## Independent verification

These tools consume the exported artifact. Keeping independent parsers
helps catch errors in the Scheme serializers.

| Tool | Imports and alternatives considered |
| --- | --- |
| `scripts/verify.py` | `json`, `re`, `datetime`, `urllib.parse`, `xml.etree.ElementTree`, `html.parser` and `struct` check serialized data. Scheme offers SRFIs 180, 115, 19 and 275, XML and bytevectors. The HTML parser checks the final browser-facing markup. |
| `scripts/verify.py` | `os`, `sys`, `pathlib.Path`, `tempfile` and `subprocess` run a second isolated export and compare every byte. R7RS process context and SRFI 170 cover only part of this harness. |
| `scripts/browser.py` | `playwright.sync_api`, `http.server`, `threading` and `functools.partial` run Chromium against a standalone server. SRFI 18 covers threads only. `json`, `sys`, `tempfile` and `pathlib.Path` supply fixtures and test paths, analogous to SRFI 180, process context and SRFI 170. |

Run `make check` to test Scheme behavior, compare exports and exercise the
static site in Chromium. Run `make check BASE_PATH=/preview/` to test a mount
below the domain root.
