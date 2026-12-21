# Mehru (مہرو)

**Occasionwear, worth repeating.**  
AI-powered Pakistani occasionwear rental marketplace connecting customers with individual outfit owners and boutiques.

## Completed Functionality (Modules 1 & 2)
- **Module 1 (Auth, Onboarding & Trust):** Branded Splash, 3-Screen Onboarding, Welcome, Registration with Terms/Privacy sheets, Login, Forgot Password, Real Email Verification with token refresh & cooldown, Profile Completion, Account Mode Selection, and Trust Profile foundation.
- **Module 2 (Profile Management & Mode Switching):**
  - **Customer Profile & Edit Profile:** Initials-based avatar fallback (or HTTPS photo URL), Trust Profile badges, edit name/phone/city/photo, and navigation to wardrobe/bookings/settings.
  - **Personal Style Questionnaire:** Occasions, outfit categories, selectable colour swatches, styles, fits, fabrics, coverage, PKR budget range, notes, and Gul AI consent (`users/{uid}/style_profile/preferences`).
  - **Private Measurements:** Inches/cm unit conversion, validation, guidance, save/edit/delete (`users/{uid}/style_profile/measurements`).
  - **Lender Registration & Storefront:** Unified Individual Owner & Boutique architecture, rental/cleaning/alteration/late/damage/missing-accessory policies (`lenders/{uid}`), and restricted private collection details (`lenders_private/{uid}`).
  - **Persistent Mode Switching & Navigation:** Customer (`Home | Explore | Gul | Chats | Profile`) and Lender (`Studio | Listings | Rentals | Chats | Profile`) bottom navigation shells, gated on `lenderEnabled == true`.
  - **Account Settings:** Functional profile edit, password change, style/measurements shortcuts, AI consent toggle, privacy overview, legal sheets, and logout.

## Project Structure
- `lib/core/` — Theme, color palette, typography, validators, error mapping, constants
- `lib/models/` — `UserProfile`, `AccountMode`
- `lib/services/` — `AuthService`, `FirestoreService`, `LocalStorageService`
- `lib/repositories/` — `AuthRepository`, `UserRepository`
- `lib/providers/` — `AuthProvider`, `OnboardingProvider`
- `lib/widgets/` — Reusable Mehru UI components
- `lib/screens/` — Splash, Onboarding, Auth, Profile, and Home screens
- `firestore.rules` — Owner-only security rules for `users/{uid}`
- `mehru design.pdf` — Brand & UI design reference

## Dependencies
- `firebase_core`, `firebase_auth`, `cloud_firestore`
- `provider`
- `google_fonts`
- `path_provider`
- `intl`

## Firebase Configuration (`mehru-c8794`)
- **Android App:** `com.mehru.mehru` registered in project `mehru-c8794` (Project Number `505268727052`).
- **Configured Files:** `android/app/google-services.json`, Google Services Gradle plugin (`4.4.4`) in `android/settings.gradle.kts` & `android/app/build.gradle.kts`, and `lib/firebase_options.dart` (`DefaultFirebaseOptions.isConfigured = true`).
- **Firestore Rules:** Deploy or paste `firestore.rules` in the Firebase Console under **Firestore Database → Rules**.

## Running the App
```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```
