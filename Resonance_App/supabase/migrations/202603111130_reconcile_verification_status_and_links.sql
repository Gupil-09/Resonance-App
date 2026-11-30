-- ============================================================================
-- Reconcile verification statuses and book linkage
-- Fixes legacy rows that keep books stuck in pending after admin approval.
-- ============================================================================

-- Keep update payloads schema-compatible with current iOS client.
ALTER TABLE public.authors
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

ALTER TABLE public.author_verifications
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

ALTER TABLE public.author_verifications
ADD COLUMN IF NOT EXISTS completion_date TIMESTAMPTZ;

-- Normalize legacy/variant status values.
UPDATE public.author_verifications
SET verification_status = 'verified',
    completion_date = COALESCE(completion_date, NOW()),
    updated_at = NOW()
WHERE lower(trim(verification_status)) IN (
    'approved',
    'approve',
    'accepted',
    'accept',
    'author_approved'
);

UPDATE public.author_verifications
SET verification_status = 'rejected',
    completion_date = COALESCE(completion_date, NOW()),
    updated_at = NOW()
WHERE lower(trim(verification_status)) IN (
    'reject',
    'declined',
    'denied',
    'author_rejected'
);

-- Backfill missing request.book_id using author + title matching.
WITH candidate_matches AS (
    SELECT
        v.id AS verification_id,
        b.id AS book_id,
        ROW_NUMBER() OVER (
            PARTITION BY v.id
            ORDER BY COALESCE(b.updated_at, b.created_at, NOW()) DESC, b.id
        ) AS rn
    FROM public.author_verifications v
    JOIN public.books b
      ON b.author_id = v.author_id
     AND lower(trim(COALESCE(b.title, ''))) = lower(trim(COALESCE(v.book_title, '')))
    WHERE v.book_id IS NULL
      AND COALESCE(v.book_title, '') <> ''
),
backfilled_links AS (
    SELECT verification_id, book_id
    FROM candidate_matches
    WHERE rn = 1
)
UPDATE public.author_verifications v
SET book_id = bl.book_id,
    updated_at = NOW()
FROM backfilled_links bl
WHERE v.id = bl.verification_id;

-- Reconcile book pending state from the best linked verification row.
WITH verification_candidates AS (
    -- Strongest link: request.book_id -> books.id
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

    -- Fallback: books.verification_id -> request.id
    SELECT
        b.id AS book_id,
        v.id AS verification_id,
        lower(trim(COALESCE(v.verification_status, ''))) AS verification_status,
        COALESCE(v.updated_at, v.submission_date, v.created_at, NOW()) AS rank_ts,
        2 AS priority
    FROM public.books b
    JOIN public.author_verifications v
      ON b.verification_id = v.id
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
    verification_id = cc.verification_id,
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
        WHEN lower(trim(COALESCE(b.status, ''))) IN (
            'pending_approval',
            'pending approval',
            'in_review',
            'in review',
            'pending',
            'awaiting_verification'
        ) THEN 'draft'
        ELSE b.status
    END,
    updated_at = NOW()
FROM chosen_candidates cc
WHERE b.id = cc.book_id;

-- Keep author verification status aligned with most recent verification row.
WITH latest_per_author AS (
    SELECT DISTINCT ON (v.author_id)
        v.author_id,
        lower(trim(COALESCE(v.verification_status, ''))) AS verification_status,
        COALESCE(v.updated_at, v.submission_date, v.created_at, NOW()) AS rank_ts
    FROM public.author_verifications v
    ORDER BY v.author_id, rank_ts DESC, v.id DESC
)
UPDATE public.authors a
SET
    verification_status = lpa.verification_status,
    updated_at = NOW()
FROM latest_per_author lpa
WHERE a.id = lpa.author_id;
