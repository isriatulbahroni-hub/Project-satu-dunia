-- Uji pgTAP untuk akun, karakter, dompet, dan ledger. Jalankan: supabase test db
-- STATUS: belum pernah dijalankan.
begin;
select plan(18);

insert into auth.users (id) values
  ('00000000-0000-0000-0000-0000000000a1'),
  ('00000000-0000-0000-0000-0000000000a2');
insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-0000000000a1', 'pemain_satu'),
  ('00000000-0000-0000-0000-0000000000a2', 'pemain_dua');
insert into public.characters (id, owner_id, name) values
  ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000a1', 'Budi Uji'),
  ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000a2', 'Siti Uji');

select has_table('public', 'ledger_entries', 'tabel ledger ada');

select is((select balance from public.wallets where character_id = '00000000-0000-0000-0000-0000000000c1'),
  0::bigint, 'dompet baru bersaldo 0');

select public.ledger_post('00000000-0000-0000-0000-0000000000c1', 1000, 'uji_setor', 'k1');
select is((select balance from public.wallets where character_id = '00000000-0000-0000-0000-0000000000c1'),
  1000::bigint, 'ledger_post menambah saldo');

select public.ledger_post('00000000-0000-0000-0000-0000000000c1', 1000, 'uji_setor', 'k1');
select is((select balance from public.wallets where character_id = '00000000-0000-0000-0000-0000000000c1'),
  1000::bigint, 'pengulangan kunci yang sama tidak menggandakan saldo');
select is((select count(*) from public.ledger_entries where character_id = '00000000-0000-0000-0000-0000000000c1'),
  1::bigint, 'pengulangan tidak menambah baris ledger');

select throws_ok(
  $$select public.ledger_post('00000000-0000-0000-0000-0000000000c1', 500, 'uji_setor', 'k1')$$,
  '23505', null, 'kunci sama dengan jumlah berbeda ditolak');

select throws_ok(
  $$select public.ledger_post('00000000-0000-0000-0000-0000000000c1', -5000, 'uji_tarik', 'k2')$$,
  '23514', null, 'saldo tidak boleh negatif');
select is((select balance from public.wallets where character_id = '00000000-0000-0000-0000-0000000000c1'),
  1000::bigint, 'saldo tetap setelah penarikan gagal');

select throws_ok($$update public.ledger_entries set amount = 9999$$,
  '23001', null, 'ledger tidak bisa diubah');
select throws_ok($$delete from public.ledger_entries$$,
  '23001', null, 'ledger tidak bisa dihapus');

select public.ledger_transfer('00000000-0000-0000-0000-0000000000c1',
  '00000000-0000-0000-0000-0000000000c2', 400, 'uji_transfer', 't1');
select is((select balance from public.wallets where character_id = '00000000-0000-0000-0000-0000000000c1'),
  600::bigint, 'transfer mengurangi saldo pengirim');
select is((select balance from public.wallets where character_id = '00000000-0000-0000-0000-0000000000c2'),
  400::bigint, 'transfer menambah saldo penerima');

select throws_ok(
  $$select public.ledger_transfer('00000000-0000-0000-0000-0000000000c1',
      '00000000-0000-0000-0000-0000000000c2', 10000, 'uji_transfer', 't2')$$,
  '23514', null, 'transfer melebihi saldo ditolak');

select is((select count(*) from public.ledger_verify()), 0::bigint,
  'saldo semua dompet cocok dengan jumlah ledger');

select lives_ok(
  $$insert into public.characters (owner_id, name) values
      ('00000000-0000-0000-0000-0000000000a1', 'Budi Dua'),
      ('00000000-0000-0000-0000-0000000000a1', 'Budi Tiga')$$,
  'karakter ke-2 dan ke-3 diterima');
select throws_ok(
  $$insert into public.characters (owner_id, name) values
      ('00000000-0000-0000-0000-0000000000a1', 'Budi Empat')$$,
  '23514', null, 'karakter ke-4 ditolak');

select function_privs_are('public', 'ledger_post', array['uuid', 'bigint', 'text', 'text'],
  'authenticated', array[]::text[], 'klien tidak boleh menjalankan ledger_post');

delete from public.characters where id = '00000000-0000-0000-0000-0000000000c2';
select is((select count(*) from public.ledger_entries where character_id = '00000000-0000-0000-0000-0000000000c2'),
  1::bigint, 'menghapus karakter tidak menghapus catatan ledger');

select * from finish();
rollback;
