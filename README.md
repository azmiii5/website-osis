# OSIS SMKN 1 Katibung — Tahap 2 (Supabase)

Project ini melanjutkan frontend Tahap 1 dan menambahkan integrasi database, autentikasi admin, dashboard CRUD, serta pemuatan data publik.

## Isi project
- `index.html`, `style.css`, `script.js`: website publik Tahap 1.
- `supabase-config.js`: tempat Project URL dan anon/publishable key.
- `supabase-public.js`: memuat berita, program, agenda, anggota, dan galeri dari database.
- `admin.html`, `admin.css`, `admin.js`: halaman login dan dashboard pengelolaan konten.
- `supabase-schema.sql`: tabel, Row Level Security (RLS), dan bucket foto.
- `assets/`: folder aset lokal.

## A. Buat project Supabase
1. Buka https://supabase.com/ lalu masuk/daftar.
2. Buat project baru, misalnya `osis-smkn1-katibung`.
3. Simpan database password di tempat aman. Jangan kirim password ke chat.
4. Setelah project siap, buka Project Settings > API.
5. Salin Project URL dan anon/publishable key (bukan service_role/secret key).

## B. Buat database dan aturan keamanan
1. Di Supabase buka SQL Editor > New query.
2. Buka file `supabase-schema.sql` dari folder project.
3. Salin seluruh isinya ke SQL Editor, lalu tekan Run.
4. Pastikan semua tabel berhasil dibuat: `profiles`, `news`, `programs`, `events`, `members`, `gallery`.
5. Bucket Storage `osis-media` akan dibuat oleh SQL.

RLS (Row Level Security) aktif. Konten publik hanya dapat membaca baris dengan `is_published = true`. Perubahan data hanya dapat dilakukan akun yang tercatat sebagai `admin` atau `editor` di tabel `profiles`.

## C. Isi konfigurasi frontend
Buka `supabase-config.js`, lalu ganti:
- `https://YOUR-PROJECT-ID.supabase.co` dengan Project URL.
- `YOUR_SUPABASE_ANON_OR_PUBLISHABLE_KEY` dengan anon/publishable key.

Contoh format (gunakan nilai dari project milik sendiri):
```js
window.OSIS_SUPABASE_CONFIG = {
  url: "https://abcdefgh.supabase.co",
  anonKey: "eyJ..."
};
```

PENTING:
- Anon/publishable key memang digunakan di frontend dan harus dilindungi dengan RLS.
- Jangan pernah memakai `service_role` atau secret key di file JavaScript, HTML, GitHub, atau browser.
- Jangan mengirim database password atau secret key ke siapa pun.

## D. Buat akun admin pertama
1. Di Supabase buka Authentication > Users > Add user.
2. Buat akun email dan password khusus pengurus/admin. Jangan gunakan password pribadi yang dipakai di akun lain.
3. Setelah user dibuat, buka SQL Editor dan jalankan query ini dengan email akun yang baru dibuat:

```sql
insert into public.profiles (id, role)
select id, 'admin'
from auth.users
where email = 'EMAIL_ADMIN_KAMU'
on conflict (id) do update set role = 'admin';
```

4. Ganti `EMAIL_ADMIN_KAMU` dengan email admin yang tepat.
5. Login melalui `admin.html`.

Untuk menambahkan editor lain, buat user baru di Authentication > Users lalu jalankan query yang sama dengan role `'editor'`. Hanya admin yang sebaiknya diberi hak mengelola akses pengguna; versi dashboard ini tidak menyediakan manajemen role.

## E. Jalankan website
- Cara lokal: buka folder project di VS Code, jalankan Live Server, lalu kunjungi `index.html`.
- Dashboard: buka `admin.html`.
- Supabase perlu koneksi internet.
- Untuk GitHub Pages, upload seluruh file project dan aktifkan Pages pada repository.

## F. Upload gambar
Versi dashboard saat ini menerima URL gambar untuk berita, pengurus, dan galeri. Bucket Storage `osis-media` telah disiapkan di database, tetapi antarmuka upload file langsung akan menjadi penyempurnaan berikutnya. Untuk sementara, masukkan URL gambar publik yang memang boleh digunakan.

## G. Hal yang perlu diisi
- Nama dan jabatan pengurus yang sudah disahkan.
- Visi dan misi resmi.
- Program kerja yang sudah disepakati.
- Foto dokumentasi milik sekolah/organisasi atau foto yang telah mendapat izin.
- Berita, agenda, email, dan akun sosial media resmi.

## Catatan dan batasan
- Integrasi baru aktif setelah project Supabase dibuat, SQL dijalankan, dan konfigurasi diisi.
- Form kontak publik di Tahap 1 masih berupa mailto demo, belum menyimpan pesan ke database.
- Berita, program, anggota, galeri, dan agenda akan diambil dari Supabase jika tabel memiliki data. Jika tabel kosong atau konfigurasi belum diisi, konten contoh Tahap 1 tetap tampil.
- Sebelum publikasi, uji login, RLS, dan tampilan di HP/desktop.
