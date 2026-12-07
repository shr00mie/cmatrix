# Architecture overview

This document summarizes how **cmatrix** is structured at a high level: terminal/font expectations, the **Notcurses** rendering path, and how the screen is updated efficiently.

## Monospace fonts

- **Grid alignment:** The rain is a fixed **row × column** character grid. Every cell is assumed to occupy one terminal cell of **equal width**. Proportional fonts break column alignment and make streams unreadable.
- **UTF-8:** The program runs with a **UTF-8 locale** and sends text to the terminal as UTF-8 (including rain **PUA** code points bundled in the patched DejaVu font). The terminal and font must support the bytes we emit.
- **`-c` (matrix glyph) mode:** Uses halfwidth / movie-style glyphs in addition to Latin; the active terminal font must actually contain those code points (see **`README.md`** and the patched **DejaVu Sans Mono** install paths).
- **Profile font:** On some stacks (e.g. GNOME Terminal on Linux), the build can optionally switch the profile to **DejaVu Sans Mono** so the right glyphs load without manual steps; fonts are restored on exit.

## PuTTY and the “PuTTY filter”

**PuTTY** (and similar Windows SSH clients) only list fonts that pass their internal **filtering rules** (fixed pitch, acceptable TTF tables, size limits, etc.). A font that works in Linux terminals may still **fail to appear** in PuTTY’s font picker or render incorrectly over SSH.

The **patched DejaVu** shipped with this fork is adjusted so it **passes PuTTY’s filter** and displays correctly when the remote session uses that font and UTF-8. If something looks wrong over PuTTY, compare with a local Linux/macOS terminal using the same font and locale—**screenshots** and **terminal + font name** are essential for debugging.

## Notcurses

- **Role:** All drawing goes through **Notcurses** (not classic ncurses). We get **24-bit color**, UTF-8 **EGCs** on a plane, and integration with a modern terminal stack.
- **Lifecycle:** `notcurses_init()` builds a `struct notcurses *`; drawing uses the **standard plane** from `notcurses_stdplane()`. Options include suppressing banners, optionally disabling the alternate screen (`CMATRIX_NO_ALTERNATE_SCREEN`), and **no built-in SIGWINCH handler** (we handle resize ourselves where needed).
- **Output:** Rendering is **not** visible until Notcurses rasterizes/refreshes; failures to init usually mean **not a real TTY** or **locale/UTF-8** problems.
- **Platform notes:** On **macOS**, optional `/dev/tty` output and **Terminal.app** input draining work around known quirks; see `src/cmatrix.c` for details.

## Rows, columns, and cell updates

- **Simulation vs display:** The **matrix** holds per-cell simulation state (`cmatrix` structs: value, head, sweegie fade, etc.). **Screen size** comes from the plane / winsize (`screen_lines`, `screen_cols`).
- **Dirty tracking:** We keep a **`prev_cell`** buffer of the **previous frame’s** rendered output (`rendered_cell`: codepoint, foreground RGB, bold). Each frame, we compute the **current** rendered cell (including message overlay) and **compare** to `prev_cell`. **Unchanged** cells are skipped; only **changed** cells call into **`draw_cell_at()`**, which uses **`ncplane_putegc_yx()`** on the standard plane.
- **Keyframes:** After init or resize, a **full redraw** is forced so every cell is written once before incremental updates resume.
- **Rows and columns:** Outer loops walk **terminal lines** and **columns**; indices map between **line-major** `prev_cell` storage and the **matrix** index space (with care for message rows and bounds).
- **Workers:** Column simulation can run in **parallel worker threads**; rendering stays coordinated with the tracked buffers so we don’t race the UI.

For glyph sets and `-c` mode specifics, see **`SPECS.md`** and **`README.md`**.
