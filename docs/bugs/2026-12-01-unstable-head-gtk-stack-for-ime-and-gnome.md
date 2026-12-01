# Unstable sysroot for external GTK builds — IME + upstream `main`

**Status:** **stable done** (pinned stack through gtk on `release.pins` — e.g. commit `6921aa5` / last prove+monitor). **Active work:** grow **`unstable.pins`** for **pre-gtk** libraries that gtk **HEAD** (and IME branch) need.

**Stable (do not move):** `gnome` gtk `ae709f…`, Pango **1.58.2**, full `release.pins`. **Unstable (now):** build up to **`graphene`** in `build-order.txt`, **no gtk pixie**.

**Related:** [Unstable plan](../plans/unstable.md) (action checklist); [Unstable pins cherry-pick flow](2026-12-01-unstable-pins-cherry-pick-flow.md); README (two-list overview).

## Scope boundary (product)

**pixiewood-pkgs unstable is not responsible for building or publishing GTK or GDK.**

| In scope (unstable lane) | Out of scope (unstable lane) |
|--------------------------|------------------------------|
| Everything needed so **your gtk tree** (GNOME `main`, Knowles `android-ime`, …) **can configure and link** on Android | **`gtk`** itself — built in **your branch / app repo**, not as a Pixie from this distro |
| Same for **Gdk** as shipped inside the gtk repo — **not** a separate Pixie product here | **After `gtk` in `build-order.txt`** — `libadwaita`, `gtksourceview`, `libsoup`, `glib-networking`, `freerdp`, … — **separate project**, not this bug |
| Through the **pre-gtk** stack in `build-order.txt` | |

**Pre-gtk closure** (stable order, lines 1–21 — everything **before** the `gtk` entry):

`openssl` … `gdk-pixbuf`, `libepoxy`, `graphene` (and peers in that prefix). **`gdk-pixbuf`** is in scope; it is not “Gdk” from the gtk repo.

**Stable** lane continues to prove and publish **full** `build-order.txt` including **gtk** and downstream (production integration). **Unstable** only maintains the **dependency sysroot** for gtk-on-a-branch workflows.

## What unstable is (simple)

**Unstable is a second package list file** — like `release.pins`, but named `unstable.pins`, for the libraries that move with gtk HEAD (pre-gtk only).

**When you set up a build:** use the **stable** list for almost everything. For the few libraries you have published on **unstable**, you explicitly say “use the unstable build of glib” (and pango, etc.) — the rest still come from stable.

**No robots for unstable.** You run **Unstable release** by hand when you refresh that list. We are **not** planning scheduled “watch upstream and rebuild” jobs — they are hard to get right and probably not worth it. **Delete Monitor upstreams** (see **Decisions**).

## Naming: unstable, not snapshot

| Concept | Stable | Unstable |
|---------|--------|----------|
| Role | Pinned, reproducible **full** stack | **Moving** deps for external gtk builds |
| Pin list | **`release.pins`** (stable) | **`unstable.pins`** (today legacy **`snapshot.pins`**) |
| Pixie assets | `*-X.Y.Z.pixie` | **`*-unstable.pixie`** (today `*-snapshot.pixie`) |

**Why unstable:** those libraries track moving upstream — not a frozen snapshot. You refresh **unstable.pins** manually when you choose.

**Rename: confirmed** — `snapshot.pins` / `*-snapshot.pixie` / index “Snapshot” become **`unstable.*`**. Implementation after stable is green; no further product debate.

## Problem

| Lane | What it ships | Default? |
|------|----------------|----------|
| **Stable** | Pinned stack through **gtk** (+ downstream on **release**) | **Yes** |
| **Unstable** | Pre-gtk deps aligned to **gtk HEAD / IME branch**; **no gtk pixie** | Opt-in |

IME and gtk-`main` work need: fetch unstable **glib, cairo, pango, gdk-pixbuf, …**, then `meson` **gtk in the fork**. Today almost nothing is on the unstable list except **fontconfig** @ `main`; the rest is stable-only, so release cairo/pango often **do not match** what gtk `main` expects.

**`GTK_TARGET`** (`gnome` vs `GNOME.main` vs `Knowles.android-ime`) still matters for **proving and pinning unstable deps** — recipe context and pin rows are keyed to which gtk line you target — even though **this repo does not build gtk** on the unstable lane.

## Why it matters

1. **IME (`Knowles/gtk`, `android-ime`)** — You build gtk; Pixie must supply headers/pkg-config/libs through **graphene** / **gdk-pixbuf**.
2. **GNOME gtk `main`** — Same: verify upstream gtk against an **unstable sysroot**, not a full gtk package from pixiewood-pkgs.
3. **No dual gtk product** — We avoid publishing competing gtk pixies on unstable; one less merge-policy fight with **release** gtk.

## Goals

1. **`release.pins`** — unchanged: full prove through gtk (and downstream on stable).
2. **`unstable.pins`** — **pre-gtk packages only**, with branch/moving revisions where needed for gtk-HEAD compatibility.
3. **`GTK_TARGET`** on prove/fetch — selects gtk **reference** (inputs, pin label, dependency closure tests), not “build gtk here.”
4. **Two lists at fetch time** — stable list by default; only the package names you name explicitly use **unstable.pins** (see §4b).
5. **GitHub Actions** — **Stable release** and **Unstable release** only; **no Monitor upstreams** (see §5).

**Non-goals:** unstable **gtk** / **gdk** pixies; anything **after `gtk`** on `build-order.txt` (handled elsewhere).

## Proposed design

### 1. Stable tree unchanged

- `packages/gtk/gtk.wrap` + `gnome` target → pinned commit for **stable** gtk builds only.
- Nested pins (e.g. pango **1.58.2**) stay on **stable**.

### 2. Gtk targets for **context**, not unstable gtk builds

Extra rows in `packages/gtk/targets` (for prove / pin labels when dogfooding IME or GNOME `main`):

```text
gnome https://gitlab.gnome.org/GNOME/gtk.git ae709f962a51f9108a1e6381bcfbd05bbaecc840 -
GNOME.main https://gitlab.gnome.org/GNOME/gtk.git main -
Knowles.android-ime https://gitlab.gnome.org/Knowles/gtk.git android-ime -
```

**Unstable prove** uses e.g. `GTK_TARGET=GNOME.main` to build **`glib`**, **`pango`**, … and record inputs against that gtk URL/revision. **`build-pixie.sh --only gtk`** on the unstable lane is **not** a product goal (gtk stays **consumer-built**).

### 3. Unstable membership — push the barrier (not a fixed list)

**Exact membership is not frozen yet.** Intent: put **as much of the pre-gtk stack on unstable as we can** — branch/moving recipes, publish to **`unstable.pins`**, dogfood gtk @ `main` / IME until configure passes. Stop before **`gtk`**. Packages **after `gtk`** are out of scope here (see **Decisions**).

- Soft ceiling: `build-order.txt` **before** `gtk` (lines 1–21).
- **Practical rule:** try the next package on unstable when stable pins block gtk HEAD; keep stable wraps unchanged; at fetch time, pull those names from **unstable.pins**.
- Examples today: **fontconfig** @ `main`; likely **`glib`**, **cairo**, **pango**, … as we push outward — order is empirical, not a signed-off wave table.

Pango &gt; **1.58.2** may appear **only on unstable** when gtk `main` requires it — **never** silent stable changes.

### 4. Consumers

| You build gtk from | Fetch | Pixiewood provides |
|--------------------|-------|---------------------|
| `GNOME.main` | `unstable.pins` (+ merge rules) | Pre-gtk sysroot proved with `GTK_TARGET=GNOME.main` |
| `Knowles.android-ime` | same pattern | `GTK_TARGET=Knowles.android-ime` context |
| Production app (stable gtk) | `release.pins` | Full stack including gtk pixie |

### 4b. Two lists — plain language

Think of two shopping lists on GitHub:

- **`release.pins`** (stable) — pinned versions you trust for production and for the full stack through gtk.
- **`unstable.pins`** — newer pre-gtk builds for gtk-on-a-branch work.

**Stable build:** everything comes from **`release.pins`**. Each library must match the **pin in the recipe** in this repo — we do not blindly trust “whatever the list says” if the recipe changed since that row was published.

**IME / gtk-`main` build:** start from the **stable** list for most libraries. You (or your project config) say which names to swap, e.g. “use unstable **fontconfig** and **pango**.” Only those names read **`unstable.pins`**; everything else stays stable.

If the same library appears on **both** lists, **stable is the default**. Unstable is used only when you **name** that library for the unstable list. The old idea that “release always wins” when merging the two files is **wrong** for us — what matters is stable-by-default plus your explicit unstable names.

**Code still to align:** some scripts merge the two files the old way (`current-pins.sh`). Fix that when we rename `snapshot.pins` → `unstable.pins`.

### 5. GitHub Actions — Stable vs Unstable only

| Workflow name (target) | When you run it | What it does |
|------------------------|-----------------|--------------|
| **Stable release** | You changed a **stable** pin or recipe; run by hand. | Build and publish the **pinned** stack through gtk → update **`release.pins`**. No daily schedule. |
| **Unstable release** | You added or refreshed something on **unstable**; run by hand. | Build pre-gtk packages for gtk-HEAD context → update **`unstable.pins`**. No gtk. No schedule. |
| **Test** | Every push/PR (unchanged). | Runs tests. |

**Confirmed mapping from today’s files:**

| Remove / replace | New name |
|--------------------|----------|
| `prove-package.yml` (**Prove package**) | Rename to **Stable release** |
| `monitor-upstreams.yml` (**Monitor upstreams**) | **Delete** — stable is pinned and does not need a daily upstream watcher; unstable is manual. **Do not** replace with a cron for unstable. |

Optional later: a **new** `unstable-release.yml` for manual Unstable release only (no schedule). Not required before stable is green.

Optional smoke: your gtk fork repo checks that it still configures against fetched libraries (outside this repo).

## Decisions (confirmed)

| Topic | Decision |
|-------|----------|
| **Rename** | **Unstable** — `unstable.pins`, `*-unstable.pixie`, index column (replace all `snapshot.*` names). |
| **Stable builds** | **Always the pinned version** — recipe + pin-current logic; not “trust any release URL on the list.” |
| **Two lists at fetch** | **Stable list for everything by default**; you **name** which libraries use **`unstable.pins`**. |
| **After `gtk`** | **Separate track** — libadwaita, libsoup, freerdp, … — not this design. |
| **GitHub Actions** | **Stable release** + **Unstable release** (both manual). **Remove Monitor upstreams.** |
| **Automation / cron** | **No plan** — manual only. Scheduled upstream monitoring is **not** on the roadmap (unlikely to be reliable). |

## Current focus (post-stable)

1. **Land unstable infrastructure** on `main` (`unstable.pins`, **Stable release** / **Unstable release**, no **Monitor upstreams**) if your tree still has it only locally.
2. **Dogfood gtk @ `main` or IME:** fetch **stable** + **fontconfig** from **unstable** (extend the name list as you add rows).
3. **First meson failure** names the next dep (often **glib**, **cairo**, **pango**). Prove with **`GTK_TARGET=GNOME.main`**, publish to **`unstable.pins`** without changing stable wraps.
4. Repeat through **`graphene`** — gtk stays in **your** repo.

**`unstable.pins` now:** **fontconfig** only (branch `main`). Everything else still comes from **`release.pins`** until you add unstable rows.

**Constraint:** only branch-tracked (or unstable-labelled) builds go on **`unstable.pins`**. Stable wraps stay pinned; add unstable proves as HEAD gtk requires.

## Work left (infra)

1. Commit/push unstable rename + workflows (local tree may still be ahead of `origin/main`).
2. Later: fetch merge behaviour in scripts (stable default, named unstable packages).

## Implementation phases

0. ~~Stable through gtk~~ **done**  
1. Unstable infra on `main`  
2. Grow **`unstable.pins`** (failure-driven, pre-gtk)  
3. IME / gtk-`main` dogfood

## Verify

- [ ] **`unstable.pins`** has **no `gtk`** entries; **`release.pins`** gtk unchanged.
- [ ] Pre-gtk packages (e.g. glib, pango, gdk-pixbuf) publish **`*-unstable.pixie`** when recipe tracks branches for HEAD context.
- [ ] External gtk @ `main` or `android-ime` configures with stable list + named unstable libraries.
- [ ] Stable prove still builds **gtk** on **release** only.

## References

- `build-order.txt` — unstable prefix ends **before** `gtk`
- `scripts/gtk-target.sh`, `scripts/build-pixie.sh`, `scripts/obtain-package.sh`
- `release.pins` / legacy `snapshot.pins` → **`unstable.pins`**