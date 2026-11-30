-- ============================================================================
-- Keep Draft/Book state in sync with admin verification decisions
-- ============================================================================

ALTER TABLE public.books
ADD COLUMN IF NOT EXISTS awaiting_verification BOOLEAN DEFAULT FALSE;

ALTER TABLE public.books
ADD COLUMN IF NOT EXISTS verification_id UUID REFERENCES public.author_verifications(id) ON DELETE SET NULL;

ALTER TABLE public.books
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

ALTER TABLE public.authors
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

-- Admin app needs to clear pending flags after approve/reject.
ALTER TABLE public.books ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Admins can view all books" ON public.books;
CREATE POLICY "Admins can view all books" ON public.books
    FOR SELECT USING (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "Admins can update books" ON public.books;
CREATE POLICY "Admins can update books" ON public.books
    FOR UPDATE USING (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1
            FROM public.admins a
            WHERE a.user_id = auth.uid()
               OR a.user_id = public.current_public_user_id()
        )
    );

CREATE OR REPLACE FUNCTION public.sync_books_from_verification_status()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    normalized_status TEXT := lower(trim(COALESCE(NEW.verification_status, '')));
    is_pending BOOLEAN := normalized_status IN (
        'documents_submitted',
        'ai_analysis_pending',
        'ai_analysis_completed',
        'admin_review_pending',
        'pending',
        'pending_review',
        'under_review',
        'in_review',
        'awaiting_verification',
        'awaiting_admin_approval',
        'submitted',
        'not_started'
    );
    should_attach_verification BOOLEAN := normalized_status <> 'rejected';
BEGIN
    -- 1) Primary link by request.book_id when available.
    IF NEW.book_id IS NOT NULL THEN
        UPDATE public.books b
        SET
            awaiting_verification = is_pending,
            verification_id = CASE
                WHEN should_attach_verification THEN NEW.id
                ELSE NULL
            END,
            status = CASE
                WHEN is_pending THEN 'draft'
                WHEN lower(trim(COALESCE(b.status, ''))) IN (
                    'pending_approval',
                    'pending approval',
                    'in_review',
                    'in review',
                    'awaiting_verification',
                    'draft'
                ) THEN 'draft'
                ELSE b.status
            END,
            updated_at = NOW()
        WHERE b.id = NEW.book_id;
    END IF;

    -- 2) Update any rows already linked by verification_id.
    UPDATE public.books b
    SET
        awaiting_verification = is_pending,
        verification_id = CASE
            WHEN should_attach_verification THEN NEW.id
            ELSE NULL
        END,
        status = CASE
            WHEN is_pending THEN 'draft'
            WHEN lower(trim(COALESCE(b.status, ''))) IN (
                'pending_approval',
                'pending approval',
                'in_review',
                'in review',
                'awaiting_verification',
                'draft'
            ) THEN 'draft'
            ELSE b.status
        END,
        updated_at = NOW()
    WHERE b.verification_id = NEW.id;

    -- 3) Fallback: resolve by author + title when old rows missed links.
    IF NEW.book_id IS NULL AND COALESCE(trim(NEW.book_title), '') <> '' THEN
        WITH candidate AS (
            SELECT b.id
            FROM public.books b
            WHERE b.author_id = NEW.author_id
              AND lower(trim(COALESCE(b.title, ''))) = lower(trim(COALESCE(NEW.book_title, '')))
            ORDER BY COALESCE(b.updated_at, b.created_at, NOW()) DESC, b.id DESC
            LIMIT 1
        )
        UPDATE public.books b
        SET
            awaiting_verification = is_pending,
            verification_id = CASE
                WHEN should_attach_verification THEN NEW.id
                ELSE NULL
            END,
            status = CASE
                WHEN is_pending THEN 'draft'
                WHEN lower(trim(COALESCE(b.status, ''))) IN (
                    'pending_approval',
                    'pending approval',
                    'in_review',
                    'in review',
                    'awaiting_verification',
                    'draft'
                ) THEN 'draft'
                ELSE b.status
            END,
            updated_at = NOW()
        WHERE b.id IN (SELECT id FROM candidate);
    END IF;

    -- Keep author-level status aligned to latest admin decision.
    UPDATE public.authors a
    SET
        verification_status = normalized_status,
        updated_at = NOW()
    WHERE a.id = NEW.author_id;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_books_from_verification_status ON public.author_verifications;
CREATE TRIGGER trg_sync_books_from_verification_status
AFTER INSERT OR UPDATE OF verification_status, book_id
ON public.author_verifications
FOR EACH ROW
EXECUTE FUNCTION public.sync_books_from_verification_status();
