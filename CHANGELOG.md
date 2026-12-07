# Changelog

Changes in this fork relative to upstream [cmatrix](https://github.com/abishekvashok/cmatrix) (Chris Allegretta, Abishek V Ashok). This fork by shr00mie.

---

## [Unreleased]

### Recent work (git history)

- **Rendering** — Port to **Notcurses** (24-bit color, UTF-8); matrix-rain **PUA glyph** mode (`-c`); column simulation parallelized with **worker threads**; per-cell dirty updates; **macOS** fixes (e.g. Terminal.app input drain, optional fullscreen pile / resize handling).
- **Build** — **Make** + **`pkg-config notcurses`**; **CMake removed**. Install flows use **`data/scripts/`** (dependency check + compile/install script); default **`PREFIX`** `~/.local`.
- **CI** — **GitHub Actions** split by OS image (**Ubuntu** 22.04 / 24.04, **macOS** 26 / 27); workflow **badges pinned** to `master`.
- **Font** — Refreshed **patched DejaVu Sans Mono** for rain PUA code points (`data/fonts/DejaVuSansMono_patched.ttf`).
- **Docs** — README and **`cmatrix.1`** updates; changelog kept in sync with the fork.

### Added (vs upstream)

- **Head color (`-H`)** — Drop head color (default: mint / configurable name or `#RRGGBB`).
- **Tail color (`-T`)** — Tail color (default: green); replaces upstream `-C` spelling.
- **Message color (`-O`)** — Color for the `-M` message (default: red).
- **Frame rate (`-F`)** — FPS in **12–60** (default **24**); no `-u` or 0–9 speed keys.
- **Matrix glyph mode (`-c`)** — Movie-style halfwidth stream + Latin; requires UTF-8 and a font with the rain PUA glyphs (e.g. patched DejaVu).
- **Version (`-V`)** — Credits original authors and “This version by shr00mie.”

### Changed (vs upstream)

- **Terminal stack** — **Notcurses** instead of ncurses; output is not visible until render/rasterize; **UTF-8 locale** required.
- **Frame pacing** — Fixed default **24 fps** or **`-F`**; removed upstream delay/`‑u` and number-key speed control.
- **Bold** — Random/bold behavior adjusted; see **`cmatrix -h`** / **`cmatrix.1`** for current flags.
- **Active columns** — Higher fraction of columns eligible for new drops than upstream (~85% vs ~75%).
- **Platforms** — Developed and CI-tested on **Linux (Ubuntu)** and **macOS** (Intel and Apple silicon), not “Linux-only.”

### Removed (vs upstream)

- **`-u`** — Update/delay option and keyboard **0–9** speed keys (replaced by **`-F`**).
- **`-x`** — X11 window mode.
- **`-t`** — TTY selection; the program uses the normal Notcurses output path.
- **Bundled console / legacy fonts** — `mtx.pcf`, `matrix.fnt`, `matrix.psf.gz` no longer shipped in-tree for Linux console installs in this fork (use distro/user fonts; see README).
- **CMake** — Replaced by **Make** in this fork.
- **Windows/mingw** — Not supported in **configure** / build metadata for this fork (Windows font install scripts exist under **`data/scripts/windows/`** for font side only).
