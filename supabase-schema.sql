-- ============================================================================
-- OSIS SMKN 1 Katibung — Skema Database Gratis (Supabase / PostgreSQL)
-- Jalankan seluruh script ini di Supabase Dashboard > SQL Editor > New query
-- ============================================================================

create extension if not exists pgcrypto;

-- ----------------------------------------------------------------------------
-- 1. Helper trigger updated_at
-- ----------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ----------------------------------------------------------------------------
-- 2. Tabel PROFILES (hak akses admin / editor)
-- ----------------------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  role text not null default 'viewer' check (role in ('admin', 'editor', 'viewer')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

-- Helper function untuk cek role admin/editor tanpa rekursi RLS
create or replace function public.is_osis_staff()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and role in ('admin', 'editor')
  );
$$;

create or replace function public.is_osis_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and role = 'admin'
  );
$$;

-- ----------------------------------------------------------------------------
-- 3. Tabel MEMBERS (Pengurus OSIS)
-- ----------------------------------------------------------------------------
create table if not exists public.members (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  role text not null,
  class_name text not null,
  section text not null,
  section_order integer not null default 0,
  sort_order integer not null default 0,
  photo_url text,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_members_updated_at on public.members;
create trigger trg_members_updated_at
before update on public.members
for each row execute function public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 4. Tabel PROGRAMS (Program Kerja OSIS)
-- ----------------------------------------------------------------------------
create table if not exists public.programs (
  id uuid primary key default gen_random_uuid(),
  code text,
  title text not null,
  subtitle text,
  description text not null,
  category text not null,
  icon text default '◎',
  sort_order integer not null default 0,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_programs_updated_at on public.programs;
create trigger trg_programs_updated_at
before update on public.programs
for each row execute function public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 5. Tabel GALLERY (Dokumentasi / Ruang Kegiatan)
-- ----------------------------------------------------------------------------
create table if not exists public.gallery (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  category text not null default 'KEGIATAN',
  caption text,
  image_url text not null,
  is_featured boolean not null default false,
  sort_order integer not null default 0,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_gallery_updated_at on public.gallery;
create trigger trg_gallery_updated_at
before update on public.gallery
for each row execute function public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 6. Tabel NEWS (Berita & Pengumuman)
-- ----------------------------------------------------------------------------
create table if not exists public.news (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  category text not null default 'BERITA',
  summary text not null,
  content text,
  image_url text,
  published_at date not null default current_date,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_news_updated_at on public.news;
create trigger trg_news_updated_at
before update on public.news
for each row execute function public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 7. Tabel EVENTS (Agenda Kegiatan)
-- ----------------------------------------------------------------------------
create table if not exists public.events (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  event_date date not null,
  event_time text,
  location text,
  description text,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_events_updated_at on public.events;
create trigger trg_events_updated_at
before update on public.events
for each row execute function public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 8. Tabel ASPIRATIONS (Kotak Aspirasi / Program SPEAK)
-- ----------------------------------------------------------------------------
create table if not exists public.aspirations (
  id uuid primary key default gen_random_uuid(),
  sender_name text not null,
  sender_class text,
  sender_email text,
  category text not null default 'Aspirasi',
  message text not null,
  status text not null default 'baru' check (status in ('baru', 'ditinjau', 'selesai')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_aspirations_updated_at on public.aspirations;
create trigger trg_aspirations_updated_at
before update on public.aspirations
for each row execute function public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 9. Index untuk query cepat
-- ----------------------------------------------------------------------------
create index if not exists idx_members_pub_order on public.members (is_published, section_order, sort_order);
create index if not exists idx_programs_pub_order on public.programs (is_published, sort_order);
create index if not exists idx_gallery_pub_order on public.gallery (is_published, sort_order);
create index if not exists idx_news_pub_date on public.news (is_published, published_at desc);
create index if not exists idx_events_pub_date on public.events (is_published, event_date asc);
create index if not exists idx_aspirations_created on public.aspirations (created_at desc);

-- ----------------------------------------------------------------------------
-- 10. Row Level Security (RLS)
-- ----------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.members enable row level security;
alter table public.programs enable row level security;
alter table public.gallery enable row level security;
alter table public.news enable row level security;
alter table public.events enable row level security;
alter table public.aspirations enable row level security;

-- PROFILES policies
drop policy if exists "Users can read own profile" on public.profiles;
create policy "Users can read own profile"
on public.profiles for select
to authenticated
using (id = auth.uid() or public.is_osis_admin());

drop policy if exists "Admins can manage profiles" on public.profiles;
create policy "Admins can manage profiles"
on public.profiles for all
to authenticated
using (public.is_osis_admin())
with check (public.is_osis_admin());

-- MEMBERS policies
drop policy if exists "Public can read published members" on public.members;
create policy "Public can read published members"
on public.members for select
to anon, authenticated
using (is_published = true or public.is_osis_staff());

drop policy if exists "Staff can insert members" on public.members;
create policy "Staff can insert members"
on public.members for insert
to authenticated
with check (public.is_osis_staff());

drop policy if exists "Staff can update members" on public.members;
create policy "Staff can update members"
on public.members for update
to authenticated
using (public.is_osis_staff())
with check (public.is_osis_staff());

drop policy if exists "Staff can delete members" on public.members;
create policy "Staff can delete members"
on public.members for delete
to authenticated
using (public.is_osis_staff());

-- PROGRAMS policies
drop policy if exists "Public can read published programs" on public.programs;
create policy "Public can read published programs"
on public.programs for select
to anon, authenticated
using (is_published = true or public.is_osis_staff());

drop policy if exists "Staff can insert programs" on public.programs;
create policy "Staff can insert programs"
on public.programs for insert
to authenticated
with check (public.is_osis_staff());

drop policy if exists "Staff can update programs" on public.programs;
create policy "Staff can update programs"
on public.programs for update
to authenticated
using (public.is_osis_staff())
with check (public.is_osis_staff());

drop policy if exists "Staff can delete programs" on public.programs;
create policy "Staff can delete programs"
on public.programs for delete
to authenticated
using (public.is_osis_staff());

-- GALLERY policies
drop policy if exists "Public can read published gallery" on public.gallery;
create policy "Public can read published gallery"
on public.gallery for select
to anon, authenticated
using (is_published = true or public.is_osis_staff());

drop policy if exists "Staff can insert gallery" on public.gallery;
create policy "Staff can insert gallery"
on public.gallery for insert
to authenticated
with check (public.is_osis_staff());

drop policy if exists "Staff can update gallery" on public.gallery;
create policy "Staff can update gallery"
on public.gallery for update
to authenticated
using (public.is_osis_staff())
with check (public.is_osis_staff());

drop policy if exists "Staff can delete gallery" on public.gallery;
create policy "Staff can delete gallery"
on public.gallery for delete
to authenticated
using (public.is_osis_staff());

-- NEWS policies
drop policy if exists "Public can read published news" on public.news;
create policy "Public can read published news"
on public.news for select
to anon, authenticated
using (is_published = true or public.is_osis_staff());

drop policy if exists "Staff can insert news" on public.news;
create policy "Staff can insert news"
on public.news for insert
to authenticated
with check (public.is_osis_staff());

drop policy if exists "Staff can update news" on public.news;
create policy "Staff can update news"
on public.news for update
to authenticated
using (public.is_osis_staff())
with check (public.is_osis_staff());

drop policy if exists "Staff can delete news" on public.news;
create policy "Staff can delete news"
on public.news for delete
to authenticated
using (public.is_osis_staff());

-- EVENTS policies
drop policy if exists "Public can read published events" on public.events;
create policy "Public can read published events"
on public.events for select
to anon, authenticated
using (is_published = true or public.is_osis_staff());

drop policy if exists "Staff can insert events" on public.events;
create policy "Staff can insert events"
on public.events for insert
to authenticated
with check (public.is_osis_staff());

drop policy if exists "Staff can update events" on public.events;
create policy "Staff can update events"
on public.events for update
to authenticated
using (public.is_osis_staff())
with check (public.is_osis_staff());

drop policy if exists "Staff can delete events" on public.events;
create policy "Staff can delete events"
on public.events for delete
to authenticated
using (public.is_osis_staff());

-- ASPIRATIONS policies (publik bisa kirim aspirasi; hanya admin/editor yang bisa baca/kelola)
drop policy if exists "Public can submit aspirations" on public.aspirations;
create policy "Public can submit aspirations"
on public.aspirations for insert
to anon, authenticated
with check (
  char_length(trim(sender_name)) > 0
  and char_length(trim(message)) > 0
);

drop policy if exists "Staff can read aspirations" on public.aspirations;
create policy "Staff can read aspirations"
on public.aspirations for select
to authenticated
using (public.is_osis_staff());

drop policy if exists "Staff can update aspirations" on public.aspirations;
create policy "Staff can update aspirations"
on public.aspirations for update
to authenticated
using (public.is_osis_staff())
with check (public.is_osis_staff());

drop policy if exists "Staff can delete aspirations" on public.aspirations;
create policy "Staff can delete aspirations"
on public.aspirations for delete
to authenticated
using (public.is_osis_staff());

-- ----------------------------------------------------------------------------
-- 11. Storage Bucket (osis-media)
-- ----------------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('osis-media', 'osis-media', true)
on conflict (id) do update set public = true;

drop policy if exists "Public can view osis-media" on storage.objects;
create policy "Public can view osis-media"
on storage.objects for select
to public
using (bucket_id = 'osis-media');

drop policy if exists "Staff can upload osis-media" on storage.objects;
create policy "Staff can upload osis-media"
on storage.objects for insert
to authenticated
with check (bucket_id = 'osis-media' and public.is_osis_staff());

drop policy if exists "Staff can update osis-media" on storage.objects;
create policy "Staff can update osis-media"
on storage.objects for update
to authenticated
using (bucket_id = 'osis-media' and public.is_osis_staff())
with check (bucket_id = 'osis-media' and public.is_osis_staff());

drop policy if exists "Staff can delete osis-media" on storage.objects;
create policy "Staff can delete osis-media"
on storage.objects for delete
to authenticated
using (bucket_id = 'osis-media' and public.is_osis_staff());

-- ----------------------------------------------------------------------------
-- 12. Seed Data Awal (Program Kerja + 74 Pengurus OSIS 2026/2027)
-- Hanya diisi jika tabel masih kosong agar aman dijalankan ulang.
-- ----------------------------------------------------------------------------
insert into public.programs (code, title, subtitle, description, category, icon, sort_order, is_published)
select v.code, v.title, v.subtitle, v.description, v.category, v.icon, v.sort_order, true
from (
  values
    (
      'PROGRAM 01',
      'SPEAK',
      'School Place for Expression, Aspiration, and Kritik',
      'Menyediakan wadah aspirasi digital bagi siswa untuk menyampaikan ide, saran, dan kritik sebagai bahan evaluasi dan perbaikan bersama OSIS.',
      'aspirasi',
      '◎',
      1
    ),
    (
      'PROGRAM 02',
      'SHOWCASE',
      'Show Your Creativity and Skills',
      'Mengadakan pameran karya siswa SMK Negeri 1 Katibung (meliputi RPL, DKV, ATPH, serta TKR) untuk mewadahi kreativitas, menunjukkan potensi, dan menginspirasi inovasi.',
      'kreativitas',
      '✳',
      2
    ),
    (
      'PROGRAM 03',
      'SCHOOLPRENEUR FEST',
      'Create, Sell, Inspire!',
      'Mengadakan bazar penjualan makanan, minuman, dan produk kreatif siswa saat peringatan hari-hari istimewa untuk melatih jiwa kewirausahaan, kreativitas, dan disiplin.',
      'kewirausahaan',
      '◇',
      3
    )
) as v(code, title, subtitle, description, category, icon, sort_order)
where not exists (select 1 from public.programs limit 1);

insert into public.members (name, role, class_name, section, section_order, sort_order, photo_url, is_published)
select v.name, v.role, v.class_name, v.section, v.section_order, v.sort_order, v.photo_url, true
from (
  values
    -- 0. Pengurus Inti
    ('Safa Al Zena', 'Ketua', 'XI RPL', 'Pengurus Inti', 0, 1, 'images/anggota/pengurus inti/Safa al zena.jpg'),
    ('Juwita Dwi Salsa', 'Wakil Ketua I', 'XI RPL', 'Pengurus Inti', 0, 2, 'images/anggota/pengurus inti/Juwita Dwi Salsa.jpg'),
    ('Dian Afrizal', 'Wakil Ketua II', 'X DKV 2', 'Pengurus Inti', 0, 3, 'images/anggota/pengurus inti/Dian Afrizal.jpg'),
    ('Septa Ervina', 'Sekretaris I', 'XI RPL', 'Pengurus Inti', 0, 4, 'images/anggota/pengurus inti/Septa Ervina.jpg'),
    ('Jahrah Ainun Farra', 'Sekretaris II', 'X RPL 1', 'Pengurus Inti', 0, 5, 'images/anggota/pengurus inti/Jahrah Ainun Farra.jpg'),
    ('Rena Hardi Astuti', 'Bendahara I', 'XI ATPH 2', 'Pengurus Inti', 0, 6, 'images/anggota/pengurus inti/Rena Hardi Astuti.jpg'),
    ('Maghfiroh Salsabila', 'Bendahara II', 'X RPL 1', 'Pengurus Inti', 0, 7, 'images/anggota/pengurus inti/Maghfiroh Salsabila.jpg'),

    -- 1. Seksi Bidang Humas
    ('Monica Zulva Kurniawati', 'Ketua Seksi', 'XI ATPH 1', 'Seksi Bidang Humas', 1, 1, 'images/anggota/humas/Monica Zulva Kurniawati.jpg'),
    ('Eron Maulana Sanjaya', 'Anggota', 'X RPL 1', 'Seksi Bidang Humas', 1, 2, 'images/anggota/humas/eron maulana sanjaya.jpg'),
    ('Sela Santika', 'Anggota', 'X DKV 1', 'Seksi Bidang Humas', 1, 3, 'images/anggota/humas/Sela Santika.jpg'),
    ('Natasya Aulia', 'Anggota', 'X DKV 1', 'Seksi Bidang Humas', 1, 4, 'images/anggota/humas/Natasya Aulia.jpg'),
    ('Gea Ananda', 'Anggota', 'X RPL 2', 'Seksi Bidang Humas', 1, 5, 'images/anggota/humas/Gea Ananda.jpg'),
    ('Regina Zelda', 'Anggota', 'X ATPH 2', 'Seksi Bidang Humas', 1, 6, 'images/anggota/humas/Regina Zelda.jpg'),
    ('Toni', 'Anggota', 'X DKV 2', 'Seksi Bidang Humas', 1, 7, 'images/anggota/humas/toni.jpg'),

    -- 2. Seksi Bidang Kerohanian
    ('Fely Hoiriyah', 'Ketua Seksi', 'XI ATPH 2', 'Seksi Bidang Kerohanian', 2, 1, 'images/anggota/kerohanian/fely hoiriyah.jpg'),
    ('Rena Oktaviani Lestari', 'Anggota', 'X ATPH 2', 'Seksi Bidang Kerohanian', 2, 2, 'images/anggota/kerohanian/Rena Oktaviani Lestari.jpg'),
    ('Iqhfal Rashid Hanif', 'Anggota', 'X DKV 2', 'Seksi Bidang Kerohanian', 2, 3, 'images/anggota/kerohanian/Iqhfal Rashid Hanif.jpg'),
    ('Kanza Aulia Putri', 'Anggota', 'X ATPH 2', 'Seksi Bidang Kerohanian', 2, 4, 'images/anggota/kerohanian/Kanza Aulia Putri.jpg'),
    ('Zahra Dwi Ramadhani', 'Anggota', 'X ATPH 1', 'Seksi Bidang Kerohanian', 2, 5, 'images/anggota/kerohanian/Zahra Dwi Ramadhani.jpg'),
    ('Vivi Rosalita', 'Anggota', 'DKV 1', 'Seksi Bidang Kerohanian', 2, 6, 'images/anggota/kerohanian/Vivi Rosalita.jpg'),
    ('Laila Ramadani', 'Anggota', 'X RPL 1', 'Seksi Bidang Kerohanian', 2, 7, 'images/anggota/kerohanian/Laila Ramadani.jpg'),
    ('Fadila Aulia', 'Anggota', 'X RPL 1', 'Seksi Bidang Kerohanian', 2, 8, 'images/anggota/kerohanian/Fadila Aulia.jpg'),
    ('Aldo Wahyu Pranata', 'Anggota', 'X ATPH 2', 'Seksi Bidang Kerohanian', 2, 9, 'images/anggota/kerohanian/Aldo Wahyu Pranata.jpg'),

    -- 3. Seksi Bidang Kedisiplinan
    ('Novran Irpandi', 'Ketua Seksi', 'XI TKR', 'Seksi Bidang Kedisiplinan', 3, 1, 'images/anggota/kedisiplinan/Novran Irpandi.jpg'),
    ('Damar Sasongko. M', 'Anggota', 'XI ATPH 1', 'Seksi Bidang Kedisiplinan', 3, 2, 'images/anggota/kedisiplinan/damar sasongko. m.jpg'),
    ('Ahmad Farid Akbar', 'Anggota', 'X TKR 2', 'Seksi Bidang Kedisiplinan', 3, 3, 'images/anggota/kedisiplinan/Ahmad Farid Akbar.jpg'),
    ('Kevin Arya Perdana', 'Anggota', 'X TKR 1', 'Seksi Bidang Kedisiplinan', 3, 4, 'images/anggota/kedisiplinan/Kevin Arya Perdana.jpg'),
    ('Riski Pratama', 'Anggota', 'X RPL 2', 'Seksi Bidang Kedisiplinan', 3, 5, 'images/anggota/kedisiplinan/riski pratama.jpg'),
    ('Arif Akhy Assidik', 'Anggota', 'X ATPH 2', 'Seksi Bidang Kedisiplinan', 3, 6, 'images/anggota/kedisiplinan/rif Akhy Assidik.jpg'),
    ('Fais', 'Anggota', 'X TKR 2', 'Seksi Bidang Kedisiplinan', 3, 7, 'images/anggota/kedisiplinan/Fais.jpg'),
    ('Ridwan', 'Anggota', 'X ATPH 2', 'Seksi Bidang Kedisiplinan', 3, 8, 'images/anggota/kedisiplinan/Ridwan.jpg'),
    ('Mamay Mailani', 'Anggota', 'X DKV 1', 'Seksi Bidang Kedisiplinan', 3, 9, 'images/anggota/kedisiplinan/mamay mailani.jpg'),
    ('Fenilita', 'Anggota', 'X RPL 1', 'Seksi Bidang Kedisiplinan', 3, 10, 'images/anggota/kedisiplinan/Fenilita.jpg'),
    ('Putri Nurhidayah', 'Anggota', 'X RPL 2', 'Seksi Bidang Kedisiplinan', 3, 11, 'images/anggota/kedisiplinan/putri nurhidayah.jpg'),

    -- 4. Seksi Bidang Keamanan
    ('Muhamad Rosyid', 'Ketua Seksi', 'X DKV 1', 'Seksi Bidang Keamanan', 4, 1, 'images/anggota/keamanan/muhamad rosyid.jpg'),
    ('Reno Azril Al Bukhori', 'Anggota', 'XI RPL', 'Seksi Bidang Keamanan', 4, 2, 'images/anggota/keamanan/reno azril al bukhori.jpg'),
    ('Efan Saputra', 'Anggota', 'X RPL 2', 'Seksi Bidang Keamanan', 4, 3, 'images/anggota/keamanan/Efan Saputra.jpg'),
    ('Rifki Ramadan', 'Anggota', 'X TKR 1', 'Seksi Bidang Keamanan', 4, 4, 'images/anggota/keamanan/Rifki Ramadan.jpg'),
    ('Alves Fabian Sky', 'Anggota', 'X TKR 1', 'Seksi Bidang Keamanan', 4, 5, 'images/anggota/keamanan/alves fabian sky.jpg'),
    ('Miko Arnando', 'Anggota', 'X TKR 1', 'Seksi Bidang Keamanan', 4, 6, 'images/anggota/keamanan/Miko Arnando.jpg'),
    ('Cahya Khairunisa', 'Anggota', 'X RPL 2', 'Seksi Bidang Keamanan', 4, 7, 'images/anggota/keamanan/Cahya khairunisa.jpg'),
    ('Dewi Nadiatul Haq', 'Anggota', 'X RPL 2', 'Seksi Bidang Keamanan', 4, 8, 'images/anggota/keamanan/Dewi Nadiatul Haq.jpg'),
    ('Atika Ayu Pratiwi', 'Anggota', 'DKV 1', 'Seksi Bidang Keamanan', 4, 9, 'images/anggota/keamanan/Atika Ayu Pratiwi.jpg'),
    ('Aurelia Vivia Avianti', 'Anggota', 'DKV 1', 'Seksi Bidang Keamanan', 4, 10, 'images/anggota/keamanan/Aurelia Vivia Avianti.jpg'),

    -- 5. Seksi Bidang Kreativitas, Keterampilan dan Kewirausahaan
    ('Ana Riana Risti', 'Ketua Seksi', 'XI ATPH 1', 'Seksi Bidang Kreativitas, Keterampilan dan Kewirausahaan', 5, 1, 'images/anggota/kreatifitas/Ana Riana Risti.jpg'),
    ('Riska Aulia', 'Anggota', 'XI ATPH 1', 'Seksi Bidang Kreativitas, Keterampilan dan Kewirausahaan', 5, 2, 'images/anggota/kreatifitas/riska aulia.jpg'),
    ('Nadia Nur Alfiani', 'Anggota', 'X RPL 2', 'Seksi Bidang Kreativitas, Keterampilan dan Kewirausahaan', 5, 3, 'images/anggota/kreatifitas/Nadia nur alfiani.jpg'),
    ('Mila Artika Sari', 'Anggota', 'X RPL 2', 'Seksi Bidang Kreativitas, Keterampilan dan Kewirausahaan', 5, 4, 'images/anggota/kreatifitas/Mila artika sari.jpg'),
    ('Safina Azzalia', 'Anggota', 'X RPL 1', 'Seksi Bidang Kreativitas, Keterampilan dan Kewirausahaan', 5, 5, 'images/anggota/kreatifitas/Safina Azzalia.jpg'),
    ('Mirsyha Raiel Amanda', 'Anggota', 'X DKV 2', 'Seksi Bidang Kreativitas, Keterampilan dan Kewirausahaan', 5, 6, 'images/anggota/kreatifitas/Mirsyha Raiel Amanda.jpg'),
    ('Anggun Ratna Mulyani', 'Anggota', 'X DKV 1', 'Seksi Bidang Kreativitas, Keterampilan dan Kewirausahaan', 5, 7, 'images/anggota/kreatifitas/Anggun Ratna Mulyani.jpeg'),
    ('Riani Mr', 'Anggota', 'X DKV 1', 'Seksi Bidang Kreativitas, Keterampilan dan Kewirausahaan', 5, 8, 'images/anggota/kreatifitas/Riani Mr.jpg'),
    ('Seli Anggraini', 'Anggota', 'X DKV 1', 'Seksi Bidang Kreativitas, Keterampilan dan Kewirausahaan', 5, 9, 'images/anggota/kreatifitas/Seli Anggraini.jpg'),

    -- 6. Seksi Bidang Kualitas Jasmani, Kesehatan dan Gizi
    ('Anisatul Maghfiroh', 'Ketua Seksi', 'XI ATPH 2', 'Seksi Bidang Kualitas Jasmani, Kesehatan dan Gizi', 6, 1, 'images/anggota/jasmani/Anisatul Maghfiroh.jpg'),
    ('Nurlita', 'Anggota', 'XI ATPH 2', 'Seksi Bidang Kualitas Jasmani, Kesehatan dan Gizi', 6, 2, 'images/anggota/jasmani/Nurlita.jpg'),
    ('Alfa Mawaddah Ramadhani', 'Anggota', 'X DKV 2', 'Seksi Bidang Kualitas Jasmani, Kesehatan dan Gizi', 6, 3, 'images/anggota/jasmani/alfa mawaddah ramadhani.jpg'),
    ('Marsya', 'Anggota', 'X RPL 2', 'Seksi Bidang Kualitas Jasmani, Kesehatan dan Gizi', 6, 4, 'images/anggota/jasmani/Marsya.jpg'),
    ('Delvia Ima Suryani', 'Anggota', 'X RPL 1', 'Seksi Bidang Kualitas Jasmani, Kesehatan dan Gizi', 6, 5, 'images/anggota/jasmani/Delvia Ima Suryani.jpg'),
    ('Winda Lestari', 'Anggota', 'X DKV 1', 'Seksi Bidang Kualitas Jasmani, Kesehatan dan Gizi', 6, 6, 'images/anggota/jasmani/Winda Lestari.jpg'),
    ('Talita Tri Salsabila', 'Anggota', 'X ATPH 2', 'Seksi Bidang Kualitas Jasmani, Kesehatan dan Gizi', 6, 7, 'images/anggota/jasmani/Talita Tri Salsabila.jpg'),
    ('Nadia Salsabila', 'Anggota', 'X DKV 2', 'Seksi Bidang Kualitas Jasmani, Kesehatan dan Gizi', 6, 8, 'images/anggota/jasmani/Nadia Salsabila.jpg'),
    ('Jeni Yuli Ani', 'Anggota', 'X RPL 1', 'Seksi Bidang Kualitas Jasmani, Kesehatan dan Gizi', 6, 9, 'images/anggota/jasmani/Jeni Yuli Ani.jpg'),
    ('Lilis Widia Sari', 'Anggota', 'X RPL 1', 'Seksi Bidang Kualitas Jasmani, Kesehatan dan Gizi', 6, 10, 'images/anggota/jasmani/Lilis Widia Sari.jpg'),

    -- 7. Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)
    ('Rachel Nadia Sabela', 'Ketua Seksi', 'XI ATPH 1', 'Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)', 7, 1, 'images/anggota/teknologi informasi/rachel nadia sabella.jpg'),
    ('Santi Ajeng Nastitiwati', 'Anggota', 'XI ATPH 1', 'Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)', 7, 2, 'images/anggota/teknologi informasi/Santi ajeng nastitiwati.jpg'),
    ('Bima Maulana', 'Anggota', 'XI ATPH 1', 'Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)', 7, 3, 'images/anggota/teknologi informasi/bima maulana.jpg'),
    ('Nandana Azmi Rafi', 'Anggota', 'X RPL 2', 'Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)', 7, 4, 'images/anggota/teknologi informasi/Nandana azmi rafi.jpg'),
    ('Ahmad Abrori Sodiq', 'Anggota', 'X ATPH 1', 'Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)', 7, 5, 'images/anggota/teknologi informasi/Ahmad abrori sodiq.jpg'),
    ('Marsel Deri Laksana', 'Anggota', 'X RPL 2', 'Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)', 7, 6, 'images/anggota/teknologi informasi/Marsel Deri Laksana.jpg'),
    ('Aqila Ramadani', 'Anggota', 'X RPL 1', 'Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)', 7, 7, 'images/anggota/teknologi informasi/aqila ramadani.jpg'),
    ('Rahmad Iqbal Al Fadilah', 'Anggota', 'X ATPH 2', 'Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)', 7, 8, 'images/anggota/teknologi informasi/Rahmad Iqbal Al Fadilah.jpg'),
    ('Riska Dwi Yanti', 'Anggota', 'X ATPH 1', 'Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)', 7, 9, 'images/anggota/teknologi informasi/riska dwi yanti.jpg'),
    ('Aulia Oktamara Rasuma', 'Anggota', 'X RPL 2', 'Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)', 7, 10, 'images/anggota/teknologi informasi/Aulia Oktamara Rasuma.jpg'),
    ('M. Aldi Saputra', 'Anggota', 'X RPL 2', 'Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)', 7, 11, 'images/anggota/teknologi informasi/m. aldi saputra.jpg')
) as v(name, role, class_name, section, section_order, sort_order, photo_url)
where not exists (select 1 from public.members limit 1);

-- Contoh data awal Berita, Agenda, dan Galeri (opsional, hanya jika kosong)
insert into public.news (title, category, summary, content, published_at, is_published)
select v.title, v.category, v.summary, v.content, v.published_at, true
from (
  values
    (
      'Pelantikan Pengurus OSIS Periode 2026/2027',
      'BERITA',
      'Sebanyak 74 pengurus OSIS SMKN 1 Katibung resmi dilantik untuk menjalankan program kerja periode 2026/2027.',
      'Pengurus OSIS SMKN 1 Katibung periode 2026/2027 yang terdiri dari Pengurus Inti dan tujuh Seksi Bidang resmi memulai masa bakti dengan semangat kolaborasi, integritas, kreativitas, dan kepedulian.',
      date '2026-08-17'
    ),
    (
      'Pembukaan Kotak Aspirasi Digital SPEAK',
      'PENGUMUMAN',
      'Siswa kini dapat menyampaikan ide, saran, dan kritik secara langsung melalui program SPEAK di website OSIS.',
      'Melalui program SPEAK (School Place for Expression, Aspiration, and Kritik), seluruh warga sekolah dapat berpartisipasi aktif memberikan masukan membangun bagi kemajuan SMKN 1 Katibung.',
      date '2026-09-01'
    )
) as v(title, category, summary, content, published_at)
where not exists (select 1 from public.news limit 1);

insert into public.events (title, event_date, event_time, location, description, is_published)
select v.title, v.event_date, v.event_time, v.location, v.description, true
from (
  values
    ('Rapat Kerja Pengurus OSIS', date '2026-09-12', '08:00 WIB - Selesai', 'Aula SMKN 1 Katibung', 'Penyusunan jadwal pelaksanaan program kerja per seksi bidang.', true),
    ('Persiapan SHOWCASE Karya Siswa', date '2026-10-15', '09:00 WIB - 15:00 WIB', 'Lapangan Utama Sekolah', 'Kurasi karya siswa jurusan RPL, DKV, ATPH, dan TKR.', true)
) as v(title, event_date, event_time, location, description, is_published)
where not exists (select 1 from public.events limit 1);
