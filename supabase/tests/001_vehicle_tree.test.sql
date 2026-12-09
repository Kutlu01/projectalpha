begin;
select plan(9);
select has_table('brand');
select has_table('model');
select has_table('generation');
select has_table('engine_family');
select has_table('engine');
select has_table('category');
select has_table('media');
select has_table('tool');
select throws_ok(
  $$insert into brand(slug,name) values ('test-marka','A'),('test-marka','B')$$,
  '23505', null, 'brand.slug benzersiz');
select * from finish();
rollback;
