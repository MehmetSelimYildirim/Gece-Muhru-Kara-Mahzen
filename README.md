


<h1 align="center">Gece Mührü: Kara Mahzen (v4.1)</h1>

<p align="center">
  <strong>Yıldırım Studio,Mehmet Selim Yıldırım</strong> tarafından geliştirilen 3D birinci şahıs Türk korku oyunu 
</p>

---

## Hikâye

**Karanlıksu · 1983**<img width="1370" height="762" alt="Ekran görüntüsü 2026-12-19 115748" src="https://github.com/user-attachments/assets/981e78a0-91e9-4e80-bd1e-d309546e89e7" />


1983 kışında eski medresenin altındaki **Kara Mahzen** mühürlendi; içerideki bekçiden geriye yalnızca yarım yanmış bir gaz lambası kaldı. **Yusuf Hoca**, kuzeydeki demir kapıyı açabilmek için odalara ve koridorlara dağılmış **koruyucu duaları**, ardından **Unutulan Arşiv**'deki kayıp **mühür sayfalarını** toplamak zorunda.

Ancak mahzen kimseyi kolay bırakmıyor… Duaları topla, gölgeden kaç ve mühür kırıldığında gerçekte neyin olduğunu öğren: **Mühür Sende Kaldı.**

---


## Öne Çıkan Özellikler

- **Doğrudan Labirentte Başlangıç:** Sabit ve geçilemez *Yıldırım Studio* açılış ekranından sonra zorluk seçimi ile beklemeden doğrudan Kara Mahzen'e girersin.
- **İki Ana Bölge:** *Kara Mahzen Koridorları* (sandıklar, çekmeceler, dolaplar, arşiv fotoğrafları) ve *Unutulan Arşiv* (Türkçe kitap kapakları, kayıp mühür sayfaları).
- **Atmosfer & Ses Tasarımı:** Özgün ortam müziği, kovalama gerilimi, adım/kapı/dolap sesleri, fısıltılar ve sürpriz korku efektleri.
- **Yeni Sürpriz Final:** Karanlık tonlarla sonlanan **"Mühür Sende Kaldı"** finali.
- **FPS Optimizasyonu (Kalite Korunarak):** TAA, optimize edilmiş hacimsel sis (temporal reprojection), gölge ve ışık mesafe optimizasyonları ile daha yüksek kare hızı.
- **Kalıcı ve Gelişmiş Ayarlar Menüsü:**
  - Tam Ekran aç/kapa
  - VSync
  - Grafik Kalitesi (`Düşük` / `Orta` / `Yüksek`)
  - Parlaklık
  - Bakış Açısı (`FOV`)
  - Fare Hassasiyeti & Y-Ekseni Ters Çevirme
  - Ses Düzeyi
  - FPS Sayacı (`Sağ üst köşe`)
  - Varsayılanlara Sıfırla

---

## Kontroller

| Tuş | İşlev |
| --- | --- |
| `W` `A` `S` `D` | Yürüme |
| `Shift` | Hızlı koşma (nefes sesi yorgunluğu bildirir) |
| `F` / `Sol Tık` | Gaz lambasını yak / söndür |
| `E` | Dua, mühür sayfası, resim veya kitap incele · kapı/sandık aç · dolaba saklan |
| `ESC` | İncelemeyi kapat / duraklatma menüsü |

---

## Kurulum ve Çalıştırma (Windows `.exe`)

Oyun **Windows için hazır `.exe`** olarak dışa aktarılmıştır; herhangi bir oyun motoru veya ek kurulum gerekmez.

1. GitHub sayfasındaki **Releases** bölümünden (veya depodaki ilgili indirme dosyasından) en güncel sürümü indirin.
2. Dosya `.zip` / `.rar` arşivi içindeyse önce bir klasöre çıkartın (`.exe` ile birlikte gelen `.pck` dosyası aynı klasörde kalmalıdır).
3. **`GeceMuhru.exe`** (veya indirdiğiniz klasördeki `.exe` dosyası) üzerine çift tıklayarak oyunu doğrudan başlatın.
4. Windows SmartScreen *"Windows kişisel bilgisayarınızı korudu"* uyarısı çıkarsa **Ek bilgi → Yine de çalıştır** seçeneğine tıklayın.

> İpucu: Daha akıcı performans için oyun içindeki **Ayarlar** menüsünden Grafik Kalitesi, VSync ve Tam Ekran seçeneklerini ayarlayabilirsiniz.

---

## Dosya Yapısı (Özet)

- `splash.tscn / splash.gd` — Sabit *Yıldırım Studio* açılış ekranı
- `menu.tscn / menu.gd` — Ana menü, zorluk seçimi ve gelişmiş ayarlar paneli
- `main.tscn / village_builder.gd` — Kara Mahzen (1983) koridorları ve etkileşimli nesneler
- `library.tscn / library_builder.gd` — Unutulan Arşiv ve mühür sayfaları
- `game_config.gd` — Kalıcı oyun ve grafik ayarları
- `game_manager.gd / ui.gd` — Oyun akışı, ses yöneticisi, FPS sayacı ve final ekranı
- `player.tscn / player.gd` — Birinci şahıs hareket, gaz lambası, FOV ve kamera kontrolü
- `monster.tscn / monster.gd` — Kovalayan karanlık varlık yapay zekâsı
- `icon.png` — Oyun simgesi
- `github-banner.jpg` — 16:9 kapak görseli


---

## Yapım Ekibi

- **Stüdyo:** Yıldırım Studio
- **Kurucu & Ses:** Mehmet Selim Yıldırım

---
## Oyun İçi Ekran Görüntüleri
<img width="1919" height="1079" alt="Ekran görüntüsü 2026-12-19 120337" src="https://github.com/user-attachments/assets/224239e6-ed5b-4b6a-89f5-4871d7334a1a" />
<img width="1919" height="1079" alt="Ekran görüntüsü 2026-12-19 115248" src="https://github.com/user-attachments/assets/ac4b9552-e3c0-4dbb-902a-6613f65c5023" />
<img width="1919" height="1079" alt="Ekran görüntüsü 2026-12-19 115328" src="https://github.com/user-attachments/assets/f2c94cad-4e09-4fb5-80fb-166ccc616fca" />
<img width="1919" height="1079" alt="Ekran görüntüsü 2026-12-19 120404" src="https://github.com/user-attachments/assets/80cc1188-5e7a-4d95-9ea0-167bdeb4c28e" />
<img width="1919" height="1079" alt="Ekran görüntüsü 2026-12-19 120816" src="https://github.com/user-attachments/assets/6b12fc82-fad4-4e9e-ab85-5cf25ae1aae5" />
<img width="1919" height="1079" alt="Ekran görüntüsü 2026-12-19 120432" src="https://github.com/user-attachments/assets/fb868bc7-5bff-46fd-b218-b9859289ca35" />
<img width="1919" height="1079" alt="Ekran görüntüsü 2026-12-19 120456" src="https://github.com/user-attachments/assets/25e0d386-e398-4758-8f52-8ae3b7cde440" />
<img width="1919" height="1079" alt="Ekran görüntüsü 2026-12-19 120927" src="https://github.com/user-attachments/assets/fb001193-3d26-4e13-8df5-5f7ff5e6d885" />
<img width="1919" height="1079" alt="Ekran görüntüsü 2026-12-19 120840" src="https://github.com/user-attachments/assets/4e0ca8df-ba53-4fbf-95de-ca4a1dcb701f" />
<img width="1919" height="1079" alt="Ekran görüntüsü 2026-12-19 120506" src="https://github.com/user-attachments/assets/80d8b911-d507-484e-8b51-3b0b5f45df6f" />





<p align="center">
  <em>"Karanlığa bakma… ama arkandan geleni de unutma."</em>
   <strong>Yıldırım Studio,Mehmet Selim Yıldırım</strong>
</p>
