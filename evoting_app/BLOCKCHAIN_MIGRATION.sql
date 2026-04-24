-- BLOCKCHAIN MIGRATION
-- Run this in the Supabase SQL Editor AFTER the main SUPABASE_MIGRATION.sql

-- 1. Add blockchain columns to votes table
ALTER TABLE public.votes
  ADD COLUMN IF NOT EXISTS prev_hash TEXT,
  ADD COLUMN IF NOT EXISTS block_hash TEXT,
  ADD COLUMN IF NOT EXISTS receipt_hash TEXT; -- NEW: for voter verification

-- 2. Replace cast_vote function to include blockchain hashing and receipt
CREATE OR REPLACE FUNCTION cast_vote_blockchain(
  p_election_id UUID,
  p_candidate_id UUID,
  p_prev_hash TEXT,
  p_block_hash TEXT,
  p_receipt_hash TEXT
)
RETURNS VOID AS $$
DECLARE
  voter_id UUID := auth.uid();
  v_is_verified BOOLEAN;
BEGIN
  -- Check if voter is verified
  SELECT is_verified INTO v_is_verified FROM public.profiles WHERE id = voter_id;
  
  IF v_is_verified IS NOT TRUE THEN
    RAISE EXCEPTION 'Verification Error: Your profile status is currently % . Please contact admin.', 
      COALESCE(v_is_verified::TEXT, 'NOT FOUND');
  END IF;

  -- Insert vote with blockchain fields and receipt hash
  INSERT INTO public.votes (election_id, candidate_id, voter_hash, prev_hash, block_hash, receipt_hash)
  VALUES (p_election_id, p_candidate_id, voter_id::TEXT, p_prev_hash, p_block_hash, p_receipt_hash);

  -- Mark voter as having voted for this election
  UPDATE public.profiles
  SET has_voted = has_voted || jsonb_build_object(p_election_id::TEXT, true)
  WHERE id = voter_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 3. Function to get the latest block hash for an election (for chaining)
CREATE OR REPLACE FUNCTION get_latest_vote_hash(p_election_id UUID)
RETURNS TEXT AS $$
DECLARE
  latest_hash TEXT;
BEGIN
  SELECT block_hash INTO latest_hash
  FROM public.votes
  WHERE election_id = p_election_id
  ORDER BY created_at DESC
  LIMIT 1;
  RETURN latest_hash;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
