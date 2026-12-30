# تماس‌یار پرو (Tamas Yar Pro)

CRM جیبی برای فروشندگان و ویزیتورها — Flutter + Supabase

## ساخت APK با GitHub Actions

1. این مخزن را در GitHub بساز/آپلود کن
2. برو به Actions → Build Release APK → Run workflow
3. بعد از اتمام، از Artifacts فایل APK را دانلود کن

## تنظیمات Supabase (از قبل انجام شده)

- Project URL و anon key داخل `lib/supabase_config.dart` است
- جداول `profiles` و `customers` با RLS ساخته شده‌اند
- Confirm email خاموش شده

## امکانات

- ورود/ثبت‌نام با موبایل یا ایمیل
- ذخیره مشتری‌ها روی سرور (متصل به حساب کاربر)
- دوره آزمایشی ۳۰ روزه + اشتراک
- ثبت تماس، واتساپ، قیف فروش
