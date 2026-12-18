# Team Migration — Açık Kalan TODO'lar

**Plan dosyası:** `team-migration-plan.md`
**Ne durumdayız:** Aşamalar 1-7 prod'da, 2026-05-27 tarihinde aynı gün shipped.

---

## ⏳ 1. Bartender invite end-to-end test
**Neden bekledi:** Refet bunu tek başına test edemez — gerçek bir Bartender'la yan yana gelmesi lazım (telefonda invite kabul etmesini izleyecek, sonra beverage.runsophra.com'a girip yetkilerin doğru geldiğini gösterecek).

**Test adımları:**

### Hazırlık (Refet kendi başına yapabilir, Bartender gelmeden önce)
- [ ] Hangi Bartender'la test edeceğini seç. Önerilenler:
  - **Yasin Berkoglu** (Bartender Core) — beklenen yetki: BEVERAGE:manager
  - **Can / Lalo / Merve / Onur / Sezer Coskunsu** (Bartender Junior) — beklenen yetki: BEVERAGE:staff
  - **Diana / Ersin / eyup onat / Ferhat** (Bartender Freshman) — beklenen yetki: BEVERAGE:viewer
- [ ] Pozisyonunu Supabase Studio'dan doğrula:
  ```sql
  select p.full_name, pos.name
  from profile_positions pp
  join profiles p on p.id = pp.user_id
  join positions pos on pos.id = pp.position_id
  where p.full_name = 'Yasin Berkoglu';
  ```

### Bartender geldiğinde — birlikte
- [ ] `app.runsophra.com/team` aç (Refet'in tarayıcısında)
- [ ] O kişiyi tabloda bul → tıkla → email adresini gir → **Send invite** bas
- [ ] Bartender telefonundan emaili açsın → "Accept invite & set password" tıklasın → şifre belirlesin
- [ ] Refet bir Supabase sorgu çalıştırsın (kabul ettikten hemen sonra):
  ```sql
  select app, role, granted_by
  from profile_app_access
  where user_id = (select id from profiles where email = '<bartender-email>');
  ```
  Beklenen: 2 satır
  - `SCHEDULING | staff | NULL`
  - `BEVERAGE   | manager | NULL` (eğer Core; Junior ise `staff`, Freshman ise `viewer`)
- [ ] Bartender `beverage.runsophra.com` açsın:
  - Core ise → Pricing Hub görünmeli, menü düzenleyebilmeli
  - Junior ise → Pricing Hub görünmemeli, ama envanter yazabilmeli
  - Freshman ise → Pricing Hub görünmemeli, envanter sadece okunabilir olmalı

### Eğer Bir Şey Çalışmıyorsa
- Yetki yanlış geldiyse:
  - `profile_app_access`'ı kontrol et — boş mu, yanlış role mı?
  - Eğer boş: handle_new_user trigger'ı placeholder'ı bulamamış demektir. `auth.users`'taki `raw_user_meta_data` içinde `target_profile_id` yok ise, launcher'ın sendInvite action'ı bunu set etmiyor. O takdirde sendInvite kodunu düzeltmek lazım.
  - Eğer dolu ama yanlış role: `position_app_defaults` tablosunu kontrol et (`0035` migration'ı doğru geldi mi).
- Beverage'a girip Pricing Hub'ı görmüyorsa ama görmesi gerekiyorsa:
  - `select session.permissions` (lib/session.ts log'undan veya browser console'undan) bakılmalı
  - `beverage.pricing.view` key'i `true` dönüyor mu?

---

## ✅ 2. Aşama 7 — Cleanup TAMAMLANDI 2026-05-27
30 günlük bekleme gerekçesi (manager bookmark uyumu + rollback yastığı) Refet'in solo durumunda geçersiz kaldı. Page.tsx redirect stub'ları self-contained (sadece `next/navigation` import ediyor), bookmark'lar çalışmaya devam ediyor, rollback git history'den anında geliyor. 8 orphan dosya silindi (commit `2f37897`). Aşama 6'nın iki redirect stub'ı (`page.tsx` ve `[id]/page.tsx`) sonsuza dek kalıyor — eski email link'leri / bookmark'lar için.

---

## ⏳ 3. (Opsiyonel polish) Beverage SophraRail'e Team tile ekle
Beverage'ın kendi SophraRail bileşeni yok (kendi sidebar pattern'ini kullanıyor). Plan tüm üç repoya tile demişti ama beverage atlandı. Eğer ileride beverage de SophraRail kullanmaya geçerse, Team tile o zaman eklenir. Şimdilik beverage kullanıcıları `app.runsophra.com/team` URL'ini direkt yazarak ulaşabilir.

---

## ⏳ 4. (Opsiyonel polish) Launcher /team aktif highlight
Launcher'ın `(app)/layout.tsx`'i SophraRail'e `active="home"` veriyor. /team sayfasındayken Team tile vurgulu olmuyor. Çalışmayı engellemiyor, sadece visual. Düzeltmek için SophraRail'i client component yapıp `usePathname` ile dinamik active hesaplaması yapılabilir.
