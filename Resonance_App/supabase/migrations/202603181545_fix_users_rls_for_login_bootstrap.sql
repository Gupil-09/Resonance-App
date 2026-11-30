-- ============================================================================
-- Fix login bootstrap for public.users under RLS
-- ============================================================================
-- Symptom:
--   Login fails with:
--   "new row violates row-level security policy for table users"
--
-- Cause:
--   App self-heals missing public.users row on sign-in by inserting with auth_id.
--   Remote project had no permissive INSERT policy for authenticated self rows.
--
-- Fix:
--   Allow authenticated users to SELECT/INSERT/UPDATE only their own users row.
--   Ownership is resolved by auth_id = auth.uid() (primary) and id = auth.uid() (legacy).
-- ============================================================================

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can read own profile row" ON public.users;
DROP POLICY IF EXISTS "Users can insert own profile row" ON public.users;
DROP POLICY IF EXISTS "Users can update own profile row" ON public.users;
DROP POLICY IF EXISTS "users_select_own_profile_bootstrap" ON public.users;
DROP POLICY IF EXISTS "users_insert_own_profile_bootstrap" ON public.users;
DROP POLICY IF EXISTS "users_update_own_profile_bootstrap" ON public.users;

CREATE POLICY "users_select_own_profile_bootstrap"
ON public.users
FOR SELECT
TO authenticated
USING (
    auth_id = auth.uid()
    OR id = auth.uid()
);

CREATE POLICY "users_insert_own_profile_bootstrap"
ON public.users
FOR INSERT
TO authenticated
WITH CHECK (
    auth_id = auth.uid()
    OR id = auth.uid()
);

CREATE POLICY "users_update_own_profile_bootstrap"
ON public.users
FOR UPDATE
TO authenticated
USING (
    auth_id = auth.uid()
    OR id = auth.uid()
)
WITH CHECK (
    auth_id = auth.uid()
    OR id = auth.uid()
);
