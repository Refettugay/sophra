# 24 — Phase 1.5: Çok Restoranlı Sophra Planı

Tarih: 2026-12-07 · Durum: plan (hiçbir şey kurulmadı)
Temel: [08 — Merge Plan](08%20—%20Merge%20Plan%20(Schedule%20+%20Beverage).md) → "Deferred — for when Sophra-as-SaaS is on the table"

## Amaç

Sophra = kabuk. Her restoran = bir müşteri (organizasyon).

```
runsophra.com → Giriş sayfası → Sophra kişinin restoranını bulur → Meyhouse / Restoran B / Restoran C …
```

- Tek veritabanı, her restoranın kilitli bir çekmecesi var.
- Araçlar arasındaki bağlar korunur: Schedule ↔ Tip ↔ Team Kiosk ↔ Beverage Kiosk ↔ Beverage Tool ↔ Launcher.
- Meyhouse devam etse de bıraksa da sistem kaybolmaz.

## Bilinen durum

- Meyhouse'a ait sabit ID yok. Bahşiş motorları `calc_model` ayarıyla çalışıyor.
- Scheduling'de müşteri ayrımı yok (`organization_id` yok). İşin asıl kısmı burada.
- Beverage'da `Organization` ve `Membership` tabloları var, ama `getMeyhouseOrg()` her zaman en eski organizasyonu alıyor (`beverage-management/src/lib/session.ts`).
- Koda gömülü Meyhouse bilgileri:
  - Rapor başlığı: `payout-report.ts` `reportTitle()`
  - Bahşiş politikası başlığı: `TipPolicy.tsx`
  - Recipe Book mağazaları: `recipe-book/types.ts` (`"meyhouse" | "meze-kebab"`)
  - Bar sayfa başlığı: `app/bar/layout.tsx`
  - Mağaza adlarından "Meyhouse " silen `.replace("Meyhouse ", "")` çağrıları
  - Hesaplama motorlarının adları ("Palo Alto engine", "Meze Kebab engine")
- Meyhouse'un kararı belli değil. Plan, Meyhouse'un devam edebileceğini varsayıyor; bu yol iki durumda da işe yarar.

## Aşama 0 — Güvenlik ağı (hemen)

1. Supabase veritabanının tam yedeği ([12 — Backup & Restore](12%20—%20Database%20Backup%20&%20Restore%20Procedure.md)).
2. Bütün kodun GitHub'da güncel olduğunu kontrol et (launcher, scheduling, beverage-management, runsophra-website).
3. Geçiş döneminde canlıda aceleci bir değişiklik yapılmaz. Bahşiş dönemleri ve maaşlar bu sisteme bağlı.

## Aşama 1 — Bağlantı haritası (Meyhouse'tan ayrılmadan önce en değerli belge)

Çıktı: `docs/25 — Sophra Bağlantı Haritası.md`

- Hangi aracın hangi tabloyu okuduğu ve yazdığı.
- Araçları birbirine bağlayan anahtarlar. Örnekler:
  - Beverage `Location.scheduleLocationId` → Schedule lokasyonu
  - `profiles`: ortak kullanıcılar ve roller
  - Kiosk ve sayım tokenları
  - Staff ordering erişimi
  - Bar Recipe Book grup linki
- Veride duran ayarlar:
  - Bahşiş `rate_config`, rol ve pozisyon eşlemeleri, PDR ve lunch kuralları
  - Side duty listeleri ve istasyonlar
  - Kapalı günler, şablonlar, bordro dönemi
- Her bağ için: "yeni bir restoran açılırken bunun kurulması gerekir mi?"

## Aşama 2 — Meyhouse ile iş tarafı (paralel, karar Refet'te)

- Devam ederlerse: şartlar (ücret, destek, kim neye erişir).
- Bırakırlarsa: verilerinin teslim formatı (CSV, Excel) ve tarihi. Personelin kişisel bilgileri ve maaş verisi Meyhouse'a aittir; teslimden sonra Sophra'da tutulmaz.
- Bunu yazılı netleştir.

## Aşama 3 — Phase 1.5'i kopyada kur (Supabase branch, canlıya dokunmadan)

1. `organizations` tablosu. Meyhouse = ilk satır.
2. Her müşteri tablosuna `organization_id`. Varsayılan değer Meyhouse olduğu için mevcut veri otomatik etiketlenir.
3. `subscriptions`: hangi restoran hangi ürünü kullanıyor (Schedule, Tips, Beverage…). Launcher ikonları buna göre görünür.
4. `product_memberships`: kişi bazında ürün erişimi (barmen Beverage'ı görür, host görmez).
5. RLS kilitleri: herkes sadece kendi organizasyonunu görür.
6. Beverage: "en eski organizasyon" yerine "kullanıcının organizasyonu".
7. Giriş sonrası yönlendirme. Restoran seçim ekranı sadece birden çok restoranı olan kişilere çıkar.
8. Koddaki Meyhouse metinleri organizasyon ayarlarına taşınır. Meyhouse için ekranda hiçbir şey değişmez.
9. `/admin`, sadece Refet için:
   - Restoran ekleme ve davet gönderme
   - Abonelik ayarlama
   - Kişi sayıları
   - Bir restoranı dışa aktarma ve kapatma

## Aşama 4 — Demo Restoran (sistemin kalıcı kopyası)

- Aşama 1'deki haritaya göre kurulur: tüm bağlar ve ayarlar Meyhouse'la aynı yapıda.
- Sahte verilerle doldurulur: personel, ürünler, tarifler, vardiyalar. Meyhouse'un gerçek kişileri, maaşları veya kendi tarifleri kopyalanmaz.
- Üç amacı var:
  1. Satış için canlı vitrin
  2. Yeni restoran açarken şablon
  3. Her değişiklikten sonra bağların testi
- Kopyada iki test yapılır:
  1. Demo baştan sona çalışıyor mu: Schedule → Tip → Team Kiosk → Beverage Kiosk → Beverage Tool
  2. Demo kullanıcısı Meyhouse verisini hiçbir yerde göremiyor mu

## Aşama 5 — Canlıya alma

- Küçük parçalar halinde. Her parça bir bayrağın arkasında, gerekirse kapatılıp geri alınır.
- Servis dışı saatlerde, bahşiş dönemi kapanırken değil.
- Her parçadan sonra günlük sayfaların kontrolü: Schedule, Tips, Team Kiosk, Beverage Kiosk, Beverage Tool, Launcher.
- Sonra iPad kiosklarını yenile.

## Aşama 6 — Meyhouse kararına göre

- **A. Devam:** Meyhouse = Müşteri #1. Hiçbir şey değişmez.
- **B. Bırakır:** `/admin` → Meyhouse → verileri dışa aktar, teslim et, kapat. Sophra, Demo Restoran ve bütün bağlar çalışmaya devam eder.

## Kapsam dışı (şimdilik)

- Otomatik faturalama ve Stripe (yaklaşık 20 müşteriden sonra; o zamana kadar elle fatura).
- Yeni ürün özellikleri.

## Açık kararlar

- Meyhouse devam ediyor mu? (Aşama 6)
- Hesaplama motorlarının yeni genel adları (ör. "Palo Alto engine" → "Pool + Bar engine").
- Demo Restoran'ın adı ve içeriği.
