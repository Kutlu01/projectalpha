begin;
select plan(7);
insert into category(slug,name,icon,sort,section) values ('t','T','x',1,'tamir');
insert into guide(slug,category_id,title,summary,difficulty,duration_min,diy_allowed,status) values
  ('pub',(select id from category where slug='t'),'P','S',1,5,true,'published'),
  ('drf',(select id from category where slug='t'),'D','S',1,5,true,'draft');
insert into guide_step(guide_id,step_no,title,body_md)
  select id,1,'a','b' from guide where slug in ('pub','drf');
set local role anon;
select results_eq($$select slug from guide where slug in ('pub','drf') order by slug$$,
  $$values ('pub')$$, 'anon yalnız yayındakini görür');
select is((select count(*)::int from guide_step s join guide g on g.id = s.guide_id
  where g.slug in ('pub','drf')), 1, 'taslağın adımları gizli');
select is((select count(*)::int from category where slug='t'), 1, 'kategori herkese açık');
select throws_ok($$insert into brand(slug,name) values ('x','X')$$, '42501', null, 'anon yazamaz');
select throws_ok($$update guide set title='hack'$$, '42501', null, 'anon güncelleyemez');
select ok(not has_table_privilege('anon','public.guide','TRUNCATE'), 'anon tabloyu boşaltamaz');
select ok(not has_table_privilege('anon','public.brand','INSERT'), 'anon için insert yetkisi hiç yok');
select * from finish();
rollback;
