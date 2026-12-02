# Panelo

MySQL 8, Spring Boot 3, Spring JDBC ve Thymeleaf ile geliştirilmiş çizgi roman katalog, puanlama ve okuma kaydı uygulaması.

## Gereksinimler

- Java 21
- Maven 3.8+
- MySQL 8.0+

## Kurulum

1. MySQL sunucusunu başlatın:

   ```bash
   sudo systemctl start mysql
   ```

2. Veritabanını oluşturun:

   ```bash
   mysql -u root -p < database/schema.sql
   ```

3. Uygulama kullanıcı bilgilerinin MySQL’de tanımlı olduğunu doğrulayın:

   ```text
   panelo_app / panelo123 / localhost
   ```

4. Uygulamayı çalıştırın:

   ```bash
   mvn spring-boot:run
   ```

5. Tarayıcıdan açın:

   ```text
   http://localhost:8080
   ```

## Sentetik Veri

En az 250.000 satırlık okuma kaydı ve yorum yüklemek için:

```bash
mysql -u root -p < database/generate_synthetic.sql
```

Bu betik yaklaşık 300.000 okuma kaydı ve 250.000 puan/yorum kaydı üretir.

## Yüksek Hacimli Veri

CSV dosyalarını üretin:

```bash
/usr/bin/python3 database/generate_synthetic_files.py
```

Toplu yükleyin:

```bash
mysql --local-infile=1 -uroot -p < database/load_synthetic_files.sql
```

Beklenen hedef: 300.000+ okuma kaydı ve 250.000+ yorum/puan.

## Analitik Sorgular

Beş karmaşık sorguyu çalıştırın:

```bash
mysql -u root -p < database/analytics.sql
```

Sorgulardan önce ve sonra indeks karşılaştırması için `EXPLAIN ANALYZE` kullanın.

## İndeks Performansı

Örnek:

```sql
EXPLAIN ANALYZE
SELECT * FROM reading_logs WHERE user_id=1005 ORDER BY logged_at DESC;

ALTER TABLE reading_logs DROP INDEX idx_rl_user_time;
-- Sorguyu tekrar EXPLAIN ANALYZE ile karşılaştırın
ALTER TABLE reading_logs ADD INDEX idx_rl_user_time(user_id,logged_at);
```

## İşlem Kanıtı

```bash
mysql -uroot -p < database/transaction_test.sql
```
