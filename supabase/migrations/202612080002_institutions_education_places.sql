-- Sukhan: institutions, poet education, and place relationships
-- Apply this migration in Supabase SQL Editor.
-- Existing poet/profile records are preserved. No biographies are published by this migration.

ALTER TABLE public.poets
  ADD COLUMN IF NOT EXISTS birth_city text,
  ADD COLUMN IF NOT EXISTS birth_region text,
  ADD COLUMN IF NOT EXISTS birth_country text,
  ADD COLUMN IF NOT EXISTS death_city text,
  ADD COLUMN IF NOT EXISTS death_region text,
  ADD COLUMN IF NOT EXISTS death_country text;

CREATE TABLE IF NOT EXISTS public.institutions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  city text,
  region text,
  country text NOT NULL DEFAULT 'Pakistan',
  institution_type text NOT NULL DEFAULT 'other'
    CHECK (institution_type IN ('university','college','school','madrasa','other')),
  website text,
  description text,
  is_published boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (name, city, country)
);

CREATE TABLE IF NOT EXISTS public.poet_educations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  poet_id uuid NOT NULL REFERENCES public.poets(id) ON DELETE CASCADE,
  institution_id uuid NOT NULL REFERENCES public.institutions(id) ON DELETE RESTRICT,
  education_level text,
  qualification text,
  field_of_study text,
  start_year integer CHECK (start_year IS NULL OR start_year BETWEEN 1800 AND 2100),
  end_year integer CHECK (end_year IS NULL OR end_year BETWEEN 1800 AND 2100),
  notes text,
  verification_status text NOT NULL DEFAULT 'needs_review'
    CHECK (verification_status IN ('source_supported','needs_review','disputed')),
  source_url text,
  source_note text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (poet_id, institution_id, qualification, field_of_study)
);

CREATE TABLE IF NOT EXISTS public.poet_places (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  poet_id uuid NOT NULL REFERENCES public.poets(id) ON DELETE CASCADE,
  place_type text NOT NULL
    CHECK (place_type IN ('birth','death','residence','education','work','other')),
  place_name text,
  city text NOT NULL,
  region text,
  country text,
  start_year integer CHECK (start_year IS NULL OR start_year BETWEEN 1800 AND 2100),
  end_year integer CHECK (end_year IS NULL OR end_year BETWEEN 1800 AND 2100),
  notes text,
  source_url text,
  source_note text,
  verification_status text NOT NULL DEFAULT 'needs_review'
    CHECK (verification_status IN ('source_supported','needs_review','disputed')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.profile_educations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  profile_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  institution_id uuid NOT NULL REFERENCES public.institutions(id) ON DELETE RESTRICT,
  qualification text,
  field_of_study text,
  start_year integer CHECK (start_year IS NULL OR start_year BETWEEN 1800 AND 2100),
  end_year integer CHECK (end_year IS NULL OR end_year BETWEEN 1800 AND 2100),
  is_public boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (profile_id, institution_id, qualification, field_of_study)
);

CREATE INDEX IF NOT EXISTS poet_educations_poet_id_idx ON public.poet_educations(poet_id);
CREATE INDEX IF NOT EXISTS poet_educations_institution_id_idx ON public.poet_educations(institution_id);
CREATE INDEX IF NOT EXISTS poet_places_poet_id_idx ON public.poet_places(poet_id);
CREATE INDEX IF NOT EXISTS poet_places_city_idx ON public.poet_places(city);
CREATE UNIQUE INDEX IF NOT EXISTS poet_places_unique_fact_idx
  ON public.poet_places (poet_id, place_type, city, COALESCE(source_url, ''));
CREATE INDEX IF NOT EXISTS profile_educations_profile_id_idx ON public.profile_educations(profile_id);
CREATE INDEX IF NOT EXISTS profile_educations_institution_id_idx ON public.profile_educations(institution_id);

ALTER TABLE public.institutions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.poet_educations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.poet_places ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profile_educations ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Published institutions are public" ON public.institutions;
CREATE POLICY "Published institutions are public"
  ON public.institutions FOR SELECT TO anon, authenticated
  USING (is_published OR public.is_sukhan_admin());

DROP POLICY IF EXISTS "Admins manage institutions" ON public.institutions;
CREATE POLICY "Admins manage institutions"
  ON public.institutions FOR ALL TO authenticated
  USING (public.is_sukhan_admin())
  WITH CHECK (public.is_sukhan_admin());

DROP POLICY IF EXISTS "Published poet education is public" ON public.poet_educations;
CREATE POLICY "Published poet education is public"
  ON public.poet_educations FOR SELECT TO anon, authenticated
  USING (
    public.is_sukhan_admin()
    OR EXISTS (
      SELECT 1 FROM public.poets p
      WHERE p.id = poet_educations.poet_id AND p.is_published = true
    )
  );

DROP POLICY IF EXISTS "Admins manage poet education" ON public.poet_educations;
CREATE POLICY "Admins manage poet education"
  ON public.poet_educations FOR ALL TO authenticated
  USING (public.is_sukhan_admin())
  WITH CHECK (public.is_sukhan_admin());

DROP POLICY IF EXISTS "Published poet places are public" ON public.poet_places;
CREATE POLICY "Published poet places are public"
  ON public.poet_places FOR SELECT TO anon, authenticated
  USING (
    public.is_sukhan_admin()
    OR EXISTS (
      SELECT 1 FROM public.poets p
      WHERE p.id = poet_places.poet_id AND p.is_published = true
    )
  );

DROP POLICY IF EXISTS "Admins manage poet places" ON public.poet_places;
CREATE POLICY "Admins manage poet places"
  ON public.poet_places FOR ALL TO authenticated
  USING (public.is_sukhan_admin())
  WITH CHECK (public.is_sukhan_admin());

DROP POLICY IF EXISTS "Users read public institution links" ON public.profile_educations;
CREATE POLICY "Users read public institution links"
  ON public.profile_educations FOR SELECT TO anon, authenticated
  USING (is_public OR profile_id = auth.uid() OR public.is_sukhan_admin());

DROP POLICY IF EXISTS "Users add own education" ON public.profile_educations;
CREATE POLICY "Users add own education"
  ON public.profile_educations FOR INSERT TO authenticated
  WITH CHECK (profile_id = auth.uid());

DROP POLICY IF EXISTS "Users update own education" ON public.profile_educations;
CREATE POLICY "Users update own education"
  ON public.profile_educations FOR UPDATE TO authenticated
  USING (profile_id = auth.uid() OR public.is_sukhan_admin())
  WITH CHECK (profile_id = auth.uid() OR public.is_sukhan_admin());

DROP POLICY IF EXISTS "Users delete own education" ON public.profile_educations;
CREATE POLICY "Users delete own education"
  ON public.profile_educations FOR DELETE TO authenticated
  USING (profile_id = auth.uid() OR public.is_sukhan_admin());

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT ON public.institutions, public.poet_educations, public.poet_places, public.profile_educations TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.institutions, public.poet_educations, public.poet_places TO authenticated;
GRANT INSERT, UPDATE, DELETE ON public.profile_educations TO authenticated;

-- Institution directory: established institutions supported by the cited biographies.
INSERT INTO public.institutions (name, city, region, country, institution_type, description, is_published)
VALUES
  ('Islamia College', 'Kohat', 'Khyber Pakhtunkhwa', 'Pakistan', 'college', 'Institution attended by poet Ahmad Faraz, according to Rekhta.', true),
  ('Edwardes College', 'Peshawar', 'Khyber Pakhtunkhwa', 'Pakistan', 'college', 'Institution attended by poet Ahmad Faraz.', true),
  ('University of Peshawar', 'Peshawar', 'Khyber Pakhtunkhwa', 'Pakistan', 'university', 'Ahmad Faraz studied Urdu and Persian at this university.', true),
  ('Islamia High School, Rizvia Colony', 'Karachi', 'Sindh', 'Pakistan', 'school', 'School attended by poet Parveen Shakir.', true),
  ('Rising Sun School', 'Karachi', 'Sindh', 'Pakistan', 'school', 'School attended briefly by poet Parveen Shakir.', true),
  ('Rizvia Girls Secondary School', 'Karachi', 'Sindh', 'Pakistan', 'school', 'School attended by poet Parveen Shakir.', true),
  ('Sir Syed College for Girls', 'Karachi', 'Sindh', 'Pakistan', 'college', 'College attended by poet Parveen Shakir.', true),
  ('University of Karachi', 'Karachi', 'Sindh', 'Pakistan', 'university', 'Parveen Shakir completed university studies here.', true),
  ('Harvard University', 'Cambridge', 'Massachusetts', 'United States', 'university', 'Parveen Shakir completed a Master of Public Administration at Harvard Kennedy School.', true),
  ('Syed-ul-Madaris', 'Amroha', 'Uttar Pradesh', 'India', 'madrasa', 'Traditional religious school attended by poet Jaun Elia.', true)
ON CONFLICT (name, city, country) DO UPDATE
SET description = EXCLUDED.description,
    is_published = true;

-- Verified / source-supported education links. Uncertain or unsupported claims are deliberately omitted.
INSERT INTO public.poet_educations
  (poet_id, institution_id, education_level, qualification, field_of_study, notes, verification_status, source_url, source_note)
SELECT p.id, i.id, v.education_level, v.qualification, v.field_of_study, v.notes,
       'source_supported', v.source_url, v.source_note
FROM (VALUES
  ('احمد فراز','Islamia College','Kohat','college','College studies',NULL::text,'', 'https://www.rekhta.org/poets/ahmad-faraz/profile','Rekhta biography names Islamia College, Kohat.'),
  ('احمد فراز','Edwardes College','Peshawar','college','College studies',NULL::text,'', 'https://www.rekhta.org/poets/ahmad-faraz/profile','Rekhta biography names Edwards College, Peshawar.'),
  ('احمد فراز','University of Peshawar','Peshawar','master','M.A.','Urdu', 'M.A. Urdu', 'https://www.rekhta.org/poets/ahmad-faraz/profile','Rekhta states M.A. in Urdu and M.A. in Persian.'),
  ('احمد فراز','University of Peshawar','Peshawar','master','M.A.','Persian', 'M.A. Persian', 'https://www.rekhta.org/poets/ahmad-faraz/profile','Rekhta states M.A. in Urdu and M.A. in Persian.'),
  ('پروین شاکر','Islamia High School, Rizvia Colony','Karachi','school','School education',NULL::text,'', 'https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Cambridge research article details her early schooling.'),
  ('پروین شاکر','Rising Sun School','Karachi','school','School education',NULL::text,'', 'https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Cambridge research article says she attended briefly.'),
  ('پروین شاکر','Rizvia Girls Secondary School','Karachi','school','Secondary education',NULL::text,'', 'https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Cambridge research article details her schooling.'),
  ('پروین شاکر','Sir Syed College for Girls','Karachi','college','F.A.','Arts', 'F.A.', 'https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Cambridge research article says she enrolled for F.A. after matriculation.'),
  ('پروین شاکر','University of Karachi','Karachi','bachelor','B.A.','English', 'B.A. English', 'https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Cambridge research article gives admission in 1969 and B.A. in 1971.'),
  ('پروین شاکر','University of Karachi','Karachi','master','M.A.','English Literature', 'M.A. English Literature', 'https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Cambridge research article gives M.A. in English Literature in 1972.'),
  ('پروین شاکر','Harvard University','Cambridge','master','M.P.A.','Public Administration', 'M.P.A. Public Administration', 'https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Cambridge research article states M.P.A. through the Edward Mason Program at Harvard Kennedy School in 1992.'),
  ('جون ایلیا','Syed-ul-Madaris','Amroha','traditional','Adeeb Kamil','Urdu', 'Traditional qualification', 'https://www.rekhta.org/authors/jaun-elia/profile','Rekhta states early education under his father and qualifications Adeeb Kamil (Urdu), Kamil (Persian), Fazil (Arabic).')
) AS v(poet_name, institution_name, institution_city, education_level, qualification, field_of_study, notes, source_url, source_note)
JOIN public.poets p ON p.name = v.poet_name
JOIN public.institutions i ON i.name = v.institution_name AND i.city = v.institution_city
ON CONFLICT DO NOTHING;

-- Add the additional traditional qualifications of Jaun Elia without falsely assigning them to a university.
INSERT INTO public.poet_educations
  (poet_id, institution_id, education_level, qualification, field_of_study, notes, verification_status, source_url, source_note)
SELECT p.id, i.id, 'traditional', v.qualification, v.field_of_study,
       'Traditional qualification; not represented as a university degree.',
       'source_supported', 'https://www.rekhta.org/authors/jaun-elia/profile',
       'Rekhta lists these qualifications in Jaun Elia’s biography.'
FROM public.poets p
JOIN public.institutions i ON i.name = 'Syed-ul-Madaris' AND i.city = 'Amroha'
CROSS JOIN (VALUES ('Kamil','Persian'),('Fazil','Arabic')) AS v(qualification, field_of_study)
WHERE p.name = 'جون ایلیا'
ON CONFLICT DO NOTHING;

-- Birth and death places are kept separately from education institutions.
INSERT INTO public.poet_places
  (poet_id, place_type, city, region, country, notes, verification_status, source_url, source_note)
SELECT p.id, v.place_type, v.city, v.region, v.country, v.notes,
       'source_supported', v.source_url, v.source_note
FROM (VALUES
  ('احمد فراز','birth','Nowshera','Khyber Pakhtunkhwa','Pakistan','Rekhta biography says he was born at Nav Shahra; it separately identifies Kohat as his ancestral place.','https://www.rekhta.org/poets/ahmad-faraz/profile','Rekhta biography.'),
  ('احمد فراز','death','Islamabad','Islamabad Capital Territory','Pakistan','Place of death.','https://www.rekhta.org/poets/ahmad-faraz/profile','Rekhta profile.'),
  ('احمد فراز','residence','Peshawar','Khyber Pakhtunkhwa','Pakistan','Studied and worked in Peshawar; exact residence dates are not asserted.','https://www.rekhta.org/poets/ahmad-faraz/profile','Rekhta biography.'),
  ('پروین شاکر','birth','Karachi','Sindh','Pakistan','Place of birth.','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Cambridge research article.'),
  ('پروین شاکر','death','Islamabad','Islamabad Capital Territory','Pakistan','Place of death in a road accident.','https://radio.gov.pk/24-11-2021/69th-birth-anniversary-of-eminent-urdu-poet-parveen-shakir-being-observed-today','Radio Pakistan biographical profile.'),
  ('پروین شاکر','residence','Karachi','Sindh','Pakistan','Early life, education and teaching career.','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Cambridge research article.'),
  ('پروین شاکر','residence','Islamabad','Islamabad Capital Territory','Pakistan','Later career in the civil service.','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Cambridge research article.'),
  ('جون ایلیا','birth','Amroha','Uttar Pradesh','India','Place of birth.','https://www.rekhta.org/authors/jaun-elia/profile','Rekhta profile.'),
  ('جون ایلیا','death','Karachi','Sindh','Pakistan','Place of death.','https://www.rekhta.org/authors/jaun-elia/profile','Rekhta profile.'),
  ('جون ایلیا','residence','Karachi','Sindh','Pakistan','Migrated to Pakistan in 1957 and settled in Karachi.','https://www.rekhta.org/authors/jaun-elia/profile','Rekhta biography.'),
  ('سارا شگفتہ','birth','Gujranwala','Punjab','Pakistan','Place of birth.','https://www.rekhta.org/poets/sara-shagufta/profile','Rekhta profile.'),
  ('سارا شگفتہ','death','Karachi','Sindh','Pakistan','Died in Drigh Colony, Karachi.','https://wordswithoutborders.org/contributors/view/sara-shagufta/','Words Without Borders contributor biography.'),
  ('سارا شگفتہ','residence','Karachi','Sindh','Pakistan','Family relocated to Karachi during her childhood; she lived most of her life there.','https://wordswithoutborders.org/contributors/view/sara-shagufta/','Words Without Borders contributor biography.')
) AS v(poet_name, place_type, city, region, country, notes, source_url, source_note)
JOIN public.poets p ON p.name = v.poet_name
ON CONFLICT DO NOTHING;

-- Keep the existing legacy city field as a display fallback, while explicit fields remain authoritative.
UPDATE public.poets
SET birth_city = CASE name
  WHEN 'احمد فراز' THEN 'نوشہرہ'
  WHEN 'پروین شاکر' THEN 'کراچی'
  WHEN 'جون ایلیا' THEN 'امروہہ'
  WHEN 'سارا شگفتہ' THEN 'گوجرانوالہ'
  ELSE birth_city
END,
birth_region = CASE name
  WHEN 'احمد فراز' THEN 'خیبر پختونخوا'
  WHEN 'پروین شاکر' THEN 'سندھ'
  WHEN 'جون ایلیا' THEN 'اتر پردیش'
  WHEN 'سارا شگفتہ' THEN 'پنجاب'
  ELSE birth_region
END,
birth_country = CASE name
  WHEN 'احمد فراز' THEN 'پاکستان'
  WHEN 'پروین شاکر' THEN 'پاکستان'
  WHEN 'جون ایلیا' THEN 'بھارت'
  WHEN 'سارا شگفتہ' THEN 'پاکستان'
  ELSE birth_country
END,
death_city = CASE name
  WHEN 'احمد فراز' THEN 'اسلام آباد'
  WHEN 'پروین شاکر' THEN 'اسلام آباد'
  WHEN 'جون ایلیا' THEN 'کراچی'
  WHEN 'سارا شگفتہ' THEN 'کراچی'
  ELSE death_city
END,
death_region = CASE name
  WHEN 'احمد فراز' THEN 'اسلام آباد کیپیٹل ٹیریٹری'
  WHEN 'پروین شاکر' THEN 'اسلام آباد کیپیٹل ٹیریٹری'
  WHEN 'جون ایلیا' THEN 'سندھ'
  WHEN 'سارا شگفتہ' THEN 'سندھ'
  ELSE death_region
END,
death_country = CASE name
  WHEN 'جون ایلیا' THEN 'پاکستان'
  ELSE death_country
END
WHERE name IN ('احمد فراز','پروین شاکر','جون ایلیا','سارا شگفتہ');
