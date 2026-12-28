-- ============================================================
-- BirdDex — Friends-only sightings
-- Run in Supabase SQL Editor after 004_fix_security_definer_view.sql
--
-- Before: anyone, even logged out, could read every sighting
--         (bird, date, notes, location, attached photo).
-- After:  only you and friends you have accepted can read yours.
--
-- This changes who can READ data. It does not delete or edit any
-- sightings, profiles or friendships.
-- ============================================================

BEGIN;

-- ── 1. Stop strangers reading sightings ──────────────────────
-- "sightings_all_own" (you) and "sightings_select_friends"
-- (accepted friends) from 001 stay in place and do the rest.
DROP POLICY IF EXISTS "sightings_select_public_profiles" ON public.sightings;

-- ── 2. Friend requests must start as "pending" ───────────────
-- Before, a request could be created already "accepted", which
-- would let someone make themselves your friend without asking.
DROP POLICY IF EXISTS "friendships_insert_own" ON public.friendships;
CREATE POLICY "friendships_insert_own" ON public.friendships
  FOR INSERT
  WITH CHECK (requester_id = auth.uid() AND status = 'pending');

-- ── 3. Responding to a request can only change its status ────
-- Before, the person responding could also rewrite who the
-- request was from, and so "befriend" someone who never asked.
REVOKE UPDATE ON public.friendships FROM anon, authenticated;
GRANT  UPDATE (status) ON public.friendships TO authenticated;

-- ── 4. Let either person end a friendship ────────────────────
-- 001 had no delete rule, so "remove friend" silently did nothing.
-- It matters now, because removing a friend is how you stop
-- sharing your sightings with them.
DROP POLICY IF EXISTS "friendships_delete_own" ON public.friendships;
CREATE POLICY "friendships_delete_own" ON public.friendships
  FOR DELETE
  USING (requester_id = auth.uid() OR addressee_id = auth.uid());

COMMIT;

-- ── To undo part 1 (make sightings public again) ─────────────
-- CREATE POLICY "sightings_select_public_profiles" ON public.sightings
--   FOR SELECT USING (
--     EXISTS (
--       SELECT 1 FROM public.profiles p
--       WHERE p.id = public.sightings.user_id AND p.is_public = true
--     )
--   );
