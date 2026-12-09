-- ÖRNEK VERİ: yayından önce usta tarafından doğrulanacak.
-- Bu araca özel, doğrulanmamış sayısal değerler (yağ kapasitesi, lastik ölçüsü vb.) bilerek eklenmedi.

insert into public.category (slug, name, icon, sort) values
  ('motor-bakim',      'Motor ve Bakım',        'oil',     1),
  ('uyari-isiklari',   'Uyarı Işıkları',        'warning', 2),
  ('ekran-multimedya', 'Ekran ve Multimedya',   'screen',  3),
  ('lastik',           'Lastik',                'tire',    4),
  ('genel-bilgi',      'Genel Bilgiler',        'info',    5),
  ('ariza-tespiti',    'Arıza Tespiti',         'search',  6),
  ('ustaya-soyle',     'Ustaya Söylenecekler',  'wrench',  7);

insert into public.brand (slug, name, sort) values ('renault', 'Renault', 1);
insert into public.model (brand_id, slug, name, sort)
  select id, 'clio', 'Clio', 1 from public.brand where slug = 'renault';
insert into public.generation (model_id, slug, name, year_from, year_to, body_types)
  select id, 'clio-5', 'Clio 5', 2019, null, '{hatchback}' from public.model where slug = 'clio';
insert into public.engine_family (code, name, fuel) values ('K9K', '1.5 dCi', 'dizel');
insert into public.engine (generation_id, engine_family_id, slug, display_name, power_hp, transmission)
  select g.id, f.id, 'renault-clio-5-15dci-100', '1.5 dCi 100 hp', 100, 'manuel'
  from public.generation g, public.engine_family f where g.slug = 'clio-5' and f.code = 'K9K';

insert into public.tool (name, icon) values ('Temiz bez', 'cloth'), ('İş eldiveni', 'glove');

-- Yayındaki rehber: motor yağı seviye kontrolü (K9K ailesinin tamamına uygulanır)
insert into public.guide (slug, category_id, title, summary, difficulty, duration_min, diy_allowed, safety_notes, status)
select 'motor-yagi-seviye-kontrolu', c.id, 'Motor yağı seviye kontrolü',
  'Yağ çubuğuyla motor yağı seviyesini doğru şekilde ölçün.', 1, 10, true,
  'Motor sıcakken egzoz ve motor parçaları yakabilir. Motor kapalıyken bile radyatör fanı kendiliğinden çalışabilir; ellerinizi ve kıyafetinizi fandan uzak tutun.',
  'published'
from public.category c where c.slug = 'motor-bakim';

insert into public.guide_step (guide_id, step_no, title, body_md, warning)
select g.id, s.no, s.title, s.body, s.warning
from public.guide g, (values
  (1, 'Aracı hazırlayın', 'Aracı **düz bir zemine** park edin, el frenini çekin ve motoru kapatın.', null),
  (2, 'Bekleyin', 'Yağın karterde toplanması için motoru kapattıktan sonra **en az 5–10 dakika** bekleyin.', 'Motor sıcaksa parçalara dokunmayın.'),
  (3, 'Yağ çubuğunu çıkarın', 'Kaputu açın. Genellikle sarı ya da turuncu tutamaklı yağ çubuğunu çekip çıkarın ve ucunu temiz bir bezle silin.', null),
  (4, 'Ölçün', 'Çubuğu sonuna kadar yerine itin, tekrar çıkarın. Yağ izi **MIN ile MAX işaretleri arasında** olmalıdır.', null),
  (5, 'Sonucu değerlendirin', 'Seviye MIN''e yakın ya da altındaysa araç kılavuzunda belirtilen özellikteki yağdan **az miktarda** ekleyip tekrar ölçün. MAX''ın üzerine çıkmayın. Seviye sık sık düşüyorsa ustaya gösterin.', 'Fazla yağ da motora zarar verir.')
) as s(no, title, body, warning)
where g.slug = 'motor-yagi-seviye-kontrolu';

insert into public.guide_tool (guide_id, tool_id)
select g.id, t.id from public.guide g, public.tool t
where g.slug = 'motor-yagi-seviye-kontrolu' and t.name in ('Temiz bez', 'İş eldiveni');

-- Taslak rehber: yayında görünmemeli
insert into public.guide (slug, category_id, title, summary, difficulty, duration_min, diy_allowed, status)
select 'motor-yagi-degisimi', c.id, 'Motor yağı değişimi', 'Taslak — içerik hazırlanıyor.', 3, 60, false, 'draft'
from public.category c where c.slug = 'motor-bakim';

insert into public.guide_applicability (guide_id, scope, scope_id)
select g.id, 'engine_family', f.id from public.guide g, public.engine_family f
where g.slug in ('motor-yagi-seviye-kontrolu', 'motor-yagi-degisimi') and f.code = 'K9K';

-- Uyarı ışıkları (iso_code alanında şimdilik iç kodlar kullanılıyor)
insert into public.warning_light (iso_code, name, color, severity, meaning, what_to_do, can_drive) values
  ('yag-basinci', 'Yağ basıncı uyarısı', 'kirmizi', 3,
   'Motor yağ basıncı düşük. Motor yeterince yağlanmıyor olabilir.',
   'Güvenli bir yerde hemen durun ve motoru kapatın. Yağ seviyesini kontrol edin. Seviye normalse motoru çalıştırmayın, aracı çekici ile servise götürün.',
   false),
  ('motor-ariza', 'Motor arıza lambası', 'sari', 2,
   'Motor yönetim sistemi bir arıza kaydetti.',
   'Aracı sakin sürün ve en kısa sürede arıza kodunu okutun. Lamba yanıp sönüyorsa hızınızı düşürün ve hemen servise gidin.',
   true),
  ('lastik-basinci', 'Lastik basıncı uyarısı', 'sari', 2,
   'Bir ya da daha fazla lastiğin basıncı düşük.',
   'Lastiklerden biri gözle görülür şekilde inikse ya da hızla hava kaybediyorsa güvenli bir yerde hemen durun ve stepne veya tamir kitini kullanın. Değilse ilk fırsatta lastik basınçlarını soğukken ölçün ve sürücü kapısı kenarındaki etikette yazan değere getirin.',
   true);

-- Belirti ve arıza tespit akışı
insert into public.symptom (slug, title, category_id)
select 'yag-uyari-isigi-yandi', 'Yağ uyarı ışığı yandı', id from public.category where slug = 'ariza-tespiti';

insert into public.diag_node (symptom_id, sort, question)
select id, 0, 'Işık kırmızı mı ve motor çalışırken sürekli yanıyor mu?'
from public.symptom where slug = 'yag-uyari-isigi-yandi';

insert into public.diag_node (symptom_id, parent_id, sort, answer_label, check_text, result_guide_id, escalate)
select s.id, n.id, x.sort, x.answer, x.check_text,
       case when x.guide is null then null else (select id from public.guide where slug = x.guide) end, x.escalate
from public.symptom s
join public.diag_node n on n.symptom_id = s.id and n.parent_id is null
cross join (values
  (0, 'Evet', 'Aracı güvenli bir yerde hemen durdurun ve motoru kapatın. Motoru tekrar çalıştırmayın.', null, true),
  (1, 'Hayır, kısa süre yanıp söndü', 'Motor soğuduktan sonra yağ seviyesini kontrol edin. Seviye normalse ya da ışık tekrar yanarsa aracı kullanmadan ustaya gösterin.', 'motor-yagi-seviye-kontrolu', false)
) as x(sort, answer, check_text, guide, escalate)
where s.slug = 'yag-uyari-isigi-yandi';

insert into public.handover_item (symptom_id, label, hint, sort)
select s.id, x.label, x.hint, x.sort from public.symptom s, (values
  (0, 'Işık ne zaman yandı?', 'İlk çalıştırmada mı, motor ısınınca mı, virajda ya da frende mi?'),
  (1, 'Son yağ değişimi ne zaman yapıldı?', 'Tarih ve kaç km önce yapıldığı'),
  (2, 'Işık yanarken motordan ses geldi mi?', 'Tıkırtı, vuruntu ya da farklı bir ses')
) as x(sort, label, hint)
where s.slug = 'yag-uyari-isigi-yandi';

insert into public.content_release (note) values ('İlk örnek içerik');
