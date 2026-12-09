begin;
select plan(7);
set local role anon;
select is(jsonb_array_length(get_vehicle_bundle('renault-clio-5-15dci-100')->'guides'), 1, 'seed: 1 yayında rehber');
select is(jsonb_array_length(get_vehicle_bundle('renault-clio-5-15dci-100')->'categories'), 11, 'seed: 11 kategori');
select is(jsonb_array_length(get_vehicle_bundle('renault-clio-5-15dci-100')->'warning_lights'), 3, 'seed: 3 uyarı ışığı');
select is(get_content_release(), 1::bigint, 'seed: release 1');
select is_empty($$select n.id from diag_node n
  where not n.escalate and not exists (select 1 from diag_node c where c.parent_id = n.id)
    and coalesce(n.check_text,'') not ilike '%ustaya%'$$, 'her yaprak ya ustaya yönlendirir ya da escalate');
select ok((select what_to_do ilike '%hemen durun%' from warning_light where iso_code='lastik-basinci'),
  'lastik ışığı: belirgin inik lastikte hemen dur uyarısı');
select ok((select what_to_do not ilike '%sıfırla%' from warning_light where iso_code='lastik-basinci'),
  'lastik ışığı: araca özel sıfırlama adımı genel metinde yok');
select * from finish();
rollback;
