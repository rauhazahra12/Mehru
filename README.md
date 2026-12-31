# Mehru (مہرو)

**Occasionwear, worth repeating.** Mehru is a Flutter academic demonstration of a Pakistani occasionwear rental marketplace for customers, individual outfit owners, and boutiques.

## Run locally

Use Flutter with Dart 3.13.5 or a compatible newer Dart 3 release. The repository includes Firebase registrations for Android and web.

```bash
flutter pub get
flutter devices
flutter run -d chrome
```

For Android, choose your device ID from `flutter devices` and run `flutter run -d <device-id>`. If you have a local `.env` file, pass it as build-time configuration with `flutter run -d chrome --dart-define-from-file=.env`. Git ignores this file. With no overrides, both AI agents use `gemini-3.5-flash-lite`, and the App Check debug option defaults to off.

## Code structure

| Path | Responsibility |
| --- | --- |
| `lib/main.dart`, `lib/app.dart` | Firebase initialization, Provider setup, and routing through onboarding, sign-in, verification, profile completion, and account mode. |
| `lib/screens/`, `lib/widgets/` | Feature screens and reusable UI components. |
| `lib/providers/` | View state and actions for authentication, profile, marketplace, inventory and rentals. |
| `lib/models/` | User and lender profiles, outfits and filters, rental dates, bookings and payments. |
| `lib/repositories/`, `lib/services/` | Business operations, Firestore queries and transactions, and interfaces to Firebase Auth, local storage and media. |
| `lib/ai/` | Gul and Mehr workflows, Firestore-backed lookups, and the shared Firebase AI Logic client. |
| `lib/core/` | Theme, typography, constants and validation utilities. |
| `test/` | Unit, widget and simulated workflows for authentication, listing discovery and rental deals. |
| `firestore.rules`, `firestore.indexes.json` | Firestore access policies and query indexes. |

The app uses a lightweight MVVM approach. Screens read state and call actions through Provider. Repositories coordinate domain operations and persistence.

## Modules 1–11

| Module | Functionality |
| --- | --- |
| 1. Authentication, onboarding and trust | Onboarding, account creation and sign-in, password recovery, Firebase Auth email verification, and profile completion. |
| 2. Profiles and mode switching | One account supports customer and lender modes. Lender registration unlocks listing publication. Users manage their profiles, style preferences, and private measurements. |
| 3. Marketplace, search and discovery | Published Firestore listings, search, filters, pagination, and city and occasion browsing. |
| 4. Outfit details and favourites | Listing photos, garment details, measurement and fit information, storefronts, and private favourites. |
| 5. Lender Studio and inventory | Listing creation, photographs, drafts, publication and lifecycle controls, rental terms, and Studio summaries. |
| 6. Booking and availability | Collection and return scheduling, availability locks and cleaning buffers, deal requests, handover checklists, and private condition evidence. |
| 7. Payments and charges | Simulated central checkout, authorized manual proof verification, lender payout records and itemized settlements. New bookings use a zero security deposit. Historical payment and deposit records remain accessible through the applicable rental flow. |
| 8. Chat and notifications | Participant-only chat, outfit and rental links, Deal Done requests, notifications, and checkout safety warnings. |
| 9. Gul | Customer styling and outfit recommendations grounded in published listings and availability, rental guidance, and private conversation history. |
| 10. Mehr | Lender assistance from Studio with garment-photo listing drafts, price comparisons, inventory and calendar information, opt-in demand, earnings and payout summaries, customer message drafts, and condition comparison. |
| 11. Reviews, reputation, safety and help | Verified two-way rental reviews, reputation displays, private reports and disputes, blocking, Help Centre, support email drafts, and rental safety information. |

Customer navigation is **Home · Explore · Gul · Chats · Profile**. Lender navigation is **Studio · Listings · Rentals · Chats · Profile**. Mehr opens from Studio.

## Rental workflow

1. **Set up an account.** Sign up, verify your email and complete your profile. Use customer mode to browse. To publish, switch to lender mode and complete lender registration.
2. **Publish and discover an outfit.** In Studio or Listings, the lender adds photos, measurements, availability and rental terms, reviews the commission policy, and publishes. Customers browse published outfits in Explore, save favourites, or ask Gul for styling suggestions grounded in the marketplace.
3. **Agree on the rental.** The customer opens a conversation with the lender and chooses **Deal Done**. They enter their event and in-person collection and return dates, review the quote and accept the agreement. The lender can confirm, reject or request changes. Confirmation holds the rental dates and cleaning buffer and opens checkout.
4. **Submit simulated payment proof.** The customer submits example proof through central checkout. Available methods depend on the checkout configuration. An authorized verifier reviews the proof. New rentals have **no mandatory security deposit**. On a PKR 2,000 rental, Mehru’s **15%** commission is PKR 300 and the lender earns PKR 1,700. Use demonstration data throughout checkout.
5. **Collect, return and review.** Both parties complete their in-person collection and return checklists. Verified payment and both collection checklists make the lender’s simulated payout eligible. Any additional charges can be recorded and reviewed through the settlement flow. After completion, both parties can leave a review.

Gul matches customer requests to published listings and checks rental availability. Mehr opens from Studio to answer lender questions about inventory, bookings and earnings, or to prepare listing and message drafts for review.

## Testing

```bash
flutter analyze
flutter test --coverage
```

The tests under `test/` include a password-reset journey with a fake Auth provider, a customer deal and lender revision flow with an in-memory repository, and separate widget checks for booking and retry controls. Run the three focused files with:

```bash
flutter test test/auth_system_test.dart test/rental_integration_test.dart test/mehru_controls_widget_test.dart
```

## Firebase and external configuration

- Use Firebase project `mehru-c8794` with the Android and web registrations in `lib/firebase_options.dart`. Deploy the repository’s Firestore rules and indexes to that project and validate both account modes manually.
- Configure the central checkout and authorized verifier in `mehru_payment_config/checkout`. Review reports and disputes through Firebase Console with trusted access, or use the `mehruModerator` custom claim for restricted moderation access.
- Set up the Gemini Developer API in Firebase Console under **AI services → AI Logic**. The configured reCAPTCHA Enterprise site key supports localhost and Mehru's Firebase web domains. Use `MEHRU_APP_CHECK_WEB_SITE_KEY` to specify a different reCAPTCHA Enterprise key and `MEHRU_GEMINI_MODEL` to select another supported model. Set up Play Integrity on Android, or register an App Check debug token for local builds using `MEHRU_APP_CHECK_DEBUG`.
- New outfit and chat photos use Firestore by default and accept JPEG, PNG and WebP up to 6 MB. Deploy the photo rules and index exemption with the app. Signed-in customers can read photos linked to published outfits. Chat photos are committed with the message and are visible to that conversation's participants. `OUTFIT_UPLOAD_ENDPOINT` can still override listing photo storage. `PRIVATE_RENTAL_MEDIA_ENDPOINT` can still read older chat attachments.
- Set `PRIVATE_EVIDENCE_ENDPOINT` for private handover photographs. Central checkout proof is stored in restricted Firestore documents. For features that use the optional `PRIVATE_RENTAL_MEDIA_ENDPOINT`, authorize access by record and scope and store images privately. Validate Firebase ID tokens, ownership or authorized access, media type and size, and expire orphaned uploads. Allow the required Chrome origins and request headers.
- Set `MEHRU_SUPPORT_EMAIL` to the official support address. Users review and send support email drafts through their mail app.
