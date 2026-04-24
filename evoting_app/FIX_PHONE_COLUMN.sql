-- FIX: ADD MISSING PHONE COLUMN
-- Run this in Supabase SQL Editor to fix the registration error.

ALTER TABLE public.profiles 
  ADD COLUMN IF NOT EXISTS phone TEXT;

-- Also ensure state/district names exist (from previous fix)
ALTER TABLE public.profiles 
  ADD COLUMN IF NOT EXISTS state TEXT,
  ADD COLUMN IF NOT EXISTS district TEXT;
