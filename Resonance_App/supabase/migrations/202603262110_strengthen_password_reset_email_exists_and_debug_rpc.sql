-- ============================================================================
-- Strengthen forgot-password validation + diagnostics
-- ============================================================================
-- Problem:
--   public.users can contain legacy/orphan rows, which may mislead reset validation.
--
-- Fix:
--   - Validate against auth.users (active auth account must exist).
--   - Add a diagnostics RPC for app-side DEBUG logging.

CREATE OR REPLACE FUNCTION public.email_exists_for_password_reset(p_email TEXT)
RETURNS BOOLEAN
LANGUAGE SQL
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM auth.users au
        WHERE lower(trim(au.email)) = lower(trim(p_email))
          AND au.deleted_at IS NULL
    );
$$;

CREATE OR REPLACE FUNCTION public.password_reset_debug_lookup(p_email TEXT)
RETURNS JSONB
LANGUAGE SQL
SECURITY DEFINER
SET search_path = public
AS $$
    WITH normalized AS (
        SELECT lower(trim(p_email)) AS email
    )
    SELECT jsonb_build_object(
        'normalized_email', n.email,
        'public_users_count', (
            SELECT count(*)
            FROM public.users pu
            WHERE lower(trim(pu.email)) = n.email
        ),
        'auth_users_count', (
            SELECT count(*)
            FROM auth.users au
            WHERE lower(trim(au.email)) = n.email
              AND au.deleted_at IS NULL
        ),
        'public_users_with_auth_count', (
            SELECT count(*)
            FROM public.users pu
            JOIN auth.users au
              ON au.id = pu.auth_id
            WHERE lower(trim(pu.email)) = n.email
              AND lower(trim(au.email)) = n.email
              AND au.deleted_at IS NULL
        ),
        'public_user_ids', (
            SELECT COALESCE(jsonb_agg(pu.id), '[]'::jsonb)
            FROM public.users pu
            WHERE lower(trim(pu.email)) = n.email
        ),
        'public_auth_ids', (
            SELECT COALESCE(jsonb_agg(pu.auth_id), '[]'::jsonb)
            FROM public.users pu
            WHERE lower(trim(pu.email)) = n.email
        )
    )
    FROM normalized n;
$$;

REVOKE ALL ON FUNCTION public.email_exists_for_password_reset(TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.password_reset_debug_lookup(TEXT) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.email_exists_for_password_reset(TEXT) TO anon;
GRANT EXECUTE ON FUNCTION public.email_exists_for_password_reset(TEXT) TO authenticated;

GRANT EXECUTE ON FUNCTION public.password_reset_debug_lookup(TEXT) TO anon;
GRANT EXECUTE ON FUNCTION public.password_reset_debug_lookup(TEXT) TO authenticated;
