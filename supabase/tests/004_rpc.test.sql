begin;
select plan(9);

-- Test aracı: marka b > model m > nesil g > motorlar e1 (aile F1) ve e2 (aile F2)
insert into brand(slug,name) values ('b','B');
insert into model(brand_id,slug,name) select id,'m','M' from brand where slug='b';
insert into generation(model_id,slug,name,year_from) select id,'g','G',2020 from model where slug='m'
  and brand_id=(select id from brand where slug='b');
insert into engine_family(code,name,fuel) values ('F1','F1','dizel'),('F2','F2','benzin');
insert into engine(generation_id,engine_family_id,slug,display_name)
  select g.id, f.id, 'b-m-g-'||lower(replace(f.code,'F','e')), f.code
  from generation g, engine_family f where g.slug='g' and f.code in ('F1','F2');
insert into category(slug,name,icon,sort,section) values ('t-rpc','T','x',99,'tamir');
insert into guide(slug,category_id,title,summary,difficulty,duration_min,diy_allowed,status)
  select s, (select id from category where slug='t-rpc'), s, 'S', 1, 5, true, st
  from (values ('r-all','published'),('r-fam','published'),('r-e2','published'),('r-draft','draft')) v(s,st);
insert into guide_applicability(guide_id,scope,scope_id) values
  ((select id from guide where slug='r-all'),'all',null),
  ((select id from guide where slug='r-draft'),'all',null),
  ((select id from guide where slug='r-fam'),'engine_family',(select id from engine_family where code='F1')),
  ((select id from guide where slug='r-fam'),'model',(select id from model where slug='m')),
  ((select id from guide where slug='r-e2'),'engine',(select id from engine where slug='b-m-g-e2'));
insert into symptom(slug,title,category_id) values ('s-rpc','S',(select id from category where slug='t-rpc'));
insert into diag_node(symptom_id,sort,question,result_guide_id) values
  ((select id from symptom where slug='s-rpc'),0,'q1',(select id from guide where slug='r-e2')),
  ((select id from symptom where slug='s-rpc'),1,'q2',(select id from guide where slug='r-all'));

select results_eq(
  $$select g.slug from guide g where g.id in (select applicable_guide_ids(
    (select id from engine where slug='b-m-g-e1'))) and g.slug like 'r-%' order by 1$$,
  $$values ('r-all'),('r-draft'),('r-fam')$$, 'uygulanabilir rehberler (RLS öncesi, superuser)');

select is((select count(*)::int from jsonb_array_elements(get_vehicle_bundle('b-m-g-e1')->'guides') x
          where x->>'slug' like 'r-%'), 2, 'RLS atlanınca da taslak yok (service role/superuser)');

set local role anon;
select is((select count(*)::int from jsonb_array_elements(get_vehicle_bundle('b-m-g-e1')->'guides') x
          where x->>'slug' like 'r-%'), 2, 'taslak yok, r-fam tek kez');
select ok(not (get_vehicle_bundle('b-m-g-e1')->'guides') @> '[{"slug":"r-e2"}]', 'başka motorun rehberi yok');
select is((select count(*)::int from jsonb_array_elements(get_vehicle_bundle('b-m-g-e1')->'symptoms') s,
                jsonb_array_elements(s->'nodes') n
          where s->>'slug' = 's-rpc' and n->>'result_guide' is not null), 1, 'uygulanmayan result_guide null');
select is(get_vehicle_bundle('yok-boyle-motor'), null, 'bilinmeyen slug null');
select is(get_vehicle_bundle('b-m-g-e1')->'specs', '[]'::jsonb, 'boş dizi null değil');
select ok(jsonb_path_exists(get_catalog(),
  '$.brands[*].models[*].generations[*].engines[*] ? (@.slug == "b-m-g-e1")'), 'katalog');
select is(get_content_release(), (select coalesce(max(id),0) from content_release), 'release = max(id), boşsa 0');
select * from finish();
rollback;
