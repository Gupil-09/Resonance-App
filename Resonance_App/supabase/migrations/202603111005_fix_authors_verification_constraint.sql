-- ============================================================================
-- Remove brittle legacy authors.verification_status check constraint.
-- Some existing projects contain legacy status values outside the newer enum set.
-- Keeping this unconstrained avoids trigger failures when verification rows sync.
-- ============================================================================

ALTER TABLE public.authors
DROP CONSTRAINT IF EXISTS authors_verification_status_check;
