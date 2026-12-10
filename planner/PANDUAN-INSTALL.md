# Cara memasang Little Things Planner di komputer kantor
Tidak perlu admin, tidak perlu mengetik perintah, dan gratis.

Tombol **Install** di Chrome/Edge hanya muncul kalau planner dibuka dari alamat **https://**.
Jadi caranya dua langkah: (1) taruh folder ini di internet sekali saja, (2) buka link-nya di komputer kantor lalu klik Install.

---

## Langkah 1 — Dapatkan link https (pilih salah satu, cukup sekali)

### Pilihan A: GitHub Pages (gratis, link permanen) — disarankan
1. Buka **github.com**, lalu daftar atau masuk.
2. Klik tombol **+** di kanan atas → **New repository**.
3. Isi nama, misalnya `little-planner`. Pilih **Public**, lalu klik **Create repository**.
4. Di halaman berikutnya klik tautan **uploading an existing file**.
5. Ekstrak zip ini dulu, lalu buka folder `little-things-planner`. Pilih **semua file di dalamnya**
   (index.html, sw.js, manifest.webmanifest, ikon, screenshot, dan lain-lain) dan seret ke halaman GitHub.
   Seret isinya, bukan folder atau zip-nya.
6. Klik **Commit changes**.
7. Buka **Settings** → **Pages** (menu kiri). Di "Branch" pilih **main** dan **/ (root)**, lalu klik **Save**.
8. Tunggu 1–2 menit lalu muat ulang halaman. Link-mu akan muncul, misalnya
   `https://namamu.github.io/little-planner/`

Catatan: repository Public artinya kode planner bisa dilihat orang. **Isi to-do dan catatanmu tidak ikut terunggah**,
karena semuanya tersimpan di browser komputer kantor.

### Pilihan B: Netlify Drop (paling cepat)
1. Buka **app.netlify.com/drop**.
2. Seret folder `little-things-planner` (yang sudah diekstrak) ke kotak di halaman itu.
3. Langsung muncul link `https://....netlify.app`.
4. Buat akun gratis (Sign up) supaya link-nya permanen dan tidak terhapus.

---

## Langkah 2 — Install di komputer kantor

### Microsoft Edge
1. Buka link https tadi.
2. Klik tombol **⬇ Install app** di kanan atas planner.
   Kalau tidak muncul, klik ikon **App available** (kotak kecil dengan +) di ujung kanan kolom alamat,
   atau menu **⋯ → Apps → Install this site as an app**.
3. Klik **Install**. Centang "Pin to taskbar" / "Create desktop shortcut" kalau ditawarkan.

### Google Chrome
1. Buka link https tadi.
2. Klik **⬇ Install app** di planner, atau ikon install (monitor dengan panah) di kolom alamat.
   Cara lain: menu **⋮ → Cast, save, and share → Install page as app**.
3. Klik **Install**.

Setelah itu planner terbuka di jendela sendiri tanpa kolom alamat, dan muncul di Start menu.
Klik kanan ikonnya di taskbar lalu pilih **Pin to taskbar**.
Install ini hanya untuk akun Windows-mu, jadi **tidak butuh hak admin**.

---

## Pertanyaan umum

**Tombol install tidak muncul sama sekali?**
Pastikan alamatnya diawali `https://`. Kalau sudah dan tetap tidak ada, kemungkinan IT kantor mematikan fitur ini.
Planner tetap bisa dipakai: buka link-nya, klik kanan tab → **Pin**, atau jadikan halaman pembuka browser.

**Apakah bisa dipakai tanpa internet?**
Bisa, setelah planner pernah dibuka sekali saat online. Tampilan, huruf, dan datanya tersimpan di komputer.

**Di mana dataku tersimpan? Bagaimana kalau pindah komputer?**
Di browser komputer itu, di profil Windows-mu. Pakai **↓ Backup** secara rutin. Di komputer lain,
install planner dari link yang sama, lalu pakai **↑ Restore**.

**Bagaimana kalau aku memperbarui planner?**
Upload ulang file yang berubah ke GitHub atau Netlify. Aplikasi yang sudah terpasang otomatis memakai versi baru
saat dibuka berikutnya. Data tidak hilang.

**Bisa dibuka dengan klik dua kali index.html saja?**
Bisa, semua fitur jalan. Hanya tombol Install yang tidak muncul, karena browser tidak mengizinkan install dari file lokal.
