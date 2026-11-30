# delete-account

Supabase Edge Function that deletes the currently authenticated user's account using `SUPABASE_SERVICE_ROLE_KEY`.

This handles both roles (`author` and `listener`) by:

- verifying caller access token
- deleting known dependent rows in `public` tables
- deleting `public.users` profile rows
- deleting the Auth user from `auth.users` via Admin API

## Required secrets

Set function secrets:

- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`

Example:

```bash
supabase secrets set \
  SUPABASE_URL="https://<project-ref>.supabase.co" \
  SUPABASE_SERVICE_ROLE_KEY="<service-role-key>"
```

## Deploy

```bash
supabase functions deploy delete-account
```

## Invoke (client)

Call with the user's access token:

```bash
curl -X POST \
  "https://<project-ref>.supabase.co/functions/v1/delete-account" \
  -H "Authorization: Bearer <access-token>"
```

Successful response:

```json
{
  "success": true
}
```

The function also returns `warnings` when optional tables/columns are missing in a project, but still completes account deletion when possible.
