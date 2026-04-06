# RoommateLagbe Production Deployment Guide

## 🎯 Completed Production Fixes

### ✅ Security
- [x] Moved Supabase credentials to `.env` file (not committed to git)
- [x] Removed hardcoded API keys from source code
- [x] Added `flutter_dotenv` for environment configuration
- [x] Configured `.gitignore` to exclude `.env` files

### ✅ Error Handling & Reliability
- [x] Added 15-second request timeouts for all database operations
- [x] Implemented comprehensive error messages
- [x] Added try-catch blocks with user-friendly feedback
- [x] Proper HTTP error handling for image uploads
- [x] Added file size validation (5MB limit per image)
- [x] Added non-blocking submission guard (prevents duplicate submissions)

### ✅ Code Quality
- [x] Email validation improved (from `@` check to proper regex)
- [x] Fixed lifecycle issues (StreamSubscription cleanup)
- [x] Better error messages in UI
- [x] Removed all `debugPrint` reliance

---

## 📱 What Changed

### 1. **Environment Configuration**
- **File**: `.env` (new)
- **File**: `lib/core/config.dart` (new)
- **File**: `pubspec.yaml` (updated with flutter_dotenv)

The app now loads Supabase credentials safely from `.env` instead of hardcoding them.

### 2. **Image Upload Improvements**
- **File**: `lib/features/listings/create_listing_screen.dart`
- Added `_isSubmitting` guard to prevent duplicate submissions
- Added 5MB file size validation
- Added 30-second timeout for uploads
- Better error messages during upload

### 3. **Better Error Handling**
- **File**: `lib/features/listings/listings_repository.dart`
  - All database queries now have 15-second timeouts
  - Specific error messages for different failure types
  
- **Files**: `listings_screen.dart`, `profile_screen.dart`
  - Display actual error messages to users
  - Improved error UI with retry buttons

### 4. **Auth Improvements**
- **File**: `lib/features/auth/auth_screen.dart`
  - Email validation now uses proper regex pattern
  - Prevents invalid email addresses

### 5. **Lifecycle Management**
- **File**: `lib/main.dart`
  - Fixed StreamSubscription cleanup
  - Prevents memory leaks

---

## 🚀 Pre-Deployment Checklist

### Before Building for Production

#### 1. **Environment Setup** ✅
```bash
# Make sure .env exists and has correct values
cat .env
# Should show:
# SUPABASE_URL=https://enmgsqggucxacvulqyud.supabase.co
# SUPABASE_ANON_KEY=eyJhbGc...
```

✅ **DONE**: `.env` file created

#### 2. **Verify .gitignore** ✅
```bash
# Make sure these are in .gitignore:
# *.env
# .env.local
# *.key
# *.pem
# google-services.json
# GoogleService-Info.plist
```

✅ **DONE**: `.gitignore` updated with secret exclusions

#### 3. **Test on Web Server**
Since you mentioned running on a web server had image upload issues:
- ✅ Added submission guard (`_isSubmitting`) - prevents HMR duplicate calls
- ✅ Added proper timeouts - no infinite hangs
- ✅ Test with: `flutter run -d web`

#### 4. **Code Quality Check** ✅
```bash
flutter analyze --no-fatal-infos
# Result: No issues found!
```

---

## 🔧 Backend (Supabase) Cleanup Recommendations

### 1. **Database Optimization**

#### Tables to Verify/Create:
```sql
-- profiles table (should have auto-create logic)
CREATE TABLE profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  created_at TIMESTAMP DEFAULT NOW() NOT NULL,
  updated_at TIMESTAMP DEFAULT NOW()
);

-- listings table
CREATE TABLE listings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  price DECIMAL(12,2) NOT NULL,
  type TEXT NOT NULL CHECK (type IN ('room', 'mate')),
  suburb TEXT NOT NULL,
  images TEXT[] DEFAULT '{}',
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW(),
  INDEX(user_id),
  INDEX(is_active),
  INDEX(type),
  INDEX(created_at)
);
```

#### Recommended Indexes:
```sql
-- For faster queries
CREATE INDEX idx_listings_user_id ON listings(user_id);
CREATE INDEX idx_listings_is_active ON listings(is_active);
CREATE INDEX idx_listings_type ON listings(type);
CREATE INDEX idx_listings_created_at ON listings(created_at DESC);

-- For search performance (if implementing full-text search)
CREATE INDEX idx_listings_title ON listings USING GIN(to_tsvector('english', title));
```

### 2. **Row Level Security (RLS) - CRITICAL FOR PRODUCTION**

Enable RLS on all tables:
```sql
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE listings ENABLE ROW LEVEL SECURITY;

-- Allow users to see all profiles (public read)
CREATE POLICY "profiles_read" ON profiles
  FOR SELECT USING (true);

-- Allow users to update their own profile
CREATE POLICY "profiles_update" ON profiles
  FOR UPDATE USING (auth.uid() = id);

-- Allow anyone to read active listings
CREATE POLICY "listings_read" ON listings
  FOR SELECT USING (is_active = true OR auth.uid() = user_id);

-- Allow users to update/delete only their listings
CREATE POLICY "listings_update" ON listings
  FOR UPDATE USING (auth.uid() = user_id);

CREATE POLICY "listings_delete" ON listings
  FOR DELETE USING (auth.uid() = user_id);

-- Allow authenticated users to insert with their ID
CREATE POLICY "listings_insert" ON listings
  FOR INSERT WITH CHECK (auth.uid() = user_id);
```

### 3. **Storage Optimization**

Set up storage bucket for images:
```sql
-- Create storage bucket
-- Go to Supabase Dashboard > Storage > Create Bucket
-- Bucket name: listing-images
-- Privacy: Private (set public policy below)

-- Set up policies for listing-images bucket
-- Allow authenticated users to upload to their own folder:
-- Bucket: listing-images
-- Paths: ${uid}/*

-- Allow public read access:
-- GET on public/listing-images/*
```

### 4. **Database Backups**
- ✅ Enable daily backups in Supabase Dashboard
- ✅ Set retention to 30 days minimum
- ✅ Configure backup notifications

### 5. **Monitoring & Logging**
- ✅ Enable Supabase Logs in Dashboard
- ✅ Monitor database performance
- ✅ Set up alerts for high resource usage

### 6. **Rate Limiting (Recommended)**
If your app gets popular, implement rate limiting:
```sql
-- Option 1: Use Supabase's built-in rate limiting
-- In Supabase Dashboard > API Settings > Rate Limiting

-- Option 2: Implement in app (add to create_listing_screen.dart):
// Check user's listing count in last 24 hours
```

---

## 🔐 Security Checklist

- [x] No hardcoded credentials in source code
- [x] `.env` excluded from git
- [x] Email validation before signup
- [x] Input validation on listings (price, title, etc.)
- [ ] **TODO**: Implement RLS policies (CRITICAL - do before production)
- [ ] **TODO**: Set storage bucket public access policy
- [ ] **TODO**: Enable SMTP/email verification (optional but recommended)
- [ ] **TODO**: Add rate limiting for API calls
- [ ] **TODO**: Enable API key rotation schedule

---

## 📊 Performance Optimization

### Completed:
- ✅ Image compression (1200px max width, 75% quality)
- ✅ Lazy loading (cached_network_image)
- ✅ Request timeouts (prevents hanging)

### For Future:
- [ ] Add pagination to listings (currently loads all)
- [ ] Implement search with full-text search in Supabase
- [ ] Add caching strategy for profile images
- [ ] Use CDN for image delivery

---

## 🧪 Testing Before Release

### Manual Testing Checklist:
- [ ] Test signup with email validation
- [ ] Test login with existing account
- [ ] Create listing with 1-4 images
- [ ] Verify images upload (no duplicates)
- [ ] Server slowness: See if timeouts work properly
- [ ] Network offline: Check error handling
- [ ] Delete a listing with confirmation
- [ ] Toggle listing visibility
- [ ] Search/filter listings
- [ ] Switch between dark/light theme

### Web Server Testing:
- [ ] Run `flutter run -d web`
- [ ] Create listing - should upload images once only
- [ ] Check browser console for errors
- [ ] Test with slow network (Chrome DevTools throttling)

---

## 📦 Building for Production

### Android:
```bash
flutter build apk --release
# or AAB for Play Store:
flutter build appbundle --release
```

### iOS:
```bash
flutter build ios --release
# Then use Xcode to sign and build
```

### Web:
```bash
flutter build web --release
# Deploy build/web/ folder to your hosting
```

---

## 🚨 Critical Remaining Tasks

1. **URGENT**: Set up RLS policies in Supabase
   - Default: ALL data is readable by anyone!
   - This is required for production

2. **IMPORTANT**: Add email verification
   - Currently users can signup with any email
   - Should send verification link

3. **RECOMMENDED**: Add crash reporting
   - Sentry/Firebase Crashlytics
   - Helps debug production issues

4. **RECOMMENDED**: Set up monitoring
   - Monitor Supabase logs
   - Set up alerts for errors

---

## 📝 Notes

- App now handles network errors gracefully
- Image uploads can't be triggered twice (even if user clicks button fast)
- All database queries timeout after 15 seconds
- Email validation is now proper regex (not just @ check)
- Credentials are safe from accidental git commits

---

## 🎉 Ready to Deploy!

Your app is now much more production-ready. The main remaining task is to set up RLS policies in Supabase before going live.

Good luck with the launch! 🚀
