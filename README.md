# Chess Analyzer (Flutter)

    flutter create --platforms=android .
    flutter pub get
    flutter run --release

- Android and iOS only: the `stockfish` plugin has no web support.
- Stockfish and dartchess are GPL-3.0, so a published app must release its source under GPL.
- Brilliant and Great are not detected yet. The opening book is small.
- Needs Flutter 3.35 or newer.

## Supabase

1. Put the publishable key (`sb_publishable_...`) in `lib/config.dart`.
2. `supabase/schema.sql` is already applied to the project. Do not run it again.
3. Deploy `supabase/functions/reward-ad` (Dashboard > Edge Functions, name it `reward-ad`).
4. For testing sign up, turn off "Confirm email" (Authentication > Sign In / Providers > Email),
   or set up custom SMTP. The built-in mailer only reaches your own team members.

`android/app/src/release/AndroidManifest.xml` gives release builds internet access. Keep it.

`reward-ad` is for testing only: it grants points without proof that an ad was watched
(5 a day at most). Replace it with AdMob server-side verification before publishing.

## Engines

Stockfish 18 Lite in `assets/engine/` (GPL-3.0) runs both Self Analyse and Review Game.

`server/` is not used yet. It is a starting point for full Stockfish 18 on Render, called by a Supabase Edge Function.
