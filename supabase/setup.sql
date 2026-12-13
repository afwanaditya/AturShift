-- =====================================================================
-- AturShift - setup database Supabase
-- Cara pakai: Supabase > SQL Editor > New query > tempel seluruh isi file
-- ini > ganti email admin di BAGIAN 1 > Run.
-- Aman dijalankan sekali pada project baru.
-- =====================================================================


-- ---------------------------------------------------------------------
-- BAGIAN 1. Email admin
-- Ganti email di bawah. Akun Google dengan email ini otomatis jadi admin,
-- akun lain otomatis jadi pegawai. Boleh lebih dari satu baris.
-- ---------------------------------------------------------------------
create table if not exists public.admin_emails (
  email text primary key
);

insert into public.admin_emails (email) values
  ('GANTI_DENGAN_EMAIL_ADMIN@gmail.com')
on conflict do nothing;


-- ---------------------------------------------------------------------
-- BAGIAN 2. Tabel
-- ---------------------------------------------------------------------
create table if not exists public.outlets (
  id uuid primary key default gen_random_uuid(),
  nama text not null,
  alamat text,
  created_at timestamptz not null default now()
);

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null,
  nama text,
  foto_url text,
  role text not null default 'pegawai' check (role in ('admin', 'pegawai')),
  jabatan text,
  outlet_id uuid references public.outlets (id) on delete set null,
  no_hp text,
  tanggal_bergabung date default current_date,
  aktif boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.shift_types (
  id uuid primary key default gen_random_uuid(),
  nama text not null,
  jam_mulai time not null,
  jam_selesai time not null,
  warna text,
  created_at timestamptz not null default now()
);

-- Jadwal: satu baris per pegawai per tanggal.
create table if not exists public.schedules (
  id uuid primary key default gen_random_uuid(),
  pegawai_id uuid not null references public.profiles (id) on delete cascade,
  tanggal date not null,
  shift_type_id uuid references public.shift_types (id) on delete set null,
  status text not null default 'kerja' check (status in ('kerja', 'libur', 'cuti')),
  catatan text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (pegawai_id, tanggal)
);

-- Pengajuan ubah shift (rentang tanggal) dan tukar shift dengan rekan.
create table if not exists public.shift_change_requests (
  id uuid primary key default gen_random_uuid(),
  pegawai_id uuid not null references public.profiles (id) on delete cascade,
  jenis text not null check (jenis in ('ubah', 'tukar')),
  tanggal_mulai date not null,
  tanggal_selesai date not null,
  shift_type_id_baru uuid references public.shift_types (id) on delete set null,
  rekan_id uuid references public.profiles (id) on delete set null,
  rekan_setuju boolean,
  alasan text,
  status text not null default 'menunggu'
    check (status in ('menunggu', 'disetujui', 'ditolak', 'dibatalkan')),
  catatan_admin text,
  diproses_oleh uuid references public.profiles (id) on delete set null,
  diproses_pada timestamptz,
  created_at timestamptz not null default now(),
  check (tanggal_selesai >= tanggal_mulai),
  check (jenis <> 'tukar' or rekan_id is not null)
);

create table if not exists public.leave_requests (
  id uuid primary key default gen_random_uuid(),
  pegawai_id uuid not null references public.profiles (id) on delete cascade,
  jenis text not null check (jenis in ('tahunan', 'sakit', 'izin')),
  tanggal_mulai date not null,
  tanggal_selesai date not null,
  alasan text,
  status text not null default 'menunggu'
    check (status in ('menunggu', 'disetujui', 'ditolak', 'dibatalkan')),
  catatan_admin text,
  diproses_oleh uuid references public.profiles (id) on delete set null,
  diproses_pada timestamptz,
  created_at timestamptz not null default now(),
  check (tanggal_selesai >= tanggal_mulai)
);

create table if not exists public.leave_balances (
  pegawai_id uuid not null references public.profiles (id) on delete cascade,
  tahun int not null,
  jatah int not null default 12,
  terpakai int not null default 0,
  primary key (pegawai_id, tahun)
);

-- Data wajah untuk absensi (descriptor 128 angka dari face-api.js).
create table if not exists public.face_profiles (
  pegawai_id uuid primary key references public.profiles (id) on delete cascade,
  descriptor jsonb not null,
  foto_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.attendances (
  id uuid primary key default gen_random_uuid(),
  pegawai_id uuid not null references public.profiles (id) on delete cascade,
  tanggal date not null default current_date,
  schedule_id uuid references public.schedules (id) on delete set null,
  jam_masuk timestamptz,
  jam_keluar timestamptz,
  foto_masuk_path text,
  foto_keluar_path text,
  skor_wajah_masuk real,
  skor_wajah_keluar real,
  created_at timestamptz not null default now(),
  unique (pegawai_id, tanggal)
);

create index if not exists schedules_tanggal_idx on public.schedules (tanggal);
create index if not exists attendances_tanggal_idx on public.attendances (tanggal);


-- ---------------------------------------------------------------------
-- BAGIAN 3. Fungsi bantu dan trigger
-- ---------------------------------------------------------------------

-- Apakah pengguna yang sedang login adalah admin?
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles where id = auth.uid() and role = 'admin'
  );
$$;

-- Buat profil + saldo cuti otomatis saat pengguna pertama kali login.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, email, nama, foto_url, role)
  values (
    new.id,
    new.email,
    coalesce(
      new.raw_user_meta_data ->> 'full_name',
      new.raw_user_meta_data ->> 'name',
      split_part(new.email, '@', 1)
    ),
    new.raw_user_meta_data ->> 'avatar_url',
    case
      when exists (
        select 1 from public.admin_emails a where lower(a.email) = lower(new.email)
      ) then 'admin'
      else 'pegawai'
    end
  )
  on conflict (id) do nothing;

  insert into public.leave_balances (pegawai_id, tahun)
  values (new.id, extract(year from now())::int)
  on conflict do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Pegawai tidak boleh mengubah peran, outlet, jabatan, atau status aktifnya sendiri.
create or replace function public.guard_profile_update()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    new.role := old.role;
    new.email := old.email;
    new.jabatan := old.jabatan;
    new.outlet_id := old.outlet_id;
    new.aktif := old.aktif;
  end if;
  return new;
end;
$$;

drop trigger if exists guard_profile_update on public.profiles;
create trigger guard_profile_update
  before update on public.profiles
  for each row execute function public.guard_profile_update();

-- Hanya admin yang boleh menyetujui/menolak pengajuan.
-- Pegawai hanya boleh membatalkan pengajuannya sendiri.
create or replace function public.guard_request_status()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    if new.status in ('disetujui', 'ditolak') and new.status is distinct from old.status then
      raise exception 'Hanya admin yang dapat menyetujui atau menolak pengajuan';
    end if;
    if new.status = 'dibatalkan' and old.pegawai_id <> auth.uid() then
      raise exception 'Pengajuan hanya dapat dibatalkan oleh pemiliknya';
    end if;
  end if;
  return new;
end;
$$;

-- Saat cuti disetujui: tandai jadwal sebagai cuti dan kurangi saldo cuti tahunan.
create or replace function public.apply_leave_approval()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  d date;
begin
  if new.status = 'disetujui' and old.status is distinct from 'disetujui' then
    for d in
      select generate_series(new.tanggal_mulai, new.tanggal_selesai, interval '1 day')::date
    loop
      insert into public.schedules (pegawai_id, tanggal, shift_type_id, status)
      values (new.pegawai_id, d, null, 'cuti')
      on conflict (pegawai_id, tanggal)
      do update set shift_type_id = null, status = 'cuti', updated_at = now();
    end loop;

    if new.jenis = 'tahunan' then
      insert into public.leave_balances (pegawai_id, tahun, terpakai)
      values (
        new.pegawai_id,
        extract(year from new.tanggal_mulai)::int,
        (new.tanggal_selesai - new.tanggal_mulai + 1)
      )
      on conflict (pegawai_id, tahun)
      do update set terpakai = public.leave_balances.terpakai + excluded.terpakai;
    end if;
  end if;

  if new.status in ('disetujui', 'ditolak') and old.status is distinct from new.status then
    new.diproses_oleh := auth.uid();
    new.diproses_pada := now();
  end if;

  return new;
end;
$$;

-- Saat pengajuan shift disetujui: terapkan ke jadwal untuk seluruh rentang tanggal.
create or replace function public.apply_shift_change_approval()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  d date;
  mine record;
  theirs record;
begin
  if new.status = 'disetujui' and old.status is distinct from 'disetujui' then
    for d in
      select generate_series(new.tanggal_mulai, new.tanggal_selesai, interval '1 day')::date
    loop
      if new.jenis = 'ubah' then
        insert into public.schedules (pegawai_id, tanggal, shift_type_id, status)
        values (
          new.pegawai_id, d, new.shift_type_id_baru,
          case when new.shift_type_id_baru is null then 'libur' else 'kerja' end
        )
        on conflict (pegawai_id, tanggal)
        do update set shift_type_id = excluded.shift_type_id,
                      status = excluded.status,
                      updated_at = now();

      elsif new.jenis = 'tukar' then
        select shift_type_id, status into mine
          from public.schedules where pegawai_id = new.pegawai_id and tanggal = d;
        select shift_type_id, status into theirs
          from public.schedules where pegawai_id = new.rekan_id and tanggal = d;

        insert into public.schedules (pegawai_id, tanggal, shift_type_id, status)
        values (new.pegawai_id, d, theirs.shift_type_id, coalesce(theirs.status, 'libur'))
        on conflict (pegawai_id, tanggal)
        do update set shift_type_id = excluded.shift_type_id,
                      status = excluded.status,
                      updated_at = now();

        insert into public.schedules (pegawai_id, tanggal, shift_type_id, status)
        values (new.rekan_id, d, mine.shift_type_id, coalesce(mine.status, 'libur'))
        on conflict (pegawai_id, tanggal)
        do update set shift_type_id = excluded.shift_type_id,
                      status = excluded.status,
                      updated_at = now();
      end if;
    end loop;
  end if;

  if new.status in ('disetujui', 'ditolak') and old.status is distinct from new.status then
    new.diproses_oleh := auth.uid();
    new.diproses_pada := now();
  end if;

  return new;
end;
$$;

-- Urutan trigger mengikuti abjad nama: a_guard dulu, lalu b_apply.
drop trigger if exists a_guard_leave_status on public.leave_requests;
create trigger a_guard_leave_status
  before update on public.leave_requests
  for each row execute function public.guard_request_status();

drop trigger if exists b_apply_leave_approval on public.leave_requests;
create trigger b_apply_leave_approval
  before update on public.leave_requests
  for each row execute function public.apply_leave_approval();

drop trigger if exists a_guard_shift_status on public.shift_change_requests;
create trigger a_guard_shift_status
  before update on public.shift_change_requests
  for each row execute function public.guard_request_status();

drop trigger if exists b_apply_shift_approval on public.shift_change_requests;
create trigger b_apply_shift_approval
  before update on public.shift_change_requests
  for each row execute function public.apply_shift_change_approval();


-- ---------------------------------------------------------------------
-- BAGIAN 4. Row Level Security
-- ---------------------------------------------------------------------
alter table public.admin_emails enable row level security;
alter table public.outlets enable row level security;
alter table public.profiles enable row level security;
alter table public.shift_types enable row level security;
alter table public.schedules enable row level security;
alter table public.shift_change_requests enable row level security;
alter table public.leave_requests enable row level security;
alter table public.leave_balances enable row level security;
alter table public.face_profiles enable row level security;
alter table public.attendances enable row level security;

-- admin_emails: hanya admin
create policy "admin_emails_admin" on public.admin_emails
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- outlets & shift_types: semua pengguna login boleh membaca, admin mengelola
create policy "outlets_read" on public.outlets
  for select to authenticated using (true);
create policy "outlets_admin" on public.outlets
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

create policy "shift_types_read" on public.shift_types
  for select to authenticated using (true);
create policy "shift_types_admin" on public.shift_types
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- profiles: semua pengguna login boleh membaca (untuk roster tim)
create policy "profiles_read" on public.profiles
  for select to authenticated using (true);
create policy "profiles_update_self_or_admin" on public.profiles
  for update to authenticated
  using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());
create policy "profiles_admin_insert" on public.profiles
  for insert to authenticated with check (public.is_admin());
create policy "profiles_admin_delete" on public.profiles
  for delete to authenticated using (public.is_admin());

-- schedules: semua boleh membaca (roster tim), hanya admin yang mengubah langsung
create policy "schedules_read" on public.schedules
  for select to authenticated using (true);
create policy "schedules_admin" on public.schedules
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- shift_change_requests: pemilik, rekan yang diajak tukar, dan admin
create policy "scr_read" on public.shift_change_requests
  for select to authenticated
  using (pegawai_id = auth.uid() or rekan_id = auth.uid() or public.is_admin());
create policy "scr_insert_own" on public.shift_change_requests
  for insert to authenticated
  with check (pegawai_id = auth.uid() and status = 'menunggu');
create policy "scr_update" on public.shift_change_requests
  for update to authenticated
  using (pegawai_id = auth.uid() or rekan_id = auth.uid() or public.is_admin())
  with check (pegawai_id = auth.uid() or rekan_id = auth.uid() or public.is_admin());
create policy "scr_admin_delete" on public.shift_change_requests
  for delete to authenticated using (public.is_admin());

-- leave_requests: pemilik dan admin
create policy "leave_read" on public.leave_requests
  for select to authenticated using (pegawai_id = auth.uid() or public.is_admin());
create policy "leave_insert_own" on public.leave_requests
  for insert to authenticated
  with check (pegawai_id = auth.uid() and status = 'menunggu');
create policy "leave_update" on public.leave_requests
  for update to authenticated
  using (pegawai_id = auth.uid() or public.is_admin())
  with check (pegawai_id = auth.uid() or public.is_admin());
create policy "leave_admin_delete" on public.leave_requests
  for delete to authenticated using (public.is_admin());

-- leave_balances: pemilik membaca, admin mengelola
create policy "balance_read" on public.leave_balances
  for select to authenticated using (pegawai_id = auth.uid() or public.is_admin());
create policy "balance_admin" on public.leave_balances
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- face_profiles: pemilik mendaftarkan wajahnya sendiri, admin bisa mengelola
create policy "face_read" on public.face_profiles
  for select to authenticated using (pegawai_id = auth.uid() or public.is_admin());
create policy "face_insert" on public.face_profiles
  for insert to authenticated with check (pegawai_id = auth.uid() or public.is_admin());
create policy "face_update" on public.face_profiles
  for update to authenticated
  using (pegawai_id = auth.uid() or public.is_admin())
  with check (pegawai_id = auth.uid() or public.is_admin());
create policy "face_admin_delete" on public.face_profiles
  for delete to authenticated using (public.is_admin());

-- attendances: pemilik mencatat absensinya sendiri, admin bisa semua
create policy "att_read" on public.attendances
  for select to authenticated using (pegawai_id = auth.uid() or public.is_admin());
create policy "att_insert" on public.attendances
  for insert to authenticated with check (pegawai_id = auth.uid() or public.is_admin());
create policy "att_update" on public.attendances
  for update to authenticated
  using (pegawai_id = auth.uid() or public.is_admin())
  with check (pegawai_id = auth.uid() or public.is_admin());
create policy "att_admin_delete" on public.attendances
  for delete to authenticated using (public.is_admin());


-- ---------------------------------------------------------------------
-- BAGIAN 5. Storage untuk foto absensi (private)
-- Struktur file: absensi/<id pegawai>/<nama file>.jpg
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('absensi', 'absensi', false)
on conflict (id) do nothing;

create policy "absensi_upload_own" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'absensi' and (storage.foldername(name))[1] = auth.uid()::text);

create policy "absensi_read_own_or_admin" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'absensi'
    and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin())
  );


-- ---------------------------------------------------------------------
-- BAGIAN 6. Data awal
-- ---------------------------------------------------------------------
insert into public.outlets (nama, alamat)
select 'Kantor Pusat', 'Yogyakarta'
where not exists (select 1 from public.outlets);

insert into public.shift_types (nama, jam_mulai, jam_selesai, warna)
select * from (values
  ('Pagi',  time '07:00', time '15:00', '#FEF3C7'),
  ('Siang', time '15:00', time '23:00', '#E0F2FE'),
  ('Malam', time '23:00', time '07:00', '#E0E7FF')
) as v (nama, jam_mulai, jam_selesai, warna)
where not exists (select 1 from public.shift_types);
