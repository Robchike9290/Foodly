# CLAUDE.md — Foodly Engineering & Design Specification

This file governs all code generation, UI implementation, and backend architecture for **Foodly**. Follow every constraint below strictly.

---

## 1. Non-Negotiable Technical Constraints
- **100% Pure Java 21 (Zero Kotlin):** Write all backend microservices in Java 21. Never generate `.kt` files, Kotlin coroutines, or Gradle Kotlin DSL (`build.gradle.kts`). Use **Groovy DSL (`build.gradle`)** exclusively.
- **Database Boundary (Users Only):** Neon PostgreSQL (`users_schema`) stores **only user accounts** (ID, email, full name, BCrypt hashed+salted password, saved dietary restrictions). **Never create restaurant, menu, or location tables in PostgreSQL.** All restaurant data is fetched live per request.
- **Microservice Topology:**
  1. `backend/users-service` (Java 21 + Spring Boot 3.x): Registration, login, BCrypt password hashing, stateless JWT issuance, and dietary profile CRUD.
  2. `backend/restaurant-search-service` (Java 21 + Spring Boot 3.x): Live US restaurant discovery via Google Places API (New), menu crawling (HTML, Apache PDFBox, Tesseract OCR), three-tier dietary verification, all-in meal price estimation, and reservation/phone fallback detection.
  3. `frontend/` (React 18 + TypeScript + Vite): A **single unified SPA** containing two isolated feature modules (`src/modules/home` and `src/modules/results`) for instant client-side transitions with zero page reloads.
- **$0.00/Month Cost Guarantee:** Design all backend containers for **GraalVM Native Image** compilation to scale to zero on Google Cloud Run with `<100ms` cold starts. Enforce strict `X-Goog-FieldMask` headers on Google Places API (New) calls.

---

## 2. Visual Design System (Strict Figma Adherence)
Source of truth: **Foodly Figma** — https://www.figma.com/design/E1z69nGpD05u1v5dzhW09t/Foodly (file key `E1z69nGpD05u1v5dzhW09t`). Key nodes: Home `3:2`, Results `4:2` / `4:215` / `4:428`, Menu Preview modals `4:641` / `4:658` / `4:675`. Token values below were extracted from these nodes on 2026-12-10. The `review` skill (`.claude/skills/review/SKILL.md`) re-checks them against Figma before every push and updates this section in the same change when the design drifts. If any other project document (ARCHITECTURE.md, INFRASTRUCTURE.md, or later files) conflicts with Figma on look-and-feel, the Figma design is the source of truth and the applicable document must be updated to reflect it. Look-and-feel and functional requirements live in this file; architecture lives in ARCHITECTURE.md; infrastructure lives in INFRASTRUCTURE.md.
- **Color Palette:**
  - Page Canvas Background: `#F8F7F2` (Warm Cream)
  - Elevated Card Surface: `#FFFFFF` (Crisp White) with `1px solid #DDE3DA` border (search card radius `24px`, result card radius `14px`)
  - Menu Preview Modal Surface: `#FBF9F3` (Soft Cream), radius `20px`
  - Primary Brand & CTA Fill: `#245C45` (Deep Forest Green) with `#FFFFFF` text
  - Primary Hover Fill: `#1E4E3A` (sanctioned darkening of `#245C45`; the Figma mock has no hover state)
  - Secondary Pill / Chip Surface: `#EDF1E7` (Soft Sage) — filter chips, numbered badges, icon buttons
  - Terracotta Accent (menu-modal eyebrow `MENU PREVIEW · {Cuisine}`): `#B65430`
  - Primary Ink Text: `#173E32` (Green-Black)
  - Muted Secondary Text: `#63716A`
  - Warning / Phone-Confirm Badge (required for Tier 3 phone prompts; not shown in the mock): `#FEF3C7` background with `#92400E` text & `#F59E0B` border
- **Typography:**
  - Editorial Headings (`"A little craving. A great discovery."` at `60px`, `"Your kind of places."` at `34px`, `"From "where?" to "see you there."`): High-contrast Serif — **Playfair Display Medium** (`Fraunces` or `Georgia` only as fallback).
  - `Foodly` Wordmark: `Inter Bold` `34px` (sans-serif, not serif).
  - UI Controls, Inputs, Cards & Badges: Clean geometric Sans-Serif — `Inter` (Regular 400 / Medium 500 / Semi Bold 600 / Bold 700).
- **Layout & Navigation** (`1440px` canvas, `96px` nav):
  - Top Nav Bar: `Foodly` wordmark (left), `Discover restaurants` and `How it works` links (center), `Log in` / user profile pill and primary green CTA pill (`167×48`, radius `24px`; `Find my table` on Home / `Edit preferences` on Results) (right).

---

## 3. Feature Module Requirements

### A. Home Page Module (`frontend/src/modules/home`)
- **Hero & 6-Criteria Search Card ("What sounds good?")** (hero eyebrow: `"GOOD FOOD. YOUR KIND OF PLACE."`; sub-line: `"Find restaurants that fit your taste, your needs, and your plans. Your next favorite is closer than you think."`)**:**
  1. **Your Address:** Text input (e.g., `123 NW 23rd Ave, Portland, OR`).
  2. **Within (Proximity):** Radius selector in miles (`1`, `3`, `5`, `10`, `15`, `25 miles`).
  3. **Dietary Restrictions:** Multi-select toggle pills (`Vegan`, `Vegetarian`, `Gluten-free`, `Dairy-free`). Selected pill fills `#245C45` with white text; unselected is white with `1px solid #DDE3DA`. Helper copy: *"Only show restaurants that meet every selected need."*
  4. **Nationality / Cuisine:** Dropdown/combobox (e.g., `Italian`, `Mexican`, `Japanese`, `Thai`, `Indian`, `American`, `Mediterranean`).
  5. **Total Budget Per Person:** Min `$` and Max `$` inputs representing an **all-in meal** (appetizer + entrée + drink + 20% tip; the estimator always applies 20% — UI helper copy reads *"Includes an entrée, appetizer, drink + tip."*). Helper copy under Day & Time: *"Only places open at your chosen day and time."*
  6. **Day & Time:** Date picker and time selector (`7:00 PM`) filtering strictly to restaurants open at that exact day and time.
- **Logged-In JWT Dietary Pre-Fill & Adjustment Prompt:**
  - When a valid JWT is present, automatically pre-select the user's saved dietary restriction pills.
  - Display a visible inline prompt directly beneath the pills: *"Pre-filled from your saved profile — feel free to toggle any restrictions on or off for this search."* Changes apply to the current search without overwriting saved profile defaults unless explicitly saved.
- **Additional Sections (in order):** Discovery-principles strip (01 Your neighborhood, your radius / 02 Your dietary needs, respected / 03 Your budget, all-in / 04 Your time, not "closed"), illustrative preview cards (`"Your next 'we should go back.'"` with a `Sample matches for …` caption and three restaurant cards), numbered 3-step `"How it works"` section (heading: `"From "where?" to "see you there.""`; steps: Tell us what matters / Find your fit / Make a delicious plan), inclusive dietary value proposition (`"Good food should include everyone."`), closing invitation (`"Your next favorite is out there."`), and dark forest green footer banner (`Foodly`, `Good food. Better discoveries.`, `© 2026 Foodly`).

### B. Result Display Module (`frontend/src/modules/results`)
- **Filter Summary Bar:** Results heading (`"Your kind of places."`) with match summary (`"3 matches near Portland · Every place meets your selected preferences"`), then active criteria chips on `#EDF1E7` (`Address`, `Within X miles`, `Dietary tags`, `Cuisine`, `$Min–$Max / person`, `Day · Time`) plus the all-in footnote (*"Entrée + appetizer + drink + tip included"*) and a `← Edit preferences` button returning instantly to `modules/home` with state preserved.
- **Split-Screen Layout:**
  - **Left Sidebar (Sorted Nearest First):** Sidebar header (`3 restaurants`, `Nearest first ↓` sort control, hint *"Select a restaurant to find it on the map."*). Numbered restaurant cards (`1`, `2`, `3`...) with a `28px` `#EDF1E7` number chip showing distance in miles (`Italian cuisine · 1.2 miles`), all-in estimated meal range (`$42–$58 / person`), closing time (`Open Fri until 10 PM`), dietary verification status label (`VEGAN DISHES FOR YOU`), recommended dishes matching confirmed restrictions, and three action buttons:
    - `View menu`: Opens the Menu Preview modal — terracotta eyebrow (`MENU PREVIEW · {Cuisine}`), restaurant name, `Recommended for your … preference` line, `APPETIZER` and `ENTRÉE` sections with itemized prices and ingredient lines, `Drink: … · $N` line, `Estimated full meal: $X–$Y per person, including tip.`, and the allergy/call verification note.
    - `Reserve` (or disabled `Walk-ins only` / `Call to reserve`): Links directly to detected reservation platform (OpenTable, Resy, Tock, Yelp Reservations) or prompts user to call the restaurant's phone number.
    - `Directions ↗`: Opens external map directions to the restaurant's coordinates.
  - **Right Interactive Map (Leaflet):** Displays the user search pin (labelled `Your search address`), dashed radius circle (required here even though the schematic mock omits it), numbered restaurant pins (`1`–`3`), zoom controls, a `Selected restaurant detail` popup, and a legend (`● Your address  1–3 Matching restaurants`). Clicking a sidebar card highlights and centers its map marker + popup; clicking a map marker highlights and scrolls to its sidebar card.

---

## 4. Three-Tier Dietary Verification Waterfall (`restaurant-search-service`)
Rationale: roughly 70–85% of independent US restaurants lack structured Vegan, Gluten-Free, or Dairy-Free metadata, so metadata alone cannot answer a dietary search. Every restaurant matching location, cuisine, open hours, and budget must pass through this exact cascade before returning to the frontend:
1. **Tier 1 — Structured API & Website Metadata:**
   - Inspect Google Places API (New) `servesVegetarianFood` and scrape `websiteUri` HTML / Schema.org `Menu` JSON-LD for explicit dietary labels (`Vegan`, `V`, `GF`, `Gluten-Free`, `Dairy-Free`, `DF`).
   - Mark any explicitly matched restriction as `CONFIRMED`. Pass remaining unconfirmed restrictions to Tier 2.
2. **Tier 2 — Algorithmic Menu, PDF & Image Extraction:**
   - Crawl menu links from `websiteUri` using **Jsoup** (HTML), **Apache PDFBox 3.x** (linked `.pdf` menus), and **Tesseract OCR via Tess4J** (linked `.jpg`/`.png`/`.webp` menu images).
   - Parse dishes into `APPETIZER`, `ENTREE`, and `DRINK` categories with dollar prices.
   - Run `DietaryIngredientAnalyzer` (rule-based exclusion dictionaries for animal products, dairy, gluten/wheat/barley/rye/soy sauce) to eliminate violating dishes and confirm safe dishes.
   - If safe dishes exist and ingredients are clear, mark the restriction `ALGORITHMICALLY_VERIFIED` and attach those dishes as recommendations. If a restaurant explicitly violates a restriction across its entire menu (e.g., a steakhouse with zero vegan/vegetarian entrées), exclude the restaurant.
3. **Tier 3 — Phone Verification Fallback Prompt:**
   - If the menu is missing, unparseable, or lacks ingredient detail to verify one or more restrictions, **do not drop the restaurant**. Mark those restrictions `UNDETERMINABLE` and return an actionable prompt (`"Call (XXX) XXX-XXXX to confirm [Restriction] options"`) rendered prominently on the card and inside the Menu Preview modal.
