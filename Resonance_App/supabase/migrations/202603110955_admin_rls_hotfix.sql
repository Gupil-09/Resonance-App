-- ============================================================================
-- HOTFIX: ADMIN/AUTHOR VERIFICATION RLS MAPPING
-- ============================================================================
-- Problem fixed:
--   author_verifications insert failed with:
--   "new row violates row-level security policy for table author_verifications"
--
-- Root cause:
--   Existing policies assumed authors.user_id = auth.uid().
--   In this app flow, authors.user_id is public.users.id.
--
-- This script updates policies to support BOTH mappings:
--   1) direct auth user id
--   2) public.users.id resolved from current auth session
-- ============================================================================

-- Helper: resolve current public.users.id from auth.uid()
CREATE OR REPLACE FUNCTION public.current_public_user_id()
RETURNS UUID
LANGUAGE SQL
STABLE
AS $$
    SELECT u.id
    FROM public.users u
    WHERE u.auth_id = auth.uid()
    LIMIT 1;
$$;

-- ----------------------------------------------------------------------------
-- ADMINS
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Admins can view their own data" ON public.admins;
CREATE POLICY "Admins can view their own data" ON public.admins
    FOR SELECT USING (
        user_id = auth.uid()
        OR user_id = public.current_public_user_id()
    );

-- ----------------------------------------------------------------------------
-- AUTHOR_VERIFICATIONS
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Authors can view their own verifications" ON public.author_verifications;
CREATE POLICY "Authors can view their own verifications" ON public.author_verifications
    FOR SELECT USING (
        author_id IN (
            SELECT id
            FROM public.authors
            WHERE user_id = auth.uid()
               OR user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "Admins can view all verifications" ON public.author_verifications;
CREATE POLICY "Admins can view all verifications" ON public.author_verifications
    FOR SELECT USING (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "Authors can create verifications" ON public.author_verifications;
CREATE POLICY "Authors can create verifications" ON public.author_verifications
    FOR INSERT WITH CHECK (
        author_id IN (
            SELECT id
            FROM public.authors
            WHERE user_id = auth.uid()
               OR user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "Admins can update verifications" ON public.author_verifications;
CREATE POLICY "Admins can update verifications" ON public.author_verifications
    FOR UPDATE USING (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "Admins can delete verifications" ON public.author_verifications;
CREATE POLICY "Admins can delete verifications" ON public.author_verifications
    FOR DELETE USING (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

-- ----------------------------------------------------------------------------
-- VERIFICATION_DOCUMENTS
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Authors can view their own documents" ON public.verification_documents;
CREATE POLICY "Authors can view their own documents" ON public.verification_documents
    FOR SELECT USING (
        verification_id IN (
            SELECT id
            FROM public.author_verifications
            WHERE author_id IN (
                SELECT id
                FROM public.authors
                WHERE user_id = auth.uid()
                   OR user_id = public.current_public_user_id()
            )
        )
    );

DROP POLICY IF EXISTS "Admins can view all documents" ON public.verification_documents;
CREATE POLICY "Admins can view all documents" ON public.verification_documents
    FOR SELECT USING (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "Authors can upload documents" ON public.verification_documents;
CREATE POLICY "Authors can upload documents" ON public.verification_documents
    FOR INSERT WITH CHECK (
        verification_id IN (
            SELECT id
            FROM public.author_verifications
            WHERE author_id IN (
                SELECT id
                FROM public.authors
                WHERE user_id = auth.uid()
                   OR user_id = public.current_public_user_id()
            )
        )
    );

DROP POLICY IF EXISTS "Admins can delete documents" ON public.verification_documents;
CREATE POLICY "Admins can delete documents" ON public.verification_documents
    FOR DELETE USING (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

-- ----------------------------------------------------------------------------
-- AI_ANALYSIS_RESULTS
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Authors can view their AI analysis" ON public.ai_analysis_results;
CREATE POLICY "Authors can view their AI analysis" ON public.ai_analysis_results
    FOR SELECT USING (
        verification_id IN (
            SELECT id
            FROM public.author_verifications
            WHERE author_id IN (
                SELECT id
                FROM public.authors
                WHERE user_id = auth.uid()
                   OR user_id = public.current_public_user_id()
            )
        )
    );

DROP POLICY IF EXISTS "Admins can view all AI analysis" ON public.ai_analysis_results;
CREATE POLICY "Admins can view all AI analysis" ON public.ai_analysis_results
    FOR SELECT USING (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "System can create AI analysis" ON public.ai_analysis_results;
CREATE POLICY "System can create AI analysis" ON public.ai_analysis_results
    FOR INSERT WITH CHECK (true);

DROP POLICY IF EXISTS "Admins can delete AI analysis" ON public.ai_analysis_results;
CREATE POLICY "Admins can delete AI analysis" ON public.ai_analysis_results
    FOR DELETE USING (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

-- ----------------------------------------------------------------------------
-- ADMIN_REVIEWS
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Authors can view reviews of their verifications" ON public.admin_reviews;
CREATE POLICY "Authors can view reviews of their verifications" ON public.admin_reviews
    FOR SELECT USING (
        verification_id IN (
            SELECT id
            FROM public.author_verifications
            WHERE author_id IN (
                SELECT id
                FROM public.authors
                WHERE user_id = auth.uid()
                   OR user_id = public.current_public_user_id()
            )
        )
    );

DROP POLICY IF EXISTS "Admins can view all reviews" ON public.admin_reviews;
CREATE POLICY "Admins can view all reviews" ON public.admin_reviews
    FOR SELECT USING (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "Admins can create reviews" ON public.admin_reviews;
CREATE POLICY "Admins can create reviews" ON public.admin_reviews
    FOR INSERT WITH CHECK (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "Admins can delete reviews" ON public.admin_reviews;
CREATE POLICY "Admins can delete reviews" ON public.admin_reviews
    FOR DELETE USING (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

-- ----------------------------------------------------------------------------
-- AUTHOR_NOTIFICATIONS
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Authors can view their notifications" ON public.author_notifications;
CREATE POLICY "Authors can view their notifications" ON public.author_notifications
    FOR SELECT USING (
        author_id IN (
            SELECT id
            FROM public.authors
            WHERE user_id = auth.uid()
               OR user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "Authors can mark notifications as read" ON public.author_notifications;
CREATE POLICY "Authors can mark notifications as read" ON public.author_notifications
    FOR UPDATE USING (
        author_id IN (
            SELECT id
            FROM public.authors
            WHERE user_id = auth.uid()
               OR user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "System can create notifications" ON public.author_notifications;
CREATE POLICY "System can create notifications" ON public.author_notifications
    FOR INSERT WITH CHECK (true);

DROP POLICY IF EXISTS "Admins can delete notifications" ON public.author_notifications;
CREATE POLICY "Admins can delete notifications" ON public.author_notifications
    FOR DELETE USING (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

-- ============================================================================
-- DONE
-- ============================================================================
