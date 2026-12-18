# AGENTS.md: Aseprite Model 3D (extension)

Dokumen ini dibaca agent di SETIAP tugas. Ikuti semua aturan di sini.

## 1. Tujuan proyek

Membuat extension Aseprite (Lua) yang menjadikan Aseprite tempat untuk 3D modelling polygonal sederhana, bergaya editor 3D ringan:

- Viewport 3D di dalam dialog Aseprite (kamera orbit/pan/zoom).
- Mode Object (tambah primitif, move/rotate/scale) dan mode Edit (vertex/edge/face, extrude, loop cut).
- Tekstur memakai sprite Aseprite, UV layout, painting.
- Import/export .obj, simpan/muat project.

Rujukan fitur: tool "Aseprite Model Maker 3D" (hanya sebagai gambaran fitur, jangan menyalin kode atau aset siapa pun).

Ini dibangun bertahap. Kerjakan HANYA tahap yang diminta di prompt, jangan loncat ke tahap berikutnya.

## 2. Lingkungan

- Target: Aseprite 1.3 atau lebih baru, scripting Lua bawaan Aseprite.
- OS pengembang: Windows (path contoh: `%APPDATA%\Aseprite\extensions`). Kode harus tetap lintas platform (pakai `app.fs.joinPath`, jangan hardcode `\` atau `/`).
- Hanya Lua murni bawaan Aseprite. TIDAK ada LuaRocks, TIDAK ada modul C, TIDAK ada library eksternal.
- Tidak ada akses GPU. Semua render dihitung di CPU lewat Lua.

## 3. Aturan paling penting: jangan mengarang API

- Dokumentasi API Aseprite ada di `docs/api/` (salinan repo `aseprite/api`). BACA dokumentasi itu sebelum memakai fungsi Aseprite.
- Jangan memakai fungsi, properti, atau event Aseprite yang tidak ditemukan di `docs/api/`. Kalau tidak yakin sebuah fungsi ada, tulis di jawabanmu bahwa kamu tidak yakin, lalu beri alternatif yang aman. Jangan menebak.
- Di akhir tiap tugas, tulis daftar "API Aseprite yang dipakai" (nama fungsi/event + file dokumentasi tempat kamu memeriksanya).
- Jika versi Aseprite pengguna mungkin tidak mendukung sebuah fitur, sebutkan versi minimal yang dibutuhkan.

## 4. Struktur folder (jangan diubah tanpa diminta)

```
aseprite-model3d/
├── AGENTS.md
├── docs/api/                 # salinan dokumentasi API Aseprite (read-only)
├── extension/                # ISI folder ini yang dipasang ke Aseprite
│   ├── package.json
│   ├── main.lua              # hanya init(plugin)/exit(plugin) + pendaftaran perintah
│   └── src/
│       ├── viewer.lua        # dialog + kanvas
│       ├── math3d.lua        # vec3, mat4, proyeksi, ray
│       ├── camera.lua
│       ├── mesh.lua
│       ├── primitives.lua
│       ├── render.lua
│       ├── objects.lua
│       ├── tools.lua
│       ├── gui.lua          # komponen kanvas: layout, state, hit-test, gambar
│       ├── ui.lua           # susunan panel/toolbar Object mode
│       ├── editmode.lua
│       ├── history.lua       # undo/redo milik sendiri
│       ├── io_obj.lua
│       ├── project.lua
│       ├── uv.lua
│       └── texture.lua
├── tests/                    # script tes headless (tanpa GUI)
└── scripts/                  # skrip bantu (misalnya kemas .aseprite-extension)
```

File baru boleh ditambahkan di dalam `extension/src/` sesuai kebutuhan tahap, tapi sebutkan di jawabanmu.

## 5. Aturan kode

- `main.lua` tipis: hanya mendaftarkan perintah. Logika ada di `src/`.
- Muat modul dengan `dofile`/`require` yang memakai `plugin.path`, dan pastikan reload cepat: `viewer.lua` dimuat ulang tiap perintah diklik supaya perubahan terbaca tanpa restart Aseprite.
- Satu modul = satu tanggung jawab. Modul logika murni (math3d, mesh, history, io_obj) TIDAK boleh memanggil API Aseprite (`app`, `Dialog`, dll.), supaya bisa dites headless.
- Pakai `local` untuk semua variabel dan fungsi. Tidak ada global baru.
- Komentar singkat dalam bahasa Indonesia untuk bagian yang tidak jelas. Nama fungsi dan variabel dalam bahasa Inggris.
- Jangan menambah fitur di luar tahap yang diminta. Jangan refactor file lain tanpa diminta.

## 6. Performa (Lua itu lambat)

- Render hanya saat ada perubahan (dirty flag), bukan tiap frame terus-menerus.
- Hindari membuat tabel baru di dalam loop render (pakai ulang buffer).
- Resolusi viewport dibuat bisa diatur (render kecil lalu diperbesar).
- Gunakan backface culling dan z-buffer yang efisien. Cache hasil transformasi yang tidak berubah.
- Jika sebuah operasi berpotensi lambat untuk mesh besar, sebutkan di jawaban.

## 7. Pengujian

- Logika murni dites headless: `aseprite -b --script tests/nama_tes.lua`. Tiap modul logika punya tes sendiri di `tests/`.
- Tes harus mencetak `PASS`/`FAIL` per kasus dan berakhir dengan ringkasan.
- Bagian tampilan/GUI tidak bisa kamu uji sendiri. Berikan pengguna daftar langkah cek manual yang singkat dan jelas ("klik X, harusnya terlihat Y").
- Jangan mengklaim sesuatu "sudah berfungsi" kalau belum dites. Bedakan: "sudah dites headless" vs "perlu dicek manual di GUI".


## 8. Format jawaban

- Implementasikan seluruh perubahan langsung pada file di workspace proyek.
- Jangan hanya memberikan potongan kode atau instruksi manual jika tugas meminta implementasi.
- JANGAN menampilkan full coding atau seluruh isi file yang dibuat/diubah di CLI.
- Jangan mengulang kode yang sudah ditulis langsung ke workspace.
- Prioritaskan respons yang ringkas dan hemat token.

Urutan jawaban:
1. Ringkasan singkat implementasi.
2. Daftar file yang dibuat/diubah.
3. Ringkasan perubahan pada masing-masing file.
4. API Aseprite yang dipakai (nama fungsi/event + file dokumentasi).
5. Hasil tes aktual (PASS/FAIL atau alasan tes tidak dijalankan).
6. Langkah pengecekan manual jika diperlukan.
7. Hal yang belum selesai atau tidak pasti.

Ketentuan tambahan:
- Tampilkan potongan kode hanya jika diminta secara eksplisit atau diperlukan untuk menjelaskan bug tertentu.
- Jangan mengklaim file berhasil dibuat/diubah jika belum benar-benar tersimpan di workspace.
- Jangan mengklaim tes berhasil jika belum dijalankan.
- Jika pengguna meminta full coding, berikan isi lengkap file yang relevan.


## 9. Definisi selesai (per tugas)

Sebuah tugas dianggap selesai bila:
1. Semua file yang diminta ada dan lengkap.
2. Tes headless (jika ada modul logika) lulus.
3. Ada langkah cek manual untuk bagian GUI.
4. Daftar API Aseprite yang dipakai sudah ditulis dan cocok dengan `docs/api/`.
5. Tidak ada fitur di luar tahap yang diminta.

## 10. Yang TIDAK boleh dilakukan

- Mengarang fungsi API Aseprite.
- Menambah dependensi eksternal.
- Menyalin kode atau aset dari tool lain.
- Mengubah struktur folder atau file di luar tahap yang diminta.
- Menjalankan program lain atau menulis ke luar folder proyek tanpa diminta (Aseprite akan meminta izin, dan itu harus tetap eksplisit).
- Menyatakan sesuatu berhasil tanpa bukti tes.

## 11. Tahap proyek (urutan kerja)

1. Kerangka extension (package.json, main.lua, dialog + kanvas, reload)
2. Library matematika 3D + tes
3. Viewport dan kamera (wireframe, orbit/pan/zoom)
4. Mesh dan renderer solid (flat shading, z-buffer, culling)
5. Object mode (seleksi, transform, gizmo, daftar objek)
6. Import/export .obj dan project (JSON)
7. Edit mode (vertex/edge/face, extrude, undo/redo)
8. Tekstur dan UV (sprite sebagai tekstur)
9. Lanjutan (loop cut, auto-UV, painting di model)
10. Polish dan kemas jadi `.aseprite-extension`

Tahap yang sedang dikerjakan akan disebut di prompt.

## 12. Aturan UI (berlaku sejak tahap 4.5)

- UI digambar sendiri di satu kanvas utama memakai komponen di
  `extension/src/gui.lua`. Jangan menambah widget Dialog bawaan
  (combobox, button, number, dll.) ke dialog utama.
- Komponen baru dibuat di `gui.lua` dengan pola yang sama: logika (layout,
  hit-test, state) terpisah dari fungsi gambar, dan logikanya dites headless.
- Semua warna UI dan viewport diambil dari tabel tema, tidak hardcode.
- Dialog kecil terpisah hanya boleh dipakai bila suatu tahap memang meminta
  pemilih file atau input teks/angka yang belum tersedia di kanvas. Tahap 4.5
  memakai input inline dan tidak membuka dialog tambahan.
- Klik pada komponen UI tidak boleh diteruskan ke kamera atau alat 3D.
- Dialog viewer utama hanya berisi satu kanvas. Toolbar, panel Object mode,
  popup, dan status bar digambar pada kanvas tersebut; jangan menambahkan
  widget Dialog untuk kontrol tersebut.
- `gui.lua` memisahkan logika komponen (layout, hit-test, hover/pressed/active,
  popup, dan state) dari fungsi penggambaran. Uji logika itu headless di
  `tests/test_gui.lua`.
- Gunakan `gui.theme` sebagai satu sumber warna UI dan viewport. Susun toolbar
  dengan helper layout yang membungkus saat lebar tidak cukup; panel Object mode
  tetap ringkas, dapat dilipat, dan dapat digulir.
- Semua shortcut viewer melewati tabel pemetaan pusat di `gui.lua`. Input kamera
  dan gizmo hanya dimulai bila hit-test menyatakan klik tidak dikonsumsi UI.
