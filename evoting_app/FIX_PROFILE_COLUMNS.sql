-- FIX: ADD MISSING PROFILE COLUMNS
-- Run this in Supabase SQL Editor to ensure voter region info is saved.

ALTER TABLE public.profiles 
  ADD COLUMN IF NOT EXISTS state TEXT,
  ADD COLUMN IF NOT EXISTS district TEXT;

-- Update the existing cast_vote_blockchain if needed (already updated in previous step)
