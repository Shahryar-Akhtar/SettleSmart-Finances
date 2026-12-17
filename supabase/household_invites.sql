-- Create the household_invites table
CREATE TABLE public.household_invites (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    household_id UUID NOT NULL REFERENCES public.households(id) ON DELETE CASCADE,
    invited_by UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    invited_user UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'rejected')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (household_id, invited_user)
);

-- Enable RLS
ALTER TABLE public.household_invites ENABLE ROW LEVEL SECURITY;

-- Policies for household_invites

-- 1. Users can see invites they sent or received
CREATE POLICY "Users can view their own invites" ON public.household_invites
    FOR SELECT USING (
        auth.uid() = invited_by OR auth.uid() = invited_user
    );

-- 2. Household admins or members can invite users
CREATE POLICY "Household members can create invites" ON public.household_invites
    FOR INSERT WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.household_members
            WHERE household_members.household_id = household_invites.household_id
            AND household_members.user_id = auth.uid()
        )
    );

-- 3. Only the invited user can update their invite (to accept or reject it)
CREATE POLICY "Invited user can update their invite" ON public.household_invites
    FOR UPDATE USING (
        auth.uid() = invited_user
    );

-- 4. Sender can delete pending invites (cancel them)
CREATE POLICY "Sender can delete invites" ON public.household_invites
    FOR DELETE USING (
        auth.uid() = invited_by
    );
