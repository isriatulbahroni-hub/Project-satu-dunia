-- G1-A5: akun, karakter, dompet, dan buku besar (ledger).
-- STATUS: ditulis tanpa dijalankan terhadap Postgres. Jalankan `supabase test db` (lihat docs/modules/backend.md).

create extension if not exists pgcrypto;

-- Profil akun. Satu baris per pengguna Supabase Auth. Data minimal: hanya nama tampilan.
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(display_name) between 3 and 24),
  created_at timestamptz not null default now()
);

-- Karakter. Posisi terakhir hanya satu baris yang ditimpa (tanpa riwayat): chunk + meter lokal.
create table public.characters (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles (id) on delete cascade,
  name text not null check (char_length(name) between 3 and 24),
  last_chunk_x integer,
  last_chunk_z integer,
  last_local_x real,
  last_local_z real,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index characters_name_unique on public.characters (lower(name));
create index characters_owner_idx on public.characters (owner_id);

-- Batas karakter per akun: 3 (alasan di docs/modules/backend.md).
create function public.characters_limit() returns trigger
language plpgsql as $$
begin
  if (select count(*) from public.characters c where c.owner_id = new.owner_id) >= 3 then
    raise exception 'batas 3 karakter per akun' using errcode = 'check_violation';
  end if;
  return new;
end $$;
create trigger characters_limit_trg before insert on public.characters
  for each row execute function public.characters_limit();

-- Dompet: saldo rupiah dalam game. Hanya berubah lewat ledger (trigger di bawah).
create table public.wallets (
  character_id uuid primary key references public.characters (id) on delete cascade,
  balance bigint not null default 0 check (balance >= 0)
);

create function public.create_wallet() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.wallets (character_id) values (new.id);
  return new;
end $$;
create trigger characters_create_wallet after insert on public.characters
  for each row execute function public.create_wallet();

-- Buku besar: hanya bisa ditambah. Sengaja TANPA foreign key ke characters agar penghapusan
-- akun (hak hapus data pribadi) tidak menghapus atau memblokir catatan; baris yang tersisa
-- hanya berisi uuid yatim, jumlah, dan alasan.
create table public.ledger_entries (
  id bigint generated always as identity primary key,
  character_id uuid not null,
  amount bigint not null check (amount <> 0),
  reason text not null check (char_length(reason) between 1 and 64),
  idempotency_key text not null check (char_length(idempotency_key) between 1 and 100),
  created_at timestamptz not null default now(),
  unique (character_id, idempotency_key)
);
create index ledger_entries_character_idx on public.ledger_entries (character_id, id);

create function public.ledger_apply() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.wallets set balance = balance + new.amount where character_id = new.character_id;
  if not found then
    raise exception 'dompet tidak ditemukan' using errcode = 'foreign_key_violation';
  end if;
  return new;
end $$;
create trigger ledger_entries_apply after insert on public.ledger_entries
  for each row execute function public.ledger_apply();

create function public.ledger_forbid_change() returns trigger
language plpgsql as $$
begin
  raise exception 'ledger hanya boleh ditambah' using errcode = 'restrict_violation';
end $$;
create trigger ledger_no_update_delete before update or delete on public.ledger_entries
  for each row execute function public.ledger_forbid_change();
create trigger ledger_no_truncate before truncate on public.ledger_entries
  for each statement execute function public.ledger_forbid_change();

-- Satu-satunya cara mengubah uang. Idempoten per (karakter, kunci).
create function public.ledger_post(p_character uuid, p_amount bigint, p_reason text, p_key text)
returns bigint
language plpgsql security definer set search_path = public as $$
declare
  v_id bigint;
  v_amount bigint;
begin
  insert into public.ledger_entries as le (character_id, amount, reason, idempotency_key)
  values (p_character, p_amount, p_reason, p_key)
  on conflict (character_id, idempotency_key) do nothing
  returning le.id into v_id;

  if v_id is null then
    select le.id, le.amount into v_id, v_amount
      from public.ledger_entries le
     where le.character_id = p_character and le.idempotency_key = p_key;
    if v_amount <> p_amount then
      raise exception 'idempotency_key sudah dipakai dengan jumlah berbeda'
        using errcode = 'unique_violation';
    end if;
  end if;
  return v_id;
end $$;

-- Transfer atomik antar karakter. p_key maksimal 94 karakter (ditambah akhiran ':out' / ':in').
create function public.ledger_transfer(p_from uuid, p_to uuid, p_amount bigint, p_reason text, p_key text)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_amount is null or p_amount <= 0 then
    raise exception 'jumlah transfer harus positif' using errcode = 'check_violation';
  end if;
  if p_from = p_to then
    raise exception 'pengirim dan penerima sama' using errcode = 'check_violation';
  end if;
  -- kunci dompet dengan urutan tetap agar tidak terjadi deadlock
  perform 1 from public.wallets w where w.character_id in (p_from, p_to) order by w.character_id for update;
  perform public.ledger_post(p_from, -p_amount, p_reason, p_key || ':out');
  perform public.ledger_post(p_to, p_amount, p_reason, p_key || ':in');
end $$;

-- Pemeriksa konsistensi: dompet yang saldonya tidak sama dengan jumlah ledger. Harus kosong.
create function public.ledger_verify()
returns table (char_id uuid, wallet_balance bigint, ledger_sum bigint)
language sql stable security definer set search_path = public as $$
  select w.character_id, w.balance, coalesce(sum(l.amount), 0)::bigint
    from public.wallets w
    left join public.ledger_entries l on l.character_id = w.character_id
   group by w.character_id, w.balance
  having w.balance <> coalesce(sum(l.amount), 0)
$$;

-- Keamanan: klien hanya boleh MEMBACA miliknya sendiri. Semua tulis lewat server (service_role).
alter table public.profiles enable row level security;
alter table public.characters enable row level security;
alter table public.wallets enable row level security;
alter table public.ledger_entries enable row level security;

revoke all on public.profiles, public.characters, public.wallets, public.ledger_entries
  from anon, authenticated;
grant select on public.profiles, public.characters, public.wallets, public.ledger_entries
  to authenticated;

create policy profiles_select_own on public.profiles for select to authenticated
  using (id = (select auth.uid()));
create policy characters_select_own on public.characters for select to authenticated
  using (owner_id = (select auth.uid()));
create policy wallets_select_own on public.wallets for select to authenticated
  using (exists (select 1 from public.characters c
                  where c.id = wallets.character_id and c.owner_id = (select auth.uid())));
create policy ledger_select_own on public.ledger_entries for select to authenticated
  using (exists (select 1 from public.characters c
                  where c.id = ledger_entries.character_id and c.owner_id = (select auth.uid())));

revoke all on function public.ledger_post(uuid, bigint, text, text) from public, anon, authenticated;
revoke all on function public.ledger_transfer(uuid, uuid, bigint, text, text) from public, anon, authenticated;
revoke all on function public.ledger_verify() from public, anon, authenticated;
grant execute on function public.ledger_post(uuid, bigint, text, text) to service_role;
grant execute on function public.ledger_transfer(uuid, uuid, bigint, text, text) to service_role;
grant execute on function public.ledger_verify() to service_role;
