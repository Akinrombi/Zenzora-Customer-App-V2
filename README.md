# Zenzora Customer App V2

Clean Flutter rebuild for the Zenzora customer Android app.

## Backend
- Existing Supabase project remains the source of truth.
- Firebase, maps, location and notification plugins are intentionally excluded from the first bootable milestone to isolate startup failures.
- No database migrations are included. Existing customer data remains untouched.
- Never put Supabase service-role or Paystack secret keys in a mobile app.

## Run
```bash
flutter create --platforms=android --org com.zenzora --project-name zenzora_customer .
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_OR_ANON_KEY
```

The app still opens if backend configuration is missing; authentication then displays a setup message.


## Build status
GitHub Actions runs the analyzer, widget tests and debug APK build on every push to `main`.
