# Snapshot / “head” pins underused — phased cherry-pick flow

**Status:** open — design vs practice; no change to CI yet

## Problem

The repo was meant to publish **two coherent package lists**:

- **`release.pins`** — pinned tarballs/tags (and commit pins that still ship as versioned `*-X.Y.Z.pixie` names), kept in sync through `build-order.txt` and daily **Monitor upstreams** / **Prove package**.
- **`snapshot.pins`** — branch/HEAD tracks (`*-snapshot.pixie`), for consumers who want upstream motion without re-pinning every library.

In practice almost everything lives on **release** only. **`snapshot.pins`** today has **fontconfig** alone (`revision = main` in `packages/fontconfig/fontconfig.wrap`). The GitHub Pages index “Snapshot” column is mostly empty. We are not running a meaningful **head** distro next to the pinned release set.

That is not wrong for stability, but it leaves the original story half-implemented: there is no gradual path to “gtk @ main + the deps that matter,” and no documented rules for mixing the two lists without breaking `pixie-pkg fetch`.

## Evidence

| Mechanism | Behaviour |
|-----------|-----------|
| `publish-package.sh` | `*-snapshot.pixie` → `snapshot.pins`; versioned assets → `release.pins`. |
| `current-pins.sh` / prove | **`release.pins` wins** when the same package exists in both files. |
| Wrap pins | Only **`fontconfig`** uses a branch (`main`). **`gtk`** is a fixed commit but still publishes as **`gtk-arm-v31-4.24.1.pixie`** on **release** (version from built `.pc`). |
| `snapshot.pins` in git | Two entries (fontconfig, both ABIs), versus **24** package names on **release**. |

So “HEAD releases” happen only where a recipe explicitly tracks a branch **and** CI publishes that build into the snapshot list. That is currently one library, refreshed when monitor rebuilds fontconfig.

## Why it matters

- **Knowles / branch gtk** and similar forks need a story for “latest gtk + a sysroot that still resolves.” Today that is mostly “pin gtk in the app repo and hope **release** deps match,” not a maintained snapshot column.
- **Font stack drift** (`fontconfig` on `main`, rest pinned) is already a partial snapshot; without a plan, snapshot and release can diverge in subtle ways (different freetype/png packaging once those land on release).
- **Operator confusion** — README and the index describe two lists; operators reasonably assume both are populated.

## Root cause

- Policy defaulted to **pin everything** (tags, tarballs, commits) so monitor produces **release** artifacts.
- Snapshot machinery exists but **nothing selects packages for the snapshot lane** except accidental branch wraps.
- No workflow doc for “add package *N* to snapshot without forking the whole stack.”

## Proposed flow — slow cherry-pick of snapshot members

Treat snapshot growth as **intentional, one package at a time**, not “flip the whole tree to `main`.” Each step should keep **`release.pins` the default** for production; **`snapshot.pins`** is opt-in via `pixie-pkg fetch --pins snapshot.pins` (or merged index policy we document).

### Principles

1. **Release remains the integration branch** — full prove through `gtk` on numbered pins; apps should default to `release.pins`.
2. **Snapshot is cherry-picked** — only packages with a clear reason to track upstream continuously.
3. **Dependency closure per wave** — when a snapshot package needs newer deps, add **only those deps** to snapshot (or rebuild them on the snapshot CI path), not the entire `build-order.txt`.
4. **Release wins on overlap** — until we deliberately **remove** a package from release for snapshot-only experiments (not recommended early on); snapshot entries are for packages **not** on release or for a **documented** exception list.
5. **Same GitHub Actions** — branch-tracked wraps already route to `snapshot.pins`; no new publisher, only more wraps on `main`/branch + monitor cadence.

### Suggested cherry-pick order (most relevant first)

| Wave | Package(s) | Rationale | Wrap change (example) |
|------|------------|-----------|------------------------|
| **0 (done)** | `fontconfig` | Only current snapshot; font paths track freedesktop `main`. | Keep `revision = main`; ensure **release** pin exists too once proven stable (see libpng/freetype bug). |
| **1** | **`gtk`** | The list README calls out “GTK HEAD” as the snapshot that matters; biggest win for fork/ime work. | Separate track: e.g. `packages/gtk/snapshot.targets` line or second wrap pin on `main` / `android-ime` **only for snapshot builds** — 💩 exact mechanism (dual wrap vs `targets` row) TBD; must not disturb gnome `release` gtk pin. |
| **2** | **`glib`** | Gtk snapshot cannot run far ahead without matching GLib. | Cherry-pick after gtk wave proves useful: e.g. `glib` `main` or GNOME’s current stable branch, snapshot-only publish. |
| **3** | **GUI stack slice** | Rebuild gdk/gtk against moving gtk/glib. | `cairo`, `pango`, `harfbuzz`, `gdk-pixbuf`, `graphene` — add to snapshot **only when** a consumer fails with release cairo + snapshot gtk; order still `build-order.txt`. |
| **4** | **Optional** | `libsoup` / networking if snapshot gtk pulls new soup APIs. | Defer until a concrete failure. |
| **—** | **Never snapshot-by-default** | Low churn, security, toolchain. | `openssl`, `sqlite3`, `libxml2`, `freerdp`, wrap-file libs (`libpng`, `freetype`, …) stay **release** unless monitor moves tarballs on their version line. |

Waves are **gated**: complete wave *n* only if someone consumes `snapshot.pins` for that package (dogfood in Knowles gtk fork or a prove job that fetches snapshot + release merge).

### CI / operator steps per cherry-pick

1. **Choose package** from the table; write one line in this bug (or a short `docs/snapshot-roadmap.md` later) with owner and deps.
2. **Recipe** — branch `revision` (or dedicated snapshot wrap); keep release wrap unchanged for production gtk/glib/etc.
3. **Prove** — `workflow_dispatch` **Prove package** with `--snapshot` / track that yields `*-snapshot.pixie` for that name only; confirm `snapshot.pins` commit, not release row.
4. **Fetch test** — `pixie-pkg fetch` with snapshot list (+ default merge rules); build the consumer (e.g. gdk-only gtk) that motivated the wave.
5. **Monitor** — daily job rebuilds snapshot assets when branch moves and recipe hash unchanged logic allows; failures keep the last good snapshot pin (same as release).

### Open points (💩)

- **Dual gtk** — one commit on `release.pins`, one branch on `snapshot.pins`, without `release` winning and hiding snapshot gtk (today gtk is on release, so snapshot gtk requires either snapshot-only gtk or dropping release gtk — product decision).
- **Mixed sysroot** — document whether consumers merge `release.pins` + `snapshot.pins` with release-wins (current code) or snapshot-overrides for named packages.
- **libpng / freetype / fontconfig** — stay on **release** integration; snapshot fontconfig alone is enough until wave 3 needs a newer cairo.

## Verify (when we start wave 1)

- `snapshot.pins` lists gtk (both ABIs) with `*-snapshot.pixie` URLs; `release.pins` unchanged for gtk.
- Index Snapshot column shows gtk + fontconfig at minimum.
- A documented fetch command rebuilds a fork gtk against that sysroot without manual subproject vendoring.

## Related

- `README.md` — two-list overview.
- `docs/bugs/2026-12-01-sysroot-missing-libpng-freetype-fontconfig-dev.md` — release integration for transitive dev artifacts (orthogonal; snapshot should not skip those on release).