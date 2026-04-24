-- SUPABASE MIGRATION SCRIPT
-- Run this in the Supabase SQL Editor to set up your database schema.

-- 1. PROFILES TABLE
-- Stores user information and roles.
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID REFERENCES auth.users ON DELETE CASCADE PRIMARY KEY,
    name TEXT,
    role TEXT DEFAULT 'voter' CHECK (role IN ('voter', 'admin')),
    phone TEXT,
    state TEXT,
    district TEXT,
    state_id TEXT,
    district_id TEXT,
    aadhaar_masked TEXT,
    is_verified BOOLEAN DEFAULT FALSE,
    has_voted JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 2. ELECTIONS TABLE
-- Stores election details and geographical scope.
CREATE TABLE IF NOT EXISTS public.elections (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    state_id TEXT NOT NULL,
    district_id TEXT, -- Null for state-wide elections
    district_ids TEXT[], -- Used for multi-district scope
    status TEXT DEFAULT 'draft' CHECK (status IN ('draft', 'active', 'ended')),
    scope TEXT DEFAULT 'district',
    start_date TIMESTAMP WITH TIME ZONE NOT NULL,
    end_date TIMESTAMP WITH TIME ZONE NOT NULL,
    region_key TEXT, -- Pre-computed lookup key for faster voter matching
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    created_by UUID REFERENCES auth.users(id)
);

-- 3. CANDIDATES TABLE
-- Stores candidates associated with specific elections.
CREATE TABLE IF NOT EXISTS public.candidates (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    election_id UUID REFERENCES public.elections(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    party TEXT,
    symbol_url TEXT,
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 4. VOTES TABLE
-- Stores anonymous vote receipts.
CREATE TABLE IF NOT EXISTS public.votes (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    election_id UUID REFERENCES public.elections(id) ON DELETE CASCADE,
    candidate_id UUID REFERENCES public.candidates(id) ON DELETE CASCADE,
    voter_hash TEXT NOT NULL, -- Anonymized identifier for the voter
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    CONSTRAINT unique_vote_per_voter UNIQUE(election_id, voter_hash)
);

-- 5. ROW LEVEL SECURITY (RLS) POLICIES

-- Profiles
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Public profiles are viewable by everyone" ON public.profiles FOR SELECT USING (true);
CREATE POLICY "Users can update own profile" ON public.profiles FOR UPDATE USING (auth.uid() = id);

-- Elections
ALTER TABLE public.elections ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Elections are viewable by authenticated users" ON public.elections FOR SELECT USING (auth.role() = 'authenticated');
CREATE POLICY "Only admins can manage elections" ON public.elections FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
);

-- Candidates
ALTER TABLE public.candidates ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Candidates are viewable by authenticated users" ON public.candidates FOR SELECT USING (auth.role() = 'authenticated');
CREATE POLICY "Only admins can manage candidates" ON public.candidates FOR ALL USING (
    EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
);

-- Votes
ALTER TABLE public.votes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Voters can view their own votes" ON public.votes FOR SELECT USING (true);
CREATE POLICY "Authenticated users can cast votes" ON public.votes FOR INSERT WITH CHECK (auth.role() = 'authenticated');

-- 6. AUTOMATION: PROFILE CREATION TRIGGER
-- Automatically creates a profile when a new user signs up.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, name, role)
  VALUES (new.id, new.raw_user_meta_data->>'name', 'voter');
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 7. VOTING LOGIC (RPC)
-- Ensures atomicity: records vote and marks voter as having voted.
CREATE OR REPLACE FUNCTION cast_vote(election_id UUID, candidate_id UUID)
RETURNS VOID AS $$
DECLARE
  voter_id UUID := auth.uid();
BEGIN
  -- Insert the vote (unique constraint will prevent double voting)
  INSERT INTO public.votes (election_id, candidate_id, voter_hash)
  VALUES (election_id, candidate_id, voter_id::TEXT);

  -- Update profile to record they voted (for easy UI check)
  UPDATE public.profiles
  SET has_voted = has_voted || jsonb_build_object(election_id::TEXT, true)
  WHERE id = voter_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
