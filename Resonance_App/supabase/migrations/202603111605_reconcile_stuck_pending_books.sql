-- ============================================================================
-- Reconcile books stuck in pending after admin decisions
-- Uses normalized title matching as a final fallback for legacy/unlinked rows.
-- ============================================================================

-- 1) Backfill missing verification.book_id using normalized title keys.
WITH normalized_matches AS (
    SELECT
        v.id AS verification_id,
        b.id AS book_id,
        ROW_NUMBER() OVER (
            PARTITION BY v.id
            ORDER BY COALESCE(v.updated_at, v.submission_date, v.created_at, NOW()) DESC,
                     COALESCE(b.updated_at, b.created_at, NOW()) DESC,
                     b.id DESC
        ) AS rn
    FROM public.author_verifications v
    JOIN public.books b
      ON b.author_id = v.author_id
     AND regexp_replace(lower(COALESCE(b.title, '')), '[^a-z0-9]+', '', 'g') =
         regexp_replace(lower(COALESCE(v.book_title, '')), '[^a-z0-9]+', '', 'g')
    WHERE COALESCE(v.book_title, '') <> ''
      AND (v.book_id IS NULL OR v.book_id <> b.id)
),
chosen_links AS (
    SELECT verification_id, book_id
    FROM normalized_matches
    WHERE rn = 1
)
UPDATE public.author_verifications v
SET
    book_id = c.book_id,
    updated_at = NOW()
FROM chosen_links c
WHERE v.id = c.verification_id;

-- 2) Reconcile each book to latest linked verification (id link first, title fallback last).
WITH verification_candidates AS (
    -- Strong link: verification.book_id = books.id
    SELECT
        b.id AS book_id,
        v.id AS verification_id,
        lower(trim(COALESCE(v.verification_status, ''))) AS verification_status,
        COALESCE(v.updated_at, v.submission_date, v.created_at, NOW()) AS rank_ts,
        1 AS priority
    FROM public.books b
    JOIN public.author_verifications v
      ON v.book_id = b.id

    UNION ALL

    -- Existing link: books.verification_id = verification.id
    SELECT
        b.id AS book_id,
        v.id AS verification_id,
        lower(trim(COALESCE(v.verification_status, ''))) AS verification_status,
        COALESCE(v.updated_at, v.submission_date, v.created_at, NOW()) AS rank_ts,
        2 AS priority
    FROM public.books b
    JOIN public.author_verifications v
      ON b.verification_id = v.id

    UNION ALL

    -- Fallback link: author + normalized title
    SELECT
        b.id AS book_id,
        v.id AS verification_id,
        lower(trim(COALESCE(v.verification_status, ''))) AS verification_status,
        COALESCE(v.updated_at, v.submission_date, v.created_at, NOW()) AS rank_ts,
        3 AS priority
    FROM public.books b
    JOIN public.author_verifications v
      ON v.author_id = b.author_id
     AND COALESCE(v.book_title, '') <> ''
     AND regexp_replace(lower(COALESCE(b.title, '')), '[^a-z0-9]+', '', 'g') =
         regexp_replace(lower(COALESCE(v.book_title, '')), '[^a-z0-9]+', '', 'g')
),
ranked_candidates AS (
    SELECT
        vc.*,
        ROW_NUMBER() OVER (
            PARTITION BY vc.book_id
            ORDER BY vc.priority ASC, vc.rank_ts DESC, vc.verification_id DESC
        ) AS rn
    FROM verification_candidates vc
),
chosen_candidates AS (
    SELECT
        book_id,
        verification_id,
        verification_status
    FROM ranked_candidates
    WHERE rn = 1
)
UPDATE public.books b
SET
    verification_id = CASE
        WHEN cc.verification_status = 'rejected' THEN NULL
        ELSE cc.verification_id
    END,
    awaiting_verification = CASE
        WHEN cc.verification_status IN (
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
        ) THEN TRUE
        ELSE FALSE
    END,
    status = CASE
        WHEN cc.verification_status IN (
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
        ) THEN COALESCE(NULLIF(b.status, ''), 'draft')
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
FROM chosen_candidates cc
WHERE b.id = cc.book_id;
