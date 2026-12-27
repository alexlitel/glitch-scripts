# GlitchLab (evolved `glitch-scripts`)

A fast, unified glitch-art and generative image toolkit with:
- **Native macOS Studio App (`GlitchLab.app`)** — Built in pure SwiftUI + CoreGraphics with **zero npm dependencies** (~1.7 MB binary, millisecond real-time preview, layer pipelines, blend modes, before/after split wipe, presets, drag-and-drop, clipboard copy/paste, and full-res PNG/JPEG export).
- **Unified Node.js Engine & CLI (`cli/engine.js`, `cli/app.js`)** — Cleaned up, bug-fixed, and 20–50× faster, trimmed down to **1 npm package (`jpeg-js`)** (removed `lodash`, `yargs`, and unused `get-pixels`). Shares the Channel Shifter pixel kernel with the web app via `core/channel-shifter.js`.

---

## Quick Start

### 1. Native macOS App (`GlitchLab.app`)
Launch the pre-built native app directly:
```bash
open ./GlitchLab.app
```
To rebuild `GlitchLab.app` after editing any Swift source in `macos/Sources/`:
```bash
./macos/build-app.sh
```

**Keyboard Shortcuts inside GlitchLab:**
- `⌘O` / `⌘⇧O` — Open Image A / Image B (or drag & drop onto the canvas, or browse `input/` from the toolbar)
- `⌘V` / `⌘C` — Paste source image / Copy full-resolution output
- `⌘R` — Re-roll all layer seeds
- `⌘⇧R` — Randomize selected layer parameters
- `⌘K` — "Surprise Me" (generate a random multi-layer stack)
- `⌘\` — Toggle Before / After split wipe
- `⌘S` — Quick-save full-res JPEG into `output/`
- `⌘⇧S` — Export As… (PNG or JPEG)

### 2. Unified Node.js CLI
List all 12 effects:
```bash
node cli/app.js --list
```

Run a single effect or named preset:
```bash
node cli/app.js --preset=riso-misprint --file=IMG_7729D.JPG --seed=42109
node cli/app.js --preset=acid-offset --file=IMG_7729D.JPG --batch=3
node cli/app.js --process=channelshifter --file=IMG_7729D.JPG --randomizeParams --seed=3141592
node cli/app.js --process=glitchshapes --file=demo.jpg --mode=channelDrift --seed=42
node cli/app.js --process=slitscanshapes --file=IMG_7729D.JPG --freezeScanline --unalignedBytes=true --divisions=48
node cli/app.js --process=genimage --size=1600 --bands=24 --maxColumns=20 --palette=neon --brightness
node cli/app.js --process=interlace --fileOne=demo.jpg --fileTwo=demo2.jpg --pattern=checker --bandHeight=64
```

Chain multiple effects in a pipeline (and batch-generate variations with `--batch`):
```bash
node cli/app.js --pipeline="pixelsort|rgbsplit|databend" --file=demo.jpg --seed=99 --batch=3
```

### 3. Standalone Channel Shifter Web Studio (Zero Build Step, Zero npm Packages)
A dedicated, 100% client-side Ditherpunk HTML5 Canvas web app for full-image **Channel Shifter** (including **AUTO** drift animation mode with fullscreen **FIT / FILL** framing and toggleable onscreen controls) lives in `web/`. It shares the pixel kernel with the CLI via `core/channel-shifter.js` and deploys automatically to GitHub Pages via `.github/workflows/deploy-pages.yml`:

```bash
open ./web/index.html
# Or run: npm run web
```

---

## All 13 Effects

### Procedural Generators
1. **`genimage` (Color Grid)** — Evolved `image-generate.js`. Horizontal bands with variable columns and per-channel RGB vertical gradient stepping, fixed scanlines mode, brightness boost, and 7 color palettes (`random`, `neon`, `pastel`, `warm`, `cool`, `cyber`, `mono`).
2. **`genimage2` (Chromatic Static)** — Evolved `image-generate_2.js`. 1px–Npx horizontal or vertical color strata with optional smooth color-walk drift and split-half offset.

### Evolved Original Effects (Bugs Fixed, Happy Accidents Preserved!)
3. **`randomlines` (Random Scanlines)** — Jumped, smeared, and pixel-accurate horizontally mirrored scanline strata (now supports vertical mode and smear intervals).
4. **`glitchshapes` (Glitch Shapes)** — Preserves the iconic accidental cyan/red/white RGBA byte-phase glitch (`--mode=channelDrift`), fixes `--lines` chunk shuffling, and adds clean pixel-aligned `--mode=shapes`.
5. **`slitscanshapes` (Slitscan Shapes)** — Fixes the `getLimits()` return bug while offering `--freezeScanline` to recreate the iconic full-height barcode look, plus `--unalignedBytes` to toggle neon RGBA channel-phase shifts in `strips` or `squares` mode.
6. **`interlace` (Multi-Image Interlace)** — Fixes the duplicate `fileOne` bug, dead-code overwrite, and mismatched-dimension crashes (auto-resizes Image B to cover Image A). Supports `bands`, `scanlines`, `checker`, and `glitchJump` patterns, plus self-interlace when only one image is loaded.

### New Effects (Same Scanline / Raw Byte-Buffer Spirit)
7. **`pixelsort` (Pixel Sort)** — Thresholded span sorting by `brightness`, `hue`, `saturation`, `red`, `green`, or `blue` (horizontal or vertical, forward or reverse).
8. **`rgbsplit` (RGB Split & VHS Drift)** — Independent R/G/B X/Y plane offsets plus random per-band horizontal VHS jitter.
9. **`bitcrush` (Byte-Phase & Bitcrush)** — Direct homage to raw RGBA buffer manipulation: intentional byte-phase rotation (0–3), bit-depth posterization, XOR byte masking, and periodic byte-offset tears.
10. **`waveshear` (Wave Shear)** — Displaces scanlines via `sine`, `triangle`, `square`, `sawtooth`, or `noise` waves with `wrap` or `clamp` edges.
11. **`blockscramble` (Block Scrambler)** — Divides the image into an `M × N` tile grid and shuffles, mirrors, and permutes RGB channels per tile based on `chaos`.
12. **`databend` (Databend Echo)** — Accumulates shifted scanline feedback trails (`screen`, `xor`, `difference`, `max`) with random freeze-smear bursts.
13. **`channelalchemy` (Channel Alchemy)** — Automates & randomizes the multi-color-space Photoshop channel-shift ritual: RGB wrap-around offset → RGB-to-CMYK conversion → C/M/Y/K wrap-around offsets (with **Delete Black / Drop K Plate**) → CMYK-to-RGB → second RGB wrap pass, with per-channel 180° rotate / flip / color invert, mid-step Hue shifts, and selective marquee masking (`full`, `rect`, `ellipse`, `strips`, `multiRect` — plus interactive drag-to-draw marquee directly on the canvas in `GlitchLab.app`!).

---

## Project Layout
```
photothing2/
├── .github/workflows/
│   ├── deploy-pages.yml    # Deploys web/ + core/ to GitHub Pages on push to master
│   └── release-macos.yml   # Builds & zips GlitchLab.app for GitHub Releases on v* tags
├── core/
│   └── channel-shifter.js  # Shared zero-dependency pixel kernel (Node + Browser)
├── web/
│   ├── index.html          # Channel Shifter Studio + AUTO drift fullscreen mode
│   ├── styles.css          # 1-bit Paper / CRT adaptive stylesheet
│   └── js/
│       ├── state.js        # Defaults, presets, randomizers
│       ├── drift.js        # Auto Drift dual-buffer crossfade & fullscreen controller
│       └── app.js          # Studio UI, dual-res preview, zoom, theme, export
├── cli/
│   ├── engine.js           # Unified zero-dependency JS pixel engine (uses core/)
│   ├── app.js              # Unified CLI with pipeline & batch support
│   └── *.js                # Clean backwards-compatible shims for original scripts
├── macos/
│   ├── build-app.sh        # Compiles GlitchLab.app + generates AppIcon.icns
│   └── Sources/            # Native SwiftUI + CoreGraphics source files
├── docs/
│   └── handoff.md          # Working notes
├── input/                  # Source images (gitignored)
└── output/                 # Rendered outputs (gitignored)
```
