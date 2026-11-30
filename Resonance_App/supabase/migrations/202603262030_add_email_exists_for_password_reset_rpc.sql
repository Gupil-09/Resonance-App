-- ============================================================================
-- Forgot-password validation helper
-- ============================================================================
-- Allows app to check if an email exists before sending reset link.
-- NOTE: This intentionally enables account-existence feedback as requested.

CREATE OR REPLACE FUNCTION public.email_exists_for_password_reset(p_email TEXT)
RETURNS BOOLEAN
LANGUAGE SQL
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.users u
        WHERE lower(trim(u.email)) = lower(trim(p_email))
    );
$$;

REVOKE ALL ON FUNCTION public.email_exists_for_password_reset(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.email_exists_for_password_reset(TEXT) TO anon;
GRANT EXECUTE ON FUNCTION public.email_exists_for_password_reset(TEXT) TO authenticated;
