# Film and Series Management System

Gazi Üniversitesi · CENG454 Database Applications · 2026–2027 Güz

Katalogda film ve dizileri arayabilir, ülkeye, türe, yıla, yaş sınıfına ve Netflix'e eklenme tarihine göre filtreleyebilirsiniz. Yönetici, içerikleri ve kullanıcı hesaplarını düzenleyebilir.

| Ekip üyesi | Öğrenci no | Sorumluluk |
| --- | --- | --- |
| İlayda Ayaz | 22118080765 | Veritabanı tasarımı, DDL, veri aktarımı |
| Şevval Özik | 23118080036 | Arayüz ve form doğrulama |
| Hüseyin Yiğit Sümer | 22118080016 | Flask, SQL sorguları ve yetkilendirme |

## 1. Windows ve PowerShell ortamı

Python 3.10+ ve çalışan bir MySQL 8.0.16+ sunucusu gerekir. SQL dosyalarını MySQL Workbench'te **File → Open SQL Script** ile açın. Terminal komutlarını ZIP'i çıkardıktan sonra `app.py` dosyasının bulunduğu klasörde çalıştırın.

```powershell
py -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
if (!(Test-Path .env)) { Copy-Item .env.example .env }
.\.venv\Scripts\python.exe -c "import secrets; print(secrets.token_hex(32))"
```

Son komutun çıktısını yerel `.env` içindeki `SECRET_KEY` alanına yazın. MySQL kullanıcı adını ve şifresini `DB_USER` ve `DB_PASSWORD` alanlarına girin. Varsayılan veritabanı `film_series`. Gerçek şifreleri veya `.env` dosyasını paylaşmayın.

## 2. Veritabanı

**Mevcut kurulumda** verileriniz zaten yüklüyse yalnızca `db/admin_migration.sql` çalıştırın. Bu betik eksik kullanıcı ve işlem geçmişi tablolarını oluşturur. Yönetici hesabınız varsa doğrudan 3. adıma geçin.

**Yeni kurulumda** aşağıdaki iki yöntemden birini kullanın. Her iki yöntem de mevcut katalog tablolarını silerek yeniden kurar. Önemli verileriniz varsa önce yedek alın.

- **CSV ile kurulum** için Workbench'te `db/schema.sql` çalıştırın. PowerShell'de aşağıdaki komutu çalıştırın.
  ```powershell
  .\.venv\Scripts\python.exe db/import_netflix.py netflix_titles.csv
  ```
- **Hazır katalog** için yalnızca `db/dump.sql` çalıştırın. Bu yedek MariaDB 10.4 ile oluşturulmuştur. Tekrar CSV aktarmayın.

Her iki yeni kurulum yönteminde de ardından Workbench'te `db/admin_migration.sql` çalıştırın. İlk yönetici hesabını terminalden oluşturun. Şifreyi yazarken karakterler görünmez.

```powershell
.\.venv\Scripts\python.exe create_admin.py
```

## 3. Başlatma ve kontrol

```powershell
.\.venv\Scripts\python.exe db.py
.\.venv\Scripts\python.exe app.py
```

[Uygulamayı açın](http://127.0.0.1:5000/) ve yönetici hesabıyla giriş yapın. Bu sunucu yerel geliştirme ve ders demosu içindir.

- İlk aktarımda 6.131 film ve 2.676 dizi beklenir. CSV sezon sayılarını içerir. Bölümler yönetici tarafından eklenir.
- **Admin → Manage users → New user** üzerinden normal kullanıcı oluşturun. Normal kullanıcı katalog, detay ve istatistikleri görebilir. Yönetim sayfasında 403 yanıtı alır.
- Yönetici olarak deneme filmi ekleyin, düzenleyin ve silin. **Admin → Audit logs** son 200 işlemi gösterir. Kullanıcı yönetiminde kayıt ve günlük aynı transaction içindedir. Katalog işlemleri tamamlandıktan sonra günlük ayrı yazılır.

## SQL ve veri modeli

- `all_queries.sql` SQL referansıdır. Workbench'te tümünü çalıştırmak yalnızca okuma sorgularını yürütür. Python'un bağladığı `%s` parametreleri, DDL ve yazma sorguları açıklama satırlarıdır.
- `db/sample_queries.sql` katalog üzerinde salt okunur örnekler içerir. DDL ve silme örnekleri açıklama satırıdır. Bunları yalnızca ayrı bir test veritabanında deneyin.
- `db/er_diagram.png` katalog tablolarını gösterir. `title.type` film ve dizileri ayırır. Ek `users` ve `audit_log` tablolarının tanımları `db/admin_migration.sql` içindedir. Günlükte işlemi yapanın kullanıcı adı metin olarak saklanır.
- `CONTRACT.md` tablo, form ve Flask adreslerini listeler. SQL sorguları MySQL Connector/Python ile çalışır.

## Otomatik testler

```powershell
.\.venv\Scripts\python.exe -m unittest discover -s tests -v
```

Beş Flask testi giriş ve çıkış işlemlerini, rol kısıtlarını, katalog ve yönetim ekranlarını, form gönderimini ve CSRF kontrolünü kapsar. Testler veritabanı çağrılarını taklit eder ve yerel kayıtları değiştirmez.
