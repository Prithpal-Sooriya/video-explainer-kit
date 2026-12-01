# video-explainer-kit

Turn a technical change, doc, or spec into a short narrated explainer video — script, voice, and layout checks included — rendered locally with your own machine's tools. No cloud, no accounts: Node, Chrome, ffmpeg, and a local voice model do all the work.

Built for engineers, PMs, EMs, designers, and leaders who need to explain work that resists a slide deck: a PR that touches twenty files, a migration plan, an architecture decision record.

- **Natural narration** — one style: plain spoken English, no marketing voice.
- **One CLI** — `bin/explainer` runs the whole pipeline: prep, synth, verify, render.
- **Facts are checked** — every number you show must trace to a source you name before the video builds.
- **Layout is checked** — overlapping titles, clipped cards, unreadable grey text and off-screen beats fail the build, not the review.
- **Themes** — bring your design tokens, get Tailwind-shaped classes that the layout checker can lint. Ships with a dark, restrained "Motion Engineering" theme.

The renderer is [tiny-video-renderer](https://github.com/Prithpal-Sooriya/tiny-video-renderer) (MIT) — DOM + CSS, screenshotted by Chrome, stitched by ffmpeg. It is not vendored here: `tvr.pin` records its source (URL + sha256), `scripts/fetch-tvr.sh` pulls it at build time, and the release bundle embeds it (see `NOTICE`).

## What you get

```
video-explainer-kit/
├── bin/explainer        the CLI (setup, prep, synth, verify-audio, audition, segments, facts, tokens, render, theme)
├── render/              tiny-video-renderer: vw.ts + layout-check.js (per-beat PNG inspection, contrast, bounds) — fetched at build time from tvr.pin, embedded in the release bundle
├── kit/                 shared segment helpers (kit.ts) + stage CSS (kit.css)
├── fonts/               unbranded webfonts for consumer themes (Inter, JetBrains Mono; OFL)
├── speech/              speak_prep (script normalization), synth (Kokoro), verify_audio (Whisper), audition
├── tools/               build_segment_data (timing + captions), verify_facts, tokens, tailwind
├── themes/motion-engineering/   built-in theme (style.css, tokens, Tailwind sheet, STYLE.md)
├── example/             a complete project that renders end-to-end with narration
├── lexicon.json         base pronunciation lexicon (API, FFmpeg, CLI, id, …)
├── setup.sh             installs the speech stack into a local venv
├── tvr.pin              the tiny-video-renderer source pin (URL + sha256) — the only place a renderer version appears
└── scripts/             fetch-tvr.sh, branding-guard.sh, release.sh (maintainers)
```

## Prerequisites

| Tool | Version | Used for |
| --- | --- | --- |
| Node | 22.18+ | CLI, renderer, segment authoring (runs TypeScript directly) |
| Chrome / Chromium | any recent | screenshots the DOM frames |
| ffmpeg | any recent | stitches frames + narration into mp4 |
| uv + Python 3.12 | uv 0.4+ | speech stack (Kokoro TTS + Whisper verification) |

Install the kit from its GitHub release — the bundle is self-contained: the whole kit, the tiny-video-renderer release pinned in `tvr.pin` (already extracted into `render/`, sha256-verified at build time), and the unbranded fonts. One download is all a consumer needs.

```bash
VERSION=0.2.0
curl -LO https://github.com/Prithpal-Sooriya/video-explainer-kit/releases/download/v${VERSION}/video-explainer-kit-${VERSION}.tar.gz
curl -LO https://github.com/Prithpal-Sooriya/video-explainer-kit/releases/download/v${VERSION}/video-explainer-kit-${VERSION}.tar.gz.sha256
shasum -a 256 -c video-explainer-kit-${VERSION}.tar.gz.sha256
mkdir -p ~/.cache/video-explainer-kit
tar -xzf video-explainer-kit-${VERSION}.tar.gz -C ~/.cache/video-explainer-kit
export PATH="$HOME/.cache/video-explainer-kit/video-explainer-kit-${VERSION}/bin:$PATH"
```

The consume contract:

- **URL pattern** — `https://github.com/Prithpal-Sooriya/video-explainer-kit/releases/download/v<version>/video-explainer-kit-<version>.tar.gz`, with a `.sha256` sidecar next to it. Pin both the URL and the digest on the consumer side, in one place.
- **sha256** — the sidecar guards against corrupted and stale downloads; it is served from the same release page as the tarball, so compare it against the digest printed in the release notes if that matters to you.
- **Brand themes plug in from the consumer side** — the kit is brand agnostic. Drop your theme directory into `themes/<name>/` (a project reaches it through its `kit` symlink), point its `@font-face` at the bundled fonts served from the kit root (`/fonts/inter-var-latin.woff2`, `/fonts/jetbrains-mono-latin.woff2` — no downloading or extracting fonts yourself), and generate its Tailwind sheet:

```bash
explainer theme init <name> themes/<name>     # or copy your own theme directory in
explainer tokens build --theme themes/<name>
```

Or clone this repo and use `bin/explainer` in place. The CLI is a single Bash script; nothing is installed globally. Run `scripts/fetch-tvr.sh` (or `explainer setup`) once to populate `render/` before rendering.

## Setup (once per machine)

```bash
explainer setup          # checks Node/Chrome/ffmpeg, builds the speech venv (~/.venvs/explain-video)
```

The speech stack downloads Kokoro (voice) and Whisper (verification) models on first use — a few hundred MB, cached locally. Rendering and layout checks work without it.

## Make a video

A *project* is a directory with `scenes.json` (what you say), `facts.json` (what you must be able to prove), segment components (what you show), and a timeline. See `example/` for a complete one.

`scenes.json` speaks with Kokoro's `af_heart` voice by default; set `"voice": "af_sky"` (or any other Kokoro voice) and `"speed": 1.1` at the top level to change it for the whole project.

```bash
cd my-project

explainer prep scenes.json                 # normalize the script; prints unknown pronunciations
explainer facts scenes.json --facts facts.json --also segments/*/index.ts
explainer synth scenes.json                # Kokoro narration → audio/tracks/v1/track.{wav,mp3}
explainer verify-audio scenes.json         # Whisper re-listens; mismatches fail the build
explainer segments .                       # timing.ts + captions.ts from durations + captions
explainer render example.timeline.ts --check   # layout check; fails on overlap/contrast/bounds
explainer render example.timeline.ts       # mp4 with narration
```

Iterate on narration without re-synthesizing:

```bash
explainer audition scenes.json             # hear every line through the actual voice
```

## Rendering

`explainer render` passes through to the tiny-video-renderer (`render/vw.ts`, fetched from the pin in `tvr.pin`):

```bash
explainer render TIMELINE.ts [--dry-run] [--check] [--frames DIR] [--output FILE.mp4]
                              [--fps N] [--size WxH] [--keep-open]
```

- `--dry-run` — validate the timeline and report the frame count; renders nothing.
- `--check` — screenshot every beat and run the layout check: contrast (AA), element bounds, clipping, unknown Tailwind classes, large empty areas. Zero errors required.
- `--frames DIR` — write one PNG per beat (`01-segment-beat.png`) for quick inspection.
- `--output` — final mp4 (h264 + aac). Missing narration renders silent with a warning, so `--check` works in CI without committed audio.

## Facts ledger

Every number, date, and named claim on screen or in speech must appear in `facts.json`:

```json
{
  "facts": [
    { "id": "F1", "shown": "1,426", "kind": "verbatim", "source": "render --dry-run, 2026-01-04" },
    { "id": "F2", "shown": "41.25", "kind": "derived", "source": "budget", "derivation": "28.5 + 12.75" }
  ],
  "allow": ["3"],
  "discrepancies": []
}
```

`verbatim` needs a source, `derived` needs a derivation, `external` needs attribution, unresolved discrepancies fail, unused facts warn. Small integers (counts) can be allow-listed.

## Themes

A theme is a directory with:

| File | Required | Purpose |
| --- | --- | --- |
| `style.css` | yes | theme CSS: fonts, surfaces, decorative elements, `--vw-*` variables |
| `STYLE.md` | yes | the theme's design rules, for the human writing segments |
| `tokens.json` | no | design tokens snapshot → generates `tailwind.css` |
| `lexicon.json` | no | brand pronunciations, layered over the kit lexicon (theme wins) |
| `tailwind.css` | generated | Tailwind-shaped classes, lintable by `--check` |

Use a built-in theme by name (`motion-engineering`) or any directory with `--theme <dir>`.

Bring your own design system: export a design-tokens CSS file (`--color-*`, `--typography-*`), import it, and build the class sheet. `--from` takes a plain `.css` file, a design-tokens package directory (`dist/styles.css`, `package/dist/styles.css`, or `src/css/{brand-colors,dark-theme-colors,typography}.css`), or such a package as a `.tgz`:

```bash
explainer tokens import --from design-tokens.css --name acme --version 2.0 --out themes/acme/tokens.json
explainer tokens build --theme themes/acme           # writes themes/acme/tailwind.css
explainer tokens build --theme themes/acme --check   # CI: fail if the sheet is stale
```

Colors become `text-*` / `bg-*` / `border-*` / `fill-*` / `stroke-*` classes (text classes must pass AA contrast against `bg-default`; `-inverse` pairs are exempt). Type roles become `text-display-lg`, `text-body-sm`, and so on, scaled for 1920×1080. A theme's `@font-face` can use the unbranded fonts shipped in `fonts/` (Inter, JetBrains Mono), served at `/fonts/*.woff2`. Start a new theme from the scaffold:

```bash
explainer theme init acme themes/acme
```

The default snapshot (when a theme has no `tokens.json`) is the stock Tailwind v3.4 palette and spacing plus a generic type scale.

## CI

`.github/workflows/ci.yml` runs everything that needs no speech stack: fetching the pinned tiny-video-renderer into `render/`, the branding guard (this repo — including the fetched renderer — stays unbranded), python + node unit tests, the example project's `--dry-run`, `--check`, and the tokens drift check. Use the same commands locally:

```bash
scripts/fetch-tvr.sh
python3 -m unittest discover -s tests -p 'test_*.py'
node tests/test.ts
node bin/explainer render example/example.timeline.ts --check
```

## Releasing (maintainers)

Pushing a `v*` tag triggers `.github/workflows/release.yml`: it fetches the tiny-video-renderer pinned in `tvr.pin`, runs the branding guard and the full test suite, builds the bundle (the whole kit + the renderer in `render/` + the fonts), and attaches `video-explainer-kit-<version>.tar.gz` and its `.sha256` to the GitHub release, with the digest printed in the release notes.

```bash
scripts/release.sh 0.2.0                       # local dry-run of the same bundle into dist/; does not tag or publish
git tag v0.2.0 && git push origin v0.2.0      # when ready — the workflow builds and publishes
```

## License

MIT — see `LICENSE`. Attribution for carried and runtime dependencies in `NOTICE`.
