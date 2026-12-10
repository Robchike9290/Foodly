---
name: review
description: Foodly pre-push REVIEW checklist. Verifies the pending change against CLAUDE.md and the live Foodly Figma design system (tokens, type, layout, feature rules, dietary-verification waterfall), then lets the user bypass individual checks before pushing. Use when the REVIEW gate blocks a `git push`, when the user runs /review, or when asked to review before pushing to GitHub.
---

# Foodly REVIEW — pre-push checklist

This is the gate for every `git push` to GitHub from the Claude Code CLI. The hook
`.claude/hooks/review-gate.sh` (PreToolUse · Bash) denies a push until this checklist has run.
The push goes through only after the user signs off, with the option to bypass individual checks.

## Sources of truth

1. `CLAUDE.md` — engineering and design specification (non-negotiable rules).
2. Foodly Figma — https://www.figma.com/design/E1z69nGpD05u1v5dzhW09t/Foodly
   - file key `E1z69nGpD05u1v5dzhW09t`, page `0:1`
   - Home frame `3:2` — navigation `3:3`, hero `3:4`, search card `3:24`, discovery principles `3:5`,
     previews `3:6`, how-it-works `3:7`, dietary confidence `3:8`, closing `3:9`, footer `3:10`
   - Results frames `4:2`, `4:215`, `4:428` (one per selected-marker state) — navigation `4:3`,
     filter bar `4:4`, sidebar `4:5`, map `4:6`
   - Menu Preview modals `4:641`, `4:658`, `4:675`
   - Anchor node for quick checks: `4:3` (Results navigation)

Figma access: call `mcp__figma__create_session` with the file key first, then `get_variable_defs` /
`get_design_context` on the nodes above. The file publishes no Figma variables — tokens are raw
fills — so read them out of `get_design_context` output.

## Step 0 — Keep CLAUDE.md current with Figma

Extract the current fills and type from the token nodes (navigation `4:3`, search card `3:24`,
results card `4:49`, filter bar `4:4`, menu modal `4:641`) and compare them with `CLAUDE.md` §2.
If any value drifted, update `CLAUDE.md` §2 in the same change set before the push proceeds.
Record the outcome as check `F1` below.

## Checklist

Run every item against the diff being pushed. Each ID can be bypassed individually in Step 2.

| ID | Rule |
|----|------|
| F1 | `CLAUDE.md` §2 tokens (colors, typography, nav) match the live Figma; `CLAUDE.md` is updated in this push when they do not |
| T1 | Backend is 100% Java 21 — no `.kt` files and no Kotlin coroutines anywhere |
| T2 | Build files are Groovy DSL `build.gradle` — no `build.gradle.kts` or `settings.gradle.kts` |
| T3 | PostgreSQL `users_schema` holds only user accounts (ID, email, full name, BCrypt hashed + salted password, saved dietary restrictions) — no restaurant, menu, or location tables |
| T4 | Topology: `backend/users-service`, `backend/restaurant-search-service`, `frontend/` as one React 18 + TypeScript + Vite SPA with `src/modules/home` and `src/modules/results` |
| T5 | Backend is GraalVM Native Image ready (scale to zero on Cloud Run, `<100ms` cold starts) and every Google Places API (New) call sends a strict `X-Goog-FieldMask` |
| D1 | UI colors match §2: canvas `#F8F7F2`, surface `#FFFFFF` + `1px #DDE3DA`, primary `#245C45`, chip `#EDF1E7`, ink `#173E32`, muted `#63716A`, terracotta `#B65430`, modal surface `#FBF9F3` |
| D2 | Typography: Playfair Display Medium for editorial headings, Inter for the wordmark (Bold 34px) and every UI control |
| D3 | Top nav: `Foodly` left · `Discover restaurants` + `How it works` center · `Log in` and the green CTA pill right, CTA labelled `Find my table` on Home and `Edit preferences` on Results |
| D4 | Home search card "What sounds good?" exposes all six criteria (address, radius in miles, dietary pills `Vegan` / `Vegetarian` / `Gluten-free` / `Dairy-free`, cuisine, min + max all-in budget, day + time), the JWT pre-fill prompt ("Pre-filled from your saved profile — feel free to toggle any restrictions on or off for this search."), and filters strictly to restaurants open at the chosen day and time |
| D5 | Results module: filter chip bar plus `← Edit preferences` (instant return to `modules/home` with state preserved), split screen with numbered sidebar cards (distance in miles, `$min–$max / person`, closing time, dietary verification status, recommended dishes) and the Leaflet map (search pin, dashed radius circle, numbered pins, marker ↔ card highlight in both directions), and the three card actions `View menu` / `Reserve` (or `Walk-ins only` / `Call to reserve`) / `Directions ↗` |
| D6 | Menu Preview modal: `MENU PREVIEW · {Cuisine}` eyebrow, APPETIZER and ENTRÉE with itemized prices and ingredient lines, a Drink line, "Estimated full meal: $X–$Y per person, including tip.", and the allergy / call verification note |
| V1 | Dietary verification is the exact three-tier cascade (structured API + site metadata → Jsoup / PDFBox 3.x / Tess4J + `DietaryIngredientAnalyzer` → phone prompt), states `CONFIRMED` / `ALGORITHMICALLY_VERIFIED` / `UNDETERMINABLE`, and Tier 3 keeps the restaurant with a `Call (XXX) XXX-XXXX to confirm …` prompt instead of dropping it |

Scope each check to the files in the diff: a backend-only change does not fail D1–D6 unless it
touches rendering, and a frontend-only change does not fail T3 or T5 unless it touches those
boundaries.

## Step 1 — Run and report

Produce one line per ID: `F1 PASS — …`, `T1 FAIL — build.gradle.kts present`, `V1 SKIP — no backend files in diff`.
Lead with the failures. Keep every reason to one line, with the offending `file:line` where possible.

## Step 2 — Ask, then push or stop

Call `AskUserQuestion` once with two questions:

1. **Bypasses** (`multiSelect: true`) — one option per failing check, "which failing checks should be
   bypassed for this push?".
2. **Action** — `Push anyway with the bypasses` / `Fix the failures first` / `Cancel the push`.

Outcomes:

- **Push anyway** — re-run the original push exactly as the user asked, prefixed with the bypass
  token so the gate lets it through: `FOODLY_REVIEW_OK=1 git push <same arguments>`. In the reply,
  list the bypassed check IDs with the one-line reason each failed, so every skip is visible.
- **Fix first** — apply the fixes, re-run the checklist from Step 1, then ask again. Do not push.
- **Cancel** — do not push. Report that the push was cancelled.

Never re-push without `FOODLY_REVIEW_OK=1` after a gate denial, and never set that token without an
explicit user approval in this conversation.

## Step 3 — Open the pull request (required after the push)

Once the push checks pass or are bypassed and the push lands, open a PR for the pushed branch. This
format is the standard for every Foodly PR.

- Title: `TICKETNN: <short summary>` — take the ticket number from the branch name (branch
  `TICKET01-...` → `TICKET01`).
- Base `main`, head the pushed branch.
- Body sections, in this order:
  1. **Description of Changes** — what the PR changes and why.
  2. **Testing Performed** — what was actually run or verified, including this checklist's results
     and every bypassed check ID with its one-line reason.
  3. **Related Ticket** — the ticket ID from the branch name and a link to the Trello board so the
     work can be found there: https://trello.com/b/bsuoPN4V/foodly
- End the PR description with: 🤖 Generated with [Claude Code](https://claude.com/claude-code)

## Notes

- The gate matches `git push` only. `git commit`, `gh pr create`, and other commands are unaffected.
- A push typed in a plain terminal shell runs no Claude Code hook, so it is not gated. Mention that
  only when it matters for the change at hand.
