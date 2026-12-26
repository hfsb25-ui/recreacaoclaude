-- ESTRUTURA COMPLETA DO BANCO (35 migrations, na ordem original)
-- Cole tudo no SQL Editor do projeto Supabase NOVO e clique em Run.
-- Rode ANTES de importar os dados.

-- ===== 20251118010319_128d1829-fbfc-4599-b983-1bb72ab9916c.sql =====
-- Create age_groups table
CREATE TABLE public.age_groups (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  color TEXT NOT NULL DEFAULT '#00BCD4',
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Enable RLS for age_groups
ALTER TABLE public.age_groups ENABLE ROW LEVEL SECURITY;

-- Allow everyone to read age groups
CREATE POLICY "Anyone can view age groups"
  ON public.age_groups
  FOR SELECT
  USING (true);

-- Only authenticated users can manage age groups
CREATE POLICY "Authenticated users can insert age groups"
  ON public.age_groups
  FOR INSERT
  TO authenticated
  WITH CHECK (true);

CREATE POLICY "Authenticated users can update age groups"
  ON public.age_groups
  FOR UPDATE
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can delete age groups"
  ON public.age_groups
  FOR DELETE
  TO authenticated
  USING (true);

-- Create activities table
CREATE TABLE public.activities (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  age_group_id UUID NOT NULL REFERENCES public.age_groups(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  description TEXT,
  activity_date DATE NOT NULL,
  start_time TIME NOT NULL,
  end_time TIME NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Enable RLS for activities
ALTER TABLE public.activities ENABLE ROW LEVEL SECURITY;

-- Allow everyone to read activities
CREATE POLICY "Anyone can view activities"
  ON public.activities
  FOR SELECT
  USING (true);

-- Only authenticated users can manage activities
CREATE POLICY "Authenticated users can insert activities"
  ON public.activities
  FOR INSERT
  TO authenticated
  WITH CHECK (true);

CREATE POLICY "Authenticated users can update activities"
  ON public.activities
  FOR UPDATE
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can delete activities"
  ON public.activities
  FOR DELETE
  TO authenticated
  USING (true);

-- Create index for faster queries
CREATE INDEX idx_activities_date ON public.activities(activity_date);
CREATE INDEX idx_activities_age_group ON public.activities(age_group_id);

-- ===== 20251119005020_09174039-2b9b-4ac5-948f-f9b7482c82ee.sql =====
-- Create function to update timestamps
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SET search_path = public;

-- Create storage bucket for announcement images
INSERT INTO storage.buckets (id, name, public)
VALUES ('announcements', 'announcements', true);

-- Create announcements table
CREATE TABLE public.announcements (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT,
  image_url TEXT,
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Enable RLS
ALTER TABLE public.announcements ENABLE ROW LEVEL SECURITY;

-- Create policies for announcements
CREATE POLICY "Anyone can view active announcements"
ON public.announcements
FOR SELECT
USING (is_active = true);

CREATE POLICY "Authenticated users can manage announcements"
ON public.announcements
FOR ALL
USING (auth.role() = 'authenticated');

-- Storage policies for announcement images
CREATE POLICY "Anyone can view announcement images"
ON storage.objects
FOR SELECT
USING (bucket_id = 'announcements');

CREATE POLICY "Authenticated users can upload announcement images"
ON storage.objects
FOR INSERT
WITH CHECK (bucket_id = 'announcements' AND auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can update announcement images"
ON storage.objects
FOR UPDATE
USING (bucket_id = 'announcements' AND auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can delete announcement images"
ON storage.objects
FOR DELETE
USING (bucket_id = 'announcements' AND auth.role() = 'authenticated');

-- Create trigger for updated_at
CREATE TRIGGER update_announcements_updated_at
BEFORE UPDATE ON public.announcements
FOR EACH ROW
EXECUTE FUNCTION public.update_updated_at_column();

-- ===== 20251119012911_f86af2d4-03d4-4ff2-9d9a-1384e138e1bd.sql =====
-- Create menu_items table
CREATE TABLE public.menu_items (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  title TEXT NOT NULL,
  url TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Enable RLS
ALTER TABLE public.menu_items ENABLE ROW LEVEL SECURITY;

-- Create policies
CREATE POLICY "Anyone can view active menu items" 
ON public.menu_items 
FOR SELECT 
USING (is_active = true);

CREATE POLICY "Authenticated users can manage menu items" 
ON public.menu_items 
FOR ALL 
USING (auth.role() = 'authenticated'::text);

-- Create trigger for automatic timestamp updates
CREATE TRIGGER update_menu_items_updated_at
BEFORE UPDATE ON public.menu_items
FOR EACH ROW
EXECUTE FUNCTION public.update_updated_at_column();

-- ===== 20251119025237_3c00b1af-eace-4322-91dd-72524cad8499.sql =====
-- Create enum for user roles
CREATE TYPE public.app_role AS ENUM ('gestor', 'recreador');

-- Create user_roles table
CREATE TABLE public.user_roles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
    role app_role NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL,
    UNIQUE (user_id, role)
);

-- Enable RLS
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;

-- Create security definer function to check user role
CREATE OR REPLACE FUNCTION public.has_role(_user_id UUID, _role app_role)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_roles
    WHERE user_id = _user_id
      AND role = _role
  )
$$;

-- Create function to get user role
CREATE OR REPLACE FUNCTION public.get_user_role(_user_id UUID)
RETURNS app_role
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT role
  FROM public.user_roles
  WHERE user_id = _user_id
  LIMIT 1
$$;

-- RLS Policies for user_roles
CREATE POLICY "Users can view their own role"
ON public.user_roles
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);

CREATE POLICY "Gestores can view all roles"
ON public.user_roles
FOR SELECT
TO authenticated
USING (public.has_role(auth.uid(), 'gestor'));

CREATE POLICY "Gestores can manage all roles"
ON public.user_roles
FOR ALL
TO authenticated
USING (public.has_role(auth.uid(), 'gestor'))
WITH CHECK (public.has_role(auth.uid(), 'gestor'));

-- ===== 20251119032201_9b9b6573-13fa-4bbc-8629-251de94f18b0.sql =====
-- Create storage bucket for logo
INSERT INTO storage.buckets (id, name, public)
VALUES ('logos', 'logos', true);

-- Create site_settings table to store logo configuration
CREATE TABLE public.site_settings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    logo_url TEXT,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL,
    updated_by UUID REFERENCES auth.users(id)
);

-- Enable RLS
ALTER TABLE public.site_settings ENABLE ROW LEVEL SECURITY;

-- Anyone can view site settings
CREATE POLICY "Anyone can view site settings"
ON public.site_settings
FOR SELECT
TO authenticated, anon
USING (true);

-- Only gestores can update site settings
CREATE POLICY "Gestores can update site settings"
ON public.site_settings
FOR ALL
TO authenticated
USING (public.has_role(auth.uid(), 'gestor'))
WITH CHECK (public.has_role(auth.uid(), 'gestor'));

-- Insert initial empty settings
INSERT INTO public.site_settings (id, logo_url) 
VALUES ('00000000-0000-0000-0000-000000000001', null);

-- Storage policies for logos bucket
CREATE POLICY "Anyone can view logos"
ON storage.objects
FOR SELECT
USING (bucket_id = 'logos');

CREATE POLICY "Gestores can upload logos"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'logos' AND
  public.has_role(auth.uid(), 'gestor')
);

CREATE POLICY "Gestores can update logos"
ON storage.objects
FOR UPDATE
TO authenticated
USING (
  bucket_id = 'logos' AND
  public.has_role(auth.uid(), 'gestor')
);

CREATE POLICY "Gestores can delete logos"
ON storage.objects
FOR DELETE
TO authenticated
USING (
  bucket_id = 'logos' AND
  public.has_role(auth.uid(), 'gestor')
);

-- ===== 20251119032923_d1b6c71d-87b3-42f1-841b-5aedf1bb71dc.sql =====
-- Add footer_text column to site_settings
ALTER TABLE public.site_settings 
ADD COLUMN footer_text TEXT DEFAULT 'Recreação Hotel © 2024. Todos os direitos reservados.';

-- ===== 20251119035746_0ceb408d-4ef5-4128-a6b5-81c8d1e69f1a.sql =====
-- Add site_name field to site_settings table
ALTER TABLE public.site_settings 
ADD COLUMN site_name TEXT DEFAULT 'Recreação Hotel';

-- ===== 20251124212415_3e8377f3-1422-4237-895a-6363521aaf90.sql =====
-- Create activity ratings table
CREATE TABLE public.activity_ratings (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  activity_id uuid NOT NULL REFERENCES public.activities(id) ON DELETE CASCADE,
  guest_name text NOT NULL,
  rating integer NOT NULL CHECK (rating >= 1 AND rating <= 5),
  comment text,
  created_at timestamp with time zone NOT NULL DEFAULT now()
);

-- Enable RLS
ALTER TABLE public.activity_ratings ENABLE ROW LEVEL SECURITY;

-- Anyone can view ratings
CREATE POLICY "Anyone can view ratings"
ON public.activity_ratings
FOR SELECT
USING (true);

-- Anyone can insert ratings (guest feedback)
CREATE POLICY "Anyone can insert ratings"
ON public.activity_ratings
FOR INSERT
WITH CHECK (true);

-- Authenticated users can delete ratings (admin cleanup)
CREATE POLICY "Authenticated users can delete ratings"
ON public.activity_ratings
FOR DELETE
USING (auth.role() = 'authenticated');

-- Create index for performance
CREATE INDEX idx_activity_ratings_activity_id ON public.activity_ratings(activity_id);
CREATE INDEX idx_activity_ratings_created_at ON public.activity_ratings(created_at DESC);

-- ===== 20251124214057_034b0fb0-0c90-4703-9b38-3bb2e52bdcbe.sql =====
-- Add room_number column to activity_ratings table
ALTER TABLE public.activity_ratings 
ADD COLUMN room_number text;

-- ===== 20251124224357_53caaedd-d3d0-426e-8070-d38fa7921def.sql =====
-- Create activity_templates table for activity catalog
CREATE TABLE public.activity_templates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL UNIQUE,
  description text,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);

-- Enable RLS
ALTER TABLE public.activity_templates ENABLE ROW LEVEL SECURITY;

-- Anyone can view activity templates
CREATE POLICY "Anyone can view activity templates" 
ON public.activity_templates
FOR SELECT 
USING (true);

-- Authenticated users can insert activity templates
CREATE POLICY "Authenticated users can insert activity templates" 
ON public.activity_templates
FOR INSERT 
WITH CHECK (auth.role() = 'authenticated');

-- Authenticated users can update activity templates
CREATE POLICY "Authenticated users can update activity templates" 
ON public.activity_templates
FOR UPDATE 
USING (auth.role() = 'authenticated');

-- Authenticated users can delete activity templates
CREATE POLICY "Authenticated users can delete activity templates" 
ON public.activity_templates
FOR DELETE 
USING (auth.role() = 'authenticated');

-- ===== 20251124230547_2437908c-8107-4e79-9755-1a6ca91590c5.sql =====
-- Add weather location fields to site_settings table
ALTER TABLE site_settings 
ADD COLUMN weather_latitude DECIMAL(10, 8),
ADD COLUMN weather_longitude DECIMAL(11, 8),
ADD COLUMN weather_city_name TEXT;

COMMENT ON COLUMN site_settings.weather_latitude IS 'Latitude for weather location';
COMMENT ON COLUMN site_settings.weather_longitude IS 'Longitude for weather location';
COMMENT ON COLUMN site_settings.weather_city_name IS 'City name for weather display';

-- ===== 20251124232246_8bdcd3f4-209c-4fc1-acef-0d404ad7c1c4.sql =====
-- Create guests table
CREATE TABLE public.guests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  room_number TEXT NOT NULL,
  pin_code TEXT NOT NULL,
  total_points INTEGER DEFAULT 0,
  current_level INTEGER DEFAULT 1,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
  UNIQUE(room_number, pin_code)
);

-- Create activity_checkins table
CREATE TABLE public.activity_checkins (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  guest_id UUID REFERENCES public.guests(id) ON DELETE CASCADE NOT NULL,
  activity_id UUID REFERENCES public.activities(id) ON DELETE CASCADE NOT NULL,
  checked_in_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
  points_earned INTEGER DEFAULT 10,
  UNIQUE(guest_id, activity_id)
);

-- Create ranking_periods table
CREATE TABLE public.ranking_periods (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  period_number INTEGER NOT NULL,
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT now()
);

-- Create ranking_winners table
CREATE TABLE public.ranking_winners (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  ranking_period_id UUID REFERENCES public.ranking_periods(id) ON DELETE CASCADE NOT NULL,
  guest_id UUID REFERENCES public.guests(id) ON DELETE SET NULL,
  guest_name TEXT NOT NULL,
  room_number TEXT NOT NULL,
  final_position INTEGER NOT NULL,
  total_points INTEGER NOT NULL,
  total_checkins INTEGER NOT NULL,
  prize_name TEXT NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT now()
);

-- Create levels table
CREATE TABLE public.levels (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  level_number INTEGER UNIQUE NOT NULL,
  name TEXT NOT NULL,
  min_points INTEGER NOT NULL,
  badge_emoji TEXT NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT now()
);

-- Create reset_config table
CREATE TABLE public.reset_config (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reset_day_1 INTEGER NOT NULL,
  reset_day_2 INTEGER NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT now()
);

-- Enable RLS
ALTER TABLE public.guests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.activity_checkins ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ranking_periods ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ranking_winners ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.levels ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reset_config ENABLE ROW LEVEL SECURITY;

-- RLS Policies for guests
CREATE POLICY "Anyone can register as guest" ON public.guests
  FOR INSERT WITH CHECK (true);

CREATE POLICY "Anyone can view guests" ON public.guests
  FOR SELECT USING (true);

CREATE POLICY "Guests can update own profile" ON public.guests
  FOR UPDATE USING (true);

CREATE POLICY "Admins can manage guests" ON public.guests
  FOR ALL USING (auth.role() = 'authenticated');

-- RLS Policies for activity_checkins
CREATE POLICY "Anyone can checkin" ON public.activity_checkins
  FOR INSERT WITH CHECK (true);

CREATE POLICY "Anyone can view checkins" ON public.activity_checkins
  FOR SELECT USING (true);

CREATE POLICY "Admins can manage checkins" ON public.activity_checkins
  FOR ALL USING (auth.role() = 'authenticated');

-- RLS Policies for ranking_periods
CREATE POLICY "Anyone can view ranking periods" ON public.ranking_periods
  FOR SELECT USING (true);

CREATE POLICY "Admins manage ranking periods" ON public.ranking_periods
  FOR ALL USING (auth.role() = 'authenticated');

-- RLS Policies for ranking_winners
CREATE POLICY "Anyone can view winners" ON public.ranking_winners
  FOR SELECT USING (true);

CREATE POLICY "Admins manage winners" ON public.ranking_winners
  FOR ALL USING (auth.role() = 'authenticated');

-- RLS Policies for levels
CREATE POLICY "Anyone can view levels" ON public.levels
  FOR SELECT USING (true);

CREATE POLICY "Admins manage levels" ON public.levels
  FOR ALL USING (auth.role() = 'authenticated');

-- RLS Policies for reset_config
CREATE POLICY "Anyone can view reset config" ON public.reset_config
  FOR SELECT USING (true);

CREATE POLICY "Admins manage reset config" ON public.reset_config
  FOR ALL USING (auth.role() = 'authenticated');

-- Function to update guest level
CREATE OR REPLACE FUNCTION public.update_guest_level()
RETURNS TRIGGER AS $$
DECLARE
  new_level INTEGER;
BEGIN
  SELECT level_number INTO new_level
  FROM public.levels
  WHERE min_points <= NEW.total_points
  ORDER BY min_points DESC
  LIMIT 1;
  
  IF new_level IS NOT NULL THEN
    NEW.current_level = new_level;
  END IF;
  
  NEW.updated_at = now();
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Trigger to update level on points change
CREATE TRIGGER update_level_on_points
  BEFORE UPDATE OF total_points ON public.guests
  FOR EACH ROW
  EXECUTE FUNCTION public.update_guest_level();

-- Function to add points on checkin
CREATE OR REPLACE FUNCTION public.add_points_on_checkin()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE public.guests
  SET total_points = total_points + NEW.points_earned
  WHERE id = NEW.guest_id;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Trigger to add points
CREATE TRIGGER add_points_trigger
  AFTER INSERT ON public.activity_checkins
  FOR EACH ROW
  EXECUTE FUNCTION public.add_points_on_checkin();

-- Insert initial levels data
INSERT INTO public.levels (level_number, name, min_points, badge_emoji) VALUES
  (1, 'Iniciante', 0, '🌱'),
  (2, 'Explorador', 50, '🔍'),
  (3, 'Aventureiro', 150, '🎒'),
  (4, 'Esportista', 300, '⚽'),
  (5, 'Atleta', 500, '🏃'),
  (6, 'Campeão', 750, '🏅'),
  (7, 'Mestre', 1000, '🎯'),
  (8, 'Lenda', 1500, '⭐'),
  (9, 'Super Star', 2000, '🌟'),
  (10, 'VIP Recreation', 3000, '👑');

-- Insert default reset config (Wednesdays=3 and Sundays=0)
INSERT INTO public.reset_config (reset_day_1, reset_day_2) VALUES (3, 0);

-- Create initial ranking period
INSERT INTO public.ranking_periods (period_number, start_date, end_date, is_active) 
VALUES (1, CURRENT_DATE, CURRENT_DATE + INTERVAL '7 days', true);

-- ===== 20251124233906_95a331aa-7156-404b-a602-1dc384772db7.sql =====
-- Add reset_time column to reset_config table
ALTER TABLE reset_config 
ADD COLUMN reset_time TIME DEFAULT '00:00:00';

-- ===== 20251125150200_4158692d-3f6d-4a11-bdfd-3c47a826624d.sql =====
-- Create table for push notification subscriptions
CREATE TABLE public.push_subscriptions (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  guest_id UUID REFERENCES public.guests(id) ON DELETE CASCADE,
  endpoint TEXT NOT NULL,
  p256dh TEXT NOT NULL,
  auth TEXT NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  UNIQUE(guest_id, endpoint)
);

-- Enable RLS
ALTER TABLE public.push_subscriptions ENABLE ROW LEVEL SECURITY;

-- Policies for push subscriptions
CREATE POLICY "Users can insert their own subscriptions"
  ON public.push_subscriptions
  FOR INSERT
  WITH CHECK (true);

CREATE POLICY "Users can view their own subscriptions"
  ON public.push_subscriptions
  FOR SELECT
  USING (true);

CREATE POLICY "Users can delete their own subscriptions"
  ON public.push_subscriptions
  FOR DELETE
  USING (true);

-- Add trigger for updated_at
CREATE TRIGGER update_push_subscriptions_updated_at
  BEFORE UPDATE ON public.push_subscriptions
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- Create table for notification preferences
CREATE TABLE public.notification_preferences (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  guest_id UUID NOT NULL REFERENCES public.guests(id) ON DELETE CASCADE,
  notify_before_activity BOOLEAN DEFAULT true,
  minutes_before INTEGER DEFAULT 15,
  notify_new_activities BOOLEAN DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  UNIQUE(guest_id)
);

-- Enable RLS
ALTER TABLE public.notification_preferences ENABLE ROW LEVEL SECURITY;

-- Policies for notification preferences
CREATE POLICY "Guests can view their own preferences"
  ON public.notification_preferences
  FOR SELECT
  USING (true);

CREATE POLICY "Guests can insert their own preferences"
  ON public.notification_preferences
  FOR INSERT
  WITH CHECK (true);

CREATE POLICY "Guests can update their own preferences"
  ON public.notification_preferences
  FOR UPDATE
  USING (true);

-- Add trigger for updated_at
CREATE TRIGGER update_notification_preferences_updated_at
  BEFORE UPDATE ON public.notification_preferences
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

-- ===== 20251128210118_6dd1e78b-a042-46e6-8c0f-25b8f224201d.sql =====
-- Add splash screen configuration fields to site_settings
ALTER TABLE public.site_settings 
ADD COLUMN splash_title TEXT DEFAULT 'Recreação Hotel',
ADD COLUMN splash_subtitle TEXT DEFAULT 'Sua programação de atividades',
ADD COLUMN splash_duration INTEGER DEFAULT 2000,
ADD COLUMN splash_gradient_from TEXT DEFAULT '192 92% 60%',
ADD COLUMN splash_gradient_via TEXT DEFAULT '280 80% 65%',
ADD COLUMN splash_gradient_to TEXT DEFAULT '340 85% 70%';

-- ===== 20251128220439_2adb1a00-f0ab-4f53-b23f-83c91d0c8746.sql =====
-- Add icon and animation type fields to site_settings
ALTER TABLE public.site_settings
ADD COLUMN IF NOT EXISTS splash_icon TEXT DEFAULT 'Waves',
ADD COLUMN IF NOT EXISTS splash_animation_type TEXT DEFAULT 'scale';

-- ===== 20251219205609_65390380-e848-41b1-aa50-03eb4d011af2.sql =====
-- Add pdf_settings column to site_settings table
ALTER TABLE public.site_settings 
ADD COLUMN pdf_settings JSONB DEFAULT NULL;

-- ===== 20251219211454_efc16393-2930-4568-b8e2-ca3170c3d86a.sql =====
-- Add is_master column to activities table
ALTER TABLE public.activities ADD COLUMN is_master boolean NOT NULL DEFAULT false;

-- ===== 20251219212502_16d907be-647e-4b3a-9ae3-31f7320a9c58.sql =====
-- Add is_active column to age_groups table
ALTER TABLE public.age_groups ADD COLUMN is_active boolean NOT NULL DEFAULT true;

-- ===== 20251219214929_987eb31b-58dc-4ddc-bbdc-064a4a415bce.sql =====
-- Create table for tracking site visits
CREATE TABLE public.site_visits (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  session_id TEXT NOT NULL,
  page_path TEXT NOT NULL,
  user_agent TEXT,
  referrer TEXT,
  guest_id UUID REFERENCES public.guests(id) ON DELETE SET NULL,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Create index for faster queries
CREATE INDEX idx_site_visits_created_at ON public.site_visits(created_at);
CREATE INDEX idx_site_visits_session_id ON public.site_visits(session_id);
CREATE INDEX idx_site_visits_page_path ON public.site_visits(page_path);

-- Enable Row Level Security
ALTER TABLE public.site_visits ENABLE ROW LEVEL SECURITY;

-- Allow anyone to insert visits (for anonymous tracking)
CREATE POLICY "Anyone can insert visits" 
ON public.site_visits 
FOR INSERT 
WITH CHECK (true);

-- Allow authenticated users to view visits (for admin stats)
CREATE POLICY "Authenticated users can view visits" 
ON public.site_visits 
FOR SELECT 
USING (auth.role() = 'authenticated');

-- Allow authenticated users to delete visits (for cleanup)
CREATE POLICY "Authenticated users can delete visits" 
ON public.site_visits 
FOR DELETE 
USING (auth.role() = 'authenticated');

-- ===== 20251225161337_901a9318-26f4-4a5a-9baa-dc3aba6a98e0.sql =====
-- Add PWA icon URL column to site_settings
ALTER TABLE public.site_settings 
ADD COLUMN IF NOT EXISTS pwa_icon_url text;

-- ===== 20251225161403_f0cc945a-5bdf-4bbc-a017-a38147c2664d.sql =====
-- Create storage bucket for PWA icons
INSERT INTO storage.buckets (id, name, public) 
VALUES ('pwa-icons', 'pwa-icons', true)
ON CONFLICT (id) DO NOTHING;

-- Create storage policy for PWA icons - anyone can view
CREATE POLICY "PWA icons are publicly accessible"
ON storage.objects FOR SELECT
USING (bucket_id = 'pwa-icons');

-- Create storage policy for PWA icons - authenticated users can upload
CREATE POLICY "Authenticated users can upload PWA icons"
ON storage.objects FOR INSERT
WITH CHECK (bucket_id = 'pwa-icons' AND auth.role() = 'authenticated');

-- Create storage policy for PWA icons - authenticated users can update
CREATE POLICY "Authenticated users can update PWA icons"
ON storage.objects FOR UPDATE
USING (bucket_id = 'pwa-icons' AND auth.role() = 'authenticated');

-- Create storage policy for PWA icons - authenticated users can delete
CREATE POLICY "Authenticated users can delete PWA icons"
ON storage.objects FOR DELETE
USING (bucket_id = 'pwa-icons' AND auth.role() = 'authenticated');

-- ===== 20251227193434_be78414f-6d55-4108-a461-61a79144520c.sql =====
-- Adicionar campos para botão opcional nos anúncios
ALTER TABLE public.announcements 
ADD COLUMN button_text text DEFAULT NULL,
ADD COLUMN button_url text DEFAULT NULL;

-- ===== 20260105211511_2dc5be55-a3f4-4e27-b624-cdfe8ce7d533.sql =====
-- Create junction table for age groups and recreadores (staff)
CREATE TABLE public.age_group_recreadores (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  age_group_id uuid NOT NULL REFERENCES public.age_groups(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  recreador_name text NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  UNIQUE(age_group_id, user_id)
);

-- Enable RLS
ALTER TABLE public.age_group_recreadores ENABLE ROW LEVEL SECURITY;

-- Anyone can view (needed for PDF generation)
CREATE POLICY "Anyone can view age group recreadores"
ON public.age_group_recreadores
FOR SELECT
USING (true);

-- Authenticated users can manage
CREATE POLICY "Authenticated users can manage age group recreadores"
ON public.age_group_recreadores
FOR ALL
USING (auth.role() = 'authenticated')
WITH CHECK (auth.role() = 'authenticated');

-- ===== 20260116192533_5374cc45-2376-43af-9773-202e4917ece7.sql =====
-- Create totem_config table for lobby TV settings
CREATE TABLE public.totem_config (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  is_active BOOLEAN NOT NULL DEFAULT true,
  slides_config JSONB NOT NULL DEFAULT '[
    {"type": "schedule", "order": 1, "duration": 15, "active": true},
    {"type": "ranking", "order": 2, "duration": 10, "active": true},
    {"type": "announcements", "order": 3, "duration": 12, "active": true},
    {"type": "weather", "order": 4, "duration": 8, "active": true},
    {"type": "qrcode", "order": 5, "duration": 10, "active": true}
  ]'::jsonb,
  theme TEXT NOT NULL DEFAULT 'dark',
  qr_code_url TEXT,
  refresh_interval INTEGER NOT NULL DEFAULT 5,
  access_key TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Enable RLS
ALTER TABLE public.totem_config ENABLE ROW LEVEL SECURITY;

-- Allow public read for totem display
CREATE POLICY "Anyone can read totem config" 
ON public.totem_config 
FOR SELECT 
USING (true);

-- Only gestor can update totem config
CREATE POLICY "Gestores can manage totem config" 
ON public.totem_config 
FOR ALL 
USING (public.has_role(auth.uid(), 'gestor'));

-- Insert default config
INSERT INTO public.totem_config (id) VALUES (gen_random_uuid());

-- Add trigger for updated_at
CREATE TRIGGER update_totem_config_updated_at
BEFORE UPDATE ON public.totem_config
FOR EACH ROW
EXECUTE FUNCTION public.update_updated_at_column();

-- ===== 20260117124354_97f34356-1f13-4d43-903d-4bab8fc6de6f.sql =====
-- Add resolution column to totem_config
ALTER TABLE public.totem_config 
ADD COLUMN resolution TEXT DEFAULT '1920x1080';

-- ===== 20260118161533_f53a8dd1-bd3a-45fc-904d-ed0cf48a6dc3.sql =====
-- Add guest_id and points_earned columns to activity_ratings
ALTER TABLE public.activity_ratings 
ADD COLUMN guest_id uuid REFERENCES public.guests(id);

ALTER TABLE public.activity_ratings 
ADD COLUMN points_earned integer DEFAULT 5;

-- Create function to add points on rating
CREATE OR REPLACE FUNCTION public.add_points_on_rating()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.guest_id IS NOT NULL THEN
    UPDATE public.guests 
    SET total_points = total_points + COALESCE(NEW.points_earned, 5)
    WHERE id = NEW.guest_id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- Create trigger to automatically add points when rating is inserted
CREATE TRIGGER add_rating_points_trigger
AFTER INSERT ON public.activity_ratings
FOR EACH ROW EXECUTE FUNCTION public.add_points_on_rating();

-- ===== 20260118170354_21e2280d-c6c9-433c-b630-b61fd2c1fbc9.sql =====
-- Add unique constraint: one rating per guest per activity
CREATE UNIQUE INDEX idx_unique_guest_activity_rating 
ON public.activity_ratings (guest_id, activity_id) 
WHERE guest_id IS NOT NULL;

-- ===== 20260119160732_8b0869a2-0bb8-4378-98a5-07a61312505c.sql =====
-- Create an admin-only function to detach ratings from guests (preserve historical ratings)
CREATE OR REPLACE FUNCTION public.admin_detach_activity_ratings_guest_ids()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
BEGIN
  -- Only allow authenticated gestores
  IF auth.role() <> 'authenticated' THEN
    RAISE EXCEPTION 'not authorized';
  END IF;

  IF NOT public.has_role(auth.uid(), 'gestor'::public.app_role) THEN
    RAISE EXCEPTION 'not authorized';
  END IF;

  UPDATE public.activity_ratings
  SET guest_id = NULL
  WHERE guest_id IS NOT NULL;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_detach_activity_ratings_guest_ids() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.admin_detach_activity_ratings_guest_ids() TO authenticated;


-- ===== 20260206175148_bfdc80ef-1cd3-40c9-a98d-8fb34c95f199.sql =====
-- Create guest_spins table (tracks spins earned by guests)
CREATE TABLE public.guest_spins (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  guest_id UUID NOT NULL REFERENCES public.guests(id) ON DELETE CASCADE,
  source TEXT NOT NULL CHECK (source IN ('checkin', 'rating', 'daily')),
  used BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  used_at TIMESTAMP WITH TIME ZONE
);

-- Create spin_results table (tracks results of spins)
CREATE TABLE public.spin_results (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  guest_id UUID NOT NULL REFERENCES public.guests(id) ON DELETE CASCADE,
  spin_id UUID NOT NULL REFERENCES public.guest_spins(id) ON DELETE CASCADE,
  result_type TEXT NOT NULL CHECK (result_type IN ('points', 'minigame', 'nothing')),
  points_won INTEGER DEFAULT 0,
  minigame_type TEXT CHECK (minigame_type IN ('memory', 'quiz', 'words') OR minigame_type IS NULL),
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Create minigame_results table (tracks mini-game results)
CREATE TABLE public.minigame_results (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  guest_id UUID NOT NULL REFERENCES public.guests(id) ON DELETE CASCADE,
  game_type TEXT NOT NULL CHECK (game_type IN ('memory', 'quiz', 'words')),
  score INTEGER NOT NULL DEFAULT 0,
  points_earned INTEGER NOT NULL DEFAULT 0,
  completed_in_ms INTEGER,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Enable RLS on all tables
ALTER TABLE public.guest_spins ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.spin_results ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.minigame_results ENABLE ROW LEVEL SECURITY;

-- RLS Policies for guest_spins
CREATE POLICY "Guests can view their own spins"
  ON public.guest_spins FOR SELECT
  USING (true);

CREATE POLICY "Anyone can insert spins"
  ON public.guest_spins FOR INSERT
  WITH CHECK (true);

CREATE POLICY "Guests can update their own spins"
  ON public.guest_spins FOR UPDATE
  USING (true);

-- RLS Policies for spin_results
CREATE POLICY "Guests can view their own spin results"
  ON public.spin_results FOR SELECT
  USING (true);

CREATE POLICY "Anyone can insert spin results"
  ON public.spin_results FOR INSERT
  WITH CHECK (true);

-- RLS Policies for minigame_results
CREATE POLICY "Guests can view their own minigame results"
  ON public.minigame_results FOR SELECT
  USING (true);

CREATE POLICY "Anyone can insert minigame results"
  ON public.minigame_results FOR INSERT
  WITH CHECK (true);

-- Create indexes for better performance
CREATE INDEX idx_guest_spins_guest_id ON public.guest_spins(guest_id);
CREATE INDEX idx_guest_spins_used ON public.guest_spins(used);
CREATE INDEX idx_spin_results_guest_id ON public.spin_results(guest_id);
CREATE INDEX idx_minigame_results_guest_id ON public.minigame_results(guest_id);

-- ===== 20260206221829_cc60a13a-8be4-4251-b017-fca796b1031d.sql =====

-- Create quiz_questions table
CREATE TABLE public.quiz_questions (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  question TEXT NOT NULL,
  option_a TEXT NOT NULL,
  option_b TEXT NOT NULL,
  option_c TEXT NOT NULL,
  option_d TEXT NOT NULL,
  correct_option TEXT NOT NULL CHECK (correct_option IN ('a', 'b', 'c', 'd')),
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Enable RLS
ALTER TABLE public.quiz_questions ENABLE ROW LEVEL SECURITY;

-- Anyone can view active questions (for the game)
CREATE POLICY "Anyone can view active quiz questions"
ON public.quiz_questions
FOR SELECT
USING (is_active = true);

-- Authenticated users (gestores) can manage all questions
CREATE POLICY "Authenticated users can manage quiz questions"
ON public.quiz_questions
FOR ALL
USING (auth.role() = 'authenticated')
WITH CHECK (auth.role() = 'authenticated');


-- ===== 20260212144111_721f3d36-300d-438d-b5f5-f1d46fec3b89.sql =====

-- Add phone column to guests
ALTER TABLE public.guests ADD COLUMN IF NOT EXISTS phone text;

-- Create whatsapp_config table
CREATE TABLE public.whatsapp_config (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  instance_url text NOT NULL,
  api_key text NOT NULL,
  instance_name text NOT NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.whatsapp_config ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone can view whatsapp config" ON public.whatsapp_config
  FOR SELECT USING (true);

CREATE POLICY "Gestores can manage whatsapp config" ON public.whatsapp_config
  FOR ALL USING (has_role(auth.uid(), 'gestor'::app_role))
  WITH CHECK (has_role(auth.uid(), 'gestor'::app_role));

CREATE TRIGGER update_whatsapp_config_updated_at
  BEFORE UPDATE ON public.whatsapp_config
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- Create whatsapp_reminders table
CREATE TABLE public.whatsapp_reminders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  guest_id uuid NOT NULL REFERENCES public.guests(id) ON DELETE CASCADE,
  activity_id uuid NOT NULL REFERENCES public.activities(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending',
  sent_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(guest_id, activity_id)
);

ALTER TABLE public.whatsapp_reminders ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone can insert reminders" ON public.whatsapp_reminders
  FOR INSERT WITH CHECK (true);

CREATE POLICY "Anyone can view reminders" ON public.whatsapp_reminders
  FOR SELECT USING (true);

CREATE POLICY "Anyone can update reminders" ON public.whatsapp_reminders
  FOR UPDATE USING (true);

CREATE POLICY "Authenticated users can delete reminders" ON public.whatsapp_reminders
  FOR DELETE USING (auth.role() = 'authenticated'::text);


-- ===== 20260220121755_d24e7575-1b63-4a3f-87a9-327d47517e09.sql =====

-- Create leads table to preserve guest contact info after deletion
CREATE TABLE public.leads (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  guest_name text NOT NULL,
  room_number text NOT NULL,
  phone text,
  total_points integer DEFAULT 0,
  total_checkins integer DEFAULT 0,
  total_ratings integer DEFAULT 0,
  source_guest_id uuid,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  imported_at timestamp with time zone NOT NULL DEFAULT now()
);

-- Enable RLS
ALTER TABLE public.leads ENABLE ROW LEVEL SECURITY;

-- Only authenticated users (gestores/recreadores) can view/manage leads
CREATE POLICY "Authenticated users can view leads"
  ON public.leads FOR SELECT
  USING (auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can insert leads"
  ON public.leads FOR INSERT
  WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can update leads"
  ON public.leads FOR UPDATE
  USING (auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can delete leads"
  ON public.leads FOR DELETE
  USING (auth.role() = 'authenticated');


-- ===== 20260220122254_7f40de9f-ece4-49ec-a4e5-6bed3b459591.sql =====

-- Create admin login history table
CREATE TABLE public.admin_login_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  user_email text NOT NULL,
  user_role text,
  ip_address text,
  user_agent text,
  browser text,
  os text,
  device_type text,
  created_at timestamp with time zone NOT NULL DEFAULT now()
);

-- Enable RLS
ALTER TABLE public.admin_login_history ENABLE ROW LEVEL SECURITY;

-- Only gestores can view login history
CREATE POLICY "Gestores can view login history"
  ON public.admin_login_history FOR SELECT
  USING (has_role(auth.uid(), 'gestor'::app_role));

-- Authenticated users can insert their own login
CREATE POLICY "Authenticated users can insert login history"
  ON public.admin_login_history FOR INSERT
  WITH CHECK (auth.uid() = user_id);

-- Gestores can delete login history
CREATE POLICY "Gestores can delete login history"
  ON public.admin_login_history FOR DELETE
  USING (has_role(auth.uid(), 'gestor'::app_role));


-- ===== 20260906122252_17874c36-d3a1-4e38-b2d3-d629d0ae4793.sql =====
CREATE TABLE public.totem_alerts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  message text,
  alert_type text NOT NULL DEFAULT 'info' CHECK (alert_type IN ('info', 'warning', 'success', 'danger')),
  duration_seconds integer NOT NULL DEFAULT 10 CHECK (duration_seconds > 0 AND duration_seconds <= 300),
  play_sound boolean NOT NULL DEFAULT false,
  is_active boolean NOT NULL DEFAULT false,
  expires_at timestamp with time zone,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.totem_alerts TO authenticated;
GRANT ALL ON public.totem_alerts TO service_role;
GRANT SELECT ON public.totem_alerts TO anon;

ALTER TABLE public.totem_alerts ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated users can manage totem alerts"
  ON public.totem_alerts
  FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

CREATE POLICY "Totem can read active alerts"
  ON public.totem_alerts
  FOR SELECT
  TO anon
  USING (is_active = true AND (expires_at IS NULL OR expires_at > now()));

CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE TRIGGER update_totem_alerts_updated_at
  BEFORE UPDATE ON public.totem_alerts
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

ALTER PUBLICATION supabase_realtime ADD TABLE public.totem_alerts;
-- =====================================================================
-- Alerta de avaliação baixa no WhatsApp do gestor
-- Quando uma avaliação com nota <= limite é registrada, o banco envia
-- uma mensagem pela Evolution API para cada número cadastrado.
-- =====================================================================

create extension if not exists pg_net;

-- 1) Segurança: a configuração do WhatsApp (com a API Key) só pode ser lida por gestores
drop policy if exists "Anyone can view whatsapp config" on public.whatsapp_config;
drop policy if exists "Gestores can view whatsapp config" on public.whatsapp_config;
create policy "Gestores can view whatsapp config" on public.whatsapp_config
  for select using (public.has_role(auth.uid(), 'gestor'::app_role));

-- 2) Configuração do alerta (fica junto da configuração do WhatsApp)
alter table public.whatsapp_config
  add column if not exists rating_alert_enabled boolean not null default true,
  add column if not exists rating_alert_threshold integer not null default 2
    check (rating_alert_threshold between 1 and 4);

-- 3) Números que recebem o alerta
create table if not exists public.rating_alert_recipients (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

alter table public.rating_alert_recipients enable row level security;

drop policy if exists "Gestores manage rating alert recipients" on public.rating_alert_recipients;
create policy "Gestores manage rating alert recipients" on public.rating_alert_recipients
  for all using (public.has_role(auth.uid(), 'gestor'::app_role))
  with check (public.has_role(auth.uid(), 'gestor'::app_role));

-- 4) Registro de quando o alerta foi disparado
alter table public.activity_ratings
  add column if not exists alert_sent_at timestamptz;

-- 5) Função que monta e envia a mensagem
create or replace function public.notify_low_rating()
returns trigger
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  cfg record;
  act record;
  rcp record;
  msg text;
  digits text;
  sent integer := 0;
  has_cfg boolean := false;
  has_act boolean := false;
begin
  for cfg in
    select * from public.whatsapp_config
    where is_active = true
    order by updated_at desc
    limit 1
  loop
    has_cfg := true;
  end loop;

  if not has_cfg or not cfg.rating_alert_enabled or new.rating > cfg.rating_alert_threshold then
    return new;
  end if;

  for act in
    select a.name, a.activity_date, a.start_time, g.name as age_group
    from public.activities a
    left join public.age_groups g on g.id = a.age_group_id
    where a.id = new.activity_id
  loop
    has_act := true;
  end loop;

  if not has_act then
    return new;
  end if;

  msg := '⚠️ *Avaliação baixa na recreação*' || E'\n\n'
      || '*Atividade:* ' || coalesce(act.name, '—')
      || coalesce(' (' || act.age_group || ')', '') || E'\n'
      || '*Quando:* ' || coalesce(to_char(act.activity_date, 'DD/MM'), '—')
      || coalesce(' às ' || to_char(act.start_time, 'HH24:MI'), '') || E'\n'
      || '*Nota:* ' || repeat('⭐', new.rating) || ' (' || new.rating || ' de 5)' || E'\n'
      || '*Hóspede:* ' || coalesce(new.guest_name, '—')
      || coalesce(', apto ' || nullif(new.room_number, ''), '') || E'\n'
      || '*Comentário:* ' || coalesce(nullif(trim(new.comment), ''), '(sem comentário)') || E'\n\n'
      || 'Procure o hóspede antes do check-out 🙏';

  for rcp in
    select * from public.rating_alert_recipients where is_active = true
  loop
    digits := regexp_replace(rcp.phone, '\D', '', 'g');
    if length(digits) in (10, 11) then
      digits := '55' || digits;
    end if;
    continue when length(digits) < 12;

    perform net.http_post(
      url := rtrim(cfg.instance_url, '/') || '/message/sendText/' || cfg.instance_name,
      headers := jsonb_build_object('Content-Type', 'application/json', 'apikey', cfg.api_key),
      body := jsonb_build_object('number', digits, 'text', msg)
    );
    sent := sent + 1;
  end loop;

  if sent > 0 then
    update public.activity_ratings set alert_sent_at = now() where id = new.id;
  end if;

  return new;
exception when others then
  -- O alerta nunca pode impedir o hóspede de avaliar
  raise warning 'notify_low_rating falhou: %', sqlerrm;
  return new;
end;
$$;

revoke all on function public.notify_low_rating() from public, anon, authenticated;

drop trigger if exists trg_notify_low_rating on public.activity_ratings;
create trigger trg_notify_low_rating
  after insert on public.activity_ratings
  for each row execute function public.notify_low_rating();
-- =====================================================================
-- Hóspedes sincronizados do TOTVS PMS
-- Recebe só o mínimo: apto, titular, adultos, crianças, entrada, saída e status.
-- Os dados são apagados automaticamente 1 dia após a saída (LGPD).
-- =====================================================================

create table if not exists public.pms_stays (
  id uuid primary key default gen_random_uuid(),
  reservation_code text not null,
  uh text not null,
  guest_name text not null,
  surname text not null,
  adults integer not null default 0,
  children integer not null default 0,
  guests_listed integer not null default 0,
  arrival_date timestamptz,
  departure_date timestamptz,
  status text,
  synced_at timestamptz not null default now(),
  unique (reservation_code, uh)
);

create index if not exists pms_stays_uh_idx on public.pms_stays (uh);

alter table public.pms_stays enable row level security;

drop policy if exists "Equipe le hospedes do PMS" on public.pms_stays;
create policy "Equipe le hospedes do PMS" on public.pms_stays
  for select using (
    public.has_role(auth.uid(), 'gestor'::app_role)
    or public.has_role(auth.uid(), 'recreador'::app_role)
  );

create table if not exists public.pms_sync_log (
  id uuid primary key default gen_random_uuid(),
  synced_at timestamptz not null default now(),
  rooms integer not null default 0,
  guests integer not null default 0,
  removed integer not null default 0,
  source text
);

alter table public.pms_sync_log enable row level security;

drop policy if exists "Equipe le log do PMS" on public.pms_sync_log;
create policy "Equipe le log do PMS" on public.pms_sync_log
  for select using (
    public.has_role(auth.uid(), 'gestor'::app_role)
    or public.has_role(auth.uid(), 'recreador'::app_role)
  );
-- =====================================================================
-- Login do hóspede por apartamento + sobrenome (dados do TOTVS)
-- Não diferencia maiúsculas, minúsculas nem acentos.
-- =====================================================================

alter table public.guests add column if not exists pms_stay_key text;
create unique index if not exists guests_pms_stay_key_idx
  on public.guests (pms_stay_key) where pms_stay_key is not null;

-- Deixa o texto sem acento, minúsculo e só com letras
create or replace function public.normalize_name(t text)
returns text
language sql
immutable
as $$
  select trim(regexp_replace(
    lower(translate(coalesce(t, ''),
      'ÁÀÂÃÄÅÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑÝáàâãäåéèêëíìîïóòôõöúùûüçñýÿ',
      'AAAAAAEEEEIIIIOOOOOUUUUCNYaaaaaaeeeeiiiiooooouuuucnyy')),
    '[^a-z]+', ' ', 'g'))
$$;

create or replace function public.guest_login_pms(p_uh text, p_surname text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  st record;
  g record;
  wanted text[];
  name_words text[];
  w text;
  ok boolean;
  found_stay boolean := false;
  found_guest boolean := false;
  short_name text;
  new_pin text;
  tries integer := 0;
begin
  -- palavras do sobrenome digitado, sem "de/da/do/dos/das/e"
  wanted := array(
    select x from unnest(string_to_array(public.normalize_name(p_surname), ' ')) as x
    where length(x) > 1 and x not in ('de', 'da', 'do', 'dos', 'das', 'e')
  );
  if coalesce(array_length(wanted, 1), 0) = 0 then
    return null;
  end if;

  for st in
    select * from public.pms_stays
    where ltrim(trim(uh), '0') = ltrim(trim(p_uh), '0')
      and (departure_date is null or departure_date > now() - interval '12 hours')
    order by arrival_date desc
  loop
    -- compara com os sobrenomes do titular (todas as palavras menos o primeiro nome)
    name_words := (string_to_array(public.normalize_name(st.guest_name), ' '))[2:];
    ok := true;
    foreach w in array wanted loop
      if not (w = any(name_words)) then
        ok := false;
      end if;
    end loop;
    if ok then
      found_stay := true;
      exit;
    end if;
  end loop;

  if not found_stay then
    return null;
  end if;

  -- já existe hóspede ligado a esta reserva?
  for g in
    select * from public.guests where pms_stay_key = st.reservation_code || '|' || st.uh
  loop
    found_guest := true;
  end loop;

  if found_guest then
    return to_jsonb(g) - 'pin_code';
  end if;

  -- cria o hóspede: primeiro nome + último sobrenome (é o que aparece no ranking)
  short_name := initcap(split_part(trim(st.guest_name), ' ', 1));
  if array_length(string_to_array(trim(st.guest_name), ' '), 1) > 1 then
    short_name := short_name || ' ' || initcap(
      (string_to_array(trim(st.guest_name), ' '))[array_length(string_to_array(trim(st.guest_name), ' '), 1)]
    );
  end if;

  loop
    tries := tries + 1;
    new_pin := lpad((floor(random() * 10000))::int::text, 4, '0');
    begin
      for g in
        insert into public.guests (name, room_number, pin_code, total_points, pms_stay_key)
        values (short_name, st.uh, new_pin, 50, st.reservation_code || '|' || st.uh)
        returning *
      loop
        found_guest := true;
      end loop;
      exit;
    exception when unique_violation then
      if tries >= 20 then
        raise;
      end if;
    end;
  end loop;

  return (to_jsonb(g) - 'pin_code') || jsonb_build_object('is_new', true);
end;
$$;

revoke all on function public.guest_login_pms(text, text) from public;
grant execute on function public.guest_login_pms(text, text) to anon, authenticated;
-- Datas da estadia do hóspede logado (para a mensagem de boas-vindas e o "último dia")
create or replace function public.guest_stay_info(p_guest_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'uh', s.uh,
    'arrival_date', s.arrival_date,
    'departure_date', s.departure_date
  )
  from public.guests g
  join public.pms_stays s on g.pms_stay_key = s.reservation_code || '|' || s.uh
  where g.id = p_guest_id
  limit 1
$$;

revoke all on function public.guest_stay_info(uuid) from public;
grant execute on function public.guest_stay_info(uuid) to anon, authenticated;
-- =====================================================================
-- Relatório da Recreação no WhatsApp do gestor
-- Enviado nos dias/horário configurados no painel, para os mesmos
-- números do alerta de avaliação baixa.
-- =====================================================================

create extension if not exists pg_cron;
create extension if not exists pg_net;

-- 1) Configuração (junto da configuração do WhatsApp)
alter table public.whatsapp_config
  add column if not exists report_enabled boolean not null default true,
  add column if not exists report_days integer[] not null default '{1,3,5}',
  add column if not exists report_hour integer not null default 8
    check (report_hour between 0 and 23),
  add column if not exists report_last_sent_at timestamptz;

-- 2) Resumo diário da ocupação (só números, sem nomes) para histórico
create table if not exists public.pms_daily_snapshot (
  day date primary key,
  rooms integer not null default 0,
  adults integer not null default 0,
  children integer not null default 0,
  rooms_with_kids integer not null default 0,
  captured_at timestamptz not null default now()
);

alter table public.pms_daily_snapshot enable row level security;

drop policy if exists "Equipe le resumo diario" on public.pms_daily_snapshot;
create policy "Equipe le resumo diario" on public.pms_daily_snapshot
  for select using (
    public.has_role(auth.uid(), 'gestor'::app_role)
    or public.has_role(auth.uid(), 'recreador'::app_role)
  );

-- Cada sincronização do TOTVS atualiza o resumo do dia
create or replace function public.capture_pms_snapshot()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.pms_daily_snapshot (day, rooms, adults, children, rooms_with_kids, captured_at)
  values (
    (now() at time zone 'America/Sao_Paulo')::date,
    (select count(*) from public.pms_stays),
    (select coalesce(sum(adults), 0) from public.pms_stays),
    (select coalesce(sum(children), 0) from public.pms_stays),
    (select count(*) from public.pms_stays where children > 0),
    now()
  )
  on conflict (day) do update set
    rooms = excluded.rooms,
    adults = excluded.adults,
    children = excluded.children,
    rooms_with_kids = excluded.rooms_with_kids,
    captured_at = excluded.captured_at;
  return new;
end;
$$;

drop trigger if exists trg_capture_pms_snapshot on public.pms_sync_log;
create trigger trg_capture_pms_snapshot
  after insert on public.pms_sync_log
  for each row execute function public.capture_pms_snapshot();

-- 3) Monta o texto do relatório
create or replace function public.build_recreation_report()
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  today date := (now() at time zone 'America/Sao_Paulo')::date;
  since timestamptz;
  since_label text;
  dias text[] := array['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];
  v_rooms integer;
  v_adults integer;
  v_children integer;
  v_kids_rooms integer;
  v_arrivals integer;
  v_departures integer;
  v_app_rooms integer;
  v_ratings integer;
  v_avg numeric;
  v_threshold integer;
  v_today_acts integer;
  v_first_act time;
  r record;
  low_lines text := '';
  low_count integer := 0;
  best text;
  most text;
  leader text;
  msg text;
begin
  since := coalesce(
    (select max(report_last_sent_at) from public.whatsapp_config),
    now() - interval '2 days'
  );
  since_label := 'desde ' || dias[extract(dow from (since at time zone 'America/Sao_Paulo'))::int + 1];
  v_threshold := coalesce((select max(rating_alert_threshold) from public.whatsapp_config where is_active), 2);

  v_rooms := (select count(*) from public.pms_stays);
  v_adults := (select coalesce(sum(adults), 0) from public.pms_stays);
  v_children := (select coalesce(sum(children), 0) from public.pms_stays);
  v_kids_rooms := (select count(*) from public.pms_stays where children > 0);
  v_arrivals := (select count(*) from public.pms_stays
                 where (arrival_date at time zone 'America/Sao_Paulo')::date = today);
  v_departures := (select count(*) from public.pms_stays
                   where (departure_date at time zone 'America/Sao_Paulo')::date = today);
  v_app_rooms := (select count(*) from public.pms_stays s
                  where exists (select 1 from public.guests g
                                where g.pms_stay_key = s.reservation_code || '|' || s.uh));

  v_ratings := (select count(*) from public.activity_ratings where created_at >= since);
  v_avg := (select round(avg(rating)::numeric, 1) from public.activity_ratings where created_at >= since);

  low_count := (select count(*) from public.activity_ratings
                 where created_at >= since and rating <= v_threshold);
  for r in
    select a.name, a.activity_date, a.start_time, count(*) as qtd
    from public.activity_ratings ar
    join public.activities a on a.id = ar.activity_id
    where ar.created_at >= since and ar.rating <= v_threshold
    group by a.name, a.activity_date, a.start_time
    order by count(*) desc, a.activity_date, a.start_time
    limit 3
  loop
    low_lines := low_lines || case when low_lines = '' then '' else ', ' end
      || r.name || ' ' || dias[extract(dow from r.activity_date)::int + 1]
      || ' ' || to_char(r.start_time, 'FMHH24"h"MI')
      || case when r.qtd > 1 then ' (' || r.qtd || 'x)' else '' end;
  end loop;
  low_lines := replace(low_lines, 'h00', 'h');

  best := (select a.name || ' (⭐ ' || replace(round(avg(ar.rating)::numeric, 1)::text, '.', ',') || ')'
           from public.activity_ratings ar join public.activities a on a.id = ar.activity_id
           where ar.created_at >= since
           group by a.name having count(*) >= 2
           order by avg(ar.rating) desc, count(*) desc limit 1);

  most := (select a.name || ' (' || count(*) || ')'
           from public.activity_ratings ar join public.activities a on a.id = ar.activity_id
           where ar.created_at >= since
           group by a.name order by count(*) desc limit 1);

  leader := (select split_part(trim(name), ' ', 1)
                    || case when position(' ' in trim(name)) > 0
                            then ' ' || left(split_part(trim(name), ' ', array_length(string_to_array(trim(name), ' '), 1)), 1) || '.'
                            else '' end
                    || ', apto ' || room_number || ' (' || coalesce(total_points, 0) || ' pts)'
             from public.guests
             order by total_points desc nulls last, updated_at desc limit 1);

  v_today_acts := (select count(*) from public.activities where activity_date = today);
  v_first_act := (select min(start_time) from public.activities where activity_date = today);

  msg := '📊 *Relatório da Recreação — ' || dias[extract(dow from today)::int + 1]
      || ', ' || to_char(today, 'DD/MM') || '*' || E'\n\n'
      || '🏨 *Hotel agora*' || E'\n'
      || '• ' || v_rooms || ' aptos ocupados' || E'\n'
      || '• ' || v_adults || ' adultos · ' || v_children || ' crianças' || E'\n'
      || '• ' || v_kids_rooms || ' aptos com crianças' || E'\n'
      || '• ⬆️ ' || v_arrivals || case when v_arrivals = 1 then ' chegada' else ' chegadas' end || ' hoje · ⬇️ '
      || v_departures || case when v_departures = 1 then ' saída' else ' saídas' end || ' hoje' || E'\n\n'
      || '📱 *Uso do app* (' || since_label || ')' || E'\n'
      || '• ' || v_app_rooms || ' famílias entraram no app'
      || case when v_rooms > 0 then ' (' || round(100.0 * v_app_rooms / v_rooms) || '% dos aptos)' else '' end || E'\n'
      || '• ' || v_ratings || ' avaliações'
      || case when v_avg is not null then ' · média ⭐ ' || replace(v_avg::text, '.', ',') else '' end || E'\n'
      || case when low_count > 0
              then '• ⚠️ ' || low_count || ' avaliaç' || case when low_count = 1 then 'ão baixa' else 'ões baixas' end
                   || ' (' || low_lines  || ')' || E'\n'
              else '• ✅ Nenhuma avaliação baixa' || E'\n' end
      || E'\n' || '🏆 *Destaques*' || E'\n'
      || '• Mais bem avaliada: ' || coalesce(best, '—') || E'\n'
      || '• Mais avaliações: ' || coalesce(most, '—') || E'\n'
      || '• Líder do ranking: ' || coalesce(leader, '—') || E'\n\n'
      || '📅 *Hoje na programação:* ' || v_today_acts || ' atividade' || case when v_today_acts = 1 then '' else 's' end
      || coalesce(', a primeira às ' || replace(to_char(v_first_act, 'FMHH24"h"MI'), 'h00', 'h'), '');

  return msg;
end;
$$;

-- 4) Envia o relatório (automático nos dias/horário configurados, ou forçado pelo painel)
create or replace function public.send_recreation_report(p_force boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  cfg record;
  has_cfg boolean := false;
  rcp record;
  local_now timestamp := now() at time zone 'America/Sao_Paulo';
  msg text;
  digits text;
  sent integer := 0;
begin
  if p_force and not public.has_role(auth.uid(), 'gestor'::app_role) then
    raise exception 'Apenas gestores podem enviar o relatório manualmente';
  end if;

  for cfg in
    select * from public.whatsapp_config where is_active = true order by updated_at desc limit 1
  loop
    has_cfg := true;
  end loop;

  if not has_cfg then
    return jsonb_build_object('sent', 0, 'reason', 'WhatsApp não configurado');
  end if;

  if not p_force then
    if not cfg.report_enabled
       or not (extract(dow from local_now)::int = any(cfg.report_days))
       or extract(hour from local_now)::int <> cfg.report_hour
       or (cfg.report_last_sent_at is not null
           and (cfg.report_last_sent_at at time zone 'America/Sao_Paulo')::date = local_now::date) then
      return jsonb_build_object('sent', 0, 'reason', 'fora do dia/horário');
    end if;
  end if;

  msg := public.build_recreation_report();

  for rcp in
    select * from public.rating_alert_recipients where is_active = true
  loop
    digits := regexp_replace(rcp.phone, '\D', '', 'g');
    if length(digits) in (10, 11) then
      digits := '55' || digits;
    end if;
    continue when length(digits) < 12;

    perform net.http_post(
      url := rtrim(cfg.instance_url, '/') || '/message/sendText/' || cfg.instance_name,
      headers := jsonb_build_object('Content-Type', 'application/json', 'apikey', cfg.api_key),
      body := jsonb_build_object('number', digits, 'text', msg)
    );
    sent := sent + 1;
  end loop;

  -- só o envio automático marca a data (o "Enviar agora" do painel não atrapalha o agendado)
  if sent > 0 and not p_force then
    update public.whatsapp_config set report_last_sent_at = now() where id = cfg.id;
  end if;

  return jsonb_build_object('sent', sent);
end;
$$;

-- Pré-visualização pelo painel (só gestor)
create or replace function public.preview_recreation_report()
returns text
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.has_role(auth.uid(), 'gestor'::app_role) then
    raise exception 'Apenas gestores';
  end if;
  return public.build_recreation_report();
end;
$$;

revoke all on function public.build_recreation_report() from public, anon, authenticated;
revoke all on function public.send_recreation_report(boolean) from public, anon;
grant execute on function public.send_recreation_report(boolean) to authenticated;
revoke all on function public.preview_recreation_report() from public, anon;
grant execute on function public.preview_recreation_report() to authenticated;

-- 5) Agendamento: confere de hora em hora (a função decide se é dia/hora de enviar)
select cron.unschedule(jobid) from cron.job where jobname = 'relatorio-recreacao';
select cron.schedule('relatorio-recreacao', '0 * * * *', $$ select public.send_recreation_report(false) $$);
-- =====================================================================
-- Bichinho da Fazenda: cada apartamento adota um animal virtual que
-- cresce conforme a família participa da recreação.
-- O crescimento (XP) é calculado no servidor a partir do que já existe:
-- check-ins em atividades, avaliações e jogos.
-- =====================================================================

create table if not exists public.guest_pets (
  id uuid primary key default gen_random_uuid(),
  guest_id uuid not null unique references public.guests(id) on delete cascade,
  species text not null check (species in ('pintinho', 'potrinho', 'leitaozinho', 'bezerrinho')),
  name text not null check (char_length(name) between 1 and 20),
  created_at timestamptz not null default now()
);

alter table public.guest_pets enable row level security;

-- leitura liberada (nome e espécie do bichinho, sem dados pessoais) para o app e o totem
drop policy if exists "Todos veem os bichinhos" on public.guest_pets;
create policy "Todos veem os bichinhos" on public.guest_pets for select using (true);

drop policy if exists "Gestores gerenciam bichinhos" on public.guest_pets;
create policy "Gestores gerenciam bichinhos" on public.guest_pets
  for all using (public.has_role(auth.uid(), 'gestor'::app_role))
  with check (public.has_role(auth.uid(), 'gestor'::app_role));

-- Progresso do bichinho
create or replace function public.get_pet(p_guest_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  p record;
  has_pet boolean := false;
  n_checkins integer;
  n_ratings integer;
  n_games integer;
  xp integer;
begin
  for p in select * from public.guest_pets where guest_id = p_guest_id loop
    has_pet := true;
  end loop;

  if not has_pet then
    return null;
  end if;

  n_checkins := (select count(*) from public.activity_checkins where guest_id = p_guest_id);
  n_ratings := (select count(*) from public.activity_ratings where guest_id = p_guest_id);
  n_games := (select count(*) from public.minigame_results where guest_id = p_guest_id);
  xp := n_checkins * 15 + n_ratings * 10 + n_games * 5;

  return jsonb_build_object(
    'id', p.id,
    'species', p.species,
    'name', p.name,
    'created_at', p.created_at,
    'xp', xp,
    'checkins', n_checkins,
    'ratings', n_ratings,
    'games', n_games
  );
end;
$$;

-- Adoção (uma por apartamento/hóspede)
create or replace function public.adopt_pet(p_guest_id uuid, p_species text, p_name text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  clean_name text := left(trim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g')), 20);
begin
  if not exists (select 1 from public.guests where id = p_guest_id) then
    raise exception 'Hóspede não encontrado';
  end if;
  if clean_name = '' then
    raise exception 'Dê um nome ao bichinho';
  end if;

  insert into public.guest_pets (guest_id, species, name)
  values (p_guest_id, p_species, clean_name)
  on conflict (guest_id) do nothing;

  return public.get_pet(p_guest_id);
end;
$$;

revoke all on function public.get_pet(uuid) from public;
grant execute on function public.get_pet(uuid) to anon, authenticated;
revoke all on function public.adopt_pet(uuid, text, text) from public;
grant execute on function public.adopt_pet(uuid, text, text) to anon, authenticated;

-- ===== 20261010200000_estatisticas_historico.sql =====
-- Estatísticas: guarda o histórico de check-ins e cadastros que o reset do ranking apaga,
-- e calcula os números no banco (horário de Brasília, sem o limite de 1000 linhas).

-- 1) Arquivo de check-ins e de cadastros apagados pelo reset
CREATE TABLE IF NOT EXISTS public.checkins_archive (
  id uuid PRIMARY KEY,
  activity_id uuid,
  guest_id uuid,
  checked_in_at timestamptz NOT NULL,
  archived_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_checkins_archive_checked_in_at ON public.checkins_archive (checked_in_at);
ALTER TABLE public.checkins_archive ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Gestores leem arquivo de check-ins" ON public.checkins_archive;
CREATE POLICY "Gestores leem arquivo de check-ins" ON public.checkins_archive
  FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'gestor'::app_role));

CREATE TABLE IF NOT EXISTS public.guests_archive (
  id uuid PRIMARY KEY,
  created_at timestamptz NOT NULL,
  archived_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_guests_archive_created_at ON public.guests_archive (created_at);
ALTER TABLE public.guests_archive ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Gestores leem arquivo de cadastros" ON public.guests_archive;
CREATE POLICY "Gestores leem arquivo de cadastros" ON public.guests_archive
  FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'gestor'::app_role));

-- Só arquiva o que o reset automático apaga (roda como service_role).
-- Exclusões manuais feitas no painel (ex.: check-in lançado errado) não entram no histórico.
CREATE OR REPLACE FUNCTION public.archive_deleted_checkin()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF coalesce(auth.role(), '') = 'service_role' THEN
    INSERT INTO public.checkins_archive (id, activity_id, guest_id, checked_in_at)
    VALUES (OLD.id, OLD.activity_id, OLD.guest_id, OLD.checked_in_at)
    ON CONFLICT (id) DO NOTHING;
  END IF;
  RETURN OLD;
END $$;

DROP TRIGGER IF EXISTS trg_archive_deleted_checkin ON public.activity_checkins;
CREATE TRIGGER trg_archive_deleted_checkin
  BEFORE DELETE ON public.activity_checkins
  FOR EACH ROW EXECUTE FUNCTION public.archive_deleted_checkin();

CREATE OR REPLACE FUNCTION public.archive_deleted_guest()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF coalesce(auth.role(), '') = 'service_role' THEN
    INSERT INTO public.guests_archive (id, created_at)
    VALUES (OLD.id, OLD.created_at)
    ON CONFLICT (id) DO NOTHING;
  END IF;
  RETURN OLD;
END $$;

DROP TRIGGER IF EXISTS trg_archive_deleted_guest ON public.guests;
CREATE TRIGGER trg_archive_deleted_guest
  BEFORE DELETE ON public.guests
  FOR EACH ROW EXECUTE FUNCTION public.archive_deleted_guest();

-- 2) Visões com o período atual + histórico
CREATE OR REPLACE VIEW public.all_checkins WITH (security_invoker = true) AS
  SELECT id, activity_id, guest_id, checked_in_at, false AS archived FROM public.activity_checkins
  UNION ALL
  SELECT id, activity_id, guest_id, checked_in_at, true AS archived FROM public.checkins_archive;

CREATE OR REPLACE VIEW public.all_guest_signups WITH (security_invoker = true) AS
  SELECT id, created_at FROM public.guests
  UNION ALL
  SELECT id, created_at FROM public.guests_archive;

GRANT SELECT ON public.all_checkins, public.all_guest_signups TO authenticated;

-- 3) Números por dia (horário de Brasília)
CREATE OR REPLACE FUNCTION public.admin_daily_stats(p_from date, p_to date)
RETURNS TABLE (day date, visits bigint, visitors bigint, checkins bigint, ratings bigint, signups bigint)
LANGUAGE sql STABLE SET search_path = public AS $$
  WITH b AS (
    SELECT (p_from::timestamp AT TIME ZONE 'America/Sao_Paulo') AS t0,
           ((p_to + 1)::timestamp AT TIME ZONE 'America/Sao_Paulo') AS t1
  ),
  d AS (SELECT generate_series(p_from, p_to, interval '1 day')::date AS day),
  v AS (
    SELECT (s.created_at AT TIME ZONE 'America/Sao_Paulo')::date AS day,
           count(*) AS visits, count(DISTINCT s.session_id) AS visitors
    FROM public.site_visits s, b WHERE s.created_at >= b.t0 AND s.created_at < b.t1 GROUP BY 1
  ),
  c AS (
    SELECT (x.checked_in_at AT TIME ZONE 'America/Sao_Paulo')::date AS day, count(*) AS n
    FROM public.all_checkins x, b WHERE x.checked_in_at >= b.t0 AND x.checked_in_at < b.t1 GROUP BY 1
  ),
  r AS (
    SELECT (x.created_at AT TIME ZONE 'America/Sao_Paulo')::date AS day, count(*) AS n
    FROM public.activity_ratings x, b WHERE x.created_at >= b.t0 AND x.created_at < b.t1 GROUP BY 1
  ),
  g AS (
    SELECT (x.created_at AT TIME ZONE 'America/Sao_Paulo')::date AS day, count(*) AS n
    FROM public.all_guest_signups x, b WHERE x.created_at >= b.t0 AND x.created_at < b.t1 GROUP BY 1
  )
  SELECT d.day,
         coalesce(v.visits, 0), coalesce(v.visitors, 0),
         coalesce(c.n, 0), coalesce(r.n, 0), coalesce(g.n, 0)
  FROM d
  LEFT JOIN v ON v.day = d.day
  LEFT JOIN c ON c.day = d.day
  LEFT JOIN r ON r.day = d.day
  LEFT JOIN g ON g.day = d.day
  ORDER BY d.day;
$$;

-- Visitas por dia da semana e hora (horário de Brasília)
CREATE OR REPLACE FUNCTION public.admin_visit_hours(p_from timestamptz, p_to timestamptz)
RETURNS TABLE (dow int, hour int, visits bigint)
LANGUAGE sql STABLE SET search_path = public AS $$
  SELECT extract(dow FROM created_at AT TIME ZONE 'America/Sao_Paulo')::int,
         extract(hour FROM created_at AT TIME ZONE 'America/Sao_Paulo')::int,
         count(*)
  FROM public.site_visits
  WHERE created_at >= p_from AND created_at < p_to
  GROUP BY 1, 2;
$$;

-- Total de visitas e visitantes únicos num intervalo
CREATE OR REPLACE FUNCTION public.admin_visit_totals(p_from timestamptz, p_to timestamptz)
RETURNS TABLE (visits bigint, visitors bigint)
LANGUAGE sql STABLE SET search_path = public AS $$
  SELECT count(*), count(DISTINCT session_id)
  FROM public.site_visits
  WHERE created_at >= p_from AND created_at < p_to;
$$;

-- Páginas mais visitadas num intervalo
CREATE OR REPLACE FUNCTION public.admin_top_pages(p_from timestamptz, p_to timestamptz, p_limit int DEFAULT 6)
RETURNS TABLE (page_path text, visits bigint)
LANGUAGE sql STABLE SET search_path = public AS $$
  SELECT page_path, count(*)
  FROM public.site_visits
  WHERE created_at >= p_from AND created_at < p_to
  GROUP BY 1 ORDER BY 2 DESC LIMIT p_limit;
$$;

GRANT EXECUTE ON FUNCTION public.admin_daily_stats(date, date) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_visit_hours(timestamptz, timestamptz) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_visit_totals(timestamptz, timestamptz) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_top_pages(timestamptz, timestamptz, int) TO authenticated;

-- Check-ins e avaliações por atividade (agrupa as repetições da mesma atividade pelo nome)
CREATE OR REPLACE FUNCTION public.admin_activity_stats(p_from timestamptz DEFAULT NULL, p_to timestamptz DEFAULT NULL)
RETURNS TABLE (name text, age_group_id uuid, checkins bigint, ratings bigint, rating_sum bigint, fives bigint, lows bigint)
LANGUAGE sql STABLE SET search_path = public AS $$
  WITH c AS (
    SELECT a.name, a.age_group_id, count(*) AS n
    FROM public.all_checkins x JOIN public.activities a ON a.id = x.activity_id
    WHERE (p_from IS NULL OR x.checked_in_at >= p_from) AND (p_to IS NULL OR x.checked_in_at < p_to)
    GROUP BY 1, 2
  ),
  r AS (
    SELECT a.name, a.age_group_id, count(*) AS n, sum(x.rating)::bigint AS s,
           count(*) FILTER (WHERE x.rating = 5) AS fives,
           count(*) FILTER (WHERE x.rating <= 2) AS lows
    FROM public.activity_ratings x JOIN public.activities a ON a.id = x.activity_id
    WHERE (p_from IS NULL OR x.created_at >= p_from) AND (p_to IS NULL OR x.created_at < p_to)
    GROUP BY 1, 2
  )
  SELECT coalesce(c.name, r.name), coalesce(c.age_group_id, r.age_group_id),
         coalesce(c.n, 0), coalesce(r.n, 0), coalesce(r.s, 0), coalesce(r.fives, 0), coalesce(r.lows, 0)
  FROM c FULL JOIN r ON r.name = c.name AND r.age_group_id = c.age_group_id;
$$;

-- Por faixa etária: check-ins, hóspedes únicos e avaliações
CREATE OR REPLACE FUNCTION public.admin_age_group_stats(p_from timestamptz DEFAULT NULL, p_to timestamptz DEFAULT NULL)
RETURNS TABLE (age_group_id uuid, checkins bigint, guests bigint, ratings bigint, rating_sum bigint)
LANGUAGE sql STABLE SET search_path = public AS $$
  WITH c AS (
    SELECT a.age_group_id, count(*) AS n, count(DISTINCT x.guest_id) AS g
    FROM public.all_checkins x JOIN public.activities a ON a.id = x.activity_id
    WHERE (p_from IS NULL OR x.checked_in_at >= p_from) AND (p_to IS NULL OR x.checked_in_at < p_to)
    GROUP BY 1
  ),
  r AS (
    SELECT a.age_group_id, count(*) AS n, sum(x.rating)::bigint AS s
    FROM public.activity_ratings x JOIN public.activities a ON a.id = x.activity_id
    WHERE (p_from IS NULL OR x.created_at >= p_from) AND (p_to IS NULL OR x.created_at < p_to)
    GROUP BY 1
  )
  SELECT g.id, coalesce(c.n, 0), coalesce(c.g, 0), coalesce(r.n, 0), coalesce(r.s, 0)
  FROM public.age_groups g
  LEFT JOIN c ON c.age_group_id = g.id
  LEFT JOIN r ON r.age_group_id = g.id;
$$;

-- Períodos do ranking já encerrados: cadastros (leads salvos no reset), pontos e check-ins
CREATE OR REPLACE FUNCTION public.admin_period_stats(p_limit int DEFAULT 5)
RETURNS TABLE (period_number int, start_date date, end_date date, participants bigint, points bigint, checkins bigint)
LANGUAGE sql STABLE SET search_path = public AS $$
  WITH p AS (
    SELECT rp.period_number, rp.start_date, rp.end_date, rp.is_active, rp.created_at AS t0,
           lead(rp.created_at) OVER (ORDER BY rp.period_number) AS t1
    FROM public.ranking_periods rp
  )
  SELECT p.period_number, p.start_date, (p.t1 AT TIME ZONE 'America/Sao_Paulo')::date,
         (SELECT count(*) FROM public.leads l WHERE l.created_at > p.t0 AND l.created_at <= p.t1),
         (SELECT coalesce(sum(l.total_points), 0)::bigint FROM public.leads l WHERE l.created_at > p.t0 AND l.created_at <= p.t1),
         (SELECT count(*) FROM public.all_checkins x WHERE x.checked_in_at >= p.t0 AND x.checked_in_at < p.t1)
  FROM p
  WHERE NOT coalesce(p.is_active, false) AND p.t1 IS NOT NULL
  ORDER BY p.period_number DESC
  LIMIT p_limit;
$$;

GRANT EXECUTE ON FUNCTION public.admin_activity_stats(timestamptz, timestamptz) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_age_group_stats(timestamptz, timestamptz) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_period_stats(int) TO authenticated;

-- ===== 20261010220000_consumo_hospede.sql =====
-- Consumo do hóspede (relatório "Saldo das Contas" do TOTVS, enviado pelo script do Tampermonkey).
-- Só valores de consumo por apartamento; sem nomes. O hóspede vê apenas o da própria reserva.

CREATE TABLE IF NOT EXISTS public.pms_consumption (
  reservation_code text NOT NULL,
  uh text NOT NULL,
  account_type text,
  status text,
  arrival_date date,
  departure_date date,
  diaria numeric(12,2) NOT NULL DEFAULT 0,
  restaurante numeric(12,2) NOT NULL DEFAULT 0,
  bares numeric(12,2) NOT NULL DEFAULT 0,
  banquete numeric(12,2) NOT NULL DEFAULT 0,
  eventos numeric(12,2) NOT NULL DEFAULT 0,
  lavanderia numeric(12,2) NOT NULL DEFAULT 0,
  telefonia numeric(12,2) NOT NULL DEFAULT 0,
  diversos numeric(12,2) NOT NULL DEFAULT 0,
  taxas numeric(12,2) NOT NULL DEFAULT 0,
  iss numeric(12,2) NOT NULL DEFAULT 0,
  creditos numeric(12,2) NOT NULL DEFAULT 0,
  saldo numeric(12,2) NOT NULL DEFAULT 0,
  report_date date NOT NULL,
  synced_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (reservation_code, uh)
);

ALTER TABLE public.pms_consumption ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Gestores leem consumo" ON public.pms_consumption;
CREATE POLICY "Gestores leem consumo" ON public.pms_consumption
  FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'gestor'::app_role));

-- Consumo do hóspede logado (sem diária, créditos ou saldo).
-- No relatório os débitos vêm negativos; mostramos o valor positivo (estorno maior que o consumo vira 0).
-- Liga pela reserva + apto; o código do relatório pode vir com sufixo (ex.: ABC123-00001).
CREATE OR REPLACE FUNCTION public.guest_consumption(p_guest_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  st record;
  c record;
  found_stay boolean := false;
  found_c boolean := false;
  n_accounts integer;
BEGIN
  FOR st IN
    SELECT s.reservation_code, s.uh
    FROM public.guests g
    JOIN public.pms_stays s ON g.pms_stay_key = s.reservation_code || '|' || s.uh
    WHERE g.id = p_guest_id
    LIMIT 1
  LOOP
    found_stay := true;
  END LOOP;
  IF NOT found_stay THEN
    RETURN NULL;
  END IF;

  FOR c IN
    SELECT * FROM public.pms_consumption x
    WHERE ltrim(trim(x.uh), '0') = ltrim(trim(st.uh), '0')
      AND coalesce(x.account_type, 'Hóspede') ILIKE 'h%spede'
      AND (
        upper(split_part(x.reservation_code, '-', 1)) = upper(split_part(st.reservation_code, '-', 1))
        OR upper(x.reservation_code) LIKE upper(st.reservation_code) || '%'
        OR upper(st.reservation_code) LIKE upper(x.reservation_code) || '%'
      )
    ORDER BY x.synced_at DESC
    LIMIT 1
  LOOP
    found_c := true;
  END LOOP;

  -- Se o código não bater, usa a conta do apto quando houver só uma conta de hóspede nele
  IF NOT found_c THEN
    n_accounts := (
      SELECT count(*) FROM public.pms_consumption x
      WHERE ltrim(trim(x.uh), '0') = ltrim(trim(st.uh), '0')
        AND coalesce(x.account_type, 'Hóspede') ILIKE 'h%spede'
    );
    IF n_accounts = 1 THEN
      FOR c IN
        SELECT * FROM public.pms_consumption x
        WHERE ltrim(trim(x.uh), '0') = ltrim(trim(st.uh), '0')
          AND coalesce(x.account_type, 'Hóspede') ILIKE 'h%spede'
      LOOP
        found_c := true;
      END LOOP;
    END IF;
  END IF;

  IF NOT found_c THEN
    RETURN jsonb_build_object('available', false);
  END IF;

  RETURN jsonb_build_object(
    'available', true,
    'restaurante', greatest(-c.restaurante, 0),
    'bares', greatest(-c.bares, 0),
    'banquete', greatest(-c.banquete, 0),
    'eventos', greatest(-c.eventos, 0),
    'lavanderia', greatest(-c.lavanderia, 0),
    'telefonia', greatest(-c.telefonia, 0),
    'diversos', greatest(-c.diversos, 0),
    'taxas', greatest(-c.taxas, 0),
    'iss', greatest(-c.iss, 0),
    'total', greatest(-c.restaurante, 0) + greatest(-c.bares, 0) + greatest(-c.banquete, 0) + greatest(-c.eventos, 0) + greatest(-c.lavanderia, 0)
             + greatest(-c.telefonia, 0) + greatest(-c.diversos, 0) + greatest(-c.taxas, 0) + greatest(-c.iss, 0),
    'synced_at', c.synced_at
  );
END $$;

REVOKE ALL ON FUNCTION public.guest_consumption(uuid) FROM public;
GRANT EXECUTE ON FUNCTION public.guest_consumption(uuid) TO anon, authenticated;

-- ===== 20261011100000_hospedes_na_casa.sql =====
-- Hóspedes na Casa: todos os hóspedes de cada apto (vindos do relatório do TOTVS).
-- Guarda só nome, sobrenome, idade e telefone (para sugerir nos lembretes). Sem nascimento nem e-mail.

CREATE TABLE IF NOT EXISTS public.pms_stay_guests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reservation_code text NOT NULL,
  uh text NOT NULL,
  first_name text NOT NULL DEFAULT '',
  surname text NOT NULL DEFAULT '',
  age integer,
  phone text,
  synced_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_pms_stay_guests_stay ON public.pms_stay_guests (reservation_code, uh);

ALTER TABLE public.pms_stay_guests ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Gestores leem hóspedes do PMS" ON public.pms_stay_guests;
CREATE POLICY "Gestores leem hóspedes do PMS" ON public.pms_stay_guests
  FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'gestor'::app_role));

-- Login do hóspede: apto + sobrenome do titular OU de qualquer pessoa do apto
CREATE OR REPLACE FUNCTION public.guest_login_pms(p_uh text, p_surname text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  st record;
  g record;
  sg record;
  wanted text[];
  name_words text[];
  w text;
  ok boolean;
  found_stay boolean := false;
  found_guest boolean := false;
  short_name text;
  new_pin text;
  tries integer := 0;
BEGIN
  wanted := array(
    SELECT x FROM unnest(string_to_array(public.normalize_name(p_surname), ' ')) AS x
    WHERE length(x) > 1 AND x NOT IN ('de', 'da', 'do', 'dos', 'das', 'e')
  );
  IF coalesce(array_length(wanted, 1), 0) = 0 THEN
    RETURN NULL;
  END IF;

  FOR st IN
    SELECT * FROM public.pms_stays
    WHERE ltrim(trim(uh), '0') = ltrim(trim(p_uh), '0')
      AND (departure_date IS NULL OR departure_date > now() - interval '12 hours')
    ORDER BY arrival_date DESC
  LOOP
    -- 1) sobrenomes do titular (todas as palavras menos o primeiro nome)
    name_words := (string_to_array(public.normalize_name(st.guest_name), ' '))[2:];
    ok := true;
    FOREACH w IN ARRAY wanted LOOP
      IF NOT (w = ANY(name_words)) THEN
        ok := false;
      END IF;
    END LOOP;

    -- 2) sobrenome de qualquer outra pessoa do apto
    IF NOT ok THEN
      FOR sg IN
        SELECT surname FROM public.pms_stay_guests
        WHERE reservation_code = st.reservation_code AND uh = st.uh
      LOOP
        name_words := string_to_array(public.normalize_name(sg.surname), ' ');
        ok := true;
        FOREACH w IN ARRAY wanted LOOP
          IF NOT (w = ANY(name_words)) THEN
            ok := false;
          END IF;
        END LOOP;
        EXIT WHEN ok;
      END LOOP;
    END IF;

    IF ok THEN
      found_stay := true;
      EXIT;
    END IF;
  END LOOP;

  IF NOT found_stay THEN
    RETURN NULL;
  END IF;

  -- já existe hóspede ligado a esta reserva? (a família usa a mesma conta)
  FOR g IN
    SELECT * FROM public.guests WHERE pms_stay_key = st.reservation_code || '|' || st.uh
  LOOP
    found_guest := true;
  END LOOP;

  IF found_guest THEN
    RETURN to_jsonb(g) - 'pin_code';
  END IF;

  -- cria o hóspede: primeiro nome + último sobrenome do titular (é o que aparece no ranking)
  short_name := initcap(split_part(trim(st.guest_name), ' ', 1));
  IF array_length(string_to_array(trim(st.guest_name), ' '), 1) > 1 THEN
    short_name := short_name || ' ' || initcap(
      (string_to_array(trim(st.guest_name), ' '))[array_length(string_to_array(trim(st.guest_name), ' '), 1)]
    );
  END IF;

  LOOP
    tries := tries + 1;
    new_pin := lpad((floor(random() * 10000))::int::text, 4, '0');
    BEGIN
      FOR g IN
        INSERT INTO public.guests (name, room_number, pin_code, total_points, pms_stay_key)
        VALUES (short_name, st.uh, new_pin, 50, st.reservation_code || '|' || st.uh)
        RETURNING *
      LOOP
        found_guest := true;
      END LOOP;
      EXIT;
    EXCEPTION WHEN unique_violation THEN
      IF tries >= 20 THEN
        RAISE;
      END IF;
    END;
  END LOOP;

  RETURN (to_jsonb(g) - 'pin_code') || jsonb_build_object('is_new', true);
END;
$$;

REVOKE ALL ON FUNCTION public.guest_login_pms(text, text) FROM public;
GRANT EXECUTE ON FUNCTION public.guest_login_pms(text, text) TO anon, authenticated;

-- Telefones da reserva para sugerir nos lembretes, sempre mascarados: "Bruno · (21) •••••-3514"
CREATE OR REPLACE FUNCTION public.guest_pms_phones(p_guest_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  st record;
  sg record;
  digits text;
  local_digits text;
  out jsonb := '[]'::jsonb;
  seen text[] := '{}';
BEGIN
  FOR st IN
    SELECT s.reservation_code, s.uh
    FROM public.guests g
    JOIN public.pms_stays s ON g.pms_stay_key = s.reservation_code || '|' || s.uh
    WHERE g.id = p_guest_id
    LIMIT 1
  LOOP
    FOR sg IN
      SELECT id, first_name, phone, age FROM public.pms_stay_guests
      WHERE reservation_code = st.reservation_code AND uh = st.uh AND coalesce(phone, '') <> ''
      ORDER BY coalesce(age, 99) DESC
    LOOP
      digits := regexp_replace(sg.phone, '\D', '', 'g');
      IF length(digits) < 10 OR digits = ANY(seen) THEN
        CONTINUE;
      END IF;
      seen := seen || digits;
      local_digits := CASE WHEN length(digits) >= 12 AND left(digits, 2) = '55' THEN substr(digits, 3) ELSE digits END;
      out := out || jsonb_build_object(
        'id', sg.id,
        'label', initcap(split_part(sg.first_name, ' ', 1)) || ' · (' || left(local_digits, 2) || ') •••••-' || right(local_digits, 4)
      );
    END LOOP;
  END LOOP;
  RETURN out;
END;
$$;

REVOKE ALL ON FUNCTION public.guest_pms_phones(uuid) FROM public;
GRANT EXECUTE ON FUNCTION public.guest_pms_phones(uuid) TO anon, authenticated;

-- O hóspede escolhe um dos telefones sugeridos; o número completo nunca vai para o navegador
CREATE OR REPLACE FUNCTION public.guest_use_pms_phone(p_guest_id uuid, p_stay_guest_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  sg record;
  digits text;
  done boolean := false;
BEGIN
  FOR sg IN
    SELECT p.phone
    FROM public.guests g
    JOIN public.pms_stay_guests p ON g.pms_stay_key = p.reservation_code || '|' || p.uh
    WHERE g.id = p_guest_id AND p.id = p_stay_guest_id
    LIMIT 1
  LOOP
    digits := regexp_replace(coalesce(sg.phone, ''), '\D', '', 'g');
    IF length(digits) IN (10, 11) THEN
      digits := '55' || digits;
    END IF;
    IF length(digits) >= 12 THEN
      UPDATE public.guests SET phone = digits WHERE id = p_guest_id;
      done := true;
    END IF;
  END LOOP;
  RETURN done;
END;
$$;

REVOKE ALL ON FUNCTION public.guest_use_pms_phone(uuid, uuid) FROM public;
GRANT EXECUTE ON FUNCTION public.guest_use_pms_phone(uuid, uuid) TO anon, authenticated;

-- Religa hóspedes já cadastrados quando o código da reserva muda de formato
-- (ex.: "ABC123" no método antigo e "ABC123-00001" no Hóspedes na Casa), sem perder pontos.
CREATE OR REPLACE FUNCTION public.pms_relink_guests()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  n integer;
BEGIN
  UPDATE public.guests g
  SET pms_stay_key = s.reservation_code || '|' || s.uh
  FROM public.pms_stays s
  WHERE g.pms_stay_key IS NOT NULL
    AND g.pms_stay_key <> s.reservation_code || '|' || s.uh
    AND ltrim(split_part(g.pms_stay_key, '|', 2), '0') = ltrim(s.uh, '0')
    AND upper(split_part(split_part(g.pms_stay_key, '|', 1), '-', 1)) = upper(split_part(s.reservation_code, '-', 1))
    AND NOT EXISTS (SELECT 1 FROM public.guests g2 WHERE g2.pms_stay_key = s.reservation_code || '|' || s.uh);
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END;
$$;

REVOKE ALL ON FUNCTION public.pms_relink_guests() FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.pms_relink_guests() TO service_role;

-- ===== 20261011120000_telefone_titular.sql =====
-- Lembretes: sugerir só o telefone do hóspede principal (titular) da reserva.
ALTER TABLE public.pms_stay_guests ADD COLUMN IF NOT EXISTS is_main boolean NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.guest_pms_phones(p_guest_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  st record;
  sg record;
  digits text;
  local_digits text;
  has_main boolean;
  out jsonb := '[]'::jsonb;
BEGIN
  FOR st IN
    SELECT s.reservation_code, s.uh, s.guest_name
    FROM public.guests g
    JOIN public.pms_stays s ON g.pms_stay_key = s.reservation_code || '|' || s.uh
    WHERE g.id = p_guest_id
    LIMIT 1
  LOOP
    has_main := EXISTS (
      SELECT 1 FROM public.pms_stay_guests
      WHERE reservation_code = st.reservation_code AND uh = st.uh AND is_main
    );
    -- titular marcado pelo TOTVS; se não vier marcado, o nome do titular da reserva
    FOR sg IN
      SELECT id, first_name, phone FROM public.pms_stay_guests
      WHERE reservation_code = st.reservation_code AND uh = st.uh AND coalesce(phone, '') <> ''
        AND (
          (has_main AND is_main)
          OR (NOT has_main AND public.normalize_name(first_name || ' ' || surname) = public.normalize_name(st.guest_name))
        )
      LIMIT 1
    LOOP
      digits := regexp_replace(sg.phone, '\D', '', 'g');
      IF length(digits) < 10 THEN
        CONTINUE;
      END IF;
      local_digits := CASE WHEN length(digits) >= 12 AND left(digits, 2) = '55' THEN substr(digits, 3) ELSE digits END;
      out := out || jsonb_build_object(
        'id', sg.id,
        'label', initcap(split_part(sg.first_name, ' ', 1)) || ' · (' || left(local_digits, 2) || ') •••••-' || right(local_digits, 4)
      );
    END LOOP;
  END LOOP;
  RETURN out;
END;
$$;

REVOKE ALL ON FUNCTION public.guest_pms_phones(uuid) FROM public;
GRANT EXECUTE ON FUNCTION public.guest_pms_phones(uuid) TO anon, authenticated;

-- Usar o telefone: também só o do titular
CREATE OR REPLACE FUNCTION public.guest_use_pms_phone(p_guest_id uuid, p_stay_guest_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  allowed jsonb;
  sg record;
  digits text;
  done boolean := false;
BEGIN
  allowed := public.guest_pms_phones(p_guest_id);
  IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(allowed) e WHERE e->>'id' = p_stay_guest_id::text) THEN
    RETURN false;
  END IF;
  FOR sg IN SELECT phone FROM public.pms_stay_guests WHERE id = p_stay_guest_id LOOP
    digits := regexp_replace(coalesce(sg.phone, ''), '\D', '', 'g');
    IF length(digits) IN (10, 11) THEN
      digits := '55' || digits;
    END IF;
    IF length(digits) >= 12 THEN
      UPDATE public.guests SET phone = digits WHERE id = p_guest_id;
      done := true;
    END IF;
  END LOOP;
  RETURN done;
END;
$$;

REVOKE ALL ON FUNCTION public.guest_use_pms_phone(uuid, uuid) FROM public;
GRANT EXECUTE ON FUNCTION public.guest_use_pms_phone(uuid, uuid) TO anon, authenticated;


-- ===== 20261013210000_limite_login.sql =====
-- Limite de tentativas no login do hóspede.
-- Depois de 3 erros no mesmo apto em 15 min, aquele apto fica bloqueado por 15 minutos.
-- Uma mesma rede (IP) também é barrada com 20 erros em 15 min (folga porque o Wi-Fi do hotel é compartilhado). Acertar o login limpa os erros daquele IP/apto.

CREATE TABLE IF NOT EXISTS public.guest_login_attempts (
  id bigserial PRIMARY KEY,
  uh text NOT NULL,
  ip text NOT NULL,
  ok boolean NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS guest_login_attempts_ip_idx ON public.guest_login_attempts (ip, created_at);
CREATE INDEX IF NOT EXISTS guest_login_attempts_uh_idx ON public.guest_login_attempts (uh, created_at);
ALTER TABLE public.guest_login_attempts ENABLE ROW LEVEL SECURITY;
-- sem políticas: ninguém lê nem grava direto, só as funções abaixo

CREATE OR REPLACE FUNCTION public.login_ip()
RETURNS text
LANGUAGE plpgsql
STABLE
SET search_path = public
AS $$
DECLARE
  h json;
  v text;
BEGIN
  BEGIN
    h := current_setting('request.headers', true)::json;
  EXCEPTION WHEN others THEN
    h := NULL;
  END;
  v := coalesce(
    nullif(trim(coalesce(h->>'cf-connecting-ip', '')), ''),
    nullif(trim(split_part(coalesce(h->>'x-forwarded-for', ''), ',', 1)), ''),
    nullif(trim(coalesce(h->>'x-real-ip', '')), ''),
    'desconhecido'
  );
  RETURN v;
END;
$$;

CREATE OR REPLACE FUNCTION public.login_uh_norm(p_uh text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$ SELECT upper(ltrim(trim(coalesce(p_uh, '')), '0')) $$;

CREATE OR REPLACE FUNCTION public.login_bloqueado(p_uh text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_ip text := public.login_ip();
  v_uh text := public.login_uh_norm(p_uh);
  n_ip integer;
  n_uh integer;
BEGIN
  n_ip := (SELECT count(*) FROM public.guest_login_attempts
           WHERE ip = v_ip AND NOT ok AND created_at > now() - interval '15 minutes');
  n_uh := (SELECT count(*) FROM public.guest_login_attempts
           WHERE uh = v_uh AND NOT ok AND created_at > now() - interval '15 minutes');
  RETURN (v_ip <> 'desconhecido' AND n_ip >= 20) OR n_uh >= 3;
END;
$$;

CREATE OR REPLACE FUNCTION public.login_registrar(p_uh text, p_ok boolean)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_ip text := public.login_ip();
  v_uh text := public.login_uh_norm(p_uh);
BEGIN
  IF p_ok THEN
    DELETE FROM public.guest_login_attempts WHERE NOT ok AND uh = v_uh AND ip = v_ip;
  ELSE
    INSERT INTO public.guest_login_attempts (uh, ip, ok) VALUES (v_uh, v_ip, false);
  END IF;
  -- faxina: guarda só o último dia
  DELETE FROM public.guest_login_attempts WHERE created_at < now() - interval '1 day';
END;
$$;

REVOKE ALL ON FUNCTION public.login_bloqueado(text) FROM public, anon, authenticated;
REVOKE ALL ON FUNCTION public.login_registrar(text, boolean) FROM public, anon, authenticated;

-- Login por apartamento + sobrenome, agora com limite de tentativas
CREATE OR REPLACE FUNCTION public.guest_login_pms(p_uh text, p_surname text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  st record;
  g record;
  sg record;
  wanted text[];
  name_words text[];
  w text;
  ok boolean;
  found_stay boolean := false;
  found_guest boolean := false;
  short_name text;
  new_pin text;
  tries integer := 0;
BEGIN
  IF public.login_bloqueado(p_uh) THEN
    RAISE EXCEPTION 'BLOQUEADO' USING ERRCODE = 'P0001';
  END IF;

  wanted := array(
    SELECT x FROM unnest(string_to_array(public.normalize_name(p_surname), ' ')) AS x
    WHERE length(x) > 1 AND x NOT IN ('de', 'da', 'do', 'dos', 'das', 'e')
  );
  IF coalesce(array_length(wanted, 1), 0) = 0 THEN
    PERFORM public.login_registrar(p_uh, false);
    RETURN NULL;
  END IF;

  FOR st IN
    SELECT * FROM public.pms_stays
    WHERE ltrim(trim(uh), '0') = ltrim(trim(p_uh), '0')
      AND (departure_date IS NULL OR departure_date > now() - interval '12 hours')
    ORDER BY arrival_date DESC
  LOOP
    -- 1) sobrenomes do titular (todas as palavras menos o primeiro nome)
    name_words := (string_to_array(public.normalize_name(st.guest_name), ' '))[2:];
    ok := true;
    FOREACH w IN ARRAY wanted LOOP
      IF NOT (w = ANY(name_words)) THEN
        ok := false;
      END IF;
    END LOOP;

    -- 2) sobrenome de qualquer outra pessoa do apto
    IF NOT ok THEN
      FOR sg IN
        SELECT surname FROM public.pms_stay_guests
        WHERE reservation_code = st.reservation_code AND uh = st.uh
      LOOP
        name_words := string_to_array(public.normalize_name(sg.surname), ' ');
        ok := true;
        FOREACH w IN ARRAY wanted LOOP
          IF NOT (w = ANY(name_words)) THEN
            ok := false;
          END IF;
        END LOOP;
        EXIT WHEN ok;
      END LOOP;
    END IF;

    IF ok THEN
      found_stay := true;
      EXIT;
    END IF;
  END LOOP;

  IF NOT found_stay THEN
    PERFORM public.login_registrar(p_uh, false);
    RETURN NULL;
  END IF;

  -- já existe hóspede ligado a esta reserva? (a família usa a mesma conta)
  FOR g IN
    SELECT * FROM public.guests WHERE pms_stay_key = st.reservation_code || '|' || st.uh
  LOOP
    found_guest := true;
  END LOOP;

  PERFORM public.login_registrar(p_uh, true);

  IF found_guest THEN
    RETURN to_jsonb(g) - 'pin_code';
  END IF;

  -- cria o hóspede: primeiro nome + último sobrenome do titular (é o que aparece no ranking)
  short_name := initcap(split_part(trim(st.guest_name), ' ', 1));
  IF array_length(string_to_array(trim(st.guest_name), ' '), 1) > 1 THEN
    short_name := short_name || ' ' || initcap(
      (string_to_array(trim(st.guest_name), ' '))[array_length(string_to_array(trim(st.guest_name), ' '), 1)]
    );
  END IF;

  LOOP
    tries := tries + 1;
    new_pin := lpad((floor(random() * 10000))::int::text, 4, '0');
    BEGIN
      FOR g IN
        INSERT INTO public.guests (name, room_number, pin_code, total_points, pms_stay_key)
        VALUES (short_name, st.uh, new_pin, 50, st.reservation_code || '|' || st.uh)
        RETURNING *
      LOOP
        found_guest := true;
      END LOOP;
      EXIT;
    EXCEPTION WHEN unique_violation THEN
      IF tries >= 20 THEN
        RAISE;
      END IF;
    END;
  END LOOP;

  RETURN (to_jsonb(g) - 'pin_code') || jsonb_build_object('is_new', true);
END;
$$;

-- Login antigo por apartamento + PIN, agora pelo servidor e com o mesmo limite
CREATE OR REPLACE FUNCTION public.guest_login_pin(p_room text, p_pin text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  g record;
  found_guest boolean := false;
BEGIN
  IF public.login_bloqueado(p_room) THEN
    RAISE EXCEPTION 'BLOQUEADO' USING ERRCODE = 'P0001';
  END IF;
  FOR g IN
    SELECT * FROM public.guests
    WHERE room_number = trim(p_room) AND pin_code = trim(p_pin)
    LIMIT 1
  LOOP
    found_guest := true;
  END LOOP;
  IF NOT found_guest THEN
    PERFORM public.login_registrar(p_room, false);
    RETURN NULL;
  END IF;
  PERFORM public.login_registrar(p_room, true);
  RETURN to_jsonb(g) - 'pin_code';
END;
$$;

REVOKE ALL ON FUNCTION public.guest_login_pms(text, text) FROM public;
GRANT EXECUTE ON FUNCTION public.guest_login_pms(text, text) TO anon, authenticated;
REVOKE ALL ON FUNCTION public.guest_login_pin(text, text) FROM public;
GRANT EXECUTE ON FUNCTION public.guest_login_pin(text, text) TO anon, authenticated;


-- ===== 20261014120000_emoji_faixa.sql =====
-- Emoji de cada faixa etária (aparece no cartão da Programação). Vazio = o app escolhe pelo nome.
ALTER TABLE public.age_groups ADD COLUMN IF NOT EXISTS emoji text;


-- ===== 20261014140000_info_hotel.sql =====
-- Informações do hotel editáveis no painel (horários, Wi-Fi, ramais, WhatsApp).
-- Uma linha só (id = 1). Todo mundo lê; só gestor altera.
CREATE TABLE IF NOT EXISTS public.hotel_info (
  id integer PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  horarios jsonb NOT NULL DEFAULT '[]'::jsonb,
  wifi_rede text,
  wifi_senha text,
  wifi_mostrar boolean NOT NULL DEFAULT true,
  whatsapp text,
  whatsapp_mensagem text,
  ramais jsonb NOT NULL DEFAULT '[]'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.hotel_info ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Todos leem informações do hotel" ON public.hotel_info;
CREATE POLICY "Todos leem informações do hotel" ON public.hotel_info
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "Gestores editam informações do hotel" ON public.hotel_info;
CREATE POLICY "Gestores editam informações do hotel" ON public.hotel_info
  FOR ALL TO authenticated
  USING (public.has_role(auth.uid(), 'gestor'::app_role))
  WITH CHECK (public.has_role(auth.uid(), 'gestor'::app_role));

GRANT SELECT ON public.hotel_info TO anon, authenticated;
GRANT INSERT, UPDATE ON public.hotel_info TO authenticated;

-- Dados atuais (só entra se ainda não existir)
INSERT INTO public.hotel_info (id, horarios, wifi_rede, wifi_senha, wifi_mostrar, whatsapp, whatsapp_mensagem, ramais)
VALUES (
  1,
  '[{"nome":"Café da manhã","horario":"7h30 às 10h","visivel":true},
    {"nome":"Almoço","horario":"12h às 14h30","visivel":true},
    {"nome":"Lanche da tarde","horario":"16h às 17h","visivel":true},
    {"nome":"Jantar","horario":"19h às 21h30","visivel":true},
    {"nome":"Piscinas","horario":"10h às 18h45","visivel":true},
    {"nome":"Check-out","horario":"","visivel":false}]'::jsonb,
  'Hóspedes', 'hfsb2024', true,
  '5524999680997', 'Olá! Sou hóspede do apto {apto}.',
  '[{"nome":"Recepção","ramal":"9","urgente":false},
    {"nome":"Emergência","ramal":"402","urgente":true}]'::jsonb
)
ON CONFLICT (id) DO NOTHING;

-- 20261014200000_contatos_hotel.sql
-- Outros contatos de WhatsApp (farmácia, táxi, passeios…) na tela "O hotel"
ALTER TABLE public.hotel_info ADD COLUMN IF NOT EXISTS contatos jsonb NOT NULL DEFAULT '[]'::jsonb;

-- 20261017150000_relatorio_sem_chegadas.sql
-- Relatório da recreação: tira a linha de chegadas do dia (a lista do PMS só tem quem já fez check-in, então aparecia 0)
create or replace function public.build_recreation_report()
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  today date := (now() at time zone 'America/Sao_Paulo')::date;
  since timestamptz;
  since_label text;
  dias text[] := array['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];
  v_rooms integer;
  v_adults integer;
  v_children integer;
  v_kids_rooms integer;
  v_arrivals integer;
  v_departures integer;
  v_app_rooms integer;
  v_ratings integer;
  v_avg numeric;
  v_threshold integer;
  v_today_acts integer;
  v_first_act time;
  r record;
  low_lines text := '';
  low_count integer := 0;
  best text;
  most text;
  leader text;
  msg text;
begin
  since := coalesce(
    (select max(report_last_sent_at) from public.whatsapp_config),
    now() - interval '2 days'
  );
  since_label := 'desde ' || dias[extract(dow from (since at time zone 'America/Sao_Paulo'))::int + 1];
  v_threshold := coalesce((select max(rating_alert_threshold) from public.whatsapp_config where is_active), 2);

  v_rooms := (select count(*) from public.pms_stays);
  v_adults := (select coalesce(sum(adults), 0) from public.pms_stays);
  v_children := (select coalesce(sum(children), 0) from public.pms_stays);
  v_kids_rooms := (select count(*) from public.pms_stays where children > 0);
  v_arrivals := (select count(*) from public.pms_stays
                 where (arrival_date at time zone 'America/Sao_Paulo')::date = today);
  v_departures := (select count(*) from public.pms_stays
                   where (departure_date at time zone 'America/Sao_Paulo')::date = today);
  v_app_rooms := (select count(*) from public.pms_stays s
                  where exists (select 1 from public.guests g
                                where g.pms_stay_key = s.reservation_code || '|' || s.uh));

  v_ratings := (select count(*) from public.activity_ratings where created_at >= since);
  v_avg := (select round(avg(rating)::numeric, 1) from public.activity_ratings where created_at >= since);

  low_count := (select count(*) from public.activity_ratings
                 where created_at >= since and rating <= v_threshold);
  for r in
    select a.name, a.activity_date, a.start_time, count(*) as qtd
    from public.activity_ratings ar
    join public.activities a on a.id = ar.activity_id
    where ar.created_at >= since and ar.rating <= v_threshold
    group by a.name, a.activity_date, a.start_time
    order by count(*) desc, a.activity_date, a.start_time
    limit 3
  loop
    low_lines := low_lines || case when low_lines = '' then '' else ', ' end
      || r.name || ' ' || dias[extract(dow from r.activity_date)::int + 1]
      || ' ' || to_char(r.start_time, 'FMHH24"h"MI')
      || case when r.qtd > 1 then ' (' || r.qtd || 'x)' else '' end;
  end loop;
  low_lines := replace(low_lines, 'h00', 'h');

  best := (select a.name || ' (⭐ ' || replace(round(avg(ar.rating)::numeric, 1)::text, '.', ',') || ')'
           from public.activity_ratings ar join public.activities a on a.id = ar.activity_id
           where ar.created_at >= since
           group by a.name having count(*) >= 2
           order by avg(ar.rating) desc, count(*) desc limit 1);

  most := (select a.name || ' (' || count(*) || ')'
           from public.activity_ratings ar join public.activities a on a.id = ar.activity_id
           where ar.created_at >= since
           group by a.name order by count(*) desc limit 1);

  leader := (select split_part(trim(name), ' ', 1)
                    || case when position(' ' in trim(name)) > 0
                            then ' ' || left(split_part(trim(name), ' ', array_length(string_to_array(trim(name), ' '), 1)), 1) || '.'
                            else '' end
                    || ', apto ' || room_number || ' (' || coalesce(total_points, 0) || ' pts)'
             from public.guests
             order by total_points desc nulls last, updated_at desc limit 1);

  v_today_acts := (select count(*) from public.activities where activity_date = today);
  v_first_act := (select min(start_time) from public.activities where activity_date = today);

  msg := '📊 *Relatório da Recreação — ' || dias[extract(dow from today)::int + 1]
      || ', ' || to_char(today, 'DD/MM') || '*' || E'\n\n'
      || '🏨 *Hotel agora*' || E'\n'
      || '• ' || v_rooms || ' aptos ocupados' || E'\n'
      || '• ' || v_adults || ' adultos · ' || v_children || ' crianças' || E'\n'
      || '• ' || v_kids_rooms || ' aptos com crianças' || E'\n'
      || '• ⬇️ ' || v_departures || case when v_departures = 1 then ' saída' else ' saídas' end || ' hoje' || E'\n\n'
      || '📱 *Uso do app* (' || since_label || ')' || E'\n'
      || '• ' || v_app_rooms || ' famílias entraram no app'
      || case when v_rooms > 0 then ' (' || round(100.0 * v_app_rooms / v_rooms) || '% dos aptos)' else '' end || E'\n'
      || '• ' || v_ratings || ' avaliações'
      || case when v_avg is not null then ' · média ⭐ ' || replace(v_avg::text, '.', ',') else '' end || E'\n'
      || case when low_count > 0
              then '• ⚠️ ' || low_count || ' avaliaç' || case when low_count = 1 then 'ão baixa' else 'ões baixas' end
                   || ' (' || low_lines  || ')' || E'\n'
              else '• ✅ Nenhuma avaliação baixa' || E'\n' end
      || E'\n' || '🏆 *Destaques*' || E'\n'
      || '• Mais bem avaliada: ' || coalesce(best, '—') || E'\n'
      || '• Mais avaliações: ' || coalesce(most, '—') || E'\n'
      || '• Líder do ranking: ' || coalesce(leader, '—') || E'\n\n'
      || '📅 *Hoje na programação:* ' || v_today_acts || ' atividade' || case when v_today_acts = 1 then '' else 's' end
      || coalesce(', a primeira às ' || replace(to_char(v_first_act, 'FMHH24"h"MI'), 'h00', 'h'), '');

  return msg;
end;
$$;

revoke all on function public.build_recreation_report() from public, anon, authenticated;

-- 20261017160000_bichinho_cuidados.sql
-- Bichinho: cuidados do dia a dia (fome, energia, diversão, limpeza, peso e estrelinhas)
-- O celular calcula o tempo que passou; o banco só guarda o último estado (uma linha por bichinho).
alter table public.guest_pets add column if not exists cuidados jsonb not null default '{}'::jsonb;
alter table public.guest_pets add column if not exists cuidados_em timestamptz;

create or replace function public.get_pet(p_guest_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  p record;
  has_pet boolean := false;
  n_checkins integer;
  n_ratings integer;
  n_games integer;
  xp integer;
begin
  for p in select * from public.guest_pets where guest_id = p_guest_id loop
    has_pet := true;
  end loop;

  if not has_pet then
    return null;
  end if;

  n_checkins := (select count(*) from public.activity_checkins where guest_id = p_guest_id);
  n_ratings := (select count(*) from public.activity_ratings where guest_id = p_guest_id);
  n_games := (select count(*) from public.minigame_results where guest_id = p_guest_id);
  xp := n_checkins * 15 + n_ratings * 10 + n_games * 5;

  return jsonb_build_object(
    'id', p.id,
    'species', p.species,
    'name', p.name,
    'created_at', p.created_at,
    'xp', xp,
    'checkins', n_checkins,
    'ratings', n_ratings,
    'games', n_games,
    'cuidados', p.cuidados,
    'cuidados_em', p.cuidados_em
  );
end;
$$;

-- Guarda os cuidados (valores sempre entre 0 e 100; estrelinhas entre 0 e 9999)
create or replace function public.pet_salvar_cuidados(p_guest_id uuid, p_cuidados jsonb)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  c jsonb := coalesce(p_cuidados, '{}'::jsonb);
  n numeric;
  k text;
  limpo jsonb := '{}'::jsonb;
begin
  foreach k in array array['fome', 'energia', 'diversao', 'limpeza', 'gordura', 'xp'] loop
    n := least(100, greatest(0, coalesce((c ->> k)::numeric, 0)));
    limpo := limpo || jsonb_build_object(k, round(n, 1));
  end loop;
  limpo := limpo
    || jsonb_build_object('moedas', least(9999, greatest(0, coalesce((c ->> 'moedas')::int, 0))))
    || jsonb_build_object('vistos', least(9999, greatest(0, coalesce((c ->> 'vistos')::int, 0))))
    || jsonb_build_object('dormindo', coalesce((c ->> 'dormindo')::boolean, false));

  update public.guest_pets
     set cuidados = limpo, cuidados_em = now()
   where guest_id = p_guest_id;
end;
$$;

revoke all on function public.get_pet(uuid) from public;
grant execute on function public.get_pet(uuid) to anon, authenticated;
revoke all on function public.pet_salvar_cuidados(uuid, jsonb) from public;
grant execute on function public.pet_salvar_cuidados(uuid, jsonb) to anon, authenticated;

-- 20261018130000_previsao_pms.sql
-- Previsão do dia vinda do relatório "Ocupação Detalhada" do PMS (chegadas, saídas, adultos e crianças)
create table if not exists public.pms_previsao (
  dia date primary key,
  ocupados integer not null default 0,
  in_house integer not null default 0,
  chegadas integer not null default 0,
  saidas integer not null default 0,
  adultos integer not null default 0,
  criancas integer not null default 0,
  pax integer not null default 0,
  atualizado_em timestamptz not null default now()
);
alter table public.pms_previsao enable row level security;
drop policy if exists "Gestores veem a previsão" on public.pms_previsao;
create policy "Gestores veem a previsão" on public.pms_previsao for select
  using (public.has_role(auth.uid(), 'gestor'::app_role));

-- Chave do script do PMS (guardada só o "resumo" sha256, nunca a chave)
create table if not exists public.pms_chave (id integer primary key default 1 check (id = 1), hash text not null);
alter table public.pms_chave enable row level security;
insert into public.pms_chave (id, hash) values (1, 'bcca276d0f5d72cd74bbafc3d7aa28198e7c0d3756ff989c9f29be631d9eac29')
  on conflict (id) do update set hash = excluded.hash;

create or replace function public.pms_salvar_previsao(p_chave text, p_dias jsonb)
returns integer
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  d jsonb;
  n integer := 0;
begin
  if not exists (select 1 from public.pms_chave where hash = encode(extensions.digest(coalesce(p_chave, ''), 'sha256'), 'hex')) then
    raise exception 'Chave inválida';
  end if;
  for d in select * from jsonb_array_elements(coalesce(p_dias, '[]'::jsonb)) loop
    insert into public.pms_previsao (dia, ocupados, in_house, chegadas, saidas, adultos, criancas, pax, atualizado_em)
    values ((d ->> 'dia')::date,
            coalesce((d ->> 'ocupados')::int, 0), coalesce((d ->> 'in_house')::int, 0),
            coalesce((d ->> 'chegadas')::int, 0), coalesce((d ->> 'saidas')::int, 0),
            coalesce((d ->> 'adultos')::int, 0), coalesce((d ->> 'criancas')::int, 0),
            coalesce((d ->> 'pax')::int, 0), now())
    on conflict (dia) do update set
      ocupados = excluded.ocupados, in_house = excluded.in_house, chegadas = excluded.chegadas,
      saidas = excluded.saidas, adultos = excluded.adultos, criancas = excluded.criancas,
      pax = excluded.pax, atualizado_em = now();
    n := n + 1;
  end loop;
  delete from public.pms_previsao where dia < current_date - 60;
  return n;
end;
$$;
revoke all on function public.pms_salvar_previsao(text, jsonb) from public;
grant execute on function public.pms_salvar_previsao(text, jsonb) to anon, authenticated;

create or replace function public.build_recreation_report()
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  today date := (now() at time zone 'America/Sao_Paulo')::date;
  since timestamptz;
  since_label text;
  dias text[] := array['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];
  v_rooms integer;
  v_adults integer;
  v_children integer;
  v_kids_rooms integer;
  v_arrivals integer;
  v_prev_ad integer;
  v_prev_cr integer;
  v_prev_pax integer;
  v_departures integer;
  v_app_rooms integer;
  v_ratings integer;
  v_avg numeric;
  v_threshold integer;
  v_today_acts integer;
  v_first_act time;
  r record;
  low_lines text := '';
  low_count integer := 0;
  best text;
  most text;
  leader text;
  msg text;
begin
  since := coalesce(
    (select max(report_last_sent_at) from public.whatsapp_config),
    now() - interval '2 days'
  );
  since_label := 'desde ' || dias[extract(dow from (since at time zone 'America/Sao_Paulo'))::int + 1];
  v_threshold := coalesce((select max(rating_alert_threshold) from public.whatsapp_config where is_active), 2);

  v_rooms := (select count(*) from public.pms_stays);
  v_adults := (select coalesce(sum(adults), 0) from public.pms_stays);
  v_children := (select coalesce(sum(children), 0) from public.pms_stays);
  v_kids_rooms := (select count(*) from public.pms_stays where children > 0);
  v_arrivals := (select chegadas from public.pms_previsao where dia = today);
  v_prev_ad := (select adultos from public.pms_previsao where dia = today);
  v_prev_cr := (select criancas from public.pms_previsao where dia = today);
  v_prev_pax := (select pax from public.pms_previsao where dia = today);
  v_departures := (select count(*) from public.pms_stays
                   where (departure_date at time zone 'America/Sao_Paulo')::date = today);
  v_app_rooms := (select count(*) from public.pms_stays s
                  where exists (select 1 from public.guests g
                                where g.pms_stay_key = s.reservation_code || '|' || s.uh));

  v_ratings := (select count(*) from public.activity_ratings where created_at >= since);
  v_avg := (select round(avg(rating)::numeric, 1) from public.activity_ratings where created_at >= since);

  low_count := (select count(*) from public.activity_ratings
                 where created_at >= since and rating <= v_threshold);
  for r in
    select a.name, a.activity_date, a.start_time, count(*) as qtd
    from public.activity_ratings ar
    join public.activities a on a.id = ar.activity_id
    where ar.created_at >= since and ar.rating <= v_threshold
    group by a.name, a.activity_date, a.start_time
    order by count(*) desc, a.activity_date, a.start_time
    limit 3
  loop
    low_lines := low_lines || case when low_lines = '' then '' else ', ' end
      || r.name || ' ' || dias[extract(dow from r.activity_date)::int + 1]
      || ' ' || to_char(r.start_time, 'FMHH24"h"MI')
      || case when r.qtd > 1 then ' (' || r.qtd || 'x)' else '' end;
  end loop;
  low_lines := replace(low_lines, 'h00', 'h');

  best := (select a.name || ' (⭐ ' || replace(round(avg(ar.rating)::numeric, 1)::text, '.', ',') || ')'
           from public.activity_ratings ar join public.activities a on a.id = ar.activity_id
           where ar.created_at >= since
           group by a.name having count(*) >= 2
           order by avg(ar.rating) desc, count(*) desc limit 1);

  most := (select a.name || ' (' || count(*) || ')'
           from public.activity_ratings ar join public.activities a on a.id = ar.activity_id
           where ar.created_at >= since
           group by a.name order by count(*) desc limit 1);

  leader := (select split_part(trim(name), ' ', 1)
                    || case when position(' ' in trim(name)) > 0
                            then ' ' || left(split_part(trim(name), ' ', array_length(string_to_array(trim(name), ' '), 1)), 1) || '.'
                            else '' end
                    || ', apto ' || room_number || ' (' || coalesce(total_points, 0) || ' pts)'
             from public.guests
             order by total_points desc nulls last, updated_at desc limit 1);

  v_today_acts := (select count(*) from public.activities where activity_date = today);
  v_first_act := (select min(start_time) from public.activities where activity_date = today);

  msg := '📊 *Relatório da Recreação — ' || dias[extract(dow from today)::int + 1]
      || ', ' || to_char(today, 'DD/MM') || '*' || E'\n\n'
      || '🏨 *Hotel agora*' || E'\n'
      || '• ' || v_rooms || ' aptos ocupados' || E'\n'
      || '• ' || v_adults || ' adultos · ' || v_children || ' crianças' || E'\n'
      || '• ' || v_kids_rooms || ' aptos com crianças' || E'\n'
      || case when v_arrivals is not null
              then '• ⬆️ ' || v_arrivals || case when v_arrivals = 1 then ' chegada prevista' else ' chegadas previstas' end
                   || ' · ⬇️ ' || v_departures || case when v_departures = 1 then ' saída' else ' saídas' end || ' hoje' || E'\n'
                   || '• Previsão do dia: ' || v_prev_ad || ' adultos · ' || v_prev_cr || ' crianças (' || v_prev_pax || ' pessoas)' || E'\n\n'
              else '• ⬇️ ' || v_departures || case when v_departures = 1 then ' saída' else ' saídas' end || ' hoje' || E'\n\n' end
      || '📱 *Uso do app* (' || since_label || ')' || E'\n'
      || '• ' || v_app_rooms || ' famílias entraram no app'
      || case when v_rooms > 0 then ' (' || round(100.0 * v_app_rooms / v_rooms) || '% dos aptos)' else '' end || E'\n'
      || '• ' || v_ratings || ' avaliações'
      || case when v_avg is not null then ' · média ⭐ ' || replace(v_avg::text, '.', ',') else '' end || E'\n'
      || case when low_count > 0
              then '• ⚠️ ' || low_count || ' avaliaç' || case when low_count = 1 then 'ão baixa' else 'ões baixas' end
                   || ' (' || low_lines  || ')' || E'\n'
              else '• ✅ Nenhuma avaliação baixa' || E'\n' end
      || E'\n' || '🏆 *Destaques*' || E'\n'
      || '• Mais bem avaliada: ' || coalesce(best, '—') || E'\n'
      || '• Mais avaliações: ' || coalesce(most, '—') || E'\n'
      || '• Líder do ranking: ' || coalesce(leader, '—') || E'\n\n'
      || '📅 *Hoje na programação:* ' || v_today_acts || ' atividade' || case when v_today_acts = 1 then '' else 's' end
      || coalesce(', a primeira às ' || replace(to_char(v_first_act, 'FMHH24"h"MI'), 'h00', 'h'), '');

  return msg;
end;
$$;

revoke all on function public.build_recreation_report() from public, anon, authenticated;

-- 20261018140000_relatorio_sem_uso_app.sql
-- Relatório da recreação: tira a linha de famílias que entraram no app
create or replace function public.build_recreation_report()
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  today date := (now() at time zone 'America/Sao_Paulo')::date;
  since timestamptz;
  since_label text;
  dias text[] := array['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];
  v_rooms integer;
  v_adults integer;
  v_children integer;
  v_kids_rooms integer;
  v_arrivals integer;
  v_prev_ad integer;
  v_prev_cr integer;
  v_prev_pax integer;
  v_departures integer;
  v_ratings integer;
  v_avg numeric;
  v_threshold integer;
  v_today_acts integer;
  v_first_act time;
  r record;
  low_lines text := '';
  low_count integer := 0;
  best text;
  most text;
  leader text;
  msg text;
begin
  since := coalesce(
    (select max(report_last_sent_at) from public.whatsapp_config),
    now() - interval '2 days'
  );
  since_label := 'desde ' || dias[extract(dow from (since at time zone 'America/Sao_Paulo'))::int + 1];
  v_threshold := coalesce((select max(rating_alert_threshold) from public.whatsapp_config where is_active), 2);

  v_rooms := (select count(*) from public.pms_stays);
  v_adults := (select coalesce(sum(adults), 0) from public.pms_stays);
  v_children := (select coalesce(sum(children), 0) from public.pms_stays);
  v_kids_rooms := (select count(*) from public.pms_stays where children > 0);
  v_arrivals := (select chegadas from public.pms_previsao where dia = today);
  v_prev_ad := (select adultos from public.pms_previsao where dia = today);
  v_prev_cr := (select criancas from public.pms_previsao where dia = today);
  v_prev_pax := (select pax from public.pms_previsao where dia = today);
  v_departures := (select count(*) from public.pms_stays
                   where (departure_date at time zone 'America/Sao_Paulo')::date = today);

  v_ratings := (select count(*) from public.activity_ratings where created_at >= since);
  v_avg := (select round(avg(rating)::numeric, 1) from public.activity_ratings where created_at >= since);

  low_count := (select count(*) from public.activity_ratings
                 where created_at >= since and rating <= v_threshold);
  for r in
    select a.name, a.activity_date, a.start_time, count(*) as qtd
    from public.activity_ratings ar
    join public.activities a on a.id = ar.activity_id
    where ar.created_at >= since and ar.rating <= v_threshold
    group by a.name, a.activity_date, a.start_time
    order by count(*) desc, a.activity_date, a.start_time
    limit 3
  loop
    low_lines := low_lines || case when low_lines = '' then '' else ', ' end
      || r.name || ' ' || dias[extract(dow from r.activity_date)::int + 1]
      || ' ' || to_char(r.start_time, 'FMHH24"h"MI')
      || case when r.qtd > 1 then ' (' || r.qtd || 'x)' else '' end;
  end loop;
  low_lines := replace(low_lines, 'h00', 'h');

  best := (select a.name || ' (⭐ ' || replace(round(avg(ar.rating)::numeric, 1)::text, '.', ',') || ')'
           from public.activity_ratings ar join public.activities a on a.id = ar.activity_id
           where ar.created_at >= since
           group by a.name having count(*) >= 2
           order by avg(ar.rating) desc, count(*) desc limit 1);

  most := (select a.name || ' (' || count(*) || ')'
           from public.activity_ratings ar join public.activities a on a.id = ar.activity_id
           where ar.created_at >= since
           group by a.name order by count(*) desc limit 1);

  leader := (select split_part(trim(name), ' ', 1)
                    || case when position(' ' in trim(name)) > 0
                            then ' ' || left(split_part(trim(name), ' ', array_length(string_to_array(trim(name), ' '), 1)), 1) || '.'
                            else '' end
                    || ', apto ' || room_number || ' (' || coalesce(total_points, 0) || ' pts)'
             from public.guests
             order by total_points desc nulls last, updated_at desc limit 1);

  v_today_acts := (select count(*) from public.activities where activity_date = today);
  v_first_act := (select min(start_time) from public.activities where activity_date = today);

  msg := '📊 *Relatório da Recreação — ' || dias[extract(dow from today)::int + 1]
      || ', ' || to_char(today, 'DD/MM') || '*' || E'\n\n'
      || '🏨 *Hotel agora*' || E'\n'
      || '• ' || v_rooms || ' aptos ocupados' || E'\n'
      || '• ' || v_adults || ' adultos · ' || v_children || ' crianças' || E'\n'
      || '• ' || v_kids_rooms || ' aptos com crianças' || E'\n'
      || case when v_arrivals is not null
              then '• ⬆️ ' || v_arrivals || case when v_arrivals = 1 then ' chegada prevista' else ' chegadas previstas' end
                   || ' · ⬇️ ' || v_departures || case when v_departures = 1 then ' saída' else ' saídas' end || ' hoje' || E'\n'
                   || '• Previsão do dia: ' || v_prev_ad || ' adultos · ' || v_prev_cr || ' crianças (' || v_prev_pax || ' pessoas)' || E'\n\n'
              else '• ⬇️ ' || v_departures || case when v_departures = 1 then ' saída' else ' saídas' end || ' hoje' || E'\n\n' end
      || '⭐ *Avaliações* (' || since_label || ')' || E'\n'
      || '• ' || v_ratings || ' avaliações'
      || case when v_avg is not null then ' · média ⭐ ' || replace(v_avg::text, '.', ',') else '' end || E'\n'
      || case when low_count > 0
              then '• ⚠️ ' || low_count || ' avaliaç' || case when low_count = 1 then 'ão baixa' else 'ões baixas' end
                   || ' (' || low_lines  || ')' || E'\n'
              else '• ✅ Nenhuma avaliação baixa' || E'\n' end
      || E'\n' || '🏆 *Destaques*' || E'\n'
      || '• Mais bem avaliada: ' || coalesce(best, '—') || E'\n'
      || '• Mais avaliações: ' || coalesce(most, '—') || E'\n'
      || '• Líder do ranking: ' || coalesce(leader, '—') || E'\n\n'
      || '📅 *Hoje na programação:* ' || v_today_acts || ' atividade' || case when v_today_acts = 1 then '' else 's' end
      || coalesce(', a primeira às ' || replace(to_char(v_first_act, 'FMHH24"h"MI'), 'h00', 'h'), '');

  return msg;
end;
$$;

revoke all on function public.build_recreation_report() from public, anon, authenticated;

-- 20261018150000_visitas_contador.sql
-- Visitas: em vez de uma linha por visita, um contador por hora e por página.
create table if not exists public.site_visitas_hora (
  inicio timestamptz not null,          -- começo da hora (UTC)
  pagina text not null,
  visitas integer not null default 0,
  visitantes integer not null default 0, -- sessões que entraram pela 1ª vez no dia
  primary key (inicio, pagina)
);
alter table public.site_visitas_hora enable row level security;
drop policy if exists "Gestores veem visitas" on public.site_visitas_hora;
create policy "Gestores veem visitas" on public.site_visitas_hora for select to authenticated
  using (public.has_role(auth.uid(), 'gestor'::app_role));

-- Conta uma visita (o app chama a cada página aberta)
create or replace function public.registrar_visita(p_pagina text, p_novo boolean default false)
returns void
language sql
security definer
set search_path = public
as $$
  insert into public.site_visitas_hora (inicio, pagina, visitas, visitantes)
  values (date_trunc('hour', now()), left(coalesce(nullif(p_pagina, ''), '/'), 120), 1, case when p_novo then 1 else 0 end)
  on conflict (inicio, pagina) do update
    set visitas = site_visitas_hora.visitas + 1,
        visitantes = site_visitas_hora.visitantes + excluded.visitantes;
$$;
revoke all on function public.registrar_visita(text, boolean) from public;
grant execute on function public.registrar_visita(text, boolean) to anon, authenticated;

-- Passa as visitas antigas para o contador e esvazia a tabela antiga
insert into public.site_visitas_hora (inicio, pagina, visitas, visitantes)
select date_trunc('hour', created_at), left(coalesce(nullif(page_path, ''), '/'), 120), count(*), count(distinct session_id)
from public.site_visits
group by 1, 2
on conflict (inicio, pagina) do update
  set visitas = site_visitas_hora.visitas + excluded.visitas,
      visitantes = site_visitas_hora.visitantes + excluded.visitantes;
truncate public.site_visits;

-- Estatísticas do painel passam a ler o contador
create or replace function public.admin_daily_stats(p_from date, p_to date)
returns table (day date, visits bigint, visitors bigint, checkins bigint, ratings bigint, signups bigint)
language sql stable set search_path = public as $$
  with b as (
    select (p_from::timestamp at time zone 'America/Sao_Paulo') as t0,
           ((p_to + 1)::timestamp at time zone 'America/Sao_Paulo') as t1
  ),
  d as (select generate_series(p_from, p_to, interval '1 day')::date as day),
  v as (
    select (s.inicio at time zone 'America/Sao_Paulo')::date as day,
           sum(s.visitas)::bigint as visits, sum(s.visitantes)::bigint as visitors
    from public.site_visitas_hora s, b where s.inicio >= b.t0 and s.inicio < b.t1 group by 1
  ),
  c as (
    select (x.checked_in_at at time zone 'America/Sao_Paulo')::date as day, count(*) as n
    from public.all_checkins x, b where x.checked_in_at >= b.t0 and x.checked_in_at < b.t1 group by 1
  ),
  r as (
    select (x.created_at at time zone 'America/Sao_Paulo')::date as day, count(*) as n
    from public.activity_ratings x, b where x.created_at >= b.t0 and x.created_at < b.t1 group by 1
  ),
  g as (
    select (x.created_at at time zone 'America/Sao_Paulo')::date as day, count(*) as n
    from public.all_guest_signups x, b where x.created_at >= b.t0 and x.created_at < b.t1 group by 1
  )
  select d.day, coalesce(v.visits, 0), coalesce(v.visitors, 0), coalesce(c.n, 0), coalesce(r.n, 0), coalesce(g.n, 0)
  from d
  left join v on v.day = d.day
  left join c on c.day = d.day
  left join r on r.day = d.day
  left join g on g.day = d.day
  order by d.day;
$$;

create or replace function public.admin_visit_hours(p_from timestamptz, p_to timestamptz)
returns table (dow int, hour int, visits bigint)
language sql stable set search_path = public as $$
  select extract(dow from inicio at time zone 'America/Sao_Paulo')::int,
         extract(hour from inicio at time zone 'America/Sao_Paulo')::int,
         sum(visitas)::bigint
  from public.site_visitas_hora
  where inicio >= date_trunc('hour', p_from) and inicio < p_to
  group by 1, 2;
$$;

create or replace function public.admin_visit_totals(p_from timestamptz, p_to timestamptz)
returns table (visits bigint, visitors bigint)
language sql stable set search_path = public as $$
  select coalesce(sum(visitas), 0)::bigint, coalesce(sum(visitantes), 0)::bigint
  from public.site_visitas_hora
  where inicio >= date_trunc('hour', p_from) and inicio < p_to;
$$;

create or replace function public.admin_top_pages(p_from timestamptz, p_to timestamptz, p_limit int default 6)
returns table (page_path text, visits bigint)
language sql stable set search_path = public as $$
  select pagina, sum(visitas)::bigint
  from public.site_visitas_hora
  where inicio >= date_trunc('hour', p_from) and inicio < p_to
  group by 1 order by 2 desc limit p_limit;
$$;

grant execute on function public.admin_daily_stats(date, date) to authenticated;
grant execute on function public.admin_visit_hours(timestamptz, timestamptz) to authenticated;
grant execute on function public.admin_visit_totals(timestamptz, timestamptz) to authenticated;
grant execute on function public.admin_top_pages(timestamptz, timestamptz, int) to authenticated;

-- ===== 20261018160000_leads_pms.sql =====
-- Leads vindos do PMS: a cada sincronização, o titular de cada reserva vira (ou atualiza) um lead,
-- com nome, telefone, apto, entrada, saída, adultos e crianças. O lead fica guardado depois da saída.
-- Os leads antigos (salvos no reset do ranking) são apagados; o reset passa a guardar só números
-- (sem nome nem telefone) para o histórico de períodos das Estatísticas.

-- 1) Novas colunas
ALTER TABLE public.leads ADD COLUMN IF NOT EXISTS origem text NOT NULL DEFAULT 'app';
ALTER TABLE public.leads ADD COLUMN IF NOT EXISTS reservation_code text;
ALTER TABLE public.leads ADD COLUMN IF NOT EXISTS arrival_date timestamptz;
ALTER TABLE public.leads ADD COLUMN IF NOT EXISTS departure_date timestamptz;
ALTER TABLE public.leads ADD COLUMN IF NOT EXISTS adults integer NOT NULL DEFAULT 0;
ALTER TABLE public.leads ADD COLUMN IF NOT EXISTS children integer NOT NULL DEFAULT 0;
ALTER TABLE public.leads ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

CREATE UNIQUE INDEX IF NOT EXISTS leads_pms_reserva_idx
  ON public.leads (reservation_code, room_number) WHERE origem = 'pms';
CREATE INDEX IF NOT EXISTS leads_estadia_idx ON public.leads (arrival_date, departure_date);

-- 2) Só gestores veem e mexem nos leads
DROP POLICY IF EXISTS "Authenticated users can view leads" ON public.leads;
DROP POLICY IF EXISTS "Authenticated users can insert leads" ON public.leads;
DROP POLICY IF EXISTS "Authenticated users can update leads" ON public.leads;
DROP POLICY IF EXISTS "Authenticated users can delete leads" ON public.leads;
DROP POLICY IF EXISTS "Gestores gerenciam leads" ON public.leads;
CREATE POLICY "Gestores gerenciam leads" ON public.leads
  FOR ALL TO authenticated
  USING (public.has_role(auth.uid(), 'gestor'::app_role))
  WITH CHECK (public.has_role(auth.uid(), 'gestor'::app_role));

-- 3) Números de cada período do ranking (sem dados pessoais)
CREATE TABLE IF NOT EXISTS public.ranking_participantes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  total_points integer NOT NULL DEFAULT 0,
  total_checkins integer NOT NULL DEFAULT 0,
  total_ratings integer NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS ranking_participantes_created_idx ON public.ranking_participantes (created_at);
ALTER TABLE public.ranking_participantes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Gestores leem participantes" ON public.ranking_participantes;
CREATE POLICY "Gestores leem participantes" ON public.ranking_participantes
  FOR SELECT TO authenticated USING (public.has_role(auth.uid(), 'gestor'::app_role));

-- Guarda os números dos leads antigos antes de apagá-los
INSERT INTO public.ranking_participantes (created_at, total_points, total_checkins, total_ratings)
SELECT created_at, coalesce(total_points, 0), coalesce(total_checkins, 0), coalesce(total_ratings, 0)
FROM public.leads WHERE origem = 'app';
DELETE FROM public.leads WHERE origem = 'app';

-- O reset do ranking continua chamando "salvar leads": vira só números, sem nome nem telefone
CREATE OR REPLACE FUNCTION public.leads_desvia_reset()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.origem = 'pms' THEN
    RETURN NEW;
  END IF;
  INSERT INTO public.ranking_participantes (total_points, total_checkins, total_ratings)
  VALUES (coalesce(NEW.total_points, 0), coalesce(NEW.total_checkins, 0), coalesce(NEW.total_ratings, 0));
  RETURN NULL;
END $$;

DROP TRIGGER IF EXISTS trg_leads_desvia_reset ON public.leads;
CREATE TRIGGER trg_leads_desvia_reset
  BEFORE INSERT ON public.leads
  FOR EACH ROW EXECUTE FUNCTION public.leads_desvia_reset();

-- Estatísticas por período passam a contar pela tabela nova
CREATE OR REPLACE FUNCTION public.admin_period_stats(p_limit int DEFAULT 5)
RETURNS TABLE (period_number int, start_date date, end_date date, participants bigint, points bigint, checkins bigint)
LANGUAGE sql STABLE SET search_path = public AS $$
  WITH p AS (
    SELECT rp.period_number, rp.start_date, rp.end_date, rp.is_active, rp.created_at AS t0,
           lead(rp.created_at) OVER (ORDER BY rp.period_number) AS t1
    FROM public.ranking_periods rp
  )
  SELECT p.period_number, p.start_date, (p.t1 AT TIME ZONE 'America/Sao_Paulo')::date,
         (SELECT count(*) FROM public.ranking_participantes l WHERE l.created_at > p.t0 AND l.created_at <= p.t1),
         (SELECT coalesce(sum(l.total_points), 0)::bigint FROM public.ranking_participantes l WHERE l.created_at > p.t0 AND l.created_at <= p.t1),
         (SELECT count(*) FROM public.all_checkins x WHERE x.checked_in_at >= p.t0 AND x.checked_in_at < p.t1)
  FROM p
  WHERE NOT coalesce(p.is_active, false) AND p.t1 IS NOT NULL
  ORDER BY p.period_number DESC
  LIMIT p_limit;
$$;
GRANT EXECUTE ON FUNCTION public.admin_period_stats(int) TO authenticated;

-- 4) Telefone do titular da reserva (marcado pelo TOTVS; se não vier marcado, pelo nome)
CREATE OR REPLACE FUNCTION public.pms_telefone_titular(p_reserva text, p_uh text, p_nome text)
RETURNS text LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  digits text;
BEGIN
  digits := (
    SELECT regexp_replace(coalesce(g.phone, ''), '[^0-9]', '', 'g')
    FROM public.pms_stay_guests g
    WHERE g.reservation_code = p_reserva AND g.uh = p_uh AND coalesce(g.phone, '') <> ''
      AND (g.is_main OR public.normalize_name(g.first_name || ' ' || g.surname) = public.normalize_name(p_nome))
    ORDER BY g.is_main DESC
    LIMIT 1
  );
  IF digits IS NULL OR length(digits) < 10 THEN
    RETURN NULL;
  END IF;
  IF length(digits) IN (10, 11) THEN
    digits := '55' || digits;
  END IF;
  RETURN digits;
END $$;
REVOKE ALL ON FUNCTION public.pms_telefone_titular(text, text, text) FROM public, anon, authenticated;

-- 5) Só vira lead quem tem telefone. Roda quando a reserva chega e quando chega o telefone
--    (a lista de pessoas do apto chega depois da reserva).
CREATE OR REPLACE FUNCTION public.pms_salvar_lead(p_reserva text, p_uh text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  s record;
  tel text;
BEGIN
  FOR s IN SELECT * FROM public.pms_stays WHERE reservation_code = p_reserva AND uh = p_uh LIMIT 1 LOOP
    tel := public.pms_telefone_titular(s.reservation_code, s.uh, s.guest_name);
    IF tel IS NULL THEN
      RETURN;
    END IF;
    INSERT INTO public.leads (origem, reservation_code, room_number, guest_name, phone,
                              arrival_date, departure_date, adults, children)
    VALUES ('pms', s.reservation_code, s.uh, initcap(lower(s.guest_name)), tel,
            s.arrival_date, s.departure_date, s.adults, s.children)
    ON CONFLICT (reservation_code, room_number) WHERE origem = 'pms' DO UPDATE SET
      guest_name = excluded.guest_name,
      phone = excluded.phone,
      arrival_date = excluded.arrival_date,
      departure_date = excluded.departure_date,
      adults = excluded.adults,
      children = excluded.children,
      updated_at = now();
  END LOOP;
END $$;
REVOKE ALL ON FUNCTION public.pms_salvar_lead(text, text) FROM public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.pms_lead_da_reserva()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM public.pms_salvar_lead(NEW.reservation_code, NEW.uh);
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_pms_lead_da_reserva ON public.pms_stays;
CREATE TRIGGER trg_pms_lead_da_reserva
  AFTER INSERT OR UPDATE ON public.pms_stays
  FOR EACH ROW EXECUTE FUNCTION public.pms_lead_da_reserva();

CREATE OR REPLACE FUNCTION public.pms_lead_telefone()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF coalesce(NEW.phone, '') <> '' THEN
    PERFORM public.pms_salvar_lead(NEW.reservation_code, NEW.uh);
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_pms_lead_telefone ON public.pms_stay_guests;
CREATE TRIGGER trg_pms_lead_telefone
  AFTER INSERT ON public.pms_stay_guests
  FOR EACH ROW EXECUTE FUNCTION public.pms_lead_telefone();

-- 6) Já cria os leads de quem está hospedado agora
DELETE FROM public.leads WHERE origem = 'pms' AND phone IS NULL;
UPDATE public.pms_stays SET status = status;

-- ===== 20261018170000_passeios.sql =====
-- Passeios na região: lugares cadastrados pelo hotel no painel (aba "Passeios").
-- As fotos ficam no mesmo armazenamento dos anúncios, na pasta passeios/.

CREATE TABLE IF NOT EXISTS public.passeios (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  nome text NOT NULL,
  cidade text NOT NULL DEFAULT '',
  categoria text NOT NULL DEFAULT 'natureza',
  resumo text NOT NULL DEFAULT '',
  descricao text NOT NULL DEFAULT '',
  distancia text NOT NULL DEFAULT '',
  duracao text NOT NULL DEFAULT '',
  funcionamento text NOT NULL DEFAULT '',
  preco text NOT NULL DEFAULT '',
  dicas text NOT NULL DEFAULT '',
  mapa text NOT NULL DEFAULT '',
  criancas boolean NOT NULL DEFAULT false,
  chuva boolean NOT NULL DEFAULT false,
  agendar boolean NOT NULL DEFAULT false,
  imagem text,
  ativo boolean NOT NULL DEFAULT true,
  ordem integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS passeios_ordem_idx ON public.passeios (ordem);

ALTER TABLE public.passeios ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Todos veem passeios ativos" ON public.passeios;
CREATE POLICY "Todos veem passeios ativos" ON public.passeios
  FOR SELECT USING (ativo OR public.has_role(auth.uid(), 'gestor'::app_role));
DROP POLICY IF EXISTS "Gestores gerenciam passeios" ON public.passeios;
CREATE POLICY "Gestores gerenciam passeios" ON public.passeios
  FOR ALL TO authenticated
  USING (public.has_role(auth.uid(), 'gestor'::app_role))
  WITH CHECK (public.has_role(auth.uid(), 'gestor'::app_role));

-- Exemplos para começar (desligados: confira, troque a foto e ligue no painel)
INSERT INTO public.passeios (nome, cidade, categoria, resumo, descricao, distancia, duracao, funcionamento, preco, dicas, mapa, criancas, chuva, agendar, ativo, ordem)
SELECT * FROM (VALUES
  ('Centro Histórico de Vassouras', 'Vassouras', 'historia',
   'Casarões do tempo do café, praça arborizada e igreja matriz.',
   'Passeio a pé pelo centro de uma das cidades mais importantes do ciclo do café. A praça é ótima para um sorvete e para as crianças correrem.',
   '≈ 40 min de carro', '2 a 3 horas', 'Todos os dias', 'Gratuito',
   E'Vá de manhã, quando está mais fresco\nLeve calçado confortável', 'Centro Histórico Vassouras RJ', true, false, false, false, 1),
  ('Lago de Javary', 'Miguel Pereira', 'natureza',
   'Lago cercado de verde, bom para caminhar e fazer piquenique.',
   'Um dos cartões-postais de Miguel Pereira, com caminho ao redor do lago, bancos e quiosques.',
   '≈ 35 min de carro', '1 a 2 horas', 'Todos os dias, de dia', 'Gratuito',
   E'Leve repelente\nFim de tarde tem a luz mais bonita', 'Lago de Javary Miguel Pereira RJ', true, false, false, false, 2),
  ('Conservatória', 'Valença', 'historia',
   'A cidade das serestas: música pelas ruas nas noites de fim de semana.',
   'Distrito de Valença famoso pelas serestas e serenatas nas noites de sexta e sábado, com restaurantes de comida caseira.',
   '≈ 1h30 de carro', 'Noite ou dia inteiro', 'Serestas às sextas e sábados à noite', 'Gratuito',
   E'Melhor no fim de semana\nReserve o restaurante antes', 'Conservatória Valença RJ', false, false, false, false, 3)
) AS v
WHERE NOT EXISTS (SELECT 1 FROM public.passeios);

-- ===== 20261019180000_login_demo.sql =====
-- Acesso de demonstração para a análise da Play Store: apto 9999 + sobrenome Demonstracao.
-- Não precisa existir no TOTVS; cria um hóspede de teste com 0 pontos.
CREATE OR REPLACE FUNCTION public.guest_login_pms(p_uh text, p_surname text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  st record;
  g record;
  sg record;
  wanted text[];
  name_words text[];
  w text;
  ok boolean;
  found_stay boolean := false;
  found_guest boolean := false;
  short_name text;
  new_pin text;
  tries integer := 0;
BEGIN
  IF public.login_bloqueado(p_uh) THEN
    RAISE EXCEPTION 'BLOQUEADO' USING ERRCODE = 'P0001';
  END IF;

  -- Acesso de demonstração (análise da Play Store): apto 9999, sobrenome Demonstracao
  IF ltrim(trim(p_uh), '0') = '9999' AND public.normalize_name(p_surname) = 'demonstracao' THEN
    FOR g IN SELECT * FROM public.guests WHERE pms_stay_key = 'DEMO|9999' LIMIT 1 LOOP
      found_guest := true;
    END LOOP;
    IF found_guest THEN
      RETURN to_jsonb(g) - 'pin_code';
    END IF;
    LOOP
      tries := tries + 1;
      new_pin := lpad((floor(random() * 10000))::int::text, 4, '0');
      BEGIN
        FOR g IN
          INSERT INTO public.guests (name, room_number, pin_code, total_points, pms_stay_key)
          VALUES ('Hóspede Demonstração', '9999', new_pin, 0, 'DEMO|9999')
          RETURNING *
        LOOP
          found_guest := true;
        END LOOP;
        EXIT;
      EXCEPTION WHEN unique_violation THEN
        IF tries >= 20 THEN
          RAISE;
        END IF;
      END;
    END LOOP;
    RETURN (to_jsonb(g) - 'pin_code') || jsonb_build_object('is_new', true);
  END IF;

  wanted := array(
    SELECT x FROM unnest(string_to_array(public.normalize_name(p_surname), ' ')) AS x
    WHERE length(x) > 1 AND x NOT IN ('de', 'da', 'do', 'dos', 'das', 'e')
  );
  IF coalesce(array_length(wanted, 1), 0) = 0 THEN
    PERFORM public.login_registrar(p_uh, false);
    RETURN NULL;
  END IF;

  FOR st IN
    SELECT * FROM public.pms_stays
    WHERE ltrim(trim(uh), '0') = ltrim(trim(p_uh), '0')
      AND (departure_date IS NULL OR departure_date > now() - interval '12 hours')
    ORDER BY arrival_date DESC
  LOOP
    -- 1) sobrenomes do titular (todas as palavras menos o primeiro nome)
    name_words := (string_to_array(public.normalize_name(st.guest_name), ' '))[2:];
    ok := true;
    FOREACH w IN ARRAY wanted LOOP
      IF NOT (w = ANY(name_words)) THEN
        ok := false;
      END IF;
    END LOOP;

    -- 2) sobrenome de qualquer outra pessoa do apto
    IF NOT ok THEN
      FOR sg IN
        SELECT surname FROM public.pms_stay_guests
        WHERE reservation_code = st.reservation_code AND uh = st.uh
      LOOP
        name_words := string_to_array(public.normalize_name(sg.surname), ' ');
        ok := true;
        FOREACH w IN ARRAY wanted LOOP
          IF NOT (w = ANY(name_words)) THEN
            ok := false;
          END IF;
        END LOOP;
        EXIT WHEN ok;
      END LOOP;
    END IF;

    IF ok THEN
      found_stay := true;
      EXIT;
    END IF;
  END LOOP;

  IF NOT found_stay THEN
    PERFORM public.login_registrar(p_uh, false);
    RETURN NULL;
  END IF;

  -- já existe hóspede ligado a esta reserva? (a família usa a mesma conta)
  FOR g IN
    SELECT * FROM public.guests WHERE pms_stay_key = st.reservation_code || '|' || st.uh
  LOOP
    found_guest := true;
  END LOOP;

  PERFORM public.login_registrar(p_uh, true);

  IF found_guest THEN
    RETURN to_jsonb(g) - 'pin_code';
  END IF;

  -- cria o hóspede: primeiro nome + último sobrenome do titular (é o que aparece no ranking)
  short_name := initcap(split_part(trim(st.guest_name), ' ', 1));
  IF array_length(string_to_array(trim(st.guest_name), ' '), 1) > 1 THEN
    short_name := short_name || ' ' || initcap(
      (string_to_array(trim(st.guest_name), ' '))[array_length(string_to_array(trim(st.guest_name), ' '), 1)]
    );
  END IF;

  LOOP
    tries := tries + 1;
    new_pin := lpad((floor(random() * 10000))::int::text, 4, '0');
    BEGIN
      FOR g IN
        INSERT INTO public.guests (name, room_number, pin_code, total_points, pms_stay_key)
        VALUES (short_name, st.uh, new_pin, 50, st.reservation_code || '|' || st.uh)
        RETURNING *
      LOOP
        found_guest := true;
      END LOOP;
      EXIT;
    EXCEPTION WHEN unique_violation THEN
      IF tries >= 20 THEN
        RAISE;
      END IF;
    END;
  END LOOP;

  RETURN (to_jsonb(g) - 'pin_code') || jsonb_build_object('is_new', true);
END;
$$;
REVOKE ALL ON FUNCTION public.guest_login_pms(text, text) FROM public;
GRANT EXECUTE ON FUNCTION public.guest_login_pms(text, text) TO anon, authenticated;

-- ===== 20261019200000_notificacoes_push.sql =====
-- Notificações push enviadas pelo admin (aba "Notificações").
-- O hóspede ativa no app; o gestor escreve a mensagem e escolhe para quem vai.

-- 1) Inscrições: só o gestor lê/apaga direto. O hóspede usa as funções abaixo.
DROP POLICY IF EXISTS "Users can insert their own subscriptions" ON public.push_subscriptions;
DROP POLICY IF EXISTS "Users can view their own subscriptions" ON public.push_subscriptions;
DROP POLICY IF EXISTS "Users can delete their own subscriptions" ON public.push_subscriptions;
DROP POLICY IF EXISTS "Gestor gerencia inscricoes push" ON public.push_subscriptions;
CREATE POLICY "Gestor gerencia inscricoes push" ON public.push_subscriptions
  FOR ALL USING (public.has_role(auth.uid(), 'gestor'::app_role))
  WITH CHECK (public.has_role(auth.uid(), 'gestor'::app_role));

-- 2) Histórico de envios
CREATE TABLE IF NOT EXISTS public.push_envios (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  titulo text NOT NULL,
  mensagem text NOT NULL,
  publico text NOT NULL,
  apto text,
  link text,
  total integer NOT NULL DEFAULT 0,
  enviados integer NOT NULL DEFAULT 0,
  falhas integer NOT NULL DEFAULT 0,
  enviado_por uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.push_envios ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Gestor ve envios push" ON public.push_envios;
CREATE POLICY "Gestor ve envios push" ON public.push_envios
  FOR SELECT USING (public.has_role(auth.uid(), 'gestor'::app_role));

-- 3) Hóspede ativa as notificações neste aparelho
CREATE OR REPLACE FUNCTION public.push_inscrever(p_guest_id uuid, p_endpoint text, p_p256dh text, p_auth text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_endpoint IS NULL OR p_endpoint !~ '^https://' OR coalesce(p_p256dh, '') = '' OR coalesce(p_auth, '') = '' THEN
    RETURN false;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.guests WHERE id = p_guest_id) THEN
    RETURN false;
  END IF;
  -- O aparelho passa a valer só para o hóspede que está logado nele
  DELETE FROM public.push_subscriptions WHERE endpoint = p_endpoint AND guest_id <> p_guest_id;
  INSERT INTO public.push_subscriptions (guest_id, endpoint, p256dh, auth)
  VALUES (p_guest_id, p_endpoint, p_p256dh, p_auth)
  ON CONFLICT (guest_id, endpoint) DO UPDATE
    SET p256dh = excluded.p256dh, auth = excluded.auth, updated_at = now();
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.push_inscrever(uuid, text, text, text) FROM public;
GRANT EXECUTE ON FUNCTION public.push_inscrever(uuid, text, text, text) TO anon, authenticated;

-- 4) Hóspede desativa neste aparelho
CREATE OR REPLACE FUNCTION public.push_cancelar(p_endpoint text)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  DELETE FROM public.push_subscriptions WHERE endpoint = p_endpoint;
$$;
REVOKE ALL ON FUNCTION public.push_cancelar(text) FROM public;
GRANT EXECUTE ON FUNCTION public.push_cancelar(text) TO anon, authenticated;

-- 5) Quem recebe: hospedados agora, só quem tem criança, ou um apartamento
CREATE OR REPLACE FUNCTION public.push_alvos(p_publico text, p_apto text DEFAULT NULL)
RETURNS TABLE (id uuid, endpoint text, p256dh text, auth text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT ps.id, ps.endpoint, ps.p256dh, ps.auth
  FROM public.push_subscriptions ps
  JOIN public.guests g ON g.id = ps.guest_id
  WHERE CASE
    WHEN p_publico = 'apto' THEN
      ltrim(trim(g.room_number), '0') = ltrim(trim(coalesce(p_apto, '')), '0') AND coalesce(trim(p_apto), '') <> ''
    WHEN p_publico IN ('hospedados', 'criancas') THEN EXISTS (
      SELECT 1 FROM public.pms_stays s
      WHERE s.reservation_code || '|' || s.uh = g.pms_stay_key
        AND (s.departure_date IS NULL OR s.departure_date > now() - interval '12 hours')
        AND (s.arrival_date IS NULL OR s.arrival_date < now() + interval '1 day')
        AND (p_publico = 'hospedados' OR s.children > 0)
    )
    ELSE false
  END;
$$;
REVOKE ALL ON FUNCTION public.push_alvos(text, text) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.push_alvos(text, text) TO service_role;

-- 6) Contagem de aparelhos para a tela do admin
CREATE OR REPLACE FUNCTION public.push_contagem(p_apto text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.has_role(auth.uid(), 'gestor'::app_role) THEN
    RAISE EXCEPTION 'Apenas gestores';
  END IF;
  RETURN jsonb_build_object(
    'hospedados', (SELECT count(*) FROM public.push_alvos('hospedados')),
    'criancas', (SELECT count(*) FROM public.push_alvos('criancas')),
    'apto', CASE WHEN coalesce(trim(p_apto), '') = '' THEN 0 ELSE (SELECT count(*) FROM public.push_alvos('apto', p_apto)) END
  );
END;
$$;
REVOKE ALL ON FUNCTION public.push_contagem(text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.push_contagem(text) TO authenticated;

-- ===== 20261019210000_apto_com_letra.sql =====
-- Apartamentos com letra (ex.: C02): o login aceita maiúscula/minúscula, espaço, hífen e zero à esquerda.
-- "c02", "C-02", "C 2" e "C002" encontram o "C02" do TOTVS.
CREATE OR REPLACE FUNCTION public.normalizar_uh(p_uh text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT regexp_replace(upper(regexp_replace(coalesce(p_uh, ''), '[^0-9A-Za-z]', '', 'g')), '^([A-Z]*)0+([0-9])', '\1\2')
$$;

CREATE OR REPLACE FUNCTION public.guest_login_pms(p_uh text, p_surname text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  st record;
  g record;
  sg record;
  wanted text[];
  name_words text[];
  w text;
  ok boolean;
  found_stay boolean := false;
  found_guest boolean := false;
  short_name text;
  new_pin text;
  tries integer := 0;
BEGIN
  IF public.login_bloqueado(p_uh) THEN
    RAISE EXCEPTION 'BLOQUEADO' USING ERRCODE = 'P0001';
  END IF;

  -- Acesso de demonstração (análise da Play Store): apto 9999, sobrenome Demonstracao
  IF public.normalizar_uh(p_uh) = '9999' AND public.normalize_name(p_surname) = 'demonstracao' THEN
    FOR g IN SELECT * FROM public.guests WHERE pms_stay_key = 'DEMO|9999' LIMIT 1 LOOP
      found_guest := true;
    END LOOP;
    IF found_guest THEN
      RETURN to_jsonb(g) - 'pin_code';
    END IF;
    LOOP
      tries := tries + 1;
      new_pin := lpad((floor(random() * 10000))::int::text, 4, '0');
      BEGIN
        FOR g IN
          INSERT INTO public.guests (name, room_number, pin_code, total_points, pms_stay_key)
          VALUES ('Hóspede Demonstração', '9999', new_pin, 0, 'DEMO|9999')
          RETURNING *
        LOOP
          found_guest := true;
        END LOOP;
        EXIT;
      EXCEPTION WHEN unique_violation THEN
        IF tries >= 20 THEN
          RAISE;
        END IF;
      END;
    END LOOP;
    RETURN (to_jsonb(g) - 'pin_code') || jsonb_build_object('is_new', true);
  END IF;

  wanted := array(
    SELECT x FROM unnest(string_to_array(public.normalize_name(p_surname), ' ')) AS x
    WHERE length(x) > 1 AND x NOT IN ('de', 'da', 'do', 'dos', 'das', 'e')
  );
  IF coalesce(array_length(wanted, 1), 0) = 0 THEN
    PERFORM public.login_registrar(p_uh, false);
    RETURN NULL;
  END IF;

  FOR st IN
    SELECT * FROM public.pms_stays
    WHERE public.normalizar_uh(uh) = public.normalizar_uh(p_uh)
      AND (departure_date IS NULL OR departure_date > now() - interval '12 hours')
    ORDER BY arrival_date DESC
  LOOP
    -- 1) sobrenomes do titular (todas as palavras menos o primeiro nome)
    name_words := (string_to_array(public.normalize_name(st.guest_name), ' '))[2:];
    ok := true;
    FOREACH w IN ARRAY wanted LOOP
      IF NOT (w = ANY(name_words)) THEN
        ok := false;
      END IF;
    END LOOP;

    -- 2) sobrenome de qualquer outra pessoa do apto
    IF NOT ok THEN
      FOR sg IN
        SELECT surname FROM public.pms_stay_guests
        WHERE reservation_code = st.reservation_code AND uh = st.uh
      LOOP
        name_words := string_to_array(public.normalize_name(sg.surname), ' ');
        ok := true;
        FOREACH w IN ARRAY wanted LOOP
          IF NOT (w = ANY(name_words)) THEN
            ok := false;
          END IF;
        END LOOP;
        EXIT WHEN ok;
      END LOOP;
    END IF;

    IF ok THEN
      found_stay := true;
      EXIT;
    END IF;
  END LOOP;

  IF NOT found_stay THEN
    PERFORM public.login_registrar(p_uh, false);
    RETURN NULL;
  END IF;

  -- já existe hóspede ligado a esta reserva? (a família usa a mesma conta)
  FOR g IN
    SELECT * FROM public.guests WHERE pms_stay_key = st.reservation_code || '|' || st.uh
  LOOP
    found_guest := true;
  END LOOP;

  PERFORM public.login_registrar(p_uh, true);

  IF found_guest THEN
    RETURN to_jsonb(g) - 'pin_code';
  END IF;

  -- cria o hóspede: primeiro nome + último sobrenome do titular (é o que aparece no ranking)
  short_name := initcap(split_part(trim(st.guest_name), ' ', 1));
  IF array_length(string_to_array(trim(st.guest_name), ' '), 1) > 1 THEN
    short_name := short_name || ' ' || initcap(
      (string_to_array(trim(st.guest_name), ' '))[array_length(string_to_array(trim(st.guest_name), ' '), 1)]
    );
  END IF;

  LOOP
    tries := tries + 1;
    new_pin := lpad((floor(random() * 10000))::int::text, 4, '0');
    BEGIN
      FOR g IN
        INSERT INTO public.guests (name, room_number, pin_code, total_points, pms_stay_key)
        VALUES (short_name, st.uh, new_pin, 50, st.reservation_code || '|' || st.uh)
        RETURNING *
      LOOP
        found_guest := true;
      END LOOP;
      EXIT;
    EXCEPTION WHEN unique_violation THEN
      IF tries >= 20 THEN
        RAISE;
      END IF;
    END;
  END LOOP;

  RETURN (to_jsonb(g) - 'pin_code') || jsonb_build_object('is_new', true);
END;
$$;
REVOKE ALL ON FUNCTION public.guest_login_pms(text, text) FROM public;
GRANT EXECUTE ON FUNCTION public.guest_login_pms(text, text) TO anon, authenticated;

-- Notificações para um apartamento: mesma regra
CREATE OR REPLACE FUNCTION public.push_alvos(p_publico text, p_apto text DEFAULT NULL)
RETURNS TABLE (id uuid, endpoint text, p256dh text, auth text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT ps.id, ps.endpoint, ps.p256dh, ps.auth
  FROM public.push_subscriptions ps
  JOIN public.guests g ON g.id = ps.guest_id
  WHERE CASE
    WHEN p_publico = 'apto' THEN
      public.normalizar_uh(g.room_number) = public.normalizar_uh(p_apto) AND public.normalizar_uh(p_apto) <> ''
    WHEN p_publico IN ('hospedados', 'criancas') THEN EXISTS (
      SELECT 1 FROM public.pms_stays s
      WHERE s.reservation_code || '|' || s.uh = g.pms_stay_key
        AND (s.departure_date IS NULL OR s.departure_date > now() - interval '12 hours')
        AND (s.arrival_date IS NULL OR s.arrival_date < now() + interval '1 day')
        AND (p_publico = 'hospedados' OR s.children > 0)
    )
    ELSE false
  END;
$$;
REVOKE ALL ON FUNCTION public.push_alvos(text, text) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.push_alvos(text, text) TO service_role;

-- ===== 20261023100000_brinde_tripadvisor.sql =====
-- Brinde TripAdvisor: depois de 3 avaliações boas (4 ou 5 estrelas) no app,
-- o hóspede vê o convite para avaliar no TripAdvisor e um código para retirar o brinde na recepção.

CREATE TABLE IF NOT EXISTS public.brindes_tripadvisor (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  guest_id uuid UNIQUE REFERENCES public.guests(id) ON DELETE SET NULL,
  codigo text NOT NULL,
  guest_name text,
  room_number text,
  liberado_em timestamptz NOT NULL DEFAULT now(),
  entregue_em timestamptz,
  entregue_por uuid
);
CREATE INDEX IF NOT EXISTS brindes_tripadvisor_codigo_idx ON public.brindes_tripadvisor (codigo);
ALTER TABLE public.brindes_tripadvisor ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Gestor gerencia brindes" ON public.brindes_tripadvisor;
CREATE POLICY "Gestor gerencia brindes" ON public.brindes_tripadvisor
  FOR ALL USING (public.has_role(auth.uid(), 'gestor'::app_role))
  WITH CHECK (public.has_role(auth.uid(), 'gestor'::app_role));

-- Situação do brinde do hóspede; libera (cria o código) quando atinge a meta
CREATE OR REPLACE FUNCTION public.brinde_status(p_guest_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  meta constant integer := 3;
  nota_minima constant integer := 4;
  n integer;
  b record;
  g record;
  novo text;
  tentativas integer := 0;
BEGIN
  SELECT * INTO g FROM public.guests WHERE id = p_guest_id;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('liberado', false, 'boas', 0, 'meta', meta);
  END IF;

  n := (SELECT count(*) FROM public.activity_ratings WHERE guest_id = p_guest_id AND rating >= nota_minima);

  SELECT * INTO b FROM public.brindes_tripadvisor WHERE guest_id = p_guest_id;
  IF NOT FOUND AND n >= meta THEN
    LOOP
      tentativas := tentativas + 1;
      novo := lpad((floor(random() * 10000))::int::text, 4, '0');
      -- código único entre os brindes ainda não entregues
      EXIT WHEN NOT EXISTS (SELECT 1 FROM public.brindes_tripadvisor WHERE codigo = novo AND entregue_em IS NULL)
        OR tentativas >= 30;
    END LOOP;
    INSERT INTO public.brindes_tripadvisor (guest_id, codigo, guest_name, room_number)
    VALUES (p_guest_id, novo, g.name, g.room_number)
    ON CONFLICT (guest_id) DO NOTHING;
    SELECT * INTO b FROM public.brindes_tripadvisor WHERE guest_id = p_guest_id;
  END IF;

  IF b.id IS NULL THEN
    RETURN jsonb_build_object('liberado', false, 'boas', n, 'meta', meta);
  END IF;
  RETURN jsonb_build_object(
    'liberado', true,
    'boas', n,
    'meta', meta,
    'codigo', b.codigo,
    'entregue', b.entregue_em IS NOT NULL
  );
END;
$$;
REVOKE ALL ON FUNCTION public.brinde_status(uuid) FROM public;
GRANT EXECUTE ON FUNCTION public.brinde_status(uuid) TO anon, authenticated;

-- ===== 20261023110000_popups.sql =====
-- Popup de boas-vindas/promoção: aparece uma vez por aparelho enquanto estiver no período cadastrado.
CREATE TABLE IF NOT EXISTS public.popups (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  titulo text NOT NULL,
  mensagem text NOT NULL DEFAULT '',
  imagem text,
  botao_texto text,
  botao_link text,
  inicio date NOT NULL DEFAULT ((now() AT TIME ZONE 'America/Sao_Paulo')::date),
  dias integer NOT NULL DEFAULT 7 CHECK (dias BETWEEN 1 AND 365),
  publico text NOT NULL DEFAULT 'todos' CHECK (publico IN ('todos', 'hospedes')),
  ativo boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.popups ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Popups no ar sao publicos" ON public.popups;
CREATE POLICY "Popups no ar sao publicos" ON public.popups
  FOR SELECT USING (
    ativo
    AND (now() AT TIME ZONE 'America/Sao_Paulo')::date >= inicio
    AND (now() AT TIME ZONE 'America/Sao_Paulo')::date < inicio + dias
  );

DROP POLICY IF EXISTS "Gestor gerencia popups" ON public.popups;
CREATE POLICY "Gestor gerencia popups" ON public.popups
  FOR ALL USING (public.has_role(auth.uid(), 'gestor'::app_role))
  WITH CHECK (public.has_role(auth.uid(), 'gestor'::app_role));

DROP TRIGGER IF EXISTS update_popups_updated_at ON public.popups;
CREATE TRIGGER update_popups_updated_at BEFORE UPDATE ON public.popups
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ===== 20261023120000_push_todos.sql =====
-- Notificações para "todos que têm o app com avisos ativos", incluindo ex-hóspedes.
-- Antes, a inscrição era apagada junto com o cadastro do hóspede (fechamento da semana).
-- Agora ela fica guardada sem o vínculo, e quem nunca entrou com o apto também pode ativar.

ALTER TABLE public.push_subscriptions DROP CONSTRAINT IF EXISTS push_subscriptions_guest_id_fkey;
ALTER TABLE public.push_subscriptions
  ADD CONSTRAINT push_subscriptions_guest_id_fkey
  FOREIGN KEY (guest_id) REFERENCES public.guests(id) ON DELETE SET NULL;

-- Um registro por aparelho
DELETE FROM public.push_subscriptions a
USING public.push_subscriptions b
WHERE a.endpoint = b.endpoint
  AND (a.updated_at < b.updated_at OR (a.updated_at = b.updated_at AND a.ctid < b.ctid));
CREATE UNIQUE INDEX IF NOT EXISTS push_subscriptions_endpoint_key ON public.push_subscriptions (endpoint);

-- Ativar neste aparelho (com ou sem hóspede logado)
CREATE OR REPLACE FUNCTION public.push_inscrever(p_guest_id uuid, p_endpoint text, p_p256dh text, p_auth text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_endpoint IS NULL OR p_endpoint !~ '^https://' OR coalesce(p_p256dh, '') = '' OR coalesce(p_auth, '') = '' THEN
    RETURN false;
  END IF;
  IF p_guest_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.guests WHERE id = p_guest_id) THEN
    RETURN false;
  END IF;
  INSERT INTO public.push_subscriptions (guest_id, endpoint, p256dh, auth)
  VALUES (p_guest_id, p_endpoint, p_p256dh, p_auth)
  ON CONFLICT (endpoint) DO UPDATE
    SET guest_id = coalesce(excluded.guest_id, public.push_subscriptions.guest_id),
        p256dh = excluded.p256dh,
        auth = excluded.auth,
        updated_at = now();
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.push_inscrever(uuid, text, text, text) FROM public;
GRANT EXECUTE ON FUNCTION public.push_inscrever(uuid, text, text, text) TO anon, authenticated;

-- Quem recebe: + "todos"
CREATE OR REPLACE FUNCTION public.push_alvos(p_publico text, p_apto text DEFAULT NULL)
RETURNS TABLE (id uuid, endpoint text, p256dh text, auth text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT ps.id, ps.endpoint, ps.p256dh, ps.auth
  FROM public.push_subscriptions ps
  LEFT JOIN public.guests g ON g.id = ps.guest_id
  WHERE CASE
    WHEN p_publico = 'todos' THEN true
    WHEN p_publico = 'apto' THEN
      g.id IS NOT NULL AND public.normalizar_uh(g.room_number) = public.normalizar_uh(p_apto) AND public.normalizar_uh(p_apto) <> ''
    WHEN p_publico IN ('hospedados', 'criancas') THEN g.id IS NOT NULL AND EXISTS (
      SELECT 1 FROM public.pms_stays s
      WHERE s.reservation_code || '|' || s.uh = g.pms_stay_key
        AND (s.departure_date IS NULL OR s.departure_date > now() - interval '12 hours')
        AND (s.arrival_date IS NULL OR s.arrival_date < now() + interval '1 day')
        AND (p_publico = 'hospedados' OR s.children > 0)
    )
    ELSE false
  END;
$$;
REVOKE ALL ON FUNCTION public.push_alvos(text, text) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.push_alvos(text, text) TO service_role;

CREATE OR REPLACE FUNCTION public.push_contagem(p_apto text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.has_role(auth.uid(), 'gestor'::app_role) THEN
    RAISE EXCEPTION 'Apenas gestores';
  END IF;
  RETURN jsonb_build_object(
    'todos', (SELECT count(*) FROM public.push_subscriptions),
    'hospedados', (SELECT count(*) FROM public.push_alvos('hospedados')),
    'criancas', (SELECT count(*) FROM public.push_alvos('criancas')),
    'apto', CASE WHEN coalesce(trim(p_apto), '') = '' THEN 0 ELSE (SELECT count(*) FROM public.push_alvos('apto', p_apto)) END
  );
END;
$$;
REVOKE ALL ON FUNCTION public.push_contagem(text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.push_contagem(text) TO authenticated;

-- ===== 20261023130000_pontos_atomicos.sql =====
-- Pontos dos jogos somados no banco (antes o app gravava "pontos que eu tinha + ganhos",
-- usando um valor antigo guardado no celular; com outro celular da família ou uma avaliação no meio,
-- isso apagava pontos já ganhos).
CREATE OR REPLACE FUNCTION public.somar_pontos(p_guest_id uuid, p_pontos integer)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  novo integer;
BEGIN
  IF p_pontos IS NULL OR p_pontos <= 0 OR p_pontos > 100 THEN
    RAISE EXCEPTION 'Pontos inválidos';
  END IF;
  UPDATE public.guests
  SET total_points = coalesce(total_points, 0) + p_pontos
  WHERE id = p_guest_id
  RETURNING total_points INTO novo;
  RETURN novo;
END;
$$;
REVOKE ALL ON FUNCTION public.somar_pontos(uuid, integer) FROM public;
GRANT EXECUTE ON FUNCTION public.somar_pontos(uuid, integer) TO anon, authenticated;

-- ===== 20261101100000_whatsapp_atendimento.sql =====
-- Atendimento pelo WhatsApp do app:
-- 1) a equipe manda mensagem para um apartamento pelo admin (sai pelo número do app);
-- 2) quando alguém responde o número do app, o sistema identifica o hóspede
--    e encaminha a mensagem para os números de atendimento cadastrados.

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Chave secreta do endereço que a Evolution chama quando chega mensagem
ALTER TABLE public.whatsapp_config
  ADD COLUMN IF NOT EXISTS webhook_token text NOT NULL DEFAULT encode(gen_random_bytes(18), 'hex'),
  ADD COLUMN IF NOT EXISTS encaminhar_respostas boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS encaminhar_desconhecidos boolean NOT NULL DEFAULT true;

-- Números que recebem as respostas dos hóspedes (dá para trocar quando quiser no admin)
CREATE TABLE IF NOT EXISTS public.atendimento_numeros (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  nome text NOT NULL,
  telefone text NOT NULL,
  ativo boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.atendimento_numeros ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Gestor gerencia numeros de atendimento" ON public.atendimento_numeros;
CREATE POLICY "Gestor gerencia numeros de atendimento" ON public.atendimento_numeros
  FOR ALL USING (public.has_role(auth.uid(), 'gestor'::app_role))
  WITH CHECK (public.has_role(auth.uid(), 'gestor'::app_role));

-- Histórico das mensagens (enviadas pela equipe e recebidas dos hóspedes)
CREATE TABLE IF NOT EXISTS public.whatsapp_mensagens (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  direcao text NOT NULL CHECK (direcao IN ('saida', 'entrada')),
  telefone text NOT NULL,
  uh text,
  reservation_code text,
  guest_name text,
  texto text NOT NULL,
  wa_id text UNIQUE,
  encaminhada boolean NOT NULL DEFAULT false,
  enviado_por uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS whatsapp_mensagens_created_idx ON public.whatsapp_mensagens (created_at DESC);
ALTER TABLE public.whatsapp_mensagens ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Equipe ve mensagens whatsapp" ON public.whatsapp_mensagens;
CREATE POLICY "Equipe ve mensagens whatsapp" ON public.whatsapp_mensagens
  FOR SELECT USING (
    public.has_role(auth.uid(), 'gestor'::app_role) OR public.has_role(auth.uid(), 'recreador'::app_role)
  );

-- Telefone em formato comparável: DDD + últimos 8 dígitos
-- (no WhatsApp alguns celulares brasileiros aparecem sem o 9 da frente)
CREATE OR REPLACE FUNCTION public.tel_chave(p_tel text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  WITH d AS (SELECT regexp_replace(coalesce(p_tel, ''), '[^0-9]', '', 'g') AS n),
  s AS (SELECT CASE WHEN n LIKE '55%' AND length(n) >= 12 THEN substr(n, 3) ELSE n END AS n FROM d)
  SELECT CASE WHEN length(n) >= 10 THEN left(n, 2) || right(n, 8) ELSE n END FROM s
$$;

-- Telefone do titular de um apartamento hospedado (para a equipe mandar mensagem)
CREATE OR REPLACE FUNCTION public.whatsapp_telefone_quarto(p_reserva text, p_uh text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  s record;
  tel text;
BEGIN
  SELECT * INTO s FROM public.pms_stays WHERE reservation_code = p_reserva AND uh = p_uh LIMIT 1;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  -- 1) titular (ou quem tiver telefone) na lista de pessoas do TOTVS
  tel := (
    SELECT regexp_replace(g.phone, '[^0-9]', '', 'g')
    FROM public.pms_stay_guests g
    WHERE g.reservation_code = s.reservation_code AND g.uh = s.uh
      AND length(regexp_replace(coalesce(g.phone, ''), '[^0-9]', '', 'g')) >= 10
    ORDER BY g.is_main DESC
    LIMIT 1
  );
  -- 2) telefone que o hóspede cadastrou no app (lembretes)
  IF tel IS NULL THEN
    tel := (
      SELECT regexp_replace(gu.phone, '[^0-9]', '', 'g')
      FROM public.guests gu
      WHERE gu.pms_stay_key = s.reservation_code || '|' || s.uh
        AND length(regexp_replace(coalesce(gu.phone, ''), '[^0-9]', '', 'g')) >= 10
      LIMIT 1
    );
  END IF;
  IF tel IS NOT NULL AND length(tel) IN (10, 11) THEN
    tel := '55' || tel;
  END IF;
  RETURN jsonb_build_object(
    'telefone', tel,
    'uh', s.uh,
    'reservation_code', s.reservation_code,
    'guest_name', initcap(lower(s.guest_name))
  );
END;
$$;
REVOKE ALL ON FUNCTION public.whatsapp_telefone_quarto(text, text) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.whatsapp_telefone_quarto(text, text) TO service_role;

-- Quem é o dono deste telefone? Primeiro quem está hospedado, depois ex-hóspedes (leads)
CREATE OR REPLACE FUNCTION public.whatsapp_identificar(p_tel text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  k text := public.tel_chave(p_tel);
  r jsonb;
BEGIN
  IF length(k) < 10 THEN
    RETURN NULL;
  END IF;

  -- Hospedado agora (ou saiu há pouco): pessoas do apto no TOTVS
  SELECT jsonb_build_object(
      'situacao', 'hospedado',
      'uh', s.uh, 'reservation_code', s.reservation_code,
      'guest_name', initcap(lower(s.guest_name)),
      'pessoa', initcap(lower(trim(g.first_name || ' ' || g.surname))),
      'arrival_date', s.arrival_date, 'departure_date', s.departure_date,
      'adults', s.adults, 'children', s.children)
  INTO r
  FROM public.pms_stay_guests g
  JOIN public.pms_stays s ON s.reservation_code = g.reservation_code AND s.uh = g.uh
  WHERE public.tel_chave(g.phone) = k
    AND (s.departure_date IS NULL OR s.departure_date > now() - interval '2 days')
  ORDER BY s.arrival_date DESC NULLS LAST
  LIMIT 1;
  IF r IS NOT NULL THEN
    RETURN r;
  END IF;

  -- Telefone cadastrado no app pelo hóspede
  SELECT jsonb_build_object(
      'situacao', 'hospedado',
      'uh', s.uh, 'reservation_code', s.reservation_code,
      'guest_name', initcap(lower(s.guest_name)), 'pessoa', gu.name,
      'arrival_date', s.arrival_date, 'departure_date', s.departure_date,
      'adults', s.adults, 'children', s.children)
  INTO r
  FROM public.guests gu
  JOIN public.pms_stays s ON s.reservation_code || '|' || s.uh = gu.pms_stay_key
  WHERE public.tel_chave(gu.phone) = k
  LIMIT 1;
  IF r IS NOT NULL THEN
    RETURN r;
  END IF;

  -- Ex-hóspede (contatos guardados)
  SELECT jsonb_build_object(
      'situacao', 'ex_hospede',
      'uh', l.room_number, 'reservation_code', l.reservation_code,
      'guest_name', l.guest_name,
      'arrival_date', l.arrival_date, 'departure_date', l.departure_date,
      'adults', l.adults, 'children', l.children)
  INTO r
  FROM public.leads l
  WHERE public.tel_chave(l.phone) = k
  ORDER BY l.arrival_date DESC NULLS LAST
  LIMIT 1;
  RETURN r;
END;
$$;
REVOKE ALL ON FUNCTION public.whatsapp_identificar(text) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.whatsapp_identificar(text) TO service_role;

-- 20261211100000_relatorio_pela_funcao.sql
-- Relatório da recreação passa a ser enviado pela função whatsapp-atendimento
-- (o envio direto do banco não chegava na Evolution).
GRANT EXECUTE ON FUNCTION public.build_recreation_report() TO service_role;

SELECT cron.unschedule(jobid) FROM cron.job WHERE jobname = 'relatorio-recreacao';
SELECT cron.schedule(
  'relatorio-recreacao',
  '0 * * * *',
  $job$
  SELECT net.http_post(
    url := 'https://exxcevxihbcgleopekvt.supabase.co/functions/v1/whatsapp-atendimento?relatorio=' || webhook_token,
    headers := '{"Content-Type": "application/json"}'::jsonb,
    body := '{}'::jsonb
  )
  FROM public.whatsapp_config
  WHERE is_active = true
  ORDER BY updated_at DESC
  LIMIT 1;
  $job$
);

-- 20261226120000_pms_lancamentos.sql
-- Lançamentos de cada apto (extrato da conta no TOTVS), enviados pelo script do PMS.
-- Gestores veem tudo; o hóspede vê o consumo do próprio apto pela função guest_lancamentos. Nomes de hóspedes não são guardados.
create table if not exists public.pms_lancamentos (
  id text primary key,                 -- billingAccountItemId do TOTVS
  uh text not null,
  reservation_code text,
  reservation_item_code text,
  data timestamptz,
  item text not null default '',
  quantidade text,
  categoria text,
  tipo text,
  tipo_id integer,
  valor numeric(12,2) not null default 0,
  estornado boolean not null default false,
  diaria boolean not null default false,
  produto boolean not null default false,
  origem text,
  conta_tipo text,
  titular boolean not null default false,
  lancado_por text,
  lancado_em timestamptz,
  atualizado_em timestamptz not null default now()
);
create index if not exists pms_lancamentos_uh_idx on public.pms_lancamentos (uh);
alter table public.pms_lancamentos enable row level security;
drop policy if exists "Gestores veem os lançamentos" on public.pms_lancamentos;
create policy "Gestores veem os lançamentos" on public.pms_lancamentos for select
  using (public.has_role(auth.uid(), 'gestor'::app_role));

create table if not exists public.pms_lancamentos_sync (
  id integer primary key default 1 check (id = 1),
  sincronizado_em timestamptz not null default now(),
  quartos integer not null default 0,
  itens integer not null default 0
);
alter table public.pms_lancamentos_sync enable row level security;
drop policy if exists "Gestores veem a sync dos lançamentos" on public.pms_lancamentos_sync;
create policy "Gestores veem a sync dos lançamentos" on public.pms_lancamentos_sync for select
  using (public.has_role(auth.uid(), 'gestor'::app_role));

-- p_quartos: [{uh, reservation_code, reservation_item_code, itens:[{id, data, item, ...}]}]
-- p_completo: true quando todos os aptos foram lidos (aí apaga quem não veio = já saiu)
create or replace function public.pms_salvar_lancamentos(p_chave text, p_quartos jsonb, p_completo boolean default false)
returns integer
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  q jsonb;
  i jsonb;
  n integer := 0;
  nq integer := 0;
  uhs text[] := '{}';
begin
  if not exists (select 1 from public.pms_chave where hash = encode(extensions.digest(coalesce(p_chave, ''), 'sha256'), 'hex')) then
    raise exception 'Chave inválida';
  end if;
  for q in select * from jsonb_array_elements(coalesce(p_quartos, '[]'::jsonb)) loop
    nq := nq + 1;
    uhs := uhs || (q ->> 'uh');
    -- o extrato do apto vem inteiro: troca tudo o que havia dele
    delete from public.pms_lancamentos where uh = q ->> 'uh';
    for i in select * from jsonb_array_elements(coalesce(q -> 'itens', '[]'::jsonb)) loop
      insert into public.pms_lancamentos (
        id, uh, reservation_code, reservation_item_code, data, item, quantidade, categoria, tipo, tipo_id, valor,
        estornado, diaria, produto, origem, conta_tipo, titular, lancado_por, lancado_em, atualizado_em)
      values (
        i ->> 'id', q ->> 'uh', q ->> 'reservation_code', q ->> 'reservation_item_code',
        nullif(i ->> 'data', '')::timestamptz, coalesce(i ->> 'item', ''), i ->> 'quantidade', i ->> 'categoria', i ->> 'tipo',
        nullif(i ->> 'tipo_id', '')::int, coalesce(nullif(i ->> 'valor', '')::numeric, 0),
        coalesce((i ->> 'estornado')::boolean, false), coalesce((i ->> 'diaria')::boolean, false),
        coalesce((i ->> 'produto')::boolean, false), i ->> 'origem', i ->> 'conta_tipo',
        coalesce((i ->> 'titular')::boolean, false), i ->> 'lancado_por',
        nullif(i ->> 'lancado_em', '')::timestamptz, now())
      on conflict (id) do update set
        uh = excluded.uh, reservation_code = excluded.reservation_code,
        reservation_item_code = excluded.reservation_item_code, data = excluded.data, item = excluded.item,
        quantidade = excluded.quantidade,
        categoria = excluded.categoria, tipo = excluded.tipo, tipo_id = excluded.tipo_id, valor = excluded.valor,
        estornado = excluded.estornado, diaria = excluded.diaria, produto = excluded.produto,
        origem = excluded.origem, conta_tipo = excluded.conta_tipo, titular = excluded.titular,
        lancado_por = excluded.lancado_por, lancado_em = excluded.lancado_em, atualizado_em = now();
      n := n + 1;
    end loop;
  end loop;
  if p_completo and nq > 0 then
    delete from public.pms_lancamentos where not (uh = any(uhs));
  end if;
  insert into public.pms_lancamentos_sync (id, sincronizado_em, quartos, itens)
  values (1, now(), nq, n)
  on conflict (id) do update set sincronizado_em = now(), quartos = excluded.quartos, itens = excluded.itens;
  return n;
end;
$$;
revoke all on function public.pms_salvar_lancamentos(text, jsonb, boolean) from public;
grant execute on function public.pms_salvar_lancamentos(text, jsonb, boolean) to anon, authenticated;

-- Consumo detalhado para o hóspede: só o do próprio apto e da própria reserva.
-- Não mostra diárias, pagamentos/créditos nem lançamentos estornados.
create or replace function public.guest_lancamentos(p_guest_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  st record;
  achou boolean := false;
  v_itens jsonb;
  v_total numeric;
  v_sync timestamptz;
begin
  for st in
    select s.reservation_code, s.uh
    from public.guests g
    join public.pms_stays s on g.pms_stay_key = s.reservation_code || '|' || s.uh
    where g.id = p_guest_id
    limit 1
  loop
    achou := true;
  end loop;
  if not achou then
    return jsonb_build_object('available', false);
  end if;

  with meus as (
    select l.* from public.pms_lancamentos l
    where public.normalizar_uh(l.uh) = public.normalizar_uh(st.uh)
      and (
        l.reservation_item_code is null and l.reservation_code is null
        or upper(split_part(coalesce(l.reservation_item_code, l.reservation_code), '-', 1)) = upper(split_part(st.reservation_code, '-', 1))
        or upper(split_part(coalesce(l.reservation_code, ''), '-', 1)) = upper(split_part(st.reservation_code, '-', 1))
      )
      and not l.estornado
      and not l.diaria
      -- no TOTVS o consumo é "Débito" com valor negativo; desconto é "Débito" positivo (entra abatendo)
      -- créditos/pagamentos e estornos ficam de fora
      and l.tipo ilike 'd_bito'
      and (l.valor < 0 or l.item ilike '%desconto%')
  )
  select
    coalesce(jsonb_agg(jsonb_build_object(
      'data', m.data, 'item', m.item, 'quantidade', m.quantidade, 'valor', -m.valor,
      'origem', m.origem, 'categoria', m.categoria
    ) order by m.data desc nulls last), '[]'::jsonb),
    coalesce(sum(-m.valor), 0)
  into v_itens, v_total
  from meus m;

  select sincronizado_em into v_sync from public.pms_lancamentos_sync where id = 1;

  return jsonb_build_object(
    'available', v_sync is not null,
    'synced_at', v_sync,
    'total', v_total,
    'itens', v_itens
  );
end;
$$;
revoke all on function public.guest_lancamentos(uuid) from public;
grant execute on function public.guest_lancamentos(uuid) to anon, authenticated;
