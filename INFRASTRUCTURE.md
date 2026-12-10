# INFRASTRUCTURE.md — Foodly Infrastructure & Operations

Deployment, hosting, quotas, build, and tooling for Foodly. Functional and look-and-feel
requirements live in `CLAUDE.md` (Figma is the source of truth for visual design). System
design and API contracts live in `ARCHITECTURE.md`.

## 1. Frontend Hosting & Map Tiles
- **Static Hosting:** React ships as a single static bundle on a global CDN (Vercel / Render
  static site tier), guaranteeing instant, zero-reload transitions between `modules/home` and
  `modules/results`.
- **Map Tiles:** open-source Leaflet with free CARTO Positron / OpenStreetMap tiles (zero map
  load fees).

## 2. External API Quotas
- **Google Places API (New) & Geocoding API:** one HTTP call per search fetches US restaurants
  by location, radius, cuisine, opening hours, price level, phone number, website URI, and
  `servesVegetarianFood`; the Geocoding API resolves the search address.
- **Quota Caps:** hard daily quotas in Google Cloud Console (e.g. 30 Enterprise requests/day)
  lock monthly usage inside the free allocations (1,000 Enterprise / 10,000 Geocoding
  calls/month).

## 3. Third-Party Licenses
- Apache PDFBox 3.x — Apache 2.0 license.
- Tesseract OCR / Tess4J — Apache 2.0 license.

## 4. Build & Runtime (GraalVM Native Image)
- **Build:** standard Groovy `build.gradle` scripts (no Kotlin DSL); script locations are
  documented in `ARCHITECTURE.md` §1.
- **AOT Compilation:** GraalVM Native Image compilation (including PDFBox/Tesseract reflection
  metadata) shrinks idle RAM to 30–80MB and boots containers in under 100ms.

## 5. Free-Tier Hosting Allocation

| Application Layer | Free Provider | Monthly Free Allocation & Specifics | Cost |
|---|---|---|---|
| Frontend SPA (React / TS / Leaflet) | Vercel / Render (Static Site Tier) | Unlimited global CDN bandwidth; single unified SPA hosting `modules/home` and `modules/results` with instant client-side routing. | $0.00/mo |
| SQL Database (User Profiles Only) | Neon (Serverless Postgres) | Free tier PostgreSQL hosting `users_schema` (email, name, BCrypt password hash+salt, dietary restrictions). Zero restaurant tables. | $0.00/mo |
| Backend Services (2 Java 21 Services) | Google Cloud Run | 2M requests/mo, 180,000 vCPU-sec, 360,000 GiB-sec. Scales to 0 active instances when idle; GraalVM native images wake in <100ms. | $0.00/mo |
| Places & Menu OCR (Search & Parsing) | Google Places (New) + PDFBox / Tesseract | Quota-capped inside Google's 1,000 Enterprise + 10,000 Geocoding free monthly calls; 100% free Apache 2.0 PDFBox & Tesseract OCR. | $0.00/mo |

## 6. Workflow Lifecycle
### Local Stage
Run the React SPA via Vite dev server, execute both Java 21 Spring Boot services on the
standard JVM for hot-reloading, and connect to a local Docker PostgreSQL container. Tesseract
OCR runs locally via Homebrew/apt or Docker, avoiding cloud builds during daily coding.

### Cloud Stage
Build static frontend assets to the Vercel/Render CDN, and compile both Java services with
`./gradlew nativeCompile` into multi-stage Linux Docker containers (with `tesseract-ocr` and
`eng.traineddata` installed) for Google Cloud Run deployment.
