-- Migration: Add rejection tracking to books table
-- Date: 2026-03-12
-- Purpose: Support admin rejection workflow with rejection reason storage

-- Add rejection_reason column to books table
ALTER TABLE public.books 
ADD COLUMN IF NOT EXISTS rejection_reason TEXT;

-- Add comment explaining the column
COMMENT ON COLUMN public.books.rejection_reason IS 'Stores admin rejection notes/reason when a book verification is rejected. Null for non-rejected books.';

-- Update the status check constraint to include 'rejected' as a valid status
-- First, drop the existing constraint if it exists
DO $$ 
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_constraint 
        WHERE conname = 'books_status_check' 
        AND conrelid = 'public.books'::regclass
    ) THEN
        ALTER TABLE public.books DROP CONSTRAINT books_status_check;
    END IF;
END $$;

-- Add the updated constraint with 'rejected' status
ALTER TABLE public.books 
ADD CONSTRAINT books_status_check 
CHECK (status IN ('draft', 'ready', 'published', 'processing', 'rejected'));

-- Create an index on status for efficient queries filtering by rejected books
CREATE INDEX IF NOT EXISTS idx_books_status_rejected 
ON public.books(status) 
WHERE status = 'rejected';

-- Note: RLS policies for books table remain unchanged - authors can see their own books regardless of rejection status
