-- ============================================================
-- HomeHQ / SettleSmart — Supabase PostgreSQL Schema
-- Run this ENTIRE file in the Supabase SQL Editor (in one go)
-- ============================================================

-- ============================================================
-- 1. DROP EXISTING TABLES/TRIGGERS FOR CLEAN SLATE
-- ============================================================
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
DROP FUNCTION IF EXISTS public.handle_new_user CASCADE;
DROP FUNCTION IF EXISTS public.get_dashboard_summary CASCADE;
DROP FUNCTION IF EXISTS public.delete_own_account CASCADE;

DROP TABLE IF EXISTS public.friendships CASCADE;
DROP TABLE IF EXISTS public.chores CASCADE;
DROP TABLE IF EXISTS public.expenses CASCADE;
DROP TABLE IF EXISTS public.household_members CASCADE;
DROP TABLE IF EXISTS public.households CASCADE;
DROP TABLE IF EXISTS public.profiles CASCADE;

-- ============================================================
-- 2. TABLES
-- ============================================================

-- PROFILES (mirrors auth.users, auto-created via trigger)
CREATE TABLE public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT NOT NULL DEFAULT '',
  display_name TEXT NOT NULL DEFAULT '',
  photo_url TEXT,
  username TEXT UNIQUE,
  active_household_id UUID, -- FK added after households table exists
  fcm_tokens TEXT[] DEFAULT '{}',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- HOUSEHOLDS
CREATE TABLE public.households (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  invite_code TEXT NOT NULL UNIQUE,
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  currency TEXT NOT NULL DEFAULT 'USD',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Add FK from profiles.active_household_id -> households.id
ALTER TABLE public.profiles
  ADD CONSTRAINT fk_profiles_active_household
  FOREIGN KEY (active_household_id) REFERENCES public.households(id) ON DELETE SET NULL;

-- HOUSEHOLD MEMBERS (junction table — replaces Firebase memberIds array)
CREATE TABLE public.household_members (
  household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  role TEXT NOT NULL DEFAULT 'member' CHECK (role IN ('admin', 'member')),
  joined_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (household_id, user_id)
);

-- EXPENSES (paidBy/splits stored as JSONB — keeps model code simple)
CREATE TABLE public.expenses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  amount NUMERIC(12,2) NOT NULL,
  category TEXT NOT NULL,
  paid_by JSONB NOT NULL DEFAULT '{}',
  paid_by_names JSONB,
  split_type TEXT NOT NULL DEFAULT 'none' CHECK (split_type IN ('none', 'equal', 'exact', 'percentage')),
  splits JSONB NOT NULL DEFAULT '{}',
  receipt_id TEXT,
  notes TEXT,
  is_settled BOOLEAN NOT NULL DEFAULT false,
  date TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- CHORES
CREATE TABLE public.chores (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  assigned_to UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  assigned_to_name TEXT,
  rotation_list TEXT[] DEFAULT '{}',
  frequency TEXT NOT NULL DEFAULT 'once' CHECK (frequency IN ('once', 'daily', 'weekly', 'biweekly', 'monthly')),
  is_completed BOOLEAN NOT NULL DEFAULT false,
  last_completed_at TIMESTAMPTZ,
  due_date TIMESTAMPTZ NOT NULL,
    reminder_time TEXT,
  created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- FRIENDSHIPS (single row per pair — data source translates to pending_sent/pending_received)
CREATE TABLE public.friendships (
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  friend_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, friend_id),
  CHECK (user_id <> friend_id)
);

-- ============================================================
-- 2. INDEXES
-- ============================================================
CREATE INDEX idx_expenses_household_date ON public.expenses(household_id, date DESC);
CREATE INDEX idx_expenses_household_category ON public.expenses(household_id, category);
CREATE INDEX idx_chores_household_due ON public.chores(household_id, due_date);
CREATE INDEX idx_household_members_user ON public.household_members(user_id);
CREATE INDEX idx_friendships_friend ON public.friendships(friend_id);
CREATE INDEX idx_profiles_email ON public.profiles(email);
CREATE INDEX idx_profiles_username ON public.profiles(username);

-- ============================================================
-- 3. TRIGGER: Auto-create profile + Personal household on signup
-- ============================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
  v_household_id UUID;
  v_display_name TEXT;
BEGIN
  v_display_name := COALESCE(
    NEW.raw_user_meta_data->>'display_name',
    NEW.raw_user_meta_data->>'full_name',
    NEW.raw_user_meta_data->>'name',
    ''
  );

  -- Create profile
  INSERT INTO public.profiles (id, email, display_name, photo_url)
  VALUES (
    NEW.id,
    COALESCE(NEW.email, ''),
    v_display_name,
    COALESCE(
      NEW.raw_user_meta_data->>'photo_url',
      NEW.raw_user_meta_data->>'avatar_url'
    )
  );

  -- Create Personal household
  INSERT INTO public.households (name, invite_code, created_by, currency)
  VALUES (
    'Personal',
    upper(substr(md5(random()::text), 1, 6)),
    NEW.id,
    'USD'
  )
  RETURNING id INTO v_household_id;

  -- Add user as admin of Personal household
  INSERT INTO public.household_members (household_id, user_id, role)
  VALUES (v_household_id, NEW.id, 'admin');

  -- Set active household
  UPDATE public.profiles
  SET active_household_id = v_household_id
  WHERE id = NEW.id;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================================
-- 4. RPC: Server-side dashboard aggregation (THE KILLER FEATURE)
-- ============================================================
CREATE OR REPLACE FUNCTION public.get_dashboard_summary(p_household_id UUID)
RETURNS JSON AS $$
DECLARE
  v_start_of_month TIMESTAMPTZ;
  v_end_of_month TIMESTAMPTZ;
  v_start_of_week TIMESTAMPTZ;
  v_start_of_today TIMESTAMPTZ;
  v_result JSON;
BEGIN
  v_start_of_month := date_trunc('month', now());
  v_end_of_month := date_trunc('month', now()) + interval '1 month';
  v_start_of_week := date_trunc('week', now());
  v_start_of_today := date_trunc('day', now());

  SELECT json_build_object(
    'totalSpentThisMonth', COALESCE((
      SELECT SUM(amount) FROM public.expenses
      WHERE household_id = p_household_id AND date >= v_start_of_month AND date < v_end_of_month
    ), 0),
    'totalSpentToday', COALESCE((
      SELECT SUM(amount) FROM public.expenses
      WHERE household_id = p_household_id AND date >= v_start_of_today AND date < v_start_of_today + interval '1 day'
    ), 0),
    'totalSpentThisWeek', COALESCE((
      SELECT SUM(amount) FROM public.expenses
      WHERE household_id = p_household_id AND date >= v_start_of_week AND date < v_start_of_week + interval '1 week'
    ), 0),
    'totalExpensesThisMonth', COALESCE((
      SELECT COUNT(*) FROM public.expenses
      WHERE household_id = p_household_id AND date >= v_start_of_month AND date < v_end_of_month
    ), 0),
    'spendingByCategory', COALESCE((
      SELECT json_object_agg(category, total) FROM (
        SELECT category, SUM(amount) as total FROM public.expenses
        WHERE household_id = p_household_id AND date >= v_start_of_month AND date < v_end_of_month
        GROUP BY category
      ) sub
    ), '{}'::json),
    'dailySpending', COALESCE((
      SELECT json_agg(json_build_object('date', to_char(d::date, 'YYYY-MM-DD'), 'amount', COALESCE(s.total, 0)) ORDER BY d)
      FROM generate_series(now() - interval '29 days', now(), interval '1 day') d
      LEFT JOIN (
        SELECT date_trunc('day', date) as day, SUM(amount) as total
        FROM public.expenses
        WHERE household_id = p_household_id AND date >= now() - interval '29 days'
        GROUP BY date_trunc('day', date)
      ) s ON date_trunc('day', d) = s.day
    ), '[]'::json),
    'recentExpenses', COALESCE((
      SELECT json_agg(row_to_json(e) ORDER BY e.date DESC)
      FROM (
        SELECT id, household_id, title, amount, category, split_type,
               paid_by, paid_by_names, splits,
               receipt_id, notes, is_settled, date, created_at, updated_at
        FROM public.expenses
        WHERE household_id = p_household_id AND date >= v_start_of_month AND date < v_end_of_month
        ORDER BY date DESC LIMIT 5
      ) e
    ), '[]'::json)
  ) INTO v_result;

  RETURN v_result;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================
-- 5. RPC: Delete own account
-- ============================================================
CREATE OR REPLACE FUNCTION public.delete_own_account()
RETURNS void AS $$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  -- 1. Explicitly clean up profile and cascade app data
  DELETE FROM public.profiles WHERE id = v_uid;

  -- 2. Delete user identity from auth.users so Supabase Auth account is completely purged
  DELETE FROM auth.users WHERE id = v_uid;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================
-- 6. ROW LEVEL SECURITY (RLS)
-- ============================================================
-- Helper functions to prevent infinite recursion in RLS policies
CREATE OR REPLACE FUNCTION public.is_household_member(p_household_id UUID)
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM public.household_members
    WHERE household_id = p_household_id AND user_id = auth.uid()
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION public.is_household_admin(p_household_id UUID)
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM public.household_members
    WHERE household_id = p_household_id AND user_id = auth.uid() AND role = 'admin'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.households ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.household_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chores ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.friendships ENABLE ROW LEVEL SECURITY;

-- PROFILES: anyone can read (needed for friend lookup / member display)
CREATE POLICY "Profiles: public read" ON public.profiles
  FOR SELECT USING (true);

CREATE POLICY "Profiles: self update" ON public.profiles
  FOR UPDATE USING (auth.uid() = id);

CREATE POLICY "Profiles: self insert" ON public.profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

-- HOUSEHOLDS: members can read, creator can create, admins can update/delete
CREATE POLICY "Households: member read" ON public.households
  FOR SELECT USING (
    public.is_household_member(id)
    OR invite_code IS NOT NULL -- Allow lookup by invite code for joining
  );

CREATE POLICY "Households: authenticated create" ON public.households
  FOR INSERT WITH CHECK (auth.uid() = created_by);

CREATE POLICY "Households: admin update" ON public.households
  FOR UPDATE USING (public.is_household_admin(id));

CREATE POLICY "Households: admin delete" ON public.households
  FOR DELETE USING (public.is_household_admin(id));

-- HOUSEHOLD MEMBERS
CREATE POLICY "Members: household read" ON public.household_members
  FOR SELECT USING (
    public.is_household_member(household_id)
    OR user_id = auth.uid() -- Users can always see their own memberships
  );

CREATE POLICY "Members: self or admin insert" ON public.household_members
  FOR INSERT WITH CHECK (
    user_id = auth.uid()
    OR public.is_household_admin(household_id)
  );

CREATE POLICY "Members: self or admin delete" ON public.household_members
  FOR DELETE USING (
    user_id = auth.uid()
    OR public.is_household_admin(household_id)
  );

CREATE POLICY "Members: admin update" ON public.household_members
  FOR UPDATE USING (
    public.is_household_admin(household_id)
  );

-- EXPENSES: household members have full CRUD
CREATE POLICY "Expenses: member select" ON public.expenses
  FOR SELECT USING (public.is_household_member(household_id));

CREATE POLICY "Expenses: member insert" ON public.expenses
  FOR INSERT WITH CHECK (public.is_household_member(household_id));

CREATE POLICY "Expenses: member update" ON public.expenses
  FOR UPDATE USING (public.is_household_member(household_id));

CREATE POLICY "Expenses: member delete" ON public.expenses
  FOR DELETE USING (public.is_household_member(household_id));

-- CHORES: household members have full CRUD
CREATE POLICY "Chores: member select" ON public.chores
  FOR SELECT USING (public.is_household_member(household_id));

CREATE POLICY "Chores: member insert" ON public.chores
  FOR INSERT WITH CHECK (public.is_household_member(household_id));

CREATE POLICY "Chores: member update" ON public.chores
  FOR UPDATE
  USING (public.is_household_member(household_id))
  WITH CHECK (public.is_household_member(household_id));

CREATE POLICY "Chores: member delete" ON public.chores
  FOR DELETE USING (public.is_household_member(household_id));

-- FRIENDSHIPS: users can see/manage their own
CREATE POLICY "Friendships: own read" ON public.friendships
  FOR SELECT USING (auth.uid() = user_id OR auth.uid() = friend_id);

CREATE POLICY "Friendships: self create" ON public.friendships
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Friendships: involved update" ON public.friendships
  FOR UPDATE USING (auth.uid() = user_id OR auth.uid() = friend_id);

CREATE POLICY "Friendships: involved delete" ON public.friendships
  FOR DELETE USING (auth.uid() = user_id OR auth.uid() = friend_id);

-- ============================================================
-- 7. ENABLE REALTIME on watched tables
-- ============================================================
-- Tables dropped at the top of the script are automatically removed from the publication,
-- so it is safe to just add them here.
ALTER PUBLICATION supabase_realtime ADD TABLE public.expenses;
ALTER PUBLICATION supabase_realtime ADD TABLE public.chores;
ALTER PUBLICATION supabase_realtime ADD TABLE public.friendships;
ALTER PUBLICATION supabase_realtime ADD TABLE public.households;
ALTER PUBLICATION supabase_realtime ADD TABLE public.household_members;
ALTER PUBLICATION supabase_realtime ADD TABLE public.profiles;
-- SETTLEMENTS
CREATE TABLE public.settlements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
  paid_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  paid_to UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  amount NUMERIC(12,2) NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'completed', 'rejected')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- RLS
ALTER TABLE public.settlements ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view their household settlements"
ON public.settlements FOR SELECT
USING (
  household_id IN (
    SELECT household_id FROM public.household_members WHERE user_id = auth.uid()
  )
);

CREATE POLICY "Users can insert settlements"
ON public.settlements FOR INSERT
WITH CHECK (
  household_id IN (
    SELECT household_id FROM public.household_members WHERE user_id = auth.uid()
  )
  AND (paid_by = auth.uid() OR paid_to = auth.uid())
);

CREATE POLICY "Users can update their settlements"
ON public.settlements FOR UPDATE
USING (
  household_id IN (
    SELECT household_id FROM public.household_members WHERE user_id = auth.uid()
  )
  AND (paid_by = auth.uid() OR paid_to = auth.uid())
);

-- RPC for approving a settlement
CREATE OR REPLACE FUNCTION public.accept_settlement(p_settlement_id UUID)
RETURNS void AS $$
DECLARE
  v_settlement RECORD;
BEGIN
  -- Get the settlement
  SELECT * INTO v_settlement FROM public.settlements WHERE id = p_settlement_id;
  
  IF v_settlement IS NULL OR v_settlement.status != 'pending' THEN
    RAISE EXCEPTION 'Settlement not found or not pending';
  END IF;

  -- Ensure caller is the receiver
  IF v_settlement.paid_to != auth.uid() THEN
    RAISE EXCEPTION 'Only the receiver can accept the settlement';
  END IF;

  -- Update status
  UPDATE public.settlements SET status = 'completed', updated_at = now() WHERE id = p_settlement_id;

  -- Mark expenses in this space as settled (dues have been paid back)
  UPDATE public.expenses 
  SET is_settled = true, updated_at = now() 
  WHERE household_id = v_settlement.household_id AND is_settled = false;

  -- Clean up any legacy fake settlement/payment expenses
  DELETE FROM public.expenses 
  WHERE household_id = v_settlement.household_id 
    AND (LOWER(category) = 'settlement' OR LOWER(title) = 'payment');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================
-- 8. SPACE MESSAGES (Group Chat per Space)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.space_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    content TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_space_messages_household_created 
ON public.space_messages(household_id, created_at ASC);

ALTER TABLE public.space_messages ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Space messages: member select" ON public.space_messages
    FOR SELECT USING (public.is_household_member(household_id));

CREATE POLICY "Space messages: member insert" ON public.space_messages
    FOR INSERT WITH CHECK (
        auth.uid() = sender_id AND public.is_household_member(household_id)
    );

CREATE POLICY "Space messages: delete" ON public.space_messages
    FOR DELETE USING (
        auth.uid() = sender_id OR 
        (SELECT role FROM public.household_members WHERE household_id = space_messages.household_id AND user_id = auth.uid()) = 'admin'
    );

ALTER PUBLICATION supabase_realtime ADD TABLE public.space_messages;

