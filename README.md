# EUEE Prep

An Android app for practising past Ethiopian university entrance exams offline, and the web studio that publishes the papers.

- `lib/`: the Flutter app
- `content-studio/`: the Next.js and Supabase studio, deployed from `master` (also serves the paper catalogue and the privacy policy)
- `docs/`: design decisions, the content pack format and the Play Store listing
- `tools/`: pack validation and the icon script

```
flutter run --dart-define=API_BASE_URL=https://euee-prep-ajd8.vercel.app
flutter test
```
