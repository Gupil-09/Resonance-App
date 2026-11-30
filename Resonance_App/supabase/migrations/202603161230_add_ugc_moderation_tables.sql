-- Add first-pass UGC moderation support for content reports, author blocking,
-- and review visibility controls.

ALTER TABLE public.reviews
ADD COLUMN IF NOT EXISTS is_hidden boolean NOT NULL DEFAULT false;

CREATE TABLE IF NOT EXISTS public.content_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_user_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  target_type text NOT NULL CHECK (target_type IN ('author', 'book', 'review')),
  target_id uuid NOT NULL,
  reported_user_id uuid REFERENCES public.users(id) ON DELETE SET NULL,
  reported_author_id uuid REFERENCES public.authors(id) ON DELETE SET NULL,
  reason text NOT NULL CHECK (
    reason IN (
      'abusive_content',
      'harassment',
      'hate_speech',
      'sexual_content',
      'spam',
      'misinformation',
      'copyright',
      'other'
    )
  ),
  details text,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'under_review', 'actioned', 'dismissed')),
  admin_notes text,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  updated_at timestamptz NOT NULL DEFAULT timezone('utc', now())
);

CREATE TABLE IF NOT EXISTS public.user_blocks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  blocker_user_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  blocked_user_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  blocked_author_id uuid REFERENCES public.authors(id) ON DELETE SET NULL,
  reason text,
  created_at timestamptz NOT NULL DEFAULT timezone('utc', now()),
  UNIQUE (blocker_user_id, blocked_user_id),
  UNIQUE (blocker_user_id, blocked_author_id)
);

CREATE INDEX IF NOT EXISTS idx_content_reports_status_created_at
ON public.content_reports(status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_content_reports_reporter_user_id
ON public.content_reports(reporter_user_id);

CREATE INDEX IF NOT EXISTS idx_content_reports_reported_author_id
ON public.content_reports(reported_author_id);

CREATE INDEX IF NOT EXISTS idx_user_blocks_blocker_user_id
ON public.user_blocks(blocker_user_id);

CREATE INDEX IF NOT EXISTS idx_user_blocks_blocked_author_id
ON public.user_blocks(blocked_author_id)
WHERE blocked_author_id IS NOT NULL;

ALTER TABLE public.content_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_blocks ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can create own content reports" ON public.content_reports;
CREATE POLICY "Users can create own content reports"
ON public.content_reports
FOR INSERT
WITH CHECK (reporter_user_id = auth.uid());

DROP POLICY IF EXISTS "Users can view own content reports" ON public.content_reports;
CREATE POLICY "Users can view own content reports"
ON public.content_reports
FOR SELECT
USING (reporter_user_id = auth.uid());

DROP POLICY IF EXISTS "Admins can manage content reports" ON public.content_reports;
CREATE POLICY "Admins can manage content reports"
ON public.content_reports
FOR ALL
USING (
  EXISTS (
    SELECT 1
    FROM public.admins a
    WHERE a.user_id = auth.uid()
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.admins a
    WHERE a.user_id = auth.uid()
  )
);

DROP POLICY IF EXISTS "Users can manage own blocks" ON public.user_blocks;
CREATE POLICY "Users can manage own blocks"
ON public.user_blocks
FOR ALL
USING (blocker_user_id = auth.uid())
WITH CHECK (blocker_user_id = auth.uid());

DROP POLICY IF EXISTS "Admins can view all blocks" ON public.user_blocks;
CREATE POLICY "Admins can view all blocks"
ON public.user_blocks
FOR SELECT
USING (
  EXISTS (
    SELECT 1
    FROM public.admins a
    WHERE a.user_id = auth.uid()
  )
);