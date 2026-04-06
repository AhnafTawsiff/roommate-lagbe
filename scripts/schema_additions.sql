-- RoommateLagbe Production Database Schema
-- Run this SQL in Supabase SQL Editor to set up your backend

-- ============================================================================
-- 1. CREATE TABLES
-- ============================================================================

-- Profiles table (linked to auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW() NOT NULL,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Listings table
CREATE TABLE IF NOT EXISTS public.listings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  price DECIMAL(12,2) NOT NULL CHECK (price > 0),
  type TEXT NOT NULL CHECK (type IN ('room', 'mate')),
  suburb TEXT NOT NULL,
  images TEXT[] DEFAULT '{}'::TEXT[],
  is_active BOOLEAN DEFAULT TRUE NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW() NOT NULL,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================================================
-- 2. CREATE INDEXES FOR PERFORMANCE
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_profiles_id ON public.profiles(id);
CREATE INDEX IF NOT EXISTS idx_listings_user_id ON public.listings(user_id);
CREATE INDEX IF NOT EXISTS idx_listings_is_active ON public.listings(is_active);
CREATE INDEX IF NOT EXISTS idx_listings_type ON public.listings(type);
CREATE INDEX IF NOT EXISTS idx_listings_created_at ON public.listings(created_at DESC);

-- For search (if implementing full-text search in future)
CREATE INDEX IF NOT EXISTS idx_listings_title_search ON public.listings USING GIN(to_tsvector('english', title));

-- ============================================================================
-- 3. ENABLE ROW LEVEL SECURITY (RLS) - CRITICAL FOR PRODUCTION
-- ============================================================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.listings ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- 4. CREATE RLS POLICIES FOR PROFILES
-- ============================================================================

-- Allow all authenticated users to read all profiles
DROP POLICY IF EXISTS "profiles_select_public" ON public.profiles;
CREATE POLICY "profiles_select_public" ON public.profiles
  FOR SELECT USING (true);

-- Allow users to update only their own profile
DROP POLICY IF EXISTS "profiles_update_own" ON public.profiles;
CREATE POLICY "profiles_update_own" ON public.profiles
  FOR UPDATE USING (auth.uid() = id);

-- Allow users to insert their own profile (for auto-create)
DROP POLICY IF EXISTS "profiles_insert_own" ON public.profiles;
CREATE POLICY "profiles_insert_own" ON public.profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

-- ============================================================================
-- 5. CREATE RLS POLICIES FOR LISTINGS
-- ============================================================================

-- Allow anyone to read active listings OR their own listings
DROP POLICY IF EXISTS "listings_select_public" ON public.listings;
CREATE POLICY "listings_select_public" ON public.listings
  FOR SELECT USING (is_active = true OR auth.uid() = user_id);

-- Allow authenticated users to insert listings
DROP POLICY IF EXISTS "listings_insert_authenticated" ON public.listings;
CREATE POLICY "listings_insert_authenticated" ON public.listings
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Allow users to update only their own listings
DROP POLICY IF EXISTS "listings_update_own" ON public.listings;
CREATE POLICY "listings_update_own" ON public.listings
  FOR UPDATE USING (auth.uid() = user_id);

-- Allow users to delete only their own listings
DROP POLICY IF EXISTS "listings_delete_own" ON public.listings;
CREATE POLICY "listings_delete_own" ON public.listings
  FOR DELETE USING (auth.uid() = user_id);

-- ============================================================================
-- 6. CREATE TRIGGER FOR UPDATED_AT COLUMN (Auto timestamp)
-- ============================================================================

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger for profiles
DROP TRIGGER IF EXISTS update_profiles_updated_at ON public.profiles;
CREATE TRIGGER update_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Trigger for listings
DROP TRIGGER IF EXISTS update_listings_updated_at ON public.listings;
CREATE TRIGGER update_listings_updated_at
  BEFORE UPDATE ON public.listings
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- ============================================================================
-- 7. GRANT PERMISSIONS
-- ============================================================================

GRANT USAGE ON SCHEMA public TO authenticated;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO anon;
GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO authenticated;

-- ============================================================================
-- 8. STORAGE CONFIGURATION (Run in Supabase GUI - Storage section)
-- ============================================================================

-- Instructions:
-- 1. Go to Supabase Dashboard > Storage
-- 2. Create new bucket named: "listing-images"
-- 3. Set Privacy: Private (we'll use policies for access)
-- 4. Create these policies:
--
-- POLICY 1 - Allow upload to own folder:
-- Target roles: authenticated
-- Allowed operations: INSERT
-- With expression: (bucket_id = 'listing-images' AND auth.uid()::text = (storage.foldername(name))[1])
--
-- POLICY 2 - Allow authenticated users to read all images:
-- Target roles: authenticated, anon
-- Allowed operations: SELECT
-- With expression: (bucket_id = 'listing-images')
--
-- POLICY 3 - Allow delete own images:
-- Target roles: authenticated
-- Allowed operations: DELETE
-- With expression: (bucket_id = 'listing-images' AND auth.uid()::text = (storage.foldername(name))[1])

-- ============================================================================
-- 9. BACKUP AND RECOVERY
-- ============================================================================

-- In Supabase Dashboard:
-- 1. Go to Database > Backups
-- 2. Enable daily automated backups
-- 3. Set retention to 30 days minimum
-- 4. Configure backup notifications to your email

-- ============================================================================
-- VERIFICATION QUERIES
-- ============================================================================

-- Check if tables exist and are configured correctly:
-- SELECT * FROM information_schema.tables WHERE table_schema = 'public';

-- Check RLS status:
-- SELECT schemaname, tablename, rowsecurity FROM pg_tables 
-- WHERE schemaname = 'public';

-- Check policies:
-- SELECT schemaname, tablename, policyname FROM pg_policies
-- WHERE schemaname = 'public';

-- ============================================================================
-- ADDITIONS — run these after the base schema above
-- ============================================================================

-- Extra profile columns
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS token_balance     INT     NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS free_listing_used BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS free_reveals_used INT     NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS phone             TEXT    UNIQUE,
  ADD COLUMN IF NOT EXISTS user_type         TEXT    CHECK (user_type IN ('landlord', 'seeker'));

-- Extra listing columns
ALTER TABLE public.listings
  ADD COLUMN IF NOT EXISTS district     TEXT,
  ADD COLUMN IF NOT EXISTS phone_number TEXT,
  ADD COLUMN IF NOT EXISTS extras       JSONB NOT NULL DEFAULT '{}';

-- Token transactions
CREATE TABLE IF NOT EXISTS public.token_transactions (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID        NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  amount      INT         NOT NULL,
  type        TEXT        NOT NULL,
  listing_id  UUID        REFERENCES public.listings(id) ON DELETE SET NULL,
  reference   TEXT        UNIQUE,
  price_tk    INT,
  status      TEXT        NOT NULL DEFAULT 'completed',
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Phone reveals
CREATE TABLE IF NOT EXISTS public.phone_reveals (
  id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID        NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  listing_id  UUID        NOT NULL REFERENCES public.listings(id) ON DELETE CASCADE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, listing_id)
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_token_transactions_user_id ON public.token_transactions(user_id);
CREATE INDEX IF NOT EXISTS idx_phone_reveals_user_listing  ON public.phone_reveals(user_id, listing_id);
CREATE INDEX IF NOT EXISTS idx_listings_district           ON public.listings(district);
CREATE INDEX IF NOT EXISTS idx_profiles_phone              ON public.profiles(phone);

-- RLS
ALTER TABLE public.token_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.phone_reveals      ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "tt_select_own" ON public.token_transactions;
CREATE POLICY "tt_select_own" ON public.token_transactions
  FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "tt_insert_own" ON public.token_transactions;
CREATE POLICY "tt_insert_own" ON public.token_transactions
  FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "pr_select_own" ON public.phone_reveals;
CREATE POLICY "pr_select_own" ON public.phone_reveals
  FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "pr_insert_own" ON public.phone_reveals;
CREATE POLICY "pr_insert_own" ON public.phone_reveals
  FOR INSERT WITH CHECK (auth.uid() = user_id);

GRANT ALL ON public.token_transactions TO authenticated;
GRANT ALL ON public.phone_reveals      TO authenticated;
