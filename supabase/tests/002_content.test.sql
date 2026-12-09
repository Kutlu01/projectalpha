begin;
select plan(6);
select has_table('guide');
select has_table('guide_applicability');
select has_table('diag_node');
select has_table('content_release');
insert into category(slug,name,icon,sort,section) values ('t','T','x',1,'tamir');
insert into guide(slug,category_id,title,summary,difficulty,duration_min,diy_allowed)
  values ('g', (select id from category where slug='t'), 'G','S',1,5,true);
select throws_ok($$insert into guide_applicability(guide_id,scope,scope_id)
  values ((select id from guide where slug='g'),'all',5)$$, '23514', null, 'all kapsamı scope_id almaz');
select throws_ok($$insert into guide(slug,category_id,title,summary,difficulty,duration_min,diy_allowed)
  values ('g2',(select id from category where slug='t'),'G','S',4,5,true)$$, '23514', null, 'zorluk 1-3');
select * from finish();
rollback;
