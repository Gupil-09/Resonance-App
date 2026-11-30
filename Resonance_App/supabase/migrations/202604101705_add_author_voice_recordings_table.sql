-- Purpose: Persist all author voice recordings metadata so multiple recordings are retained and recoverable.

CREATE TABLE IF NOT EXISTS public.author_voice_recordings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    author_id UUID NOT NULL REFERENCES public.authors(id) ON DELETE CASCADE,
    storage_path TEXT NOT NULL UNIQUE,
    public_url TEXT,
    recording_name TEXT,
    source_file_name TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_author_voice_recordings_author_created_at
    ON public.author_voice_recordings(author_id, created_at DESC);

ALTER TABLE public.author_voice_recordings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Authors can view own voice recordings" ON public.author_voice_recordings;
CREATE POLICY "Authors can view own voice recordings" ON public.author_voice_recordings
    FOR SELECT USING (
        author_id IN (
            SELECT id
            FROM public.authors
            WHERE user_id = auth.uid()
               OR user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "Authors can create own voice recordings" ON public.author_voice_recordings;
CREATE POLICY "Authors can create own voice recordings" ON public.author_voice_recordings
    FOR INSERT WITH CHECK (
        author_id IN (
            SELECT id
            FROM public.authors
            WHERE user_id = auth.uid()
               OR user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "Authors can update own voice recordings" ON public.author_voice_recordings;
CREATE POLICY "Authors can update own voice recordings" ON public.author_voice_recordings
    FOR UPDATE USING (
        author_id IN (
            SELECT id
            FROM public.authors
            WHERE user_id = auth.uid()
               OR user_id = public.current_public_user_id()
        )
    );

DROP POLICY IF EXISTS "Authors can delete own voice recordings" ON public.author_voice_recordings;
CREATE POLICY "Authors can delete own voice recordings" ON public.author_voice_recordings
    FOR DELETE USING (
        author_id IN (
            SELECT id
            FROM public.authors
            WHERE user_id = auth.uid()
               OR user_id = public.current_public_user_id()
        )
    );
