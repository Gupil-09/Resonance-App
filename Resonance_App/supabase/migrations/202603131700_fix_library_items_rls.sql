-- Fix RLS for listener library sync operations.
-- This allows authenticated users to manage only rows that belong to their listener profile.

ALTER TABLE public.library_items ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Listeners can view own library items" ON public.library_items;
CREATE POLICY "Listeners can view own library items"
ON public.library_items
FOR SELECT
USING (
  EXISTS (
    SELECT 1
    FROM public.listeners l
    WHERE l.id = library_items.listener_id
      AND l.user_id = auth.uid()
  )
);

DROP POLICY IF EXISTS "Listeners can insert own library items" ON public.library_items;
CREATE POLICY "Listeners can insert own library items"
ON public.library_items
FOR INSERT
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.listeners l
    WHERE l.id = library_items.listener_id
      AND l.user_id = auth.uid()
  )
);

DROP POLICY IF EXISTS "Listeners can update own library items" ON public.library_items;
CREATE POLICY "Listeners can update own library items"
ON public.library_items
FOR UPDATE
USING (
  EXISTS (
    SELECT 1
    FROM public.listeners l
    WHERE l.id = library_items.listener_id
      AND l.user_id = auth.uid()
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM public.listeners l
    WHERE l.id = library_items.listener_id
      AND l.user_id = auth.uid()
  )
);

DROP POLICY IF EXISTS "Listeners can delete own library items" ON public.library_items;
CREATE POLICY "Listeners can delete own library items"
ON public.library_items
FOR DELETE
USING (
  EXISTS (
    SELECT 1
    FROM public.listeners l
    WHERE l.id = library_items.listener_id
      AND l.user_id = auth.uid()
  )
);
