# ARCHITECTURE.md — Foodly System Architecture

## 1. Repository Monorepo Structure

```text
foodly/
├── CLAUDE.md                                 # Auto-loaded instructions for Claude Code
├── ARCHITECTURE.md                           # Full system design & API contracts
├── docs/
│   └── Foodly_Architecture_Blueprint.pdf     # Printable architecture overview
├── frontend/                                 # Unified React + TypeScript SPA
│   ├── package.json
│   ├── vite.config.ts
│   └── src/
│       ├── shared/
│       │   ├── api/                          # Typed fetch clients for Users & Search services
│       │   ├── auth/                         # JWT storage, AuthContext, login/signup modal
│       │   ├── theme/                        # Cream & Forest Green CSS variables & typography
│       │   └── types/                        # SearchCriteria, RestaurantResult, DietaryStatus
│       └── modules/
│           ├── home/                         # Feature Module 1: Landing, Search Form, JWT Pre-fill
│           └── results/                      # Feature Module 2: Sidebar, Leaflet Map, Menu Modal
└── backend/
    ├── users-service/                        # Java 21 Spring Boot Microservice #1
    │   ├── build.gradle                      # Groovy DSL + GraalVM Native Image plugin
    │   ├── Dockerfile                        # Multi-stage native Linux container
    │   └── src/main/java/com/foodly/users/
    │       ├── config/                       # SecurityConfig, BCrypt, JWT Filter
    │       ├── controller/                   # AuthController (/api/v1/auth, /api/v1/users)
    │       ├── model/                        # UserEntity (users_schema)
    │       ├── repository/                   # UserRepository (Spring Data JPA)
    │       └── service/                      # UserService, JwtTokenProvider
    └── restaurant-search-service/            # Java 21 Spring Boot Microservice #2
        ├── build.gradle                      # Groovy DSL + PDFBox 3.x + Tess4J + Jsoup
        ├── Dockerfile                        # Multi-stage native container + tesseract-ocr
        └── src/main/java/com/foodly/search/
            ├── client/                       # GooglePlacesClient (with strict X-Goog-FieldMask)
            ├── controller/                   # RestaurantSearchController (/api/v1/restaurants)
            ├── menu/
            │   ├── MenuScraperService.java   # Jsoup HTML crawler
            │   ├── PdfMenuExtractor.java     # Apache PDFBox 3.x text extraction
            │   ├── ImageMenuOcrExtractor.java# Tesseract OCR (Tess4J) image extraction
            │   └── DietaryWaterfallEngine.java # Tier 1 -> Tier 2 -> Tier 3 verification
            └── service/                      # PriceCalculator, ReservationDetector, SearchService
```

---

## 2. Database Schema (`users_schema` on Neon PostgreSQL)
PostgreSQL holds **user records only**. No restaurant entities are persisted.

```sql
CREATE SCHEMA IF NOT EXISTS users_schema;

CREATE TABLE users_schema.users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email VARCHAR(255) NOT NULL UNIQUE,
    full_name VARCHAR(150) NOT NULL,
    password_hash VARCHAR(255) NOT NULL, -- BCrypt (strength 12, salted)
    dietary_restrictions TEXT[] NOT NULL DEFAULT '{}', -- e.g. {'VEGAN', 'GLUTEN_FREE'}
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
```

---

## 3. REST API Contracts

### A. `users-service` (`/api/v1`)
- `POST /api/v1/auth/register` — Creates user with BCrypt-hashed password and initial `dietaryRestrictions[]`; returns `{ token, user }`.
- `POST /api/v1/auth/login` — Verifies credentials; returns signed JWT (`HS256`, 7-day expiry) + user profile.
- `GET /api/v1/users/me` — Authenticated endpoint returning `{ id, email, fullName, dietaryRestrictions }`.
- `PUT /api/v1/users/me/dietary` — Updates saved default dietary restrictions.

### B. `restaurant-search-service` (`/api/v1`)
- `POST /api/v1/restaurants/search`
  - **Request Body:**
    ```json
    {
      "address": "123 NW 23rd Ave, Portland, OR",
      "radiusMiles": 5.0,
      "dietaryRestrictions": ["VEGAN", "GLUTEN_FREE"],
      "cuisine": "Italian",
      "minBudgetPerPerson": 35,
      "maxBudgetPerPerson": 65,
      "dayOfWeek": "FRIDAY",
      "time": "19:00"
    }
    ```
  - **Response Body:**
    ```json
    {
      "searchCenter": { "lat": 45.5236, "lng": -122.6985, "formattedAddress": "123 NW 23rd Ave" },
      "restaurants": [
        {
          "placeId": "ChIJ...",
          "name": "Oliva & Fig",
          "cuisine": "Italian",
          "distanceMiles": 1.2,
          "lat": 45.5261,
          "lng": -122.6992,
          "estimatedMealMin": 42,
          "estimatedMealMax": 58,
          "openStatusText": "Open Fri until 10 PM",
          "phoneNumber": "(503) 555-0148",
          "reservationUrl": "https://www.opentable.com/...",
          "reservationFallbackPrompt": null,
          "directionsUrl": "https://www.google.com/maps/dir/?api=1&destination=45.5261,-122.6992",
          "dietaryVerification": {
            "overallStatus": "VERIFIED_WITH_CALL_NOTE",
            "confirmedRestrictions": ["VEGAN"],
            "undeterminableRestrictions": ["GLUTEN_FREE"],
            "callPrompt": "Call (503) 555-0148 to confirm Gluten-Free options"
          },
          "recommendedMenu": {
            "appetizer": { "name": "Tuscan white bean crostini", "description": "Toasted bread, rosemary, lemon", "price": 12 },
            "entree": { "name": "Wild mushroom risotto", "description": "Arborio rice, woodland mushrooms, herbs", "price": 25 },
            "drink": { "name": "House citrus spritz (alcohol-free)", "price": 8 },
            "estimatedTotalWithTip": 54
          }
        }
      ]
    }
    ```

---

## 4. Google Places API (New) & OCR Integration Notes
- **Field Mask Optimization:** Pass `X-Goog-FieldMask: places.id,places.displayName,places.formattedAddress,places.location,places.regularOpeningHours,places.priceLevel,places.websiteUri,places.nationalPhoneNumber,places.servesVegetarianFood` on `places:searchText` / `places:searchNearby` to keep usage strictly within the free monthly tier.
- **Native Tesseract Container Setup:** In `backend/restaurant-search-service/Dockerfile`, install `tesseract-ocr` and `tesseract-ocr-eng` via `apt-get` in the runtime stage and set `TESSDATA_PREFIX=/usr/share/tesseract-ocr/5/tessdata` so Tess4J executes natively inside Google Cloud Run.

---

## 5. Engineering Standards

### A. Frontend (React + TypeScript)
- TypeScript enforces strict compile-time contracts for search payloads (address, radius in miles, dietary restrictions, nationality/cuisine, all-in per-person min/max budget, day, and time), JWT authentication headers, and the three-tier dietary verification statuses.
- Testing stack: Jest + React Testing Library for deterministic component tests.

### B. Backend (Java 21 + Spring Boot 3.x)
- 100% Java 21 across both services — leveraging Records, Pattern Matching, and Virtual Threads. No Kotlin compiler, stdlib, or DSL scripts exist anywhere in the codebase.
- Spring Framework / Spring Boot 3.x runs two independent, stateless REST microservices with embedded lightweight web tiers.
- `users-service` returns stateless signed JWTs containing user ID, email, name, and saved dietary restrictions.
- Testing stack: JUnit 5 & Mockito validating BCrypt/JWT flows, Google Places field-mask mapping, PDFBox/Tesseract menu extraction, algorithmic ingredient filtering, and all-in meal price calculations.
