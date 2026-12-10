begin;
select plan(4);
select has_table('public', 'content_sync', 'content_sync tablosu var');
select ok((select relrowsecurity from pg_class where oid = 'public.content_sync'::regclass), 'content_sync: RLS açık');
set local role anon;
select throws_ok('select * from content_sync', '42501', null, 'anon content_sync okuyamaz');
reset role;
select ok(not has_table_privilege('authenticated', 'public.content_sync', 'SELECT'),
  'authenticated content_sync okuyamaz');
select * from finish();
rollback;
