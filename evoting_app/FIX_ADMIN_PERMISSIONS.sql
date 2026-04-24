-- FIX: ADMIN VERIFICATION PERMISSION
-- Run this in the Supabase SQL Editor to allow admins to verify voters.

-- 1. Allow admins to update the 'is_verified' field on all profiles
CREATE POLICY "Admins can update all profiles" ON public.profiles
FOR UPDATE USING (
    EXISTS (
        SELECT 1 FROM public.profiles
        WHERE id = auth.uid() AND role = 'admin'
    )
);

-- 2. Ensure admins can see all profiles to verify them
-- (This might already be covered by the "Public profiles are viewable by everyone" policy,
-- but adding it explicitly for updates is safer).
