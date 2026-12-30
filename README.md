# BidCar

An inspected used-car marketplace with 360° spins and live offers. CSE-450 capstone (Flutter), IBA Karachi.

Sellers ask for an inspection. A BidCar inspector photographs the car as a guided 360° spin, inside and out, marks every dent and scratch on it, and publishes the listing. Members search, turn the car with a finger, and place live offers during a 7-day bidding window. A small refundable deposit stands behind every offer, so sellers know a winner will buy.

## Features

- **One account for everyone.** Every member can buy and sell; inspectors and managers are staff. The home screen splits by the golden ratio: search takes 61.8%, posting a car 38.2%.
- **Managers supervise, and don't trade.** They create and deactivate inspectors, assign inspections, suspend members, and take listings down with a reason the seller sees. The security rules enforce all of it, so a changed app gains nothing.
- **360° inspection.**
  - A guided capture: 36 exterior frames and 12 interior frames, with an angle ring and an onion-skin overlay.
  - Damage hotspots with close-up photos.
  - Labelled interior shots.
  - Drafts survive the app being killed.
  - Photos upload in parallel and retry, so a dropped connection only costs the photos in flight.
- **Search.** Free text ("civic under 50 lakh"), filters, sorting (including "Ending soon"), and favourites.
- **Bidding windows.**
  - Each window is 7 days, with a live countdown.
  - After it closes, the seller has 48 hours to accept a meaningful offer (≥ 85% of the asking price).
  - Three free renewals, which can lower the price ("Price lowered" badge); after that, a re-inspection.
- **Deposits and groups.**
  - Flat deposits: Rs 10k below 20 lakh, Rs 25k up to 50 lakh, Rs 50k above. They are held in a simulated wallet.
  - A group of 2–3 cars in priority order shares one deposit.
  - If a seller accepts a lower car while a higher one is still open, the buyer gets 24 hours to choose, and no answer means they take it.
  - A winner who backs out forfeits the deposit: 70% to the seller, 30% to BidCar.
- **Activity inbox.** Notes for outbids, new offers, wins, choices and released deposits, with an unread badge on the tab bar.
- **Easy for first-time users.**
  - A 3-screen illustrated intro (skippable, replayable from "How BidCar works").
  - One-time tips, and "What's this?" explanations.
  - Illustrated empty states, icons with labels, and large-text support.

## Architecture

Clean Architecture, organised by feature:

```
lib/
  app/            BidCarApp, router (go_router + bottom-nav shell), home
  core/           DI (get_it), errors, theme, prefs, shared widgets, utils
  features/
    auth/         sign up / sign in, roles
    inspection/   requests, camera capture, drafts, publishing
    listings/     search, detail, 360° viewer, bidding windows, renewals
    offers/       offer rules, placing and accepting offers
    bidding/      wallet, deposits, groups, the 24-hour choice, Activity
    onboarding/   first-launch intro
```

Each feature has three layers, and dependencies point inwards only:

| Layer | Holds | Knows about |
|---|---|---|
| `domain` | Entities, business rules (`BiddingWindow`, `BidRules`, `OfferRules`), repository interfaces, use cases | Nothing outside Dart |
| `data` | Firestore/Supabase data sources, models (map ⇄ entity), repository implementations | `domain` |
| `presentation` | Pages, widgets, Cubits/Blocs (flutter_bloc) | `domain` (through use cases) |

- **Errors** never cross a layer as exceptions. Repositories return `Either<Failure, T>` (fpdart) and the UI shows `Failure.message`.
- **Time** comes from an injectable `Clock`. Bidding phases are *derived* from the listing and the time (`BiddingWindow.phaseOf`), never stored. A window closes on time with nothing running at that moment.
- **Money and offers** change only inside Firestore transactions (read, check, write as one step). The security rules check every write again on the server (see [Security](#security)).

## Tech stack

| Concern | Choice |
|---|---|
| UI / state | Flutter 3.47, Material 3, flutter_bloc (Cubit + Bloc), equatable |
| Navigation | go_router with `StatefulShellRoute` (tabs keep their state) and an auth redirect |
| DI | get_it |
| Backend | Firebase Auth, Cloud Firestore (security rules, no server code) |
| Photos | Supabase Storage (free plan), uploads authorised by the Firebase login token |
| Device | camera, flutter_image_compress, path_provider, shared_preferences |
| Tests | flutter_test, bloc_test, mocktail, fake_cloud_firestore, alchemist (goldens), integration_test, @firebase/rules-unit-testing |

## Running it

```bash
flutter pub get
flutter run                 # phone or emulator
```

Firebase is already configured (`lib/firebase_options.dart`; these keys are public by design). Supabase settings are in `lib/core/supabase/supabase_config.dart`, and only the publishable key belongs there.

**Make a manager.** Only possible in the Firebase console, for security:

1. **Authentication → Users → Add user**: enter an email and password, then copy the new user's UID.
2. **Firestore → users → Add document**, with that UID as the document ID and three string fields: `email`, `name`, and `role` set to `manager`.

**Make an inspector.** Log in as the manager, open **Inspectors → Add inspector**, and pass on the login it shows. The password is generated, shown once and never stored; the inspector replaces it at first login.

**Demo data.** As an inspector, tap **Load demo listings** (✨ in the queue's app bar). It publishes six cars with offers, and it works in release builds too. To hide it, build with `--dart-define=DEMO_TOOLS=false`.

**Phone install (APK):**

```bash
flutter build apk --release --split-per-abi
# build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

> Supabase's free plan pauses a project after a week without use. Restore it from the Supabase dashboard before a demo.

## Tests

```bash
flutter test                                   # unit, widget, golden, accessibility
flutter test --update-goldens --tags golden    # after a deliberate visual change
```

- **Unit:** rules (`BiddingWindow`, `BidRules`, `OfferRules`, search parsing), repositories against `fake_cloud_firestore`, and the transaction logic, including races.
- **Widget:** every page and its states, the bottom-nav shell, the intro redirect, tips, and the "What's this?" sheets.
- **Golden:** key cards and screens (alchemist CI goldens).
- **Accessibility:** key screens at 1.3× text size must not overflow.

### Security rules tests (Firestore emulator)

`rules/test/app.js` sends the app's exact Firestore writes (copied from the Dart data sources). `rules/test/rules.test.js` checks that each one passes, and that the cheats next to them are refused: printing money, faking a top offer, selling a car twice, paying a seller a made-up amount, sending fake "You won" notes, and more.

```bash
cd rules
npm install
npm test        # starts the emulator, runs 67 tests, stops it
```

You need Node 20+ and Java 21+. The Firebase CLI is pinned to v15 in `rules/package.json`, because v16 needs Java 25.

### Integration tests (device + emulators)

```bash
cd rules && npx firebase emulators:start --only auth,firestore --project bidcar-4845e
# in another terminal, with an Android emulator running:
flutter test integration_test --dart-define=USE_EMULATOR=true
```

The emulators load `firestore.rules`, so these tests run with the rules on. Setup that only staff could do (publishing a car) goes through `integration_test/helpers/emulator_admin.dart`, which only the emulator accepts.

## Security

The Firebase config inside the app is public, so **`firestore.rules` is the only server-side protection**. BidCar has no server code (Cloud Functions need the paid plan): the phone does the work, and the rules accept a write only if it matches one legal move.

- **Profiles:** everyone signs up as `user`; nobody can promote themselves. Profiles, wallets and Activity are private to their owner.
- **Inspection:** only inspectors claim and publish. A claimed car can't be taken by another inspector, and members can't create listings.
- **Offers:**
  - An offer needs the buyer's active bid on that car.
  - It must meet the minimum step, at least half the asking price and at most double.
  - The window must be open by the **server's** clock.
  - The listing's top offer must point at a real offer document for exactly that amount.
- **Accepting:** only the seller. The car becomes sold, the offer accepted and the buyer's bid won in the same write. A lower car in a group can only be held for 24 hours, not sold outright, while a higher car is still open.
- **Deposits:**
  - Every wallet change names the bid it's for (`ref`). The rules check the amount against that bid: the deposit band on a new bid, only the difference when a car is added, a release only once every car has closed, and exactly 70% to the seller on a forfeit.
  - Top-ups are fixed demo amounts.
- **Activity notes:** written by whoever caused them, but only to the other side of a car they share, or by the new top bidder to the bidder they replaced.
- **Supabase Storage:**
  - The `listings` bucket is public-read; it holds JPEGs only, up to 5 MB.
  - Uploads are insert-only into `cars/…` and need a Firebase ID token for this project (the `iss` and `aud` claims are checked).
  - Nobody can overwrite or delete through the app. The secret/service_role key is never in the app.

**Deploy the rules** (once, and after any change):

```bash
cd rules && npx firebase login && npx firebase deploy --only firestore:rules --project bidcar-4845e
```

Or paste `firestore.rules` into **Firebase console → Firestore → Rules → Publish**.

### Known limits (future work)

- The wallet is simulated, and top-ups are free demo money. Real payments would move into Cloud Functions with a payment provider.
- Rules can't run queries, so two checks stay in the app only: "a car is in only one of your bids" and "one group at a time".
- Settlement is lazy: it runs when My offers opens. A scheduled Cloud Function would settle on time and send push notifications.
- Supabase can't see the inspector role (that would need Firebase custom claims via the Admin SDK), so any signed-in member *could* upload photos to the bucket. They still can't overwrite or delete anything, or publish a listing.
