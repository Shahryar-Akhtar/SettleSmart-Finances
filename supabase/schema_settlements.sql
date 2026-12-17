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

  -- Clean up any legacy fake settlement/payment expenses
  DELETE FROM public.expenses 
  WHERE household_id = v_settlement.household_id 
    AND (LOWER(category) = 'settlement' OR LOWER(title) = 'payment');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
