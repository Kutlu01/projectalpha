begin;
select plan(4);
set local role anon;
select is(jsonb_array_length(get_vehicle_bundle('renault-clio-5-15dci-100')->'guides'), 1, 'seed: 1 yayında rehber');
select is(jsonb_array_length(get_vehicle_bundle('renault-clio-5-15dci-100')->'categories'), 7, 'seed: 7 kategori');
select is(jsonb_array_length(get_vehicle_bundle('renault-clio-5-15dci-100')->'warning_lights'), 3, 'seed: 3 uyarı ışığı');
select is(get_content_release(), 1::bigint, 'seed: release 1');
select * from finish();
rollback;
