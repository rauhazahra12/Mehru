# Mehru — Engineering & Architecture Guide (`AGENTS.md`)

**Mehru (مہرو)** — *Occasionwear, worth repeating.*
AI-powered Pakistani occasionwear rental marketplace connecting customers with individual outfit owners and boutiques.

---

## 1. Permanent Application Requirements
- **Firebase Configuration:** Connected to Android app `com.mehru.mehru` in Firebase project `mehru-c8794` (Project Number `505268727052`) via `android/app/google-services.json`, Google Services Gradle plugin (`4.4.4`), and `lib/firebase_options.dart` (`DefaultFirebaseOptions.isConfigured = true`).
- **Unified Account:** One account supports both `customer` and `lender` modes (`users/{uid}.activeMode`).
- **Unified Lender Architecture:** Individual outfit owners and boutiques use the same lender architecture. Selecting lender mode never grants listing publication permissions (`lenderEnabled`) until lender registration (Module 2) is completed.
- **No CNIC / Biometrics / Admin Portal:** Do not collect CNICs, government IDs, biometric data, or selfies. Do not build an admin portal.
- **Email Verification & Trust:** Firebase Authentication is the authoritative source for email verification (`user.emailVerified`). Email verification confirms inbox access, not legal identity. Future rental requests, messaging, and listing publication require verified email + completed profile.
- **Marketplace & Rentals:**
  - Real user-uploaded outfit photos; persistent Firestore records (no hardcoded catalogue data).
  - Detailed measurements, fit assistance, cleaning status, and alteration policies.
  - Physical collection and return (no delivery).
  - Availability & double-booking prevention.
  - Cash and simulated online payments, refundable security deposits, 15% commission on original rental amount.
  - Late-return, damage, excessive cleaning, and missing accessory charges with before/after condition evidence and customer accept/dispute flow.
  - Real-time customer-to-lender messaging, two-way reviews after completed rentals, reporting/blocking, and email-based Help Centre.
- **AI Agents (Future Modules 9 & 10):**
  - **Gul** (Customer AI Agent) & **Mehr** (Lender AI Agent) using Gemini, function calling, structured data retrieval, and bounded reasoning. Consequential actions require human approval. Gul must recommend real available marketplace outfits.

---

## 2. Architecture & Folder Structure
Lightweight MVVM with Provider, Firebase Auth, and Cloud Firestore:
- `lib/core/theme/` — `MehruColors`, `MehruTypography`, `MehruTheme`
- `lib/core/constants/` — Pakistani cities, legal copy, collection names
- `lib/core/utils/` — `Validators` (including Pakistani mobile formats), `ErrorMapper`
- `lib/models/` — Immutable data models (`UserProfile`, `AccountMode`, `StylePreferences`, `UserMeasurements`, `LenderProfile`, `LenderPrivateContact`)
- `lib/services/` — Thin Firebase/local storage wrappers (`AuthService`, `FirestoreService`, `LocalStorageService`)
- `lib/repositories/` — Domain data coordination (`AuthRepository`, `UserRepository`)
- `lib/providers/` — `ChangeNotifier` ViewModels (`AuthProvider`, `OnboardingProvider`, `ProfileProvider`, `LenderProvider`)
- `lib/widgets/` — Reusable branded UI (`MehruArchFrame`, `MehruAvatar`, `MehruButton`, `MehruTextField`, `MehruHeader`, `MehruCard`, `MehruStatusBanner`, `MehruLegalSheet`)
- `lib/screens/` — Feature screens grouped by module
- `lib/ai/` — Reserved for Gul & Mehr AI agents (Modules 9–10)

Keep business logic in providers/repositories/services, never inside UI widgets.

---

## 3. Design Conventions (`mehru design.pdf`)
- **Color Story:** Wine (`#5B1A2B`), Rose (`#B86B77`), Blush (`#EAD0D4`), Beige (`#E2D8CE`), Ivory (`#FAF6F0`).
- **Typography:** `Playfair Display` (editorial headings), `DM Sans` (UI, body, tracked uppercase eyebrows), `Noto Nastaliq Urdu` (`مہرو`).
- **UI Style:** Mughal scalloped arch motifs, pill-shaped Wine primary buttons, subtle 1px Beige borders, generous whitespace, no heavy drop shadows.

---

## 4. Module Roadmap
1. **Authentication, Onboarding and Trust Management** *(Implemented)*
2. **Profile Management and Mode Switching** *(Implemented)*
3. Marketplace, Search and Discovery
4. Outfit Details and Favourites
5. Lender Studio and Inventory Management
6. Rental Booking and Availability
7. Payments, Deposits and Additional Charges
8. Real-Time Chat and Notifications
9. Gul — Customer AI Agent
10. Mehr — Lender AI Agent
11. Reviews, Reputation, Safety and Help Centre
