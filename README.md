# AturShift

PWA (Progressive Web App) untuk mengelola data pegawai, pengajuan cuti, dan penjadwalan shift.
Dibuat dengan Flutter Web, Supabase (database + login Google), dan di-deploy ke Vercel.

## Struktur

```
lib/
  main.dart            inisialisasi Supabase dan aplikasi
  config.dart          URL dan publishable key Supabase
  theme.dart           warna dan font AturShift
  models.dart          model data profil
  auth_gate.dart       cek login dan arahkan ke tampilan admin/pegawai
  pages/               halaman login, admin, dan pegawai
  widgets/             komponen bersama
web/
  index.html           halaman utama + pendaftaran service worker
  flutter_bootstrap.js loader Flutter tanpa service worker bawaan
  manifest.json        manifest PWA
  sw.js                service worker AturShift (cache offline)
  icons/               ikon PWA
supabase/setup.sql     tabel, trigger, RLS, storage, dan data awal
vercel.json            konfigurasi build Flutter di Vercel
```

## Langkah setup

1. **Isi publishable key**: buka `lib/config.dart`, ganti `TEMPEL_PUBLISHABLE_KEY_DI_SINI`
   dengan publishable key Supabase (`sb_publishable_...`).
2. **Jalankan SQL**: Supabase > SQL Editor > New query > tempel isi `supabase/setup.sql`,
   ganti `GANTI_DENGAN_EMAIL_ADMIN@gmail.com` dengan email admin, lalu Run.
3. **Push ke GitHub**:
   ```
   git init
   git add .
   git commit -m "Fase 1-2: fondasi AturShift"
   git branch -M main
   git remote add origin https://github.com/USERNAME/aturshift.git
   git push -u origin main
   ```
4. **Import ke Vercel**: Add New > Project > pilih repo `aturshift` > Deploy.
   Pengaturan build sudah diatur oleh `vercel.json`.
5. **Daftarkan URL Vercel di Supabase**: Authentication > URL Configuration
   - Site URL: `https://NAMA-PROJECT.vercel.app`
   - Redirect URLs: tambahkan `https://NAMA-PROJECT.vercel.app/**`
