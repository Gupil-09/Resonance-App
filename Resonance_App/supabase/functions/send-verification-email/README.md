# send-verification-email

Supabase Edge Function that sends email notifications for verification workflow events:

- `verification_submitted`: email admin to review author request
- `verification_approved`: email author that approval is complete and audiobook creation can continue

## Required secrets

Set function secrets:

- `RESEND_API_KEY`
- `EMAIL_FROM` (for example `Resonance <noreply@yourdomain.com>`)
- `VERIFICATION_EMAIL_SHARED_SECRET` (must match DB setting)

Example:

```bash
supabase secrets set \
  RESEND_API_KEY="<resend-key>" \
  EMAIL_FROM="Resonance <noreply@yourdomain.com>" \
  VERIFICATION_EMAIL_SHARED_SECRET="<shared-secret>"
```

## Deploy

```bash
supabase functions deploy send-verification-email
```

## DB settings required

Run in Supabase SQL editor:

```sql
ALTER DATABASE postgres SET app.settings.verification_email_function_url =
  'https://wzlgaxejwruhhsmgymcg.supabase.co/functions/v1/send-verification-email';

ALTER DATABASE postgres SET app.settings.verification_email_function_secret =
  '<shared-secret>';

```

These settings are read by trigger function `public.queue_verification_emails()`.

## Admin recipient

The admin submission notification recipient is hard-coded to:

`iamramanjot444@gmail.com`
