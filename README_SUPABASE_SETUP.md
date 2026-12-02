# Nabd — Supabase setup

Project URL: https://zdbyxkjzezshfeikygxi.supabase.co

The publishable client key is public by design and is used with RLS. Do not place a Supabase secret/service-role key in Flutter, GitHub, or the APK.

## GitHub Actions
The Android workflow injects the project URL and publishable key as build-time defines. Optional TURN values must be configured as repository Actions secrets: TURN_URL, TURN_USERNAME, TURN_CREDENTIAL. TURN credentials are not included in source control. Use a production TURN provider and rotate credentials periodically.

## Backend
The baseline schema was deployed to the new Nabd Supabase project. RLS is enabled on application tables and media buckets are private. Review Supabase Security Advisor findings before production launch.

## Limitations
Account deletion must be performed server-side using Supabase Admin Auth from a protected Edge Function; never ship a service-role key in the app. Device session inventory is informational; global revocation should use Auth session controls.
