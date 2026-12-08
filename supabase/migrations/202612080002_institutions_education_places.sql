-- Sukhan: verified poet education, institutions and geographic history
-- Development migration. Review before running in Supabase SQL Editor.
-- All poet and institution records remain unpublished until founder approval.
-- Run atomically: any SQL error rolls back the complete migration.

BEGIN;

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
  institution_id uuid REFERENCES public.institutions(id) ON DELETE RESTRICT,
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
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Allow credentials to be recorded without inventing an institution attribution.
ALTER TABLE public.poet_educations ALTER COLUMN institution_id DROP NOT NULL;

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
  created_at timestamptz NOT NULL DEFAULT now()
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
    OR (
      verification_status = 'source_supported'
      AND EXISTS (
        SELECT 1 FROM public.poets p
        WHERE p.id = poet_educations.poet_id AND p.is_published = true
      )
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
    OR (
      verification_status = 'source_supported'
      AND EXISTS (
        SELECT 1 FROM public.poets p
        WHERE p.id = poet_places.poet_id AND p.is_published = true
      )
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

-- Remove incorrect legacy institutional attributions if an earlier draft of this migration
-- was applied. Jaun's qualifications remain recorded without an invented awarding institution.
DELETE FROM public.poet_educations pe
USING public.poets p, public.institutions i
WHERE pe.poet_id = p.id AND pe.institution_id = i.id
  AND p.name = 'جون ایلیا'
  AND i.name = 'Syed-ul-Madaris';

DELETE FROM public.poet_educations pe
USING public.institutions i, public.poets p
WHERE pe.institution_id = i.id
  AND pe.poet_id = p.id
  AND p.name = 'پروین شاکر'
  AND i.name = 'Harvard University';

UPDATE public.institutions
SET is_published = false
WHERE name IN ('Syed-ul-Madaris', 'Harvard University');

-- Existing sample poet profiles are drafts until the founder explicitly approves publication.
UPDATE public.poets
SET is_published = false
WHERE name IN ('احمد فراز','پروین شاکر','جون ایلیا','سارہ شگفتہ','سارا شگفتہ');

-- Institution directory: all entries remain unpublished until founder approval.
INSERT INTO public.institutions (name, city, region, country, institution_type, description, is_published)
VALUES
  ('Islamia College', 'Kohat', 'Khyber Pakhtunkhwa', 'Pakistan', 'college', 'Attended by Ahmad Faraz; source: Rekhta biography.', false),
  ('Edwardes College', 'Peshawar', 'Khyber Pakhtunkhwa', 'Pakistan', 'college', 'Attended by Ahmad Faraz; source: Rekhta biography.', false),
  ('University of Peshawar', 'Peshawar', 'Khyber Pakhtunkhwa', 'Pakistan', 'university', 'Ahmad Faraz completed M.A. studies in Urdu and Persian; source: Rekhta biography.', false),
  ('Islamia High School, Rizvia Colony', 'Karachi', 'Sindh', 'Pakistan', 'school', 'Parveen Shakir attended from early childhood; source: Cambridge University Press research article (2026).', false),
  ('Rising Sun School', 'Karachi', 'Sindh', 'Pakistan', 'school', 'Parveen Shakir attended briefly; source: Cambridge University Press research article (2026).', false),
  ('Rizvia Girls Secondary School', 'Karachi', 'Sindh', 'Pakistan', 'school', 'Parveen Shakir attended; source: Cambridge University Press research article (2026).', false),
  ('Sir Syed College for Girls', 'Karachi', 'Sindh', 'Pakistan', 'college', 'Parveen Shakir completed F.A.; source: Cambridge University Press research article (2026).', false),
  ('University of Karachi', 'Karachi', 'Sindh', 'Pakistan', 'university', 'Parveen Shakir completed B.A. and M.A. studies; sources: Rekhta and Cambridge University Press.', false),
  ('Harvard Kennedy School', 'Cambridge', 'Massachusetts', 'United States', 'university', 'Parveen Shakir completed the Edward Mason Program M.P.A. in 1992; source: Cambridge University Press research article (2026).', false),
  ('Civil Services Academy', 'Lahore', 'Punjab', 'Pakistan', 'other', 'Parveen Shakir completed civil-service training here; source: Cambridge University Press research article (2026).', false)
ON CONFLICT (name, city, country) DO UPDATE
SET description = EXCLUDED.description,
    is_published = false;

-- Verified education facts. No institution is assigned to Jaun Elia's traditional qualifications
-- because the available reliable biography does not identify the awarding institution.
INSERT INTO public.poet_educations
  (poet_id, institution_id, education_level, qualification, field_of_study, notes, verification_status, source_url, source_note)
SELECT p.id, i.id, v.education_level, v.qualification, v.field_of_study, v.notes,
       v.verification_status, v.source_url, v.source_note
FROM (VALUES
  ('احمد فراز','Islamia College','Kohat','college','College studies',NULL::text,'Attended; exact dates not established','source_supported','https://www.rekhta.org/contributors/ahmad-faraz/profile','Rekhta biography names Islamia College, Kohat.'),
  ('احمد فراز','Edwardes College','Peshawar','college','College studies',NULL::text,'Attended; exact dates not established','source_supported','https://www.rekhta.org/contributors/ahmad-faraz/profile','Rekhta biography names Edwards College, Peshawar.'),
  ('احمد فراز','University of Peshawar','Peshawar','master','M.A.','Urdu','M.A. Urdu; year not stated','source_supported','https://www.rekhta.org/contributors/ahmad-faraz/profile','Rekhta biography states M.A. in Urdu.'),
  ('احمد فراز','University of Peshawar','Peshawar','master','M.A.','Persian','M.A. Persian; year not stated','source_supported','https://www.rekhta.org/contributors/ahmad-faraz/profile','Rekhta biography states M.A. in Persian.'),
  ('پروین شاکر','Islamia High School, Rizvia Colony','Karachi','school','School education',NULL::text,'Started school at age three','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('پروین شاکر','Rising Sun School','Karachi','school','School education',NULL::text,'Attended briefly after class five','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('پروین شاکر','Rizvia Girls Secondary School','Karachi','school','Matriculation',NULL::text,'Passed Matriculation Board exams in 1966','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('پروین شاکر','Sir Syed College for Girls','Karachi','college','F.A.','Arts','Completed Faculty of Arts (F.A.); year not specified','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('پروین شاکر','University of Karachi','Karachi','bachelor','B.A.','English','Admitted 1969; completed B.A. in 1971','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('پروین شاکر','University of Karachi','Karachi','master','M.A.','English Literature','Completed in 1972','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('پروین شاکر','University of Karachi','Karachi','master','M.A.','English Linguistics','Completed in 1981','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('پروین شاکر','Harvard Kennedy School','Cambridge','master','M.P.A.','Public Administration','Completed through Edward Mason Program in 1992','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('پروین شاکر','Civil Services Academy','Lahore','professional','Civil service training',NULL::text,'Completed training after passing the Pakistan Civil Services examination','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('جون ایلیا',NULL,NULL,'traditional','Adeeb Kamil','Urdu','Qualification listed by Rekhta; awarding institution not established by this source.','source_supported','https://www.rekhta.org/artists/jaun-elia/profile','Rekhta biography lists Adeeb Kamil (Urdu).'),
  ('جون ایلیا',NULL,NULL,'traditional','Kamil','Persian','Qualification listed by Rekhta; awarding institution not established by this source.','source_supported','https://www.rekhta.org/artists/jaun-elia/profile','Rekhta biography lists Kamil (Persian).'),
  ('جون ایلیا',NULL,NULL,'traditional','Fazil','Arabic','Qualification listed by Rekhta; awarding institution not established by this source.','source_supported','https://www.rekhta.org/artists/jaun-elia/profile','Rekhta biography lists Fazil (Arabic).'),
  ('سارہ شگفتہ',NULL,NULL,'secondary','Matriculation',NULL,'Khoj (Punjab University, 2012) says she completed Matric after marriage; Rekhta says she could not pass matriculation.','disputed','https://pu.edu.pk/images/journal/punjabi/PDF/Khoj-69.pdf','Dr Shaheen Karamat, Khoj 69, pp. 53–58; contrast Rekhta: https://www.rekhta.org/poets/sara-shagufta/profile'),
  ('سارہ شگفتہ',NULL,NULL,'higher_secondary','F.A.','Arts','Khoj (Punjab University, 2012) says she completed F.A.; the awarding institution is not identified in the article.','disputed','https://pu.edu.pk/images/journal/punjabi/PDF/Khoj-69.pdf','Dr Shaheen Karamat, Khoj 69, pp. 53–58; source discrepancy retained rather than resolved by assumption.')
) AS v(poet_name, institution_name, institution_city, education_level, qualification, field_of_study, notes, verification_status, source_url, source_note)
JOIN public.poets p ON p.name IN (v.poet_name, CASE WHEN v.poet_name = 'سارہ شگفتہ' THEN 'سارا شگفتہ' ELSE v.poet_name END)
LEFT JOIN public.institutions i ON i.name = v.institution_name AND i.city = v.institution_city
WHERE (v.institution_name IS NULL OR i.id IS NOT NULL)
  AND NOT EXISTS (
    SELECT 1 FROM public.poet_educations pe
    WHERE pe.poet_id = p.id
      AND pe.qualification = v.qualification
      AND pe.field_of_study IS NOT DISTINCT FROM v.field_of_study
      AND pe.institution_id IS NOT DISTINCT FROM i.id
  );

-- Geographic facts: city, administrative region and country are stored independently.
-- Ahmad Faraz: Rekhta's profile header says Kohat, while its biography says Nav Shahra;
-- Radio Pakistan also says Kohat. The record preserves this disagreement explicitly.
INSERT INTO public.poet_places
  (poet_id, place_type, city, region, country, notes, verification_status, source_url, source_note)
SELECT p.id, v.place_type, v.city, v.region, v.country, v.notes,
       v.verification_status, v.source_url, v.source_note
FROM (VALUES
  ('احمد فراز','birth','Nowshera','Khyber Pakhtunkhwa','Pakistan','Rekhta biography text says Nav Shahra; its profile header and Radio Pakistan say Kohat. Birthplace therefore remains disputed pending stronger primary evidence.','disputed','https://www.rekhta.org/contributors/ahmad-faraz/profile','Rekhta profile header/text conflict; Radio Pakistan reports Kohat: https://www.radio.gov.pk/12-01-2018/birth-anniversary-of-ahmad-faraz-being-observed-today'),
  ('احمد فراز','death','Islamabad','Islamabad Capital Territory','Pakistan','Died in Islamabad on 25 August 2008.','source_supported','https://www.radio.gov.pk/12-01-2018/birth-anniversary-of-ahmad-faraz-being-observed-today','Radio Pakistan reports death in Islamabad.'),
  ('احمد فراز','residence','Peshawar','Khyber Pakhtunkhwa','Pakistan','Studied and began professional career in Peshawar; no exact residence dates asserted.','source_supported','https://www.rekhta.org/contributors/ahmad-faraz/profile','Rekhta biography.'),
  ('احمد فراز','work','Islamabad','Islamabad Capital Territory','Pakistan','Later held senior roles in national literary and cultural institutions.','source_supported','https://www.rekhta.org/contributors/ahmad-faraz/profile','Rekhta biography.'),
  ('پروین شاکر','birth','Karachi','Sindh','Pakistan','Born in Karachi on 24 November 1952.','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('پروین شاکر','death','Islamabad','Islamabad Capital Territory','Pakistan','Died in Islamabad on 26 December 1994 following a road collision.','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('پروین شاکر','residence','Karachi','Sindh','Pakistan','Born, educated and initially employed in Karachi.','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('پروین شاکر','residence','Islamabad','Islamabad Capital Territory','Pakistan','Transferred to Islamabad in civil service in 1986.','source_supported','https://www.cambridge.org/core/journals/critical-pakistan-studies/article/against-the-grain-political-dimensions-in-perveen-shakirs-poetry/4AEC3458C26BD5E15C1DB5C99AF032DE','Sundas Amer, Critical Pakistan Studies, 2026.'),
  ('جون ایلیا','birth','Amroha','Uttar Pradesh','India','Born in Amroha on 14 December 1931.','source_supported','https://www.rekhta.org/artists/jaun-elia/profile','Rekhta profile.'),
  ('جون ایلیا','death','Karachi','Sindh','Pakistan','Died in Karachi on 8 November 2002; buried at Sakhi Hasan graveyard.','source_supported','https://www.rekhta.org/tribute/jaun-eliyaa','Rekhta chronology.'),
  ('جون ایلیا','residence','Karachi','Sindh','Pakistan','Migrated from India in 1957 and settled in Karachi.','source_supported','https://www.rekhta.org/tribute/jaun-eliyaa','Rekhta chronology.'),
  ('جون ایلیا','work','Karachi','Sindh','Pakistan','Worked at Ismailia Association of Pakistan from 1963 to 1968; later associated with Urdu Dictionary Board and edited Aalami Digest.','source_supported','https://www.rekhta.org/artists/jaun-elia/profile','Rekhta biography.'),
  ('سارہ شگفتہ','birth','Gujranwala','Punjab','Pakistan','Born in Gujranwala; Rekhta and Punjab University Khoj (2012) give 31 October 1954, while Encyclopaedia Sindhiana gives 14 October 1954.','source_supported','https://wordswithoutborders.org/contributors/view/sara-shagufta/','Words Without Borders confirms city and year; Sindhiana gives 14 October while some sources give 31 October.'),
  ('سارہ شگفتہ','death','Karachi','Sindh','Pakistan','Died in Karachi on 4 June 1984; Words Without Borders identifies Drigh Colony.','source_supported','https://wordswithoutborders.org/contributors/view/sara-shagufta/','Words Without Borders contributor biography.'),
  ('سارہ شگفتہ','residence','Karachi','Sindh','Pakistan','Family moved from Punjab to Karachi; she lived most of her life in Karachi.','source_supported','https://wordswithoutborders.org/contributors/view/sara-shagufta/','Words Without Borders contributor biography.')
) AS v(poet_name, place_type, city, region, country, notes, verification_status, source_url, source_note)
JOIN public.poets p ON p.name IN (v.poet_name, CASE WHEN v.poet_name = 'سارہ شگفتہ' THEN 'سارا شگفتہ' ELSE v.poet_name END)
WHERE NOT EXISTS (
  SELECT 1 FROM public.poet_places pp
  WHERE pp.poet_id = p.id AND pp.place_type = v.place_type
    AND pp.city = v.city AND pp.source_url = v.source_url
);

-- Explicit, correct legacy birth/death geography. Islamabad is a capital territory in Pakistan.
UPDATE public.poets
SET
  birth_city = CASE
    WHEN name = 'احمد فراز' THEN 'نو شہرہ (Nav Shahra؛ Kohat متبادل ماخذ میں)'
    WHEN name = 'پروین شاکر' THEN 'کراچی'
    WHEN name = 'جون ایلیا' THEN 'امروہہ'
    WHEN name IN ('سارہ شگفتہ','سارا شگفتہ') THEN 'گوجرانوالہ'
    ELSE birth_city END,
  birth_region = CASE
    WHEN name = 'احمد فراز' THEN 'خیبر پختونخوا'
    WHEN name = 'پروین شاکر' THEN 'سندھ'
    WHEN name = 'جون ایلیا' THEN 'اتر پردیش'
    WHEN name IN ('سارہ شگفتہ','سارا شگفتہ') THEN 'پنجاب'
    ELSE birth_region END,
  birth_country = CASE
    WHEN name = 'جون ایلیا' THEN 'بھارت'
    WHEN name IN ('احمد فراز','پروین شاکر','سارہ شگفتہ','سارا شگفتہ') THEN 'پاکستان'
    ELSE birth_country END,
  birth_date = CASE
    WHEN name IN ('سارہ شگفتہ','سارا شگفتہ') THEN DATE '1954-10-31'
    ELSE birth_date END,
  death_city = CASE
    WHEN name IN ('احمد فراز','پروین شاکر') THEN 'اسلام آباد'
    WHEN name IN ('جون ایلیا','سارہ شگفتہ','سارا شگفتہ') THEN 'کراچی'
    ELSE death_city END,
  death_region = CASE
    WHEN name IN ('احمد فراز','پروین شاکر') THEN 'اسلام آباد کیپیٹل ٹیریٹری'
    WHEN name IN ('جون ایلیا','سارہ شگفتہ','سارا شگفتہ') THEN 'سندھ'
    ELSE death_region END,
  death_country = CASE
    WHEN name IN ('احمد فراز','پروین شاکر','جون ایلیا','سارہ شگفتہ','سارا شگفتہ') THEN 'پاکستان'
    ELSE death_country END
WHERE name IN ('احمد فراز','پروین شاکر','جون ایلیا','سارہ شگفتہ','سارا شگفتہ');

COMMIT;
