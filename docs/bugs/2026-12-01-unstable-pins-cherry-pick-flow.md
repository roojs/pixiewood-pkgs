# Unstable pins — grow the second list (pre-gtk only)

**Status:** **active** — stable released; grow **unstable.pins** pre-gtk for gtk HEAD

**Plan (checklist):** [docs/plans/unstable.md](../plans/unstable.md)  
**Design:** [unstable sysroot for external GTK](2026-12-01-unstable-head-gtk-stack-for-ime-and-gnome.md)

## In one sentence

**Unstable** is a second package list (**`unstable.pins`**) for pre-gtk libraries that move with gtk HEAD; you build **gtk in your repo**; everything after gtk on the build order is a **separate** topic later.

## Two lists

| File | Lane | Contents |
|------|------|----------|
| **`release.pins`** | **Stable** | Pinned stack through **gtk** (and stable downstream). |
| **`unstable.pins`** | **Unstable** | Pre-gtk deps only (today mostly **fontconfig**). No gtk. |

When setting up an IME / gtk-`main` build: use **stable** for almost all libraries; **name** the ones that should come from **unstable** (e.g. fontconfig, later maybe glib/pango).

## GitHub Actions (confirmed)

| Action | Purpose |
|--------|---------|
| **Stable release** | Manual. Rebuild and publish stable pins → **`release.pins`**. Today: rename **Prove package**. |
| **Unstable release** | Manual. Rebuild pre-gtk unstable rows → **`unstable.pins`**. New workflow (no schedule). |
| **Delete Monitor upstreams** | Stable is pinned — no daily upstream job. Unstable is manual — **no** cron replacement. |

**Automation:** **not planned.** Manual releases only.

## How we grow unstable

Push as far as needed through **build-order.txt before `gtk`**. No fixed package list signed in advance — add when stable pins block your gtk branch.

**Never on unstable (this design):** gtk, gdk as a product, packages **after gtk** (libadwaita, libsoup, …).

## Decisions (confirmed)

- Rename **snapshot** → **unstable** (files and index).
- **Stable** = pinned **`release.pins`**.
- **Unstable** = second list, manual publish, no monitor workflow.
- **After gtk** = separate project later.

## Related

- `build-order.txt` (stop before `gtk`)
- `.github/workflows/prove-package.yml`, `monitor-upstreams.yml` (to rename/delete)