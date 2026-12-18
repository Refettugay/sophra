# 25 — Sophra Bağlantı Haritası

Tarih: 2026-12-07 · Kaynak: canlı veritabanı (Supabase `rcigqnzxikslmswszqvo`) ve kod
Amaç: Meyhouse verisi kalksa bile sistemin nasıl bağlı olduğunu kaybetmemek. Phase 1.5 ([24](24%20—%20Phase%201.5%20Çok%20Restoranlı%20Sophra%20Planı.md)) ve Demo Restoran bu haritaya göre kurulur.

## 0. Yedek (2026-12-07)

- Veritabanı içinde `snap_20261207` şeması var: `public` ve `beverage` tablolarının hepsi (126 tablo, 31.675 satır, sayılar doğrulandı), ayrıca şifresiz `auth.users` kopyası.
- Tablo adları `<şema>__<tablo>` biçiminde, örneğin `snap_20261207.public__tip_periods`.
- API'ye açık değil (anon ve authenticated yetkileri kaldırıldı).
- Bilgisayara indirilmiş bir dosya yedeği **henüz yok**: yereldeki `beverage-management/.env` içindeki veritabanı şifresi geçersiz. Supabase Dashboard → Database → Backups'tan indirilmeli ya da yeni şifreyle dump alınmalı (bkz. [12](12%20—%20Database%20Backup%20&%20Restore%20Procedure.md)).

## 1. Büyük resim

```
                  auth.users  (tek giriş: app.runsophra.com)
                       │
                public.profiles ── profile_app_access / feature_permissions ──► Launcher ikonları
                       │
      ┌────────────────┼──────────────────────────────┐
      │                │                              │
 public.locations ◄────┼──── beverage."Location".scheduleLocationId
 (Palo Alto, Sunnyvale,│      (Meyhouse Palo Alto, Meyhouse Sunnyvale,
  Meze Kebab, San Ramon)│       Meze Kebab, Meyhouse San Ramon)
      │                │                              │
  Schedule ──► Tips    │                       Beverage Tool
      │         │      │                              │
  Team Kiosk ◄──┘      │                       Beverage Kiosk / Bar Recipes
 (tip_entry_links)     │                       (OrderCountLink, bar_recipe_link)
                       │
              public.positions ──► beverage.position_recipe_access
```

Dört bağ her şeyi bir arada tutuyor:
1. **Kişi:** `public.profiles.id` = `auth.users.id`. Beverage dahil tüm araçlar kişiyi buradan tanır.
2. **Lokasyon:** `public.locations.id`. Beverage lokasyonları buna `scheduleLocationId` ile bağlanıyor. Bu bağ veritabanında foreign key olarak tanımlı değil, sadece bir değer olarak tutuluyor.
3. **Pozisyon:** `public.positions.id`. Bar tarif erişimi buna bağlı (`beverage.position_recipe_access`).
4. **Kiosk linkleri (token):** Team Kiosk, Beverage Kiosk ve Bar Recipe Book bu linklerle açılıyor.

## 2. Araç araç

### Schedule (scheduling uygulaması)
- Lokasyona bağlı:
  - `shifts`, `requests`, `daily_lineups`
  - `schedule_template_*`, `location_closed_days`, `closed_day_removed_shifts`
  - `special_events`, `lineup_labor_budgets`, `lineup_labor_targets`, `ai_proposals`
- Kişiye bağlı:
  - `profile_locations`, `profile_positions`, `profile_traits`
  - `staff_weekly_availability`, `staff_compensation`, `pairing_notes`
  - `lineup_call_ins`, `lineup_call_offs`, `schedule_publishes`
- Restoran geneli ayarlar (lokasyon kolonu yok, Phase 1.5'te `organization_id` gerekir):
  - `positions`, `shift_types`, `shift_color_settings`
  - `scheduling_rules`, `position_shift_templates`, `position_app_defaults`

### Tips (scheduling uygulamasının içinde)
- Hepsi lokasyona bağlı:
  - `tip_rules` (`calc_model`, oranlar, rol ve pozisyon eşlemeleri, PDR ve lunch kuralları)
  - `tip_periods`, `tip_day_approvals`, `tip_period_adjustments`, `tip_period_toast_totals`
  - `tip_position_class`, `tip_entry_notes`, `tip_input_log`, `tip_input_audit`
- Hesaplama motorları: Palo Alto, Sunnyvale ve San Ramon `palo_alto`; Meze Kebab `meze`.
- Vardiyaları Schedule'dan (`shifts`, `daily_lineups`) okuyor. Bu bağ kodda, ayrı bir tablo yok.

### Team Kiosk (iPad, `/tip-entry/[token]`)
- `tip_entry_links`: lokasyon başına bir token, toplam 4.
- Kullanılan tablolar:
  - `person_pins`, `person_pin_log` (çalışan PIN'leri)
  - `clock_fix_requests`, `clock_fix_request_log`
  - Side duties: `duty_lists`, `duty_tasks`, `duty_roles`, `position_duty_role`, `shift_duty_stations`, `duty_signoffs`, `duty_low_flags`, `duty_fallback_rules`
- Schedule'ı (vardiya ve lineup) ve Tips'i (giriş ve onay) okuyor.

### Beverage Tool (beverage-management)
- `beverage."Organization"`: tek satır, "Meyhouse". Kod her zaman en eski satırı alıyor (`src/lib/session.ts`).
- Organizasyona bağlı:
  - `Category`, `Ingredient`, `ProductSKU`, `Vendor`, `Recipe`, `Location`
  - `KioskPermission`, `approved_order`, `budget_month`, `Membership`, `Invitation`
- Organizasyon ve lokasyona bağlı:
  - `InventoryItem`, `StorageArea`, `OrderList`, `OrderCountEntry`, `OrderStaffRequest`
  - `OrderEmail`, `OrderActivityLog`, `SalesSnapshot`, `CoverSnapshot`, `KioskItemFlag`
  - `order_cart_line`, `order_history_entry`, `budget_invoice`
- Organizasyon kolonu olmayanlar (ebeveyn tablo üzerinden bağlı):
  - `OrderListItem`, `StockCount`, `IngredientPrice`, `RecipeIngredient`, `SalesItemSale`, `SalesMenuGroupSale`
  - `VendorRep`, `VendorRepLocation`, `order_cart_source`, `order_ordered_event`
- Schedule'a bağlantılar:
  - `Location.scheduleLocationId` → `public.locations`
  - `OrderingStoreScope.profileId`, `order_cart_presence.user_id` ve `approved_order.approved_by_id` → `profiles`
  - Staff ordering erişimi: `public.staff_ordering_access` (lokasyon ve kişi)

### Beverage Kiosk (`/count/[token]`)
- `beverage."OrderCountLink"`: mağaza başına bir token, toplam 4.
- Mağaza adını `Location.name` içinden "Meyhouse " silinerek gösteriyor.

### Bar Recipe Book (`/bar`)
- `bar_recipe`, `bar_recipe_ingredient`, `bar_recipe_change_log`, `bar_recipe_link` (1 grup linki).
- **Ne organizasyon ne lokasyon kolonu var.** Mağazalar kodda sabit: `"meyhouse" | "meze-kebab"`.
- Erişim: `position_recipe_access` → `public.positions`; owner'lar her zaman görür. Launcher'daki Team sayfasında bir kutucukla açılıp kapanıyor.

### Launcher (app.runsophra.com)
- `profiles.role`, `profile_app_access`, `profile_feature_overrides`, `feature_permissions` ve `position_app_defaults` hangi ikonun görüneceğine karar veriyor.
- Davet ve şifre: `invites`, `password_resets`.
- Ayrılan çalışanlar: `profile_offboard_snapshots` ve `archive_team_member` fonksiyonu.

## 3. Phase 1.5 için çıkarımlar

| Konu | Durum | Gereken |
|---|---|---|
| Schedule ve Tips lokasyon tabloları | Lokasyon üzerinden ayrılabilir | `locations.organization_id` + RLS lokasyon üzerinden |
| Restoran geneli ayarlar (`positions`, `shift_types`, `scheduling_rules`…) | Hiç ayrım yok | Her birine `organization_id` |
| Kişiler (`profiles`) | Hiç ayrım yok | Üyelik tablosu (kişi ↔ organizasyon, rol) |
| Beverage | Çoğunda `organizationId` zaten var | Kodda "en eski organizasyon" yerine "kullanıcının organizasyonu" |
| Bar Recipe Book | Ayrım yok, mağazalar kodda | `organization_id` + mağazaları `Location`'dan okumak |
| Beverage ↔ Schedule lokasyon bağı | Foreign key yok, sadece değer | Foreign key ya da aynı organizasyon kontrolü |
| Kiosk tokenları | Lokasyona bağlı | Değişiklik gerekmez, lokasyon zaten organizasyona bağlanacak |

## 4. Demo Restoran'da kurulması gerekenler (kontrol listesi)

1. Organizasyon (beverage ve yeni public organizasyon tablosu).
2. Lokasyonlar: en az biri `palo_alto`, biri `meze` motoruyla.
3. Beverage lokasyonları ve `scheduleLocationId` bağları.
4. Pozisyonlar, shift types, renkler, scheduling rules.
5. Her lokasyon için `tip_rules`.
6. Side duties: listeler, roller, istasyonlar.
7. Kişiler: owner, manager, server, bartender, kitchen. Uydurma adlar, PIN'ler ve uygulama erişimleri.
8. Kiosk linkleri: `tip_entry_links`, `OrderCountLink`, `bar_recipe_link`.
9. Beverage verisi: kategoriler, uydurma ürünler, tedarikçiler, depolama alanları, envanter.
10. Bar tarifleri (uydurma) ve `position_recipe_access`.
11. Örnek vardiyalar ve bir bahşiş dönemi.

## 5. Notlar

- Veritabanında eski yedek tablolar var: `public._backup_*`, `public.backup_*`, `beverage._bak_*`. Bunlar Meyhouse verisi; Phase 1.5'te temizlenecek ya da organizasyona bağlanacaklar.
- Bugün başka bir oturum `public.backup_lunch_2330_20261207` tablosunu oluşturmuş.
