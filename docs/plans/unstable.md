# Unstable plan — pre-gtk libraries for gtk HEAD / IME

**Purpose:** You build **gtk** in your own repo (GNOME `main`, Knowles `android-ime`, etc.). This project publishes **older-to-graphene** dependencies as `.pixie` files on a second list, **`unstable.pins`**, so that sysroot is new enough for gtk HEAD.

**Stable is done.** Do not move stable pins or re-run full stable prove unless you deliberately bump a production pin.

**Detail / history:** [unstable sysroot bug](../bugs/2026-12-01-unstable-head-gtk-stack-for-ime-and-gnome.md), [cherry-pick notes](../bugs/2026-12-01-unstable-pins-cherry-pick-flow.md).

---

## What “unstable” means here

| | **Stable** | **Unstable** |
|---|------------|----------------|
| List file | `release.pins` | `unstable.pins` |
| What it covers | Full pinned stack **through gtk** (and downstream on stable) | **Pre-gtk only** — `build-order.txt` from `openssl` through **`graphene`**, line 21 |
| gtk / gdk | Built and published **here** (stable gtk pixie) | **Not built here** — you build gtk in your tree |
| After gtk (libadwaita, libsoup, …) | On stable | **Separate project later** — not this plan |
| When it updates | Manual **Stable release** when you change a stable pin | Manual **Unstable release** when you refresh unstable rows |
| Automation | None (pinned; no daily monitor) | None planned |

**Fetching for an IME / gtk-`main` build:** use **`release.pins`** for almost every library. Override from **`unstable.pins`** only for names you need ahead of stable (e.g. **pango** on `GNOME.main`, **fontconfig** `@ main` if you need HEAD fontconfig).

**Asset names:** new unstable publishes use `*-unstable.pixie`. Older rows may still say `-snapshot.pixie` until you republish.

---

## Decisions (already made)

- Two lists: stable + unstable (not “snapshot”).
- Unstable does **not** include gtk or packages after gtk on the build order.
- **Stable release** and **Unstable release** workflows only — **no Monitor upstreams**, no cron.
- **Wall-first:** align **pre-gtk unstable recipes** to gtk HEAD in one go, prove **through `graphene`**, then **fix what breaks** — not “one library per gtk configure failure.”
- Stable wraps on `main` stay pinned; unstable uses **overlays** (`GNOME.main` / IME), not edits to stable `*.wrap`.

---

## Starting point (today)

- **`release.pins`:** full stable stack (gtk `ae709f…`, Pango 1.58.2, etc.).
- **`release.pins`:** **fontconfig** @ **2.16.2** (stable); **`unstable.pins`:** **fontconfig** @ `main` for `GNOME.main` only.
- **`packages/gtk/targets`:** `gnome` (stable) + **`GNOME.main`** (context for unstable prove).
- **Renames/workflows on `main`:** second pin file, Stable/Unstable release buttons, fetch helper — **not** gtk-ahead versions.

---

## Honest status — infra ≠ product

**Phase A was wiring** (two lists, workflow names, pages, `fetch-unstable-sysroot.sh`). Ticking that off does **not** mean gtk @ `main` has matching glib/pango/cairo. A green **Unstable release** today still:

- Builds whatever **`packages/*/*.wrap`** says (e.g. Pango **1.58.2**), not what gtk `main`’s subprojects ask for.
- Publishes versioned tarballs to **`release.pins`**; only branch tracks like fontconfig `@ main` land on **`unstable.pins`**.
- Does **not** apply per-target recipe patches/overlays (none shipped yet).

**The real work** — what you were expecting — is **engineering + dogfood**, not another manual workflow click:

| Still to build | Why it matters |
|----------------|----------------|
| **Unstable prove/publish semantics** | Unstable workflow: `--unstable` pins, `publish-package --unstable`, **do not** commit **`release.pins`** from that job. |
| **Recipes without forking stable** | Per-`GTK_TARGET` wrap overrides (patches, alternate `*.wrap` for `GNOME.main` / IME) so stable `pango.wrap` stays **1.58.2** while unstable proves newer pango. |
| **Optional: gtk subproject hint** | Resolve target revisions from gtk checkout when proving unstable (bigger; may follow overrides). |
| **Fetch merge** | `current-pins.sh` / consumers: stable default, **named** unstable overrides (not “release wins on overlap”). |
| **Gtk configure check** | After a green unstable prove through graphene: configure gtk @ `main` / IME; remaining gaps = overlay tweaks, not stable bumps. |

Until the first two rows exist, **Unstable release is a mislabel** — it’s “re-prove pinned recipes in GNOME.main context,” not “bump stack for gtk HEAD.”

---

## Strategy — wall first, peel back failures

**Not the default:** gtk configure → add **one** name to unstable → repeat. That’s slow and duplicates work.

**Default:**

1. **Seed unstable recipes in bulk** for `GTK_TARGET=GNOME.main` (and IME when needed): copy revisions from **gtk `main` subprojects** where they exist; use **`main`** / upstream head for the rest of the moving GNOME stack; leave boring tarballs (openssl, etc.) on stable versions until a prove line says otherwise.
2. **One prove** through **`graphene`** with unstable publish semantics (**A½**).
3. **First build failure** in `build-order.txt` → fix overlay/patch → re-run **full** prove (or from that package forward once tooling allows). Repeat until pre-gtk is green.
4. **Dogfood gtk** in your tree; if meson still complains, adjust overlays — still without touching stable pins.

Prove walks build order **sequentially**, so you only see the **first** break each run. That’s fine: you still **planned** the whole wall up front; you’re not **growing** `unstable.pins` one guess at a time from gtk.

**Optional later:** continue-on-error prove to collect **all** failures in one CI job (nice-to-have, not required for wall-first).

---

## Plan — phases

### Phase A — Plumbing on `main` (done when merged)

- [x] `unstable.pins`, Stable/Unstable workflows, monitor removed, script renames, pins page.
- [ ] Treat **Unstable release success** as **not** completing gtk-ahead (see table above).

### Phase A½ — Make unstable mean what we said (engineering)

- [x] Wire **Unstable release** → `prove-package.sh --unstable`, `publish-package.sh --unstable-lane`, `PIN_COMMIT_SKIP_RELEASE` (no **`release.pins`** from unstable CI).
- [x] **Target overlays:** `packages/<pkg>/overrides/<GTK_TARGET>.wrap`, `packages/gtk/overrides/<GTK_TARGET>/*.wrap.pin` via `scripts/package-recipe.sh`.
- [x] **Pango @ 1.90** for `GNOME.main` (Android patches restored under `packages/pango/packagefiles/`).
- [ ] **Bulk seed** remaining pre-gtk overlays from gtk `main` subprojects (wall prove).
- [x] Tests: `test-package-recipe.sh`, unstable-lane publish in `test-publish-package.sh`.

### Phase B — Wall prove (pre-gtk)

After **A½**:

- [ ] Land **GNOME.main** overlay set for **openssl → graphene** (aggressive / HEAD-aligned, not incremental stable drift).
- [ ] Run full unstable prove (`through=graphene`, both arches when ready); publish rows to **`unstable.pins`** only.
- [ ] On failure: fix the **first** red package in build order, re-run wall prove until green through graphene.
- [ ] Fetch merged sysroot; **configure gtk @ `main`** (and IME when relevant). Fix overlays for meson gaps — not stable pins.

**Unstable release (GitHub):** same as wall prove after **A½** — `gtk=GNOME.main`, `through=graphene`.

**Build order** (stop before `gtk`):

`openssl` → … → `fontconfig` → `glib` → … → `pango` → … → **`graphene`**

Rules:

- **`unstable.pins`** gets **every** package the wall prove published; no gtk row.
- Tarballs that prove unchanged vs stable can **omit** from unstable list later if fetch merge is “unstable overrides by name only” — but the wall run still **tries** the HEAD recipes first.

### Phase D — IME branch

Same list as `GNOME.main` where versions align; use **`Knowles.android-ime`** as `GTK_TARGET` when proving for the fork (add target row when you start IME-specific proves). gtk still builds in the fork.

### Later (out of scope)

- Packages **after gtk** on the build order.
- Scripted “watch upstream and rebuild” for unstable.
- Cleaner fetch tooling (stable default + explicit unstable names in one config file).

---

## Success criteria

- [ ] **`unstable.pins`** has **no gtk** row; **`release.pins`** gtk unchanged.
- [ ] Your gtk @ **`main`** (and IME if applicable) **configures** with stable + named unstable libraries through **graphene**.
- [ ] Index page shows **Stable** and **Unstable** columns; `unstable.pins` link works.

---

## Checklist — “am I doing unstable right?”

1. Am I only trying to fix **pre-gtk** deps, not build gtk here?
2. Did I leave **stable** wraps and **`release.pins`** gtk/pango pins alone?
3. Am I using **unstable overlays** for gtk HEAD, not editing stable wraps / **`release.pins`** gtk stack?
4. Am I running **Unstable release** by hand, not expecting a nightly job?
5. For fetch: stable everywhere except the **names** I list from unstable?

---

## Related commands (local)

```bash
# Wall prove (unstable lane; publishes *-unstable.pixie → unstable.pins only)
PROVE_PUBLISH=1 GTK_TARGET=GNOME.main \
  scripts/prove-package.sh --unstable --arch aarch64 --gtk GNOME.main --through graphene

# Fetch pre-gtk sysroot (stable release.pins + unstable overrides; no gtk pixie)
scripts/fetch-unstable-sysroot.sh --dest /path/to/sysroot --abi arm64-v8a
```

Stable production rebuilds: **Actions → Stable release** only when changing stable pins.