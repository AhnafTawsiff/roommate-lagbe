-- Run this in your Supabase SQL Editor (once).
-- Replace 'ahnaftausif256@gmail.com' with your admin email if different.

-- ── 1. Get pending purchases (admin only) ─────────────────────────────────────
CREATE OR REPLACE FUNCTION get_pending_purchases()
RETURNS TABLE(
  id          uuid,
  user_id     uuid,
  amount      int,
  price_tk    int,
  reference   text,
  created_at  timestamptz,
  full_name   text
)
LANGUAGE plpgsql SECURITY DEFINER
AS $$
BEGIN
  IF (SELECT email FROM auth.users WHERE id = auth.uid()) != 'ahnaftausif256@gmail.com' THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  RETURN QUERY
    SELECT
      tt.id, tt.user_id, tt.amount, tt.price_tk,
      tt.reference, tt.created_at,
      COALESCE(p.full_name, 'Unknown') AS full_name
    FROM token_transactions tt
    LEFT JOIN profiles p ON p.id = tt.user_id
    WHERE tt.status = 'pending_verification'
    ORDER BY tt.created_at DESC;
END;
$$;


-- ── 2. Approve purchase — credits tokens, marks completed ─────────────────────
CREATE OR REPLACE FUNCTION approve_token_purchase(p_txn_id uuid)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
AS $$
DECLARE
  v_user_id uuid;
  v_tokens  int;
BEGIN
  IF (SELECT email FROM auth.users WHERE id = auth.uid()) != 'ahnaftausif256@gmail.com' THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  SELECT user_id, amount
  INTO v_user_id, v_tokens
  FROM token_transactions
  WHERE id = p_txn_id AND status = 'pending_verification';

  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Transaction not found or already processed';
  END IF;

  UPDATE profiles
    SET token_balance = token_balance + v_tokens
    WHERE id = v_user_id;

  UPDATE token_transactions
    SET status = 'completed'
    WHERE id = p_txn_id;
END;
$$;


-- ── 3. Reject purchase — marks as rejected, no tokens credited ────────────────
CREATE OR REPLACE FUNCTION reject_token_purchase(p_txn_id uuid)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
AS $$
BEGIN
  IF (SELECT email FROM auth.users WHERE id = auth.uid()) != 'ahnaftausif256@gmail.com' THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  UPDATE token_transactions
    SET status = 'rejected'
    WHERE id = p_txn_id AND status = 'pending_verification';
END;
$$;
