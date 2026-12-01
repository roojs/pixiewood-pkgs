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

**Fetching for an IME / gtk-`main` build:** use **`release.pins`** for almost every library. For each name you have on unstable (today: **fontconfig**), take that row from **`unstable.pins`** instead.

**Asset names:** new unstable publishes use `*-unstable.pixie`. Older rows may still say `-snapshot.pixie` until you republish.

---

## Decisions (already made)

- Two lists: stable + unstable (not “snapshot”).
- Unstable does **not** include gtk or packages after gtk on the build order.
- **Stable release** and **Unstable release** workflows only — **no Monitor upstreams**, no cron.
- Grow the unstable list **as far as gtk HEAD needs** — no fixed package checklist signed in advance.
- Stable wraps stay pinned; add unstable versions when dogfooding shows a gap.

---

## Starting point (today)

- **`release.pins`:** full stable stack (gtk `ae709f…`, Pango 1.58.2, etc.).
- **`unstable.pins`:** **fontconfig** @ `main` (both ABIs).
- **`packages/gtk/targets`:** `gnome` (stable) + **`GNOME.main`** (context for unstable prove).
- **Infra:** `unstable.pins`, Stable/Unstable release workflows — **ensure this is on `main` on GitHub** (commit/push if still only local).

---

## Plan — phases

### Phase A — Infrastructure on `main`

- [ ] Commit and push: `unstable.pins`, workflow rename (**Stable release** / **Unstable release**), remove **Monitor upstreams**, script/index renames.
- [ ] Confirm GitHub **Actions** show **Stable release** and **Unstable release** (manual only).

### Phase B — Prove the loop (one package)

- [ ] In your **gtk** tree @ `main` or IME: fetch **stable** + **unstable fontconfig**; try configure.
- [ ] Note the **first** missing/wrong library (common next: **glib**, **cairo**, **pango**).
- [ ] Run **Unstable release** (or local prove) for that package with **`GTK_TARGET=GNOME.main`**, through at least that name; publish to **`unstable.pins`**.
- [ ] Republish **fontconfig** when convenient so URLs use **`-unstable.pixie`**.

**Unstable release (GitHub):** workflow **Unstable release** — `arch`, `gtk` default **`GNOME.main`**, `through` default **`graphene`** (must not include gtk).

### Phase C — Push the barrier to gtk

Repeat Phase B until gtk @ HEAD configures against:

**Order reference** (`build-order.txt`, stop before `gtk`):

`openssl` → `libxml2` → … → `fontconfig` → `glib` → … → `cairo` → `harfbuzz` → `pango` → … → `gdk-pixbuf` → `libepoxy` → **`graphene`**

Rules:

- Add a library to **`unstable.pins`** only when HEAD gtk (or IME gtk) needs a newer build than stable provides.
- Do **not** add **gtk** to `unstable.pins`.
- Low-churn tarballs (`openssl`, `libpng`, …) can stay **stable-only** until a failure says otherwise.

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
3. Am I adding libraries to **`unstable.pins`** because **HEAD gtk failed**, not on a guess?
4. Am I running **Unstable release** by hand, not expecting a nightly job?
5. For fetch: stable everywhere except the **names** I list from unstable?

---

## Related commands (local)

```bash
# Prove one package toward unstable list (example)
GTK_TARGET=GNOME.main scripts/prove-package.sh --arch aarch64 --gtk GNOME.main --through fontconfig

# Full pre-gtk unstable pass (long) — after infra on main
# Use GitHub: Actions → Unstable release

# Fetch pre-gtk sysroot (stable release.pins + unstable overrides; no gtk pixie)
scripts/fetch-unstable-sysroot.sh --dest /path/to/sysroot --abi arm64-v8a
```

Stable production rebuilds: **Actions → Stable release** only when changing stable pins.