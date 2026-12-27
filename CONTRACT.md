# Film ve Dizi Yönetim Sistemi · Teknik sözleşme

## Tablolar
| Tablo | Kolonlar | Not |
| --- | --- | --- |
| `title` | title_id PK, show_id UNIQUE, type ENUM('Movie','TV Show'), name, release_year, rating_id FK NULL, description, duration_min NULL | Film süresi burada tutulur; CHECK kısıtı tipe göre |
| `rating` | rating_id PK, code UNIQUE | TV-MA, PG-13 ... |
| `genre` / `title_genre` | genre_id, name UNIQUE / (title_id, genre_id) PK | M:N |
| `country` / `title_country` | country_id, name UNIQUE / (title_id, country_id) PK | M:N |
| `person` | person_id PK, full_name UNIQUE | |
| `title_cast` / `title_director` | (title_id, person_id) PK, title_cast tablosunda billing_order da var | M:N |
| `platform` / `title_platform` | platform_id, name UNIQUE / (title_id, platform_id) PK, date_added NULL | |
| `season` | season_id PK, title_id FK, season_number, UNIQUE(title_id, season_number) | Sadece diziler için |
| `episode` | episode_id PK, season_id FK, episode_number, name, duration_min | |
| `users` | user_id PK, username UNIQUE, email UNIQUE, password_hash, role, is_active, created_at | admin veya user |
| `audit_log` | log_id PK, actor, action, target, created_at | Kullanıcı adı işlem anında kaydedilir |

Bağlantı tablolarında ve `season`/`episode` tablolarında `ON DELETE CASCADE` kullanılır.

## Route'lar
| Method | URL | Template |
| --- | --- | --- |
| GET | `/` (q, type, genre, country, year, rating, added_from, added_to, page) | index.html |
| GET | `/title/<id>` | detail.html |
| GET/POST | `/title/new` | form.html |
| GET/POST | `/title/<id>/edit` | form.html |
| POST | `/title/<id>/delete` | `/` adresine yönlendirir |
| POST | `/title/<id>/season`, `/season/<id>/episode` | detail.html'e yönlendirir |
| GET | `/stats` | stats.html |
| GET/POST | `/login` | login.html |
| POST | `/logout` | Giriş sayfasına yönlendirir |
| GET | `/admin/`, `/admin/users`, `/admin/logs` | Yönetim paneli, kullanıcılar, son 200 işlem |
| GET/POST | `/admin/users/new` | admin/user_form.html |
| POST | `/admin/users/<id>/<action>` | role, toggle veya delete |

Giriş ve statik dosyalar dışında oturum gerekir. Kullanıcılar kataloğu, detayları ve istatistikleri okuyabilir. Katalog değişiklikleri ve yönetim ekranları admin rolü gerektirir. POST formları `_csrf` alanını gönderir. Yönetici kendi hesabını silemez, pasifleştiremez veya rolünü değiştiremez.

## Template değişkenleri
- `index.html`: `titles` (title_id, name, type, release_year, rating, genres), `options` (genres, countries, ratings, years), `args`, `page`, `total_pages`, `total_count`
- `detail.html`: `title` (title_id, show_id, type, name, release_year, rating, date_added, description, duration_min), `genres`, `countries`, `cast`, `directors`, `seasons` (season_id, season_number, episodes[episode_number, name, duration_min])
- `form.html`: `title` (yeni kayıtta None), `options`, `errors` (dict)
- `stats.html`: `by_genre`, `by_country`, `by_year`, `by_type` (her biri [{label, count}])

## Form alanları ve doğrulama
`validators.validate_title(form) -> dict` fonksiyonu boş dict dönerse form geçerlidir.
Alanlar: `name, type, release_year, date_added, rating, duration_min, season_count, description, genres, countries, cast, directors` (son dördü virgülle ayrılmış metin olarak gelir).

## Arayüzün backend'den beklentileri
1. **Sezon ve bölüm formları:** `POST /title/<id>/season` adresine `season_number` gönderilir. `POST /season/<id>/episode` adresine `episode_number`, `name` (opsiyonel) ve `duration_min` (opsiyonel) gönderilir. Kayıttan sonra `/title/<id>#season-<n>` adresine yönlendirilir, böylece eklenen sezon açık gelir.
2. **Düzenleme sayfası:** `form.html` düzenleme modunda `title` içinde `season_count`, `genres`, `countries`, `cast`, `directors` alanlarını da bekler (liste ya da virgülle ayrılmış metin olabilir). `season_count` için kolon yoktur, `season` tablosundan COUNT ile hesaplanır. Bu değer gelmezse dizi düzenlenirken "sezon sayısı zorunlu" hatası çıkar.
3. **Hatalı form:** Template girilen değerleri `request.form`'dan kendisi okur. Backend sadece `title` (yeni kayıtta None), `options` ve `errors` gönderir.
4. **Flash mesajları:** `flash()` kategorileri `success` ve `danger` olmalıdır.
5. **Doğrulama:** Formu `validators.validate_title(request.form)` doğrular. Virgülle ayrılan alanlar `validators.parse_list(text)` ile listeye çevrilir.
6. **URL'ler:** Template'ler `url_for` yerine bu dosyadaki URL'leri doğrudan kullanır. Route fonksiyonlarının adı önemli değildir.

**Yaş sınıfı** CSV'de eksik olan değerler için `title.rating_id` NULL olabilir. Ekleme ve düzenleme formunda geçerli bir yaş sınıfı seçmek zorunludur.
