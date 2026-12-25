# Mehru (مہرو)

**Occasionwear, worth repeating.** Mehru is a Flutter academic demonstration of a Pakistani occasionwear rental marketplace for customers, individual outfit owners, and boutiques.

## Modules 1–11

| Module | Functionality |
| --- | --- |
| 1. Authentication, onboarding and trust | Onboarding, account creation and sign-in, password recovery, Firebase Auth email verification, and profile completion. |
| 2. Profiles and mode switching | One account supports customer and lender modes. Lender registration unlocks listing publication. Users manage their profiles, style preferences, and private measurements. |
| 3. Marketplace, search and discovery | Published Firestore listings, search, filters, pagination, and city and occasion browsing. |
| 4. Outfit details and favourites | Listing photos, garment details, measurement and fit information, storefronts, and private favourites. |
| 5. Lender Studio and inventory | Listing creation, photographs, drafts, publication and lifecycle controls, rental terms, and Studio summaries. |
| 6. Booking and availability | Collection and return scheduling, availability locks and cleaning buffers, deal requests, handover checklists, and private condition evidence. |
| 7. Payments, deposits and charges | Central Easypaisa checkout, authorized manual payment verification, lender payouts, deposit accounting, and itemized charge and settlement records. Historical payment records are retained. New payment submissions use central checkout. For unresolved historical payments, contact support from Rental Details. |
| 8. Chat and notifications | Participant-only chat, outfit and rental links, Deal Done requests, notifications, and checkout safety warnings. |
| 9. Gul | Customer styling and outfit recommendations grounded in published listings and availability, rental guidance, and private conversation history. |
| 10. Mehr | Lender assistance from Studio with garment-photo listing drafts, price comparisons, inventory and calendar information, opt-in demand, earnings and payout summaries, customer message drafts, and condition comparison. |
| 11. Reviews, reputation, safety and help | Verified two-way rental reviews, reputation displays, private reports and disputes, blocking, Help Centre, support email drafts, and rental safety information. |

Customer navigation is **Home · Explore · Gul · Chats · Profile**. Lender navigation is **Studio · Listings · Rentals · Chats · Profile**. Mehr opens from Studio.

## Checkout and settlement

The customer starts **Deal Done** in chat and the lender confirms the terms. The customer submits one central Easypaisa payment to Mehru for the rental and refundable deposit. An authorized Mehru representative verifies payment and records the manual lender transfer after the collection checklists. The 15% commission applies to rental earnings. Mehru separately records deposit refunds and agreed charge settlements. The academic demonstration uses simulated records. Use demonstration data in checkout.

## Firebase and external configuration

- Use Firebase project `mehru-c8794` with the Android and web registrations in `lib/firebase_options.dart`. Deploy the repository’s Firestore rules and indexes to that project and validate both account modes manually.
- Configure the central checkout and authorized verifier in `mehru_payment_config/checkout`. Review reports and disputes through Firebase Console with trusted access, or use the `mehruModerator` custom claim for restricted moderation access.
- Set up the Gemini Developer API in Firebase Console under **AI services → AI Logic**. The configured reCAPTCHA Enterprise site key supports localhost and Mehru's Firebase web domains. Use `MEHRU_APP_CHECK_WEB_SITE_KEY` to specify a different reCAPTCHA Enterprise key and `MEHRU_GEMINI_MODEL` to select another supported model. Set up Play Integrity on Android, or register an App Check debug token for local builds using `MEHRU_APP_CHECK_DEBUG`.
- New outfit and chat photos use Firestore by default and accept JPEG, PNG and WebP up to 6 MB. Deploy the photo rules and index exemption with the app. Signed-in customers can read photos linked to published outfits. Chat photos are committed with the message and are visible to that conversation's participants. `OUTFIT_UPLOAD_ENDPOINT` can still override listing photo storage. `PRIVATE_RENTAL_MEDIA_ENDPOINT` can still read older chat attachments.
- Set `PRIVATE_EVIDENCE_ENDPOINT` for private handover photographs. Payments, charges, reports and disputes use the authenticated `PRIVATE_RENTAL_MEDIA_ENDPOINT`, which must authorize each scope and record and store images privately. Validate Firebase ID tokens, ownership or authorized access, media type and size, and expire orphaned uploads. Allow the required Chrome origins and request headers.
- Set `MEHRU_SUPPORT_EMAIL` to the official support address. Users review and send support email drafts through their mail app.
