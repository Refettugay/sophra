# Team Management Migration Plan
## Schedule /staff → Launcher /team

**Hazirlayan:** Claude (Cowork)
**Tarih:** 25 May 2026
**Karar:** Sec enek A — Team yonetimini launcher'a tasi
**Hedef:** Sifir bug, sifir downtime, kullanici hicbir kesinti yasamaz

---

## 1. Yonetici Ozeti

Schedule app'inde bulunan `/staff` sayfasini (4,126 satir kod, 10 dosya, 11 server action) launcher app'ine `/team` route'u olarak tasiyacagiz. Ayni anda, ilerideki Beverage Tool icin gerekli olan **app-bazli permission sistemini** kurmus olacagiz (4 yeni DB tablosu, mevcut RLS ile uyumlu).

**Suresi:** 5 asama, asama basina 1-2 gun (toplam ~7-10 calisma gunu).
**Risk seviyesi:** Dusuk-Orta — her asama bagimsiz olarak rollback edilebilir.
**Kullanici etkisi:** Asama 5'e kadar sifir (paralel build), Asama 5'te tek seferlik nav degisikligi.

---

## 2. Mevcut Durum (Arastirma Sonuclari)

### 2.1 Repo Yapisi

Sophra uc bagimsiz Next.js repo'sundan olusuyor (monorepo degil):

| Repo | Path | Port | Subdomain | Stack |
|------|------|------|-----------|-------|
| **launcher** | `C:\Sophra\launcher` | 3001 | app.runsophra.com | Next.js 16.2.4 + Supabase SSR (tam kurulu) |
| **scheduling** | `C:\Sophra\scheduling` | 3000 | schedule.runsophra.com | Next.js 16 + Supabase + 32 migration |
| **beverage-management** | `C:\Sophra\beverage-management` | ? | beverage.runsophra.com | Next.js 16 + Supabase + Prisma (`beverage` schema) |

Ucu de **ayni Supabase projesi**ne baglaniyor, `auth.users` ve `profiles` tablolarini paylasiyor. Cookies `.runsophra.com` seviyesinde paylasiliyor (cross-subdomain auth zaten cozulmus).

### 2.2 SophraRail Duplication

`SophraRail.tsx` uc repoda **manuel kopya** (90-97 satir, kucuk styling drift'i var). Tasinacak.

### 2.3 Mevcut /staff Feature'i

10 dosya, 4,126 satir, su DB tablolarini kullaniyor:
`profiles`, `staff_compensation`, `profile_positions`, `profile_locations`, `staff_weekly_availability`, `profile_traits`, `pairing_notes`, `positions`, `locations`.

11 server action: createTeamMember, updateStaff, setHourlyRate, setProfilePositions, setStaffLocations, setPrimaryPosition, deleteTeamMember, setStaffEmail, sendInvite, setStaffAvailabilityCell, setAllMealForStaff.

**Onemli:** Schedule'in `/schedule`, `/lineups`, `/requests` sayfalari profile'leri **dogrudan DB'den** okuyor, /staff feature'ini cagirmiyor. Yani /staff'i tasimak diger sayfalari kirmaz.

### 2.4 Beverage'in Auth Durumu

Beverage `src/lib/session.ts` icinde Schedule'in `profiles` tablosunu okuyor. `staff` role'lu kullanici Beverage'a girince `/my-shifts`'e redirect ediliyor. Permission `{}` (bos JSON), feature-level check yok (sadece Pricing Hub'da `canSeePricingHub` var). Yeni permission modeli icin bos altyapi hazir.

---

## 3. Risk Analizi

| Risk | Olasilik | Etki | Azaltma |
|------|----------|------|---------|
| Cross-subdomain Supabase cookie cozumsuz | Dusuk | Yuksek | Beverage zaten calisiyor; Asama 0'da dogrula |
| Realtime hook launcher'da bozulur | Orta | Orta | Asama 2'de izole test |
| handle_new_user trigger kirilir | Dusuk | Yuksek | DB migration yapmiyoruz, sadece yeni tablo ekliyoruz |
| Resend email send launcher'da calismaz | Orta | Orta | Env var'lar kopyalanir, Asama 2'de test edilir |
| Schedule kullanicilarinin bookmark'lari kirilir | Yuksek | Dusuk | Asama 6'da redirect, 30 gun korunur |
| Permission tablo'lari yanlis seed | Orta | Orta | Asama 1'de seed test'i, Asama 4'te dry-run |
| Sidebar/TopBar farkli yerlerde guncellenmesi unutulur | Orta | Dusuk | Checklist + grep |
| Manager calisirken Team sayfasi gecisi aninda hata | Orta | Orta | Asama 5'te feature flag ile gradual rollout |

**En kritik risk:** Asama 1 ile 4 arasinda Schedule eski /staff hala calisirken Launcher yeni /team de calisiyor olacak. Iki yerden ayni kisi/profile uzerine yazma riski var. Cozum: Asama 2-4 sirasinda Launcher /team'i sadece **invite-only** test grubuna ac (feature flag).

---

## 4. Hedef Mimari

### 4.1 UI Yapisi (Asama 5 sonrasi)

```
app.runsophra.com (launcher)
├─ /  (Home — mevcut dashboard)
└─ /team  (YENI — eski /staff'in yerine)
   ├─ /  (Roster: tablo, AddTeamMemberForm)
   └─ /[id]  (Detail: tabs)
      ├─ Overview
      ├─ Profile (notes, skills, traits, pairings)
      ├─ Apps & Permissions  (YENI: profile_app_access editor)
      ├─ Locations
      └─ Schedule profile  (Availability, positions, hourly rate)

schedule.runsophra.com
├─ /schedule  (mevcut)
├─ /lineups  (mevcut)
├─ /requests  (mevcut)
└─ /staff → 301 redirect to app.runsophra.com/team  (YENI)

beverage.runsophra.com
├─ /dashboard  (mevcut, permission check'i artirilmis)
└─ profile_app_access'ten 'BEVERAGE' kaydina bakar
```

### 4.2 DB Sema (Yeni Tablolar)

```sql
-- 1) Hangi kisi hangi app'e hangi role ile erisebilir
CREATE TABLE profile_app_access (
  user_id     UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  app         TEXT NOT NULL CHECK (app IN ('SCHEDULING','BEVERAGE')),
  role        TEXT NOT NULL CHECK (role IN ('viewer','staff','manager','admin')),
  granted_at  TIMESTAMPTZ DEFAULT now(),
  granted_by  UUID REFERENCES profiles(id) ON DELETE SET NULL,
  PRIMARY KEY (user_id, app)
);

-- 2) Position bazinda default'lar (Bartender → BEVERAGE: manager gibi)
CREATE TABLE position_app_defaults (
  position_id UUID NOT NULL REFERENCES positions(id) ON DELETE CASCADE,
  app         TEXT NOT NULL CHECK (app IN ('SCHEDULING','BEVERAGE')),
  role        TEXT NOT NULL,
  PRIMARY KEY (position_id, app)
);

-- 3) App-level feature katalogu
CREATE TABLE feature_permissions (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  app         TEXT NOT NULL,
  feature_key TEXT NOT NULL,  -- 'beverage.menu.edit'
  label       TEXT NOT NULL,
  description TEXT,
  category    TEXT,
  UNIQUE (app, feature_key)
);

-- 4) Per-person feature override (Toast'un Inherit/Override mantigi)
CREATE TABLE profile_feature_overrides (
  user_id     UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  feature_key TEXT NOT NULL,
  allowed     BOOLEAN NOT NULL,
  granted_at  TIMESTAMPTZ DEFAULT now(),
  granted_by  UUID REFERENCES profiles(id) ON DELETE SET NULL,
  PRIMARY KEY (user_id, feature_key)
);
```

RLS hepsinde: `SELECT` icin authenticated, `INSERT/UPDATE/DELETE` icin `is_manager()`.

### 4.3 Permission Cozumleme Algoritmasi

Bir kisinin Beverage'da `beverage.menu.edit` yapip yapamadigini soruyoruz:

```
1. profile_feature_overrides'da bu (user_id, feature_key) varsa → allowed
2. Yoksa: profile_app_access'ten (user_id, 'BEVERAGE') role'u oku
3. Yoksa: profile_positions'tan kullanici position'larini al,
          position_app_defaults'tan 'BEVERAGE' default'u al
4. Yoksa: profiles.role fallback (Schedule role'u)
5. Hicbiri yoksa: deny
```

Bu fonksiyon `lib/permissions.ts` icinde tek yerde implement edilecek, hem launcher hem beverage import edecek.

---

## 5. Migration Plani — 7 Asama

### Asama 0: Hazirlik (0.5 gun)

**Amac:** Tasimadan once gerekli her sey hazir mi dogrula.

**Yapilacaklar:**
1. Uc repoda da `team-migration` branch'i ac
2. Launcher'in `.env` dosyasinda bu env var'larin oldugunu dogrula (yoksa ekle):
   - `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`
   - `SUPABASE_SERVICE_ROLE_KEY` (auth.admin icin)
   - `RESEND_API_KEY` (invite email'ler icin)
3. Local dev'de uc app'in da ayni anda calistigini test et (port 3000/3001/3002)
4. Test kullanicisi olustur (owner, manager, supervisor, staff — birer ornek)
5. **Cross-subdomain cookie testi:** schedule'de login ol, ayni browser'da app.runsophra.com'a git — login durumu korunmali

**Test:** Manuel — local'de tum app'lerde test user ile gez.
**Rollback:** N/A (kod degisikligi yok).

---

### Asama 1: DB Migration (0.5 gun)

**Amac:** 4 yeni tablo + RLS + initial seed. UI hala yok, kullanici fark etmez.

**Yapilacaklar:**

1. Yeni migration dosyasi: `scheduling/supabase/migrations/0033_app_permissions.sql`
   - 4 tabloyu CREATE (yukaridaki sema)
   - RLS ENABLE
   - Her tabloya 4 RLS policy (read all auth, write is_manager)
   - Seed: mevcut tum profile'lara `profile_app_access` insert et:
     - `role='owner'` → `('SCHEDULING','admin'), ('BEVERAGE','admin')`
     - `role='manager'` → `('SCHEDULING','manager'), ('BEVERAGE','manager')`
     - `role='supervisor'` → `('SCHEDULING','manager'), ('BEVERAGE','viewer')`
     - `role='staff'` → `('SCHEDULING','staff')` (Beverage YOK)
   - feature_permissions seed (15-20 satir):
     - `beverage.access`, `beverage.menu.view`, `beverage.menu.edit`, `beverage.pricing.view`, `beverage.pricing.edit`, `beverage.inventory.write`, vs.
     - `scheduling.access`, `scheduling.publish`, `scheduling.staff.manage`, vs.

2. `supabase db push` ile staging'e uygula (henuz production'a degil)

3. Smoke test:
   ```sql
   SELECT count(*) FROM profile_app_access;  -- expected: profiles.count * 1-2
   SELECT * FROM feature_permissions WHERE app='BEVERAGE';
   ```

4. **Trigger guncellemesi:** `handle_new_user()`'a yeni profile insert'ten sonra `profile_app_access` auto-seed ekle (yeni invite olan kisinin de hemen erisimi olsun).

**Test:**
- Staging'e migration uygula
- RLS policy testleri (owner/manager/staff her birinin SELECT/INSERT yetkilerini test et)
- Trigger testi: yeni auth.users insert → profile + profile_app_access otomatik gelmeli

**Rollback:**
```sql
DROP TABLE profile_feature_overrides;
DROP TABLE feature_permissions;
DROP TABLE position_app_defaults;
DROP TABLE profile_app_access;
-- handle_new_user'i 0032 versionuna geri al
```

**Kullanici etkisi:** SIFIR. Yeni tablolar var ama kimse okumuyor.

---

### Asama 2: Launcher'da /team Sayfasi (3 gun)

**Amac:** Launcher'da paralel olarak yeni Team sayfasini build et. Eski /staff hala calisiyor, kimse yeni sayfayi gormez.

**Yapilacaklar:**

1. **Klasor olustur:** `launcher/src/app/(app)/team/`

2. **Tasinacak dosyalari kopyala (move degil, copy):**
   - `scheduling/src/app/(owner)/staff/page.tsx` → `launcher/src/app/(app)/team/page.tsx`
   - `StaffTable.tsx`, `AddTeamMemberForm.tsx`, `AvailabilityPill.tsx` → ayni klasore
   - `actions.ts`, `availability-actions.ts` → ayni klasore
   - `[id]/page.tsx`, `[id]/ProfileClient.tsx`, `[id]/actions.ts`, `[id]/constants.ts` → `team/[id]/` altina

3. **Helper dosyalari kopyala:**
   - `scheduling/src/lib/availability-server.ts` → `launcher/src/lib/availability-server.ts`
   - `scheduling/src/lib/availability.ts` → `launcher/src/lib/availability.ts`
   - `scheduling/src/lib/types.ts` (sadece Role, isManagerRole) → launcher'da merge
   - `scheduling/src/lib/email.ts` → launcher'in email.ts'i zaten var, merge
   - `scheduling/src/lib/useRealtimeRefresh.ts` → launcher'a kopyala
   - `scheduling/src/lib/supabase/admin.ts` → launcher'da zaten var, dogrula

4. **Path/import fix:**
   - `(owner)` → `(app)` (launcher'in route group adi farkli)
   - Internal link'leri duzelt: `/staff/${id}` → `/team/${id}`, `/staff` → `/team`
   - `<Link href="/staff">Back</Link>` → `/team`

5. **LauncherTopBar guncelle:** Title mapping ekle (`/team` → "Team")

6. **Sidebar yok launcher'da** (sadece Home var) — Asama 5'te SophraRail'e Team tile gelecek

7. **Feature flag:** Sayfayi sadece belli email'lere ac (test grubu)
   ```ts
   const TEAM_PREVIEW_USERS = ['refettugay@gmail.com', /* test users */];
   if (!TEAM_PREVIEW_USERS.includes(user.email)) return notFound();
   ```

8. **Yeni sekme: Apps & Permissions** (Toast tarzi)
   - `team/[id]/ProfileClient.tsx`'a yeni tab ekle
   - `profile_app_access` icin select dropdown (SCHEDULING role, BEVERAGE role)
   - `feature_permissions` icin checkbox grid + Inherit/Override butonlari
   - `profile_feature_overrides` write action ekle

**Test:**
- Local'de app.runsophra.com:3001/team gez
- Tum 11 server action'i test et (yeni kisi olustur, sil, role degistir, invite gonder, availability set et)
- Realtime: iki tab ac, birinde isim degistir, digerinde anlik gormeli
- Detail page'in tum sekmelerini test et
- Permissions tab: bir kisinin BEVERAGE role'unu degistir → Asama 1'de yaratilan tablodan okuduguna emin ol

**Rollback:** Launcher'da branch'i revert et. Schedule /staff hala calisiyor, kullanici fark etmez.

**Kullanici etkisi:** SIFIR (feature flag).

---

### Asama 3: Permission Library + Beverage Entegrasyonu (1 gun)

**Amac:** Permission cozumleme fonksiyonu yaz, Beverage'a entegre et. Beverage hala eski rol mantigiyla calisiyor, ama yeni sistemden de okuyabilir hale geliyor.

**Yapilacaklar:**

1. **Yeni shared lib:** `lib/permissions.ts` (her uc repoda kopya — monorepo'ya gecince tek yer olacak)
   ```ts
   export type App = 'SCHEDULING' | 'BEVERAGE';
   export type AppRole = 'viewer' | 'staff' | 'manager' | 'admin';

   export async function getAppAccess(
     supabase: SupabaseClient,
     userId: string,
     app: App
   ): Promise<AppRole | null> { /* algoritma 4.3 */ }

   export async function hasFeature(
     supabase: SupabaseClient,
     userId: string,
     featureKey: string
   ): Promise<boolean> { /* override → role default mapping */ }
   ```

2. **Beverage'a entegre et:**
   - `beverage/src/lib/session.ts` icindeki role mapping'i `getAppAccess` cagrisi ile degistir
   - Eski mantik fallback olarak kalsin: yeni tablo bos donerse eski role'a bak (safe transition)
   - `permissions: {}` JSON'unu `hasFeature` ile doldur

3. **Pricing Hub check'i guncelle:**
   - `canSeePricingHub(session)` → `hasFeature(supabase, userId, 'beverage.pricing.view')`

**Test:**
- Beverage'a owner olarak gir → her sey gozukmeli (Asama 1 seed'inden geliyor)
- Manager olarak gir → her sey gozukmeli
- Staff olarak gir → /my-shifts'e redirect (eski davranis korunuyor)
- Test kullanicisi olustur: Bartender position'i ata, profile_app_access'te BEVERAGE:manager yap → Beverage'a girip pricing hub'i gormeli
- Eski tabloyu (`profile_app_access`) bosalt → eski role mantigi fallback olarak calismali

**Rollback:** Beverage'in session.ts'ini bir onceki commit'e revert et. Yeni lib `unused` olarak kalir.

**Kullanici etkisi:** SIFIR (mevcut user'lar icin davranis ayni).

---

### Asama 4: Permissions Tabloyu Production'a (0.5 gun)

**Amac:** Asama 1'deki DB migration'i staging'den production'a tasi.

**Yapilacaklar:**

1. Staging'de en az 2 gun testi tamamla (Asama 2-3 sirasinda)
2. Production DB snapshot al
3. `supabase db push` production'a
4. Smoke test (staging ile ayni)
5. **Onemli:** Production'da Asama 2'deki feature flag hala aktif — kullanici hicbir fark gormez

**Rollback:** Hazirlik 1.5'taki SQL.

**Kullanici etkisi:** SIFIR.

---

### Asama 5: SophraRail'e Team Tile Ekle + Production'a Launcher /team (1 gun)

**Amac:** Tum kullanicilara Team sayfasini ac. **Bu kullanicinin fark edecegi ilk asama.**

**Yapilacaklar:**

1. **Uc repoda da SophraRail.tsx'e Team tile ekle** (Home'un altina):
   ```tsx
   const TEAM_URL = process.env.NEXT_PUBLIC_LAUNCHER_URL + '/team';
   <a href={TEAM_URL} className="rail-button" aria-current={active==='team' ? 'page' : undefined}>
     <Users size={18} strokeWidth={1.75} />
     <span>Team</span>
   </a>
   ```

2. **Launcher'da feature flag'i kaldir** — herkes erisebilir

3. **`active` prop'unu guncelle:** Schedule'da `active="schedule"`, Beverage'da `"beverage"`, launcher'da `"team"`

4. **Staged rollout:**
   - Asama 5a (gun 1, sabah): Tek bir test restoran'i icin canli (env var ile gate)
   - Asama 5b (gun 1, ogle): Sorun yoksa tum restoranlar
   - Asama 5c (gun 2): 24 saat izle, error log'larina bak

5. **Production deploy sirasi:**
   - Once launcher (yeni /team accessible olur)
   - Sonra scheduling (rail tile gozukur, ama Schedule /staff hala calisiyor)
   - Sonra beverage (rail tile gozukur)

**Test:**
- Her uc subdomain'den Team tile'a tikla → app.runsophra.com/team acilmali
- Mobile'da SophraRail nasil gozukuyor (yoksa MobileToolSwitcher de var, onu da guncelle)
- Error log'lar (Sentry/Vercel) — 4xx ve 5xx pikleri var mi?

**Rollback:**
- Feature flag'i geri ac (sadece test grubu)
- Veya: SophraRail'lerden Team tile'i geri cikar (3 PR revert)
- Schedule /staff dokunulmamis, hala calisiyor

**Kullanici etkisi:** ILK GORUNUR DEGISIKLIK. Manager'lara onceden duyuru gonder: "Team yonetimi artik ayri bir sekmede" + screenshot.

---

### Asama 6: Schedule'da /staff → /team Redirect (0.5 gun)

**Amac:** Eski URL'leri kirma — bookmark, eski email link, vs. korunsun.

**Yapilacaklar:**

1. `scheduling/src/app/(owner)/staff/page.tsx`'i sil veya icini bos redirect yap:
   ```ts
   import { redirect } from 'next/navigation';
   export default function Page() {
     redirect(process.env.NEXT_PUBLIC_LAUNCHER_URL + '/team');
   }
   ```
2. `staff/[id]/page.tsx` da ayni sekilde: `redirect(`${LAUNCHER}/team/${params.id}`)`
3. Scheduling Sidebar'dan `/staff` link'ini cikar (Team artik SophraRail'de)
4. TopBar TITLES'tan `/^\/staff(\/|$)/` regex'ini cikar
5. Scheduling'daki kullanilmayan dosyalari **silme** — Asama 7'ye birak (rollback icin gerekirse)

**Test:**
- Eski bookmark'i ac: schedule.runsophra.com/staff → launcher'a gitmeli
- /staff/abc123 direkt detail page'e gitmeli
- Sidebar'da artik Team Members link'i yok

**Rollback:** Redirect'i kaldir, eski page.tsx geri (git revert).

**Kullanici etkisi:** Sadece eski URL'i kullananlar fark eder, otomatik yonlendirilir.

---

### Asama 7: Cleanup (0.5 gun, en az 30 gun sonra)

**Amac:** Eski kodu sil. Ama BIR AY kullanim sonrasi.

**Yapilacaklar:**

1. Asama 5'ten beri 30 gun gecmis olsun
2. Production log'larini kontrol et: /staff endpoint'ine hala request geliyor mu?
3. Geliyorsa, redirect calisiyor mu? Evetse:
4. `scheduling/src/app/(owner)/staff/` klasorunu komple sil
5. Scheduling'tan kullanilmayan helper'lari sil (eger sadece /staff kullaniyorduysa):
   - `lib/availability-server.ts`, `lib/availability.ts` → schedule sayfasi da kullaniyor mu kontrol et, kullaniyor ise birak
   - `lib/email.ts` → diger yerlerden cagriliyor mu kontrol et
6. Scheduling'a `/staff` route hala redirect yapiyor olarak birakabilirsin (URL forwarding for emails, etc.)

**Test:** Full regression. Schedule app'inde tum sayfalar acilmali.

**Rollback:** Sadece bu asama icin git revert. Yine de Launcher /team calismaya devam eder.

**Kullanici etkisi:** SIFIR.

---

## 6. Test Stratejisi

Her asama icin **uc seviyeli test**:

**1. Manuel smoke test** (zorunlu)
- Owner, manager, supervisor, staff role'leriyle giris yap
- En sik kullanilan 5 flow: kisi ekle, isim degistir, role degistir, sil, invite gonder

**2. Cross-app test** (Asama 3+)
- Schedule'de bir kisinin role'unu degistir → Beverage'da yansimali (cache yok)
- Launcher'da permission override yap → Beverage hemen gormeli

**3. Production smoke test** (Asama 5+)
- Vercel/Sentry log'larini ilk 24 saat manuel izle
- 5xx oran %0.1'i gecerse hemen rollback

### Otomatize Test Onerisi

Bu migration sirasinda **minimum** sunlari Playwright ile script'le (uzun vadeli yatirim):
- Login flow her uc subdomain'de
- /team'de yeni kisi ekleme E2E
- Permission override → Beverage'da yansima

---

## 7. Rollback Stratejisi

Genel kural: **Her asama bagimsiz olarak revert edilebilir.**

| Asama | Hizli Rollback | Tam Rollback |
|-------|----------------|--------------|
| 1 (DB) | N/A | SQL drop tables |
| 2 (Launcher /team) | Feature flag kapat | Branch revert |
| 3 (Beverage entegrasyon) | Git revert lib/permissions.ts cagrilarini | Branch revert |
| 4 (Production DB) | DB snapshot restore | Tablolari drop |
| 5 (SophraRail + flag off) | Feature flag tekrar ac | 3 repo revert |
| 6 (Redirect) | Redirect kaldir | Eski page.tsx geri |
| 7 (Cleanup) | Git revert | Git revert |

**Kritik:** Asama 5'e kadar **hicbir asama Schedule /staff'i bozmuyor**. Yani migration'da herhangi bir asama tamamlanamasa bile kullanici Schedule /staff'i kullanmaya devam eder.

---

## 7.5 CANLI Production Guvenlik Katmani (Sen + 2 Manager)

Bu plan **canli kullanim altinda** uygulanacagi icin standart plana ek su onlemler:

### Deploy Zamanlamasi
- Tum production deploy'lari **sabah 06:00-08:00 arasi** (restoran kapali, mesai baslamamis)
- Asla aksam servisi sirasinda (17:00-23:00) deploy yok
- Hafta sonu off-hours tercih edilir

### Pre-Production Manager Testi (Asama 4'ten sonra, Asama 5'ten once — KRITIK)
1. Staging'de senin ve 2 manager'in **gercek hesabini** klonla (test@ versiyonu)
2. 30 dakikalik birlikte oturum yap — onlara yeni Team sayfasini Schedule eski Staff sayfasi yaninda goster
3. Geri bildirim al, varsa bug fix sonra Asama 5
4. Bu test olmadan Asama 5 baslamasin

### Iletisim
- Asama 5'ten **2 gun once** sen + 2 manager'a heads-up email/Slack:
  - Ne degisiyor, ne zaman, ne yapmaniz gerek (hicbir sey — sadece yeni tile gozukecek)
  - Screenshot: "Yarin sabah giris yaptiginizda boyle gozukecek"
- Asama 5 sirasinda **canli Slack/telefon hattim acik** — sorun olursa 5 dakika icinde rollback
- Asama 6'dan 1 gun once tekrar heads-up: "Yarindan itibaren /staff URL'i Team sayfasina yonlendirecek"

### Smoke Test Sirasi (Her Deploy Sonrasi)
Sen + 2 manager hesaplariyla 5 dakikada 5 sey:
1. Login (cross-subdomain test)
2. Schedule sayfasi acilir mi
3. Bir kisinin role/position'i degistirilebilir mi
4. Bir kisiye invite gonderilebilir mi
5. Availability set edilebilir mi

Herhangi biri patlarsa **derhal** rollback.

### Genisletilmis Redirect Suresi
Plan'da Asama 7 (eski kod silme) 30 gun sonra olarak yazildi. **Senin durumunda 90 gun bekle**:
- 30 gun: Bookmark'lar adapte oluyor
- 60 gun: Manager'lar tamamen yeni akisi benimsiyor
- 90 gun: Hala /staff'i kullanan varsa goruyoruz, sonra siliyoruz

### Asama 1 Trigger Update Icin Ekstra Onlem
`handle_new_user()` trigger'ina dokunmadan once:
1. Production'dan bir snapshot al (Supabase dashboard'dan tek tikla)
2. Staging'e snapshot'i yukle
3. Yeni trigger'i 10 farkli invite ile test et (placeholder merge, fresh signup, email-match)
4. Her birinin sonucu bekleneni veriyor mu kontrol et
5. Ancak sonra production'a uygula

### Rollback Egzersizi (Aktif Production Icin Onerilen)
Asama 5'ten once, **staging'de** her asamanin rollback'ini bir kez deneyelim. Boylece gercek sorun olursa "rollback yapacam ama hatirlamiyorum nasil" durumuna dusmem.

### Daily Backup Check
Sophra zaten Supabase'in otomatik daily backup'larini kullaniyor (umarim). Asama 1'den once dogrula:
- Supabase Dashboard → Database → Backups
- En son backup ne zaman, point-in-time recovery aktif mi?
- Aktif degilse, migration'dan once Pro plan'a gec veya manuel snapshot al.

---

## 8. Acik Sorular / Karar Verilecekler

Bu plani uygulamadan once netlestirilmesi gerekenler:

1. **Feature flag mekanizmasi:** Env var mi, DB tablosu mu, ucuncu parti (GrowthBook gibi) mi? Asama 2 icin gerekli.
2. **Test ortaminda Resend:** Local dev'de gercek email gondermek istemiyoruz. Sandbox mode var mi?
3. **profile_feature_overrides UI:** Toast'taki hiyerarsik permission tree'yi ne kadar detayli yapacagiz? Asama 2 scope'unu etkiler.
4. **Mobile responsiveness:** Team sayfasi mobile'da nasil olacak? Mevcut StaffTable mobile-friendly mi?
5. **Shared component package:** Asama 5'te SophraRail'e Team eklerken `@sophra/components` npm package'i kurma firsati. Ayri proje mi, simdi mi?
6. **Audit log:** profile_app_access degistirildiginde kim degistirdi loglanmali mi? `granted_by` field'i bunu kismen yapiyor ama UPDATE'leri yakalamiyor.

---

## 9. Zaman Cizelgesi (Onerilen)

```
Hafta 1 (Pazartesi-Cuma):
  Pzt: Asama 0 (Hazirlik) + Asama 1 staging
  Sal: Asama 2 baslangic
  Car: Asama 2 devam (Apps & Permissions tab dahil)
  Per: Asama 2 bitir + Asama 3
  Cum: Asama 3 test

Hafta 2 (Pazartesi-Persembe):
  Pzt: Asama 4 (production DB) + Asama 5 staging
  Sal: Asama 5a (test restoran)
  Car: Asama 5b (full rollout) + monitor
  Per: Asama 6 (redirect)

  ... 30 gun bekleme ...

Hafta 7: Asama 7 (cleanup)
```

---

## 10. Hatirlatma — Bu Plan Bittiginde Elimizde Olacak Olan

- Launcher'da merkezi Team yonetimi (Toast tarzi sekmeli detail page)
- 4 yeni DB tablosu ile granular permission sistemi
- Beverage'in `feature_permissions` ile gercek permission check'i
- Schedule /staff'in `/team`'e redirect'i (eski link'ler korunur)
- Uc repoda SophraRail'de Team tile
- Hicbir kullanici kesinti yasamadan tamamlanmis bir migration

---

**Son not:** Bu planda **hicbir yerde "Schedule /staff'i sil"den oncesinde** Launcher /team'in canli olmasi istenmiyor. Kritik veri (kisi listesi, position'lar, availability) **iki yerden de** okunabilir/yazilabilir oldugu surec yok — her zaman tek bir authoritative source vardir (DB) ve UI'lar onun uzerine binerler. Yani race condition yok.
