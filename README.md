

<h1 align="center">Gece Mührü: Kara Mahzen (v4.1)</h1>

<p align="center">
  <strong>Yıldırım Studio</strong> tarafından geliştirilen 3D birinci şahıs Türk korku oyunu 
</p>

---

## Hikâye

**Karanlıksu · 1983**<img width="1370" height="762" alt="Ekran görüntüsü 2026-12-19 115748" src="https://github.com/user-attachments/assets/981e78a0-91e9-4e80-bd1e-d309546e89e7" />


1983 kışında eski medresenin altındaki **Kara Mahzen** mühürlendi; içerideki bekçiden geriye yalnızca yarım yanmış bir gaz lambası kaldı. **Yusuf Hoca**, kuzeydeki demir kapıyı açabilmek için odalara ve koridorlara dağılmış **koruyucu duaları**, ardından **Unutulan Arşiv**'deki kayıp **mühür sayfalarını** toplamak zorunda.

Ancak mahzen kimseyi kolay bırakmıyor… Duaları topla, gölgeden kaç ve mühür kırıldığında gerçekte neyin olduğunu öğren: **Mühür Sende Kaldı.**

---

## Tanıtım Videosu

GitHub sürüm veya README sayfasına yükleyebilirsiniz: `gece-muhru-trailer.mp4` (`1280×720`, 30 fps, H.264/AAC, ~17 sn — önden takip kamerası, koşma/nefes/kovalama sesleri ve *Kara Mahzen* & *Unutulan Arşiv* sahneleri).

## Oyun İçi Ekran Görüntüleri (Önden Takip)

| Kara Mahzen Kaçış | Unutulan Arşiv | Yakın Takip |
| --- | --- | --- |
| ![Kara Mahzen kaçış](<img width="1280" height="720" alt="shot-mahzen-kacis" src="https://github.com/user-attachments/assets/045dc401-f597-4635-a846-967182721fac" />) |
![Unutulan Arşiv kaçış](<img width="1280" height="720" alt="shot-kutuphane-kacis" src="https://github.com/user-attachments/assets/a67190cb-5546-4e45-a35c-c1f636116767" />) | 
![Yakın takip](<img width="1280" height="720" alt="shot-yakin-takip" src="https://github.com/user-attachments/assets/21fa3731-1dc8-4add-abe3-ae1907b3ce63" />) |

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

## Kurulum ve Çalıştırma

### Godot 4.x (Ana Sürüm)

1. Bu depoyu indirin (`Code` → `Download ZIP` veya `git clone`).
2. **Godot Engine 4.x**'i açın ve **Import** seçeneğiyle proje klasöründeki `project.godot` dosyasını seçin.
3. Proje yüklendikten sonra **`F5`** tuşuna basarak oyunu başlatın.

### Unreal Engine 5.8.4 (Opsiyonel Yedek Sürüm)

İsteğe bağlı C++ portu için `KaranlikKoridor.uproject` dosyasını Unreal Engine 5.8.4 ile açıp **`Alt + P`** ile oynayabilirsiniz.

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
- `gece-muhru-trailer.mp4` — Tanıtım videosu

---

## Yapım Ekibi

- **Stüdyo:** Yıldırım Studio
- **Kurucu & Ses:** Mehmet Selim Yıldırım

---
<img width="1919" height="1079" alt="Ekran görüntüsü 2026-12-19 115328" src="https://github.com/user-attachments/assets/f2c94cad-4e09-4fb5-80fb-166ccc616fca" />
<img width="1919" height="1079" alt="Ekran görüntüsü 2026-12-19 115248" src="https://github.com/user-attachments/assets/ac4b9552-e3c0-4dbb-902a-6613f65c5023" />

<p align="center">
  <em>"Karanlığa bakma… ama arkandan geleni de unutma."</em>
</p>
