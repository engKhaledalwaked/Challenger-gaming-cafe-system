# Challenger

Flutter cashier and PlayStation booking app for gaming cafe operations.

## Current Implementation

- Five main pages are implemented:
	- Home
	- Booking
	- Cashier
	- Sales Report
	- Settings
- Full dark theme with modern cards and responsive layouts.
- In-memory business logic is active now:
	- Booking creation and timers (timed/open)
	- Controller pricing rule (+0.5 for 3-4 controllers)
	- Quarter rounding for JOD prices
	- Product/cart/sale flow
	- Invoice lists, deleted invoices, expenses, withdrawals (max 2), zero cash
	- Report snapshots history
- Supabase bootstrap is already wired in startup.

## Run

Install dependencies:

```bash
flutter pub get
```

Run without Supabase (local state only):

```bash
flutter run
```

Run with Supabase:

```bash
flutter run --dart-define=SUPABASE_URL=YOUR_URL --dart-define=SUPABASE_ANON_KEY=YOUR_KEY
```

## Supabase Schema

Initial schema file is available at:

- supabase/schema.sql

Apply it from Supabase SQL editor.

## Tests

```bash
flutter test
```
