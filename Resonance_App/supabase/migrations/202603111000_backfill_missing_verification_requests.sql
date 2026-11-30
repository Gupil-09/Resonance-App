-- ============================================================================
-- Backfill missing verification requests
-- Creates author_verifications rows for books that are awaiting verification
-- but have no corresponding verification request (caused by earlier RLS failures).
-- ============================================================================

-- Ensure trigger-side update to authors.verification_status accepts admin states.
ALTER TABLE public.authors
DROP CONSTRAINT IF EXISTS authors_verification_status_check;

WITH missing_requests AS (
    SELECT
        b.id AS book_id,
        b.author_id,
        COALESCE(NULLIF(b.title, ''), 'Untitled') AS book_title,
        b.description AS book_description,
        b.genre AS book_genre,
        COALESCE(NULLIF(a.pen_name, ''), NULLIF(u.full_name, ''), 'Unknown Author') AS author_name,
        COALESCE(NULLIF(u.email, ''), NULLIF(a.email, '')) AS author_email,
        COALESCE(NULLIF(u.full_name, ''), NULLIF(a.pen_name, ''), 'Unknown Author') AS full_name,
        NULLIF(a.pen_name, '') AS pen_name
    FROM public.books b
    JOIN public.authors a ON a.id = b.author_id
    LEFT JOIN public.users u
        ON u.id = a.user_id
        OR u.auth_id = a.user_id
    LEFT JOIN public.author_verifications v ON v.book_id = b.id
    WHERE COALESCE(b.awaiting_verification, FALSE) = TRUE
      AND v.id IS NULL
),
inserted AS (
    INSERT INTO public.author_verifications (
        author_id,
        author_name,
        author_email,
        book_id,
        book_title,
        book_description,
        book_genre,
        full_name,
        pen_name,
        country,
        date_of_birth,
        ownership_declaration,
        verification_status,
        submission_date,
        created_at,
        updated_at
    )
    SELECT
        mr.author_id,
        mr.author_name,
        mr.author_email,
        mr.book_id,
        mr.book_title,
        mr.book_description,
        mr.book_genre,
        mr.full_name,
        mr.pen_name,
        'Unknown',
        DATE '1970-01-01',
        NULL,
        'admin_review_pending',
        NOW(),
        NOW(),
        NOW()
    FROM missing_requests mr
    RETURNING id, book_id
)
UPDATE public.books b
SET verification_id = i.id
FROM inserted i
WHERE b.id = i.book_id;
