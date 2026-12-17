-- ============================================================
-- SPACE MESSAGES (WhatsApp-style Group Chat per Space / Household)
-- Run this in the Supabase SQL Editor to enable Space Group Chats
-- ============================================================

CREATE TABLE IF NOT EXISTS public.space_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    content TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Index for instant chronological ordering within a space
CREATE INDEX IF NOT EXISTS idx_space_messages_household_created 
ON public.space_messages(household_id, created_at ASC);

-- Enable RLS
ALTER TABLE public.space_messages ENABLE ROW LEVEL SECURITY;

-- Household members can read all messages in their space
DROP POLICY IF EXISTS "Space messages: member select" ON public.space_messages;
CREATE POLICY "Space messages: member select" ON public.space_messages
    FOR SELECT USING (public.is_household_member(household_id));

-- Household members can post messages in their space
DROP POLICY IF EXISTS "Space messages: member insert" ON public.space_messages;
CREATE POLICY "Space messages: member insert" ON public.space_messages
    FOR INSERT WITH CHECK (
        auth.uid() = sender_id AND public.is_household_member(household_id)
    );

-- Senders or Space Admins can delete messages
DROP POLICY IF EXISTS "Space messages: delete" ON public.space_messages;
CREATE POLICY "Space messages: delete" ON public.space_messages
    FOR DELETE USING (
        auth.uid() = sender_id OR 
        (SELECT role FROM public.household_members WHERE household_id = space_messages.household_id AND user_id = auth.uid()) = 'admin'
    );

-- Enable Realtime streaming for live messaging
ALTER PUBLICATION supabase_realtime ADD TABLE public.space_messages;
