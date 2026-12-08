-- Sukhan: initial verified poet profiles
-- Review and run this script in Supabase SQL Editor.
-- Only poet metadata and biographies are inserted; no copyrighted poems are copied.
-- Sara Shagufta's exact birth/death dates are left NULL because the cited bio source
-- verifies only the years (1954-1984).

INSERT INTO public.poets
  (id, name, pen_name, biography, birth_date, death_date, image_url, is_published)
SELECT
  gen_random_uuid(),
  v.name,
  v.pen_name,
  v.biography,
  v.birth_date::date,
  v.death_date::date,
  NULL,
  true
FROM (VALUES
  (
    'پروین شاکر',
    'پروین',
    'پروین شاکر جدید اردو شاعری کی اہم آوازوں میں شمار ہوتی ہیں۔ ان کی شاعری میں نسائی احساس، محبت، خود آگہی اور روزمرہ تجربات کی تازہ اور نرم اظہاریت نمایاں ہے۔ ان کا پہلا شعری مجموعہ خوشبو 1976ء میں شائع ہوا۔ وہ تدریس کے بعد سول سروس سے بھی وابستہ رہیں۔\n\nماخذ: Rekhta — https://www.rekhta.org/poets/parveen-shakir/profile ؛ Radio Pakistan — https://radio.gov.pk/24-11-2021/69th-birth-anniversary-of-eminent-urdu-poet-parveen-shakir-being-observed-today',
    '1952-11-24',
    '1994-12-26'
  ),
  (
    'احمد فراز',
    'فراز',
    'احمد فراز کا اصل نام سید احمد شاہ تھا۔ وہ جدید اردو غزل کے نمایاں شاعروں میں شمار ہوتے ہیں۔ ان کے کلام میں محبت، رومان، جدائی اور عہدِ حاضر کے سیاسی و سماجی احساسات ملتے ہیں۔ وہ ریڈیو پاکستان سے وابستہ رہے اور بعد میں تدریس و ادبی اداروں میں خدمات انجام دیں۔ ان کے معروف مجموعوں میں تنہا تنہا، دردِ آشوب اور شب خون شامل ہیں۔\n\nماخذ: Rekhta — https://www.rekhta.org/translators/ahmad-faraz/profile ؛ Radio Pakistan — https://radio.gov.pk/25-08-2025/17th-death-anniversary-of-poet-ahmed-faraz-being-observed-today',
    '1931-01-12',
    '2008-08-25'
  ),
  (
    'جون ایلیا',
    'جون',
    'جون ایلیا کا اصل نام سید حسین جعفر نقوی کے بجائے معروف مستند حوالوں میں سید حسین سبتِ اصغر نقوی / سید حسین جون اصغر کے طور پر درج ملتا ہے؛ اس لیے نام کی تاریخی صورت پر مزید تحقیق درکار ہے۔ وہ شاعر، مترجم اور مدیر تھے۔ ان کی شاعری میں فلسفیانہ سوال، تنہائی، بے ساختہ لہجہ اور روایت سے انحراف نمایاں ہیں۔ ان کا پہلا شعری مجموعہ شاید 1991ء میں شائع ہوا۔\n\nماخذ: Rekhta — https://www.rekhta.org/authors/jaun-elia/profile ؛ Radio Pakistan — https://radio.gov.pk/08-11-2026/death-anniversary-of-jaun-elia-observed-being-observed-today',
    '1931-12-14',
    '2002-11-08'
  ),
  (
    'سارہ شگفتہ',
    NULL,
    'سارہ شگفتہ پاکستانی شاعرہ تھیں جنہوں نے اردو اور پنجابی میں تجرباتی، ذاتی اور سماجی شعری اظہار کیا۔ ان کے کلام میں عورت کے تجربات، محبت، محرومی، مادریت اور سماجی ناانصافی جیسے موضوعات نمایاں ہیں۔ ان کے مجموعے آنکھیں اور نیند کا رنگ بعد از وفات شائع ہوئے۔ دستیاب معتبر تعارف ان کی زندگی کے سال 1954ء تا 1984ء بتاتا ہے؛ مکمل تاریخیں فی الحال درج نہیں کی گئیں۔\n\nماخذ: Words Without Borders — https://wordswithoutborders.org/contributors/view/sara-shagufta/',
    NULL,
    NULL
  )
) AS v(name, pen_name, biography, birth_date, death_date)
WHERE NOT EXISTS (
  SELECT 1 FROM public.poets p WHERE p.name = v.name
);
