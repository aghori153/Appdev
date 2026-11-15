# IBA RoomBook

Real-time study room booking for the IBA library. Flutter + Riverpod 2 + Cloud Firestore + Firebase Auth.

Students see every room's 30-minute slots for today and the next 6 days, book a free one, and the grid updates live on every other phone. Two people tapping the same slot at the same moment can never both get it.

## Running it

1. Create a Firebase project, enable **Email/Password** sign-in and **Cloud Firestore**.
2. `dart pub global activate flutterfire_cli` then `flutterfire configure` in this folder (generates `lib/firebase_options.dart`).
3. Seed the `rooms` collection by hand (values below).
4. Paste `rules.txt` into Firestore → Rules and publish.
5. `flutter pub get && flutter run`
6. The first time each screen loads, Firestore logs a "requires an index" error with a link. Open the link and create the index. (`firestore.indexes.json` lists the three that end up being needed.)
7. Sign up a second account, then in the console set `users/{thatUid}.role` to `admin`.

## Personalized seed values

ERP 29220 → **N = 9220**. Capacity = (9220 mod 8) + 2 = 4 + 2 = **6**.

| Doc ID | name | floor | capacity |
|---|---|---|---|
| room-9220-1 | Room-9220-1 | 1 | 6 |
| room-9220-2 | Room-9220-2 | 2 | 6 |
| room-9220-3 | Room-9220-3 | 1 | 6 |
| room-9220-4 | Room-9220-4 | 2 | 6 |
| room-9220-5 | Room-9220-5 | 1 | 6 |
| room-9220-6 | Room-9220-6 | 2 | 6 |

## Data model

**rooms/{roomId}** — `name`, `floor`, `capacity`

**rooms/{roomId}/slots/{slotKey}** — `bookingId`, `userId`
The slot lock. `slotKey` is `yyyy-MM-dd_HHmm`, e.g. `2026-11-20_1030`, so the document ID *is* the uniqueness key (roomId, date, slotStart). `bookingId == null` means the slot is free.

**bookings/{autoId}** — `roomId`, `roomName`, `date` (`yyyy-MM-dd`), `slotKey`, `slotStart`, `slotEnd` (Timestamps), `userId`, `userName`, `status` (`active | cancelled | expired | completed`), `createdAt`, plus `cancelledBy` / `updatedAt` on change. Never deleted.

**users/{uid}** — `uid`, `name`, `email`, `role` (`student | admin`), `activeBookings` (map of bookingId → slotEnd)

### Why the slot lock and the `activeBookings` map exist

The Flutter Firestore SDK can't run a *query* inside `runTransaction` — `transaction.get()` only takes a `DocumentReference`. So "check there's no active booking for (room, date, slot)" can't be a `where()` inside the transaction. Instead the check reads one document whose ID is that exact combination. Reading it inside the transaction means that if anyone else writes it before I commit, Firestore retries my transaction and the retry sees the slot as taken.

The 2-booking cap has the same problem. A query for "my active bookings" outside the transaction isn't safe (two different slots booked at once from two phones could both pass). So the user document holds `activeBookings`, and the transaction reads it with `tx.get`. Entries whose `slotEnd` has passed are dropped on the next booking, so expired bookings stop counting automatically.

Because bookings get random IDs and the lock is separate, a cancelled booking keeps its document (audit trail) and the slot can still be booked again: cancelling just sets the lock's `bookingId` back to `null`.

## Architecture

```
lib/
  core/slot_schedule.dart          slot length, opening hours, keys
  domain/
    entities/                      Booking, Room, AppUser
    repositories/                  abstract BookingRepository, RoomRepository, AuthRepository
    booking_policy.dart            2-booking cap, "slot must be in the future"
    booking_errors.dart            SlotTakenError, BookingLimitError, ...
  data/                            Firestore / FirebaseAuth implementations
  presentation/
    providers/                     all Riverpod providers
    screens/ widgets/
```

| Provider | Type | Purpose |
|---|---|---|
| `roomDayBookingsProvider` | `StreamProvider.autoDispose.family<_, (roomId, date)>` | live bookings for one room on one day |
| `roomsProvider` | `StreamProvider` | live room list |
| `myUpcomingBookingsProvider` | `StreamProvider.autoDispose` | my active upcoming bookings |
| `pastBookingsProvider` | `AsyncNotifierProvider` | history, 10 at a time with `startAfterDocument` |
| `bookingControllerProvider` | `AsyncNotifierProvider` | book / cancel / check-in; loading + error state for the UI |
| `selectedDateProvider` | `StateProvider` | which of the 7 days is selected |
| `authUidProvider`, `currentUserProvider` | `StreamProvider` | auth state and the user's profile/role |

No provider touches `BuildContext`. Snackbars come from one `ref.listen(bookingControllerProvider, ...)` in `HomeShell`.

## Security notes

**Why the client-side email check isn't security.** The `iba.edu.pk` check in the app only stops honest users. Anyone can call the Firebase Auth REST API directly with any email, or edit the APK, and get an account. That's why `rules.txt` checks `request.auth.token.email` against the domain on every read and write. Even that only proves the address *looks* right, not that the person owns it. Real enforcement would also require `email_verified == true` after sending a verification email.

**Rules summary** (`rules.txt`):
- Signed-in university users can read rooms and bookings. A user can read only their own profile (admins can read any).
- A booking can only be created with your own `userId`, status `active`, a future `slotStart`, exactly 30 minutes long, and only if the same write also points the slot lock at it (`getAfter`).
- A slot lock can only be taken while its `bookingId` is `null`. So even a client that skips the transaction can't overwrite a taken slot.
- Booking updates may only touch `status`, `cancelledBy`, `updatedAt`. Owners can cancel before the start time or check in during the slot. Admins can cancel anything.
- Deletes are denied everywhere.
- Self-promotion trap: a user may update only `name` and `activeBookings` on their own doc, so changing `role` is rejected. Profiles can only be created with `role: 'student'`.

Known limitation: a student could edit their own `activeBookings` map to get around the cap. The rules can't easily check that map against real bookings. A production version would move booking creation into a callable Cloud Function.

**No-shows.** A booking still `active` after its `slotEnd` is shown as *expired* (`Booking.statusAt`). This is client-side only. In production a scheduled Cloud Function would flip `status` to `expired` every few minutes, so the database itself is correct and not just the UI. Checking in during the slot sets `completed`.

## Tests

`flutter test`: 11 unit tests. None use widgets or real Firestore. `test/fakes/fake_booking_repository.dart` uses the real `BookingPolicy`.
- controller ends in `data(booked)` on success
- fake repo reports "slot already taken" → controller state is `AsyncError(SlotTakenError)`
- 3rd active booking → `BookingLimitError`
- bookings that already ended don't count toward the cap
- two students booking the same slot together → exactly one succeeds
- student can't cancel someone else's booking
- slot schedule, policy, expiry and email-domain checks

## Design note: a bug I hit while building the transaction

- **What I saw:** testing the 2-booking cap in Chrome, my third booking was blocked, but the snackbar said "Something went wrong. Please try again." instead of "You already have 2 active bookings."
- **Narrowing it down:** Firestore showed no third booking, so the cap check itself worked. The problem was only in the message. `errorText()` falls back to the generic message when the error isn't a `BookingError`, so the error must have lost its type somewhere between the transaction and the UI.
- **Cause:** I was throwing `BookingLimitError` (and `SlotTakenError`) inside the `runTransaction` callback. On web, the Firestore SDK runs the transaction through JavaScript and passes back its own wrapped error, not the Dart object I threw. That means the race-condition message "Someone just booked this" would also have shown up as the generic error during the viva test.
- **Fix:** a small `_transact` helper catches `BookingError` inside the callback, stores it, returns `null` so the transaction ends cleanly, and rethrows it after `runTransaction` finishes. This is safe because every check runs before any `tx.set`, so an early return commits zero writes. I also reset the stored error at the start of each attempt, because Firestore can run the callback more than once.
- **Lesson:** a correct check isn't enough if the user can't tell why they were refused. I now check the actual message the user sees, not just what happened in the database.
