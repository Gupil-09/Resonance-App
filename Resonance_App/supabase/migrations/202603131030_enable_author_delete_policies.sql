-- ============================================================================
-- Allow authors to hard-delete their own draft/rejected books
-- ============================================================================

ALTER TABLE public.books ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Authors can delete own books" ON public.books;
CREATE POLICY "Authors can delete own books" ON public.books
    FOR DELETE USING (
        EXISTS (
            SELECT 1
            FROM public.authors a
            WHERE a.id = books.author_id
              AND (
                    a.user_id = auth.uid()
                 OR a.user_id = public.current_public_user_id()
              )
        )
    );

DO $$
BEGIN
    IF to_regclass('public.generation_jobs') IS NOT NULL THEN
        EXECUTE 'ALTER TABLE public.generation_jobs ENABLE ROW LEVEL SECURITY';

        EXECUTE 'DROP POLICY IF EXISTS "Authors can delete own generation jobs" ON public.generation_jobs';

        EXECUTE '
            CREATE POLICY "Authors can delete own generation jobs" ON public.generation_jobs
                FOR DELETE USING (
                    EXISTS (
                        SELECT 1
                        FROM public.authors a
                        WHERE a.id = generation_jobs.author_id
                          AND (
                                a.user_id = auth.uid()
                             OR a.user_id = public.current_public_user_id()
                          )
                    )
                )
        ';
    END IF;
END;
$$;

