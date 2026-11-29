-- ============================================================================
-- SCHEMA SUPABASE POSTGRESQL CHO ỨNG DỤNG FINGER MATH KIDS (NHÓM 15 - 65KTPM)
-- Hướng dẫn: Copy toàn bộ nội dung file này dán vào SQL Editor trên Supabase
-- Dashboard và bấm "Run" để khởi tạo bảng cùng Row Level Security (RLS).
-- ============================================================================

-- 1. Bảng lưu hồ sơ & tiến độ học tập của bé (1-1 với tài khoản phụ huynh)
CREATE TABLE IF NOT EXISTS public.child_profiles (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL DEFAULT 'Bé Yêu',
  age INTEGER NOT NULL DEFAULT 5,
  streak_count INTEGER NOT NULL DEFAULT 0,
  longest_streak INTEGER NOT NULL DEFAULT 0,
  total_points INTEGER NOT NULL DEFAULT 0,
  last_active_date TEXT NOT NULL DEFAULT '',
  last_completed_date TEXT NOT NULL DEFAULT '',
  unlocked_badge_ids TEXT[] NOT NULL DEFAULT '{}',
  current_level INTEGER NOT NULL DEFAULT 1,
  flash_anzan_level INTEGER NOT NULL DEFAULT 1,
  flash_anzan_xp INTEGER NOT NULL DEFAULT 0,
  flash_speed_ms INTEGER NOT NULL DEFAULT 2500,
  finger_guide_enabled BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.child_profiles
  ADD COLUMN IF NOT EXISTS flash_anzan_xp INTEGER NOT NULL DEFAULT 0;

-- 2. Bảng lưu lịch sử làm bài tập chi tiết của bé
CREATE TABLE IF NOT EXISTS public.attempt_logs (
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  attempt_key TEXT NOT NULL,
  question_id TEXT NOT NULL,
  user_answer INTEGER NOT NULL,
  is_correct BOOLEAN NOT NULL,
  response_time_ms INTEGER NOT NULL,
  answered_via TEXT NOT NULL,
  timestamp TEXT NOT NULL,
  difficulty_level INTEGER NOT NULL DEFAULT 1,
  flash_anzan_speed_ms INTEGER NOT NULL DEFAULT 1200,
  question_text TEXT NOT NULL DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (user_id, attempt_key)
);

CREATE INDEX IF NOT EXISTS idx_attempt_logs_user_created
  ON public.attempt_logs (user_id, created_at DESC);

-- 3. Bật Row Level Security (RLS) bảo vệ dữ liệu từng tài khoản
ALTER TABLE public.child_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attempt_logs ENABLE ROW LEVEL SECURITY;

-- 4. Policy cho child_profiles: Chỉ chủ tài khoản mới được đọc/ghi hồ sơ của mình
DROP POLICY IF EXISTS "Users can manage own child profile" ON public.child_profiles;
CREATE POLICY "Users can manage own child profile"
  ON public.child_profiles
  FOR ALL
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- 5. Policy cho attempt_logs: Chỉ chủ tài khoản mới được đọc/ghi lịch sử bài làm của mình
DROP POLICY IF EXISTS "Users can manage own attempt logs" ON public.attempt_logs;
CREATE POLICY "Users can manage own attempt logs"
  ON public.attempt_logs
  FOR ALL
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);
