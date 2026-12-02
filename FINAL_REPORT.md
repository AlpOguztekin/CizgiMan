# Panelo – Çizgi Roman Veritabanı ve Kullanıcı Platformu

## 1. Gerçek dünya probleminin tanımı
Panelo, manga, manhwa, manhua, Amerikan ve Türk çizgi roman serilerini tek katalogda birleştirir. Kullanıcılar seri keşfedebilir, türleri ve ekolleri inceleyebilir, kütüphane durumunu güncelleyebilir, puan/yorum verebilir ve okuma kaydı tutabilir.

## 2. Gereksinim analizi
- Seri, cilt, bölüm, yazar/çizer, yayınevi, tür, ekol ve ülke katalog verileri
- Kullanıcı, rol, kütüphane, puan/yorum ve okuma kaydı yönetimi
- Reader, editor ve admin rol ayrımı
- En az 250.000 satır yüklenebilir sentetik işlem verisi
- Beş karmaşık analitik sorgu ve execution-plan karşılaştırması
- Spring JDBC ile ODBC/JDBC benzeri JDBC veri erişimi
- Transaction ile bütünsel okuma/kütüphane güncellemeleri

## 3. Kavramsal tasarım
EER diyagramı `database/EER_DIAGRAM.md` dosyasındadır. Ana varlıklar: roles, users, countries, publishers, creators, comic_schools, genres, series, volumes, chapters, library_entries, reading_logs ve reviews.

M:N ilişkiler:
- series_genres
- series_creators
- users–series library_entries
- users–series reviews

## 4. Mantıksal tasarım ve normalizasyon
- 1NF: Tekil sütunlar, tekrar eden gruplar yoktur.
- 2NF: Bileşik anahtarlardaki ilişkisel öznitelikler tüm anahtara bağlıdır.
- 3NF: Rol, ülke, ekol, yayınevi ve tür bilgileri ayrı tablolarla tekrardan ayrılmıştır.
- BCNF: Her fonksiyonel bağımlılık uygun aday anahtara dayanır.

## 5. Veri tabanı uyarlaması
- VTYS: MySQL 8
- Motor: InnoDB
- Karakter seti: utf8mb4
- Programlama dili: Java 21
- Çerçeve: Spring Boot 3.3.6, Spring JDBC, Thymeleaf
- JDBC sürücüsü: MySQL Connector/J
- Mimari: Sunum – iş mantığı – veri erişimi

### Tablolar
`database/schema.sql` tüm tabloları, indeksleri, trigger’ları ve view’ları oluşturur.

### Görünümler
- `v_series_catalog`: public katalog ve ortalama puan
- `v_users_public`: e-posta ve parola hash’i olmayan kullanıcı görünümü

### Veri yükleme
`database/generate_synthetic_files.py` verileri CSV olarak üretir. `database/load_synthetic_files.sql` MySQL `LOAD DATA LOCAL INFILE` ile toplu yükler.

Mevcut ölçülen hacim:
- 300.000+ reading_logs
- 250.000+ reviews
- 62.500 sentetik kullanıcı

### İndeks performansı
`database/index_comparison_safe.sql` ve `/tmp/panelo_index_comparison.txt` mevcut. Benchmark indeksli ölçüm maliyeti 21312, indeks kaldırıldığında 22730 olarak kaydedildi.

### Beş analitik sorgu
`database/analytics.sql` dosyasında:
1. Ekol bazında seri okuma kaydı
2. Ekol ortalamasının üstündeki seriler
3. Kullanıcı–tür pencere/ranking sorgusu
4. HAVING kullanan yayınevi sorgusu
5. Aylık trend ve LAG

## 6. Transaction
`database/transaction_test.sql` başarılı COMMIT ve ROLLBACK kanıtını gösterir:
- Başarılı işlem hem reading_logs hem library_entries kaydını korudu.
- ROLLBACK sonrası iki değişiklik geri alındı.

## 7. Uygulama ve örnek kullanım
1. `/login` üzerinden demo hesap veya kayıt kullanılır.
2. `/series` kataloğu görüntülenir ve sıralanır.
3. Seri detay sayfasında kapak, bölüm/cilt toplamı ve puan görüntülenir.
4. Reader kütüphaneye seri ekler ve okuma kaydı oluşturur.
5. Editor katalog ve bölüm ekler/düzenler.
6. Admin kullanıcı rolünü pasifleştirir ve yorum moderasyonu yapar.

Demo hesapları:
- admin: demo_admin / panelo123
- editor: demo_editor / panelo123
- reader: demo_reader / panelo123

## 8. Sonuç
Panelo, yüksek hacimli MySQL tasarımı, JDBC iş katmanı, RBAC, transaction yönetimi, analiz sorguları ve Thymeleaf arayüzünü birleştiren çalışan bir miniworld uygulamasıdır.

## 9. Referanslar
- MySQL 8.0 Reference Manual
- Spring Framework / Spring Boot Documentation
- Spring JDBC Documentation
- Thymeleaf Documentation
- AniList GraphQL API Documentation
