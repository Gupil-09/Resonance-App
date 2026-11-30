-- ============================================================================
-- Author followers: secure profile lookup RPC
-- ============================================================================
-- Problem:
--   public.users is self-readable only under RLS, so authors can read follower IDs
--   from user_follows but cannot resolve those IDs to names/emails/avatars.
--
-- Fix:
--   SECURITY DEFINER RPC that returns follower profile rows only when the caller
--   owns the requested author profile.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.get_author_followers_with_profiles(author_id_param UUID)
RETURNS TABLE (
    follower_user_id UUID,
    user_id UUID,
    auth_id UUID,
    full_name TEXT,
    email TEXT,
    profile_image_url TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    -- Author-owner guard: caller must own this author row.
    IF NOT EXISTS (
        SELECT 1
        FROM public.authors a
        WHERE a.id = author_id_param
          AND (
              a.user_id = auth.uid()
              OR a.user_id IN (
                  SELECT u.id
                  FROM public.users u
                  WHERE u.auth_id = auth.uid()
                     OR u.id = auth.uid()
              )
          )
    ) THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT
        uf.follower_user_id,
        follower_user.id,
        follower_user.auth_id,
        follower_user.full_name,
        follower_user.email,
        follower_user.profile_image_url
    FROM public.user_follows uf
    JOIN LATERAL (
        SELECT
            u.id,
            u.auth_id,
            u.full_name,
            u.email,
            u.profile_image_url
        FROM public.users u
        WHERE u.auth_id = uf.follower_user_id
           OR u.id = uf.follower_user_id
        ORDER BY
            CASE WHEN u.auth_id = uf.follower_user_id THEN 0 ELSE 1 END,
            u.created_at DESC NULLS LAST
        LIMIT 1
    ) AS follower_user ON TRUE
    WHERE uf.following_author_id = author_id_param
    ORDER BY LOWER(COALESCE(NULLIF(follower_user.full_name, ''), follower_user.email));
END;
$$;

REVOKE ALL ON FUNCTION public.get_author_followers_with_profiles(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_author_followers_with_profiles(UUID) TO authenticated;
