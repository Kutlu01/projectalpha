begin;
select plan(4);
select has_table('public', 'content_publish_chunk', 'content_publish_chunk tablosu var');
select ok((select relrowsecurity from pg_class where oid = 'public.content_publish_chunk'::regclass),
  'content_publish_chunk: RLS açık');
set local role anon;
select throws_ok('select * from content_publish_chunk', '42501', null, 'anon content_publish_chunk okuyamaz');
reset role;
select ok(not has_table_privilege('authenticated', 'public.content_publish_chunk', 'SELECT'),
  'authenticated content_publish_chunk okuyamaz');
select * from finish();
rollback;
