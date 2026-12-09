-- İçerik okuma RPC'leri. Hepsi security invoker: çağıranın RLS kuralları uygulanır,
-- böylece anon istemci taslak rehberleri hiçbir yoldan göremez.

-- Bir motora uygulanan rehber kimlikleri (all + marka/model/nesil/motor ailesi/motor kapsamları).
create or replace function public.applicable_guide_ids(p_engine_id bigint)
returns setof bigint language sql stable security invoker set search_path = public as $$
  with v as (
    select e.id as engine_id, e.engine_family_id, g.id as generation_id, m.id as model_id, m.brand_id
    from engine e join generation g on g.id = e.generation_id join model m on m.id = g.model_id
    where e.id = p_engine_id
  )
  select distinct a.guide_id
  from guide_applicability a, v
  where a.scope = 'all'
     or (a.scope = 'engine'        and a.scope_id = v.engine_id)
     or (a.scope = 'engine_family' and a.scope_id = v.engine_family_id)
     or (a.scope = 'generation'    and a.scope_id = v.generation_id)
     or (a.scope = 'model'         and a.scope_id = v.model_id)
     or (a.scope = 'brand'         and a.scope_id = v.brand_id)
$$;

create or replace function public.get_content_release()
returns bigint language sql stable security invoker set search_path = public as $$
  select coalesce(max(id), 0) from content_release
$$;

create or replace function public.get_catalog()
returns jsonb language sql stable security invoker set search_path = public as $$
  select jsonb_build_object(
    'release', get_content_release(),
    'brands', coalesce((
      select jsonb_agg(jsonb_build_object(
        'slug', b.slug, 'name', b.name,
        'models', coalesce((
          select jsonb_agg(jsonb_build_object(
            'slug', m.slug, 'name', m.name,
            'generations', coalesce((
              select jsonb_agg(jsonb_build_object(
                'slug', g.slug, 'name', g.name, 'year_from', g.year_from, 'year_to', g.year_to,
                'engines', coalesce((
                  select jsonb_agg(jsonb_build_object(
                    'slug', e.slug, 'display_name', e.display_name, 'power_hp', e.power_hp,
                    'transmission', e.transmission, 'fuel', f.fuel) order by e.display_name)
                  from engine e join engine_family f on f.id = e.engine_family_id
                  where e.generation_id = g.id), '[]'::jsonb)
              ) order by g.year_from desc, g.name)
              from generation g where g.model_id = m.id), '[]'::jsonb)
          ) order by m.sort, m.name)
          from model m where m.brand_id = b.id), '[]'::jsonb)
      ) order by b.sort, b.name)
      from brand b), '[]'::jsonb)
  )
$$;

create or replace function public.get_vehicle_bundle(p_engine_slug text)
returns jsonb language sql stable security invoker set search_path = public as $$
  with v as (
    select e.*, f.code as family_code, f.fuel, g.name as gen_name, g.year_from, g.year_to,
           g.id as gen_id, m.id as model_id, m.name as model_name, b.id as brand_id, b.name as brand_name
    from engine e
    join engine_family f on f.id = e.engine_family_id
    join generation g on g.id = e.generation_id
    join model m on m.id = g.model_id
    join brand b on b.id = m.brand_id
    where e.slug = p_engine_slug
  ),
  -- Yalnızca yayındaki rehberler. RLS de aynı süzmeyi yapar; açık filtre, RLS'i atlayan
  -- çağıranlarda (service role, SQL editörü) taslak sızmasını önleyen ikinci korumadır.
  ag as (
    select gd.* from guide gd, v
    where gd.status = 'published' and gd.id in (select applicable_guide_ids(v.id))
  ),
  media_json as (
    select id, jsonb_build_object('kind', kind, 'path', path, 'alt_text', alt_text) as j from media
  )
  select jsonb_build_object(
    'release', get_content_release(),
    'vehicle', jsonb_build_object(
      'brand', v.brand_name, 'model', v.model_name, 'generation', v.gen_name,
      'year_from', v.year_from, 'year_to', v.year_to,
      'engine', jsonb_build_object(
        'slug', v.slug, 'display_name', v.display_name, 'power_hp', v.power_hp,
        'transmission', v.transmission, 'fuel', v.fuel, 'family_code', v.family_code)),
    'categories', coalesce((
      select jsonb_agg(jsonb_build_object('slug', c.slug, 'name', c.name, 'icon', c.icon, 'sort', c.sort)
             order by c.sort) from category c), '[]'::jsonb),
    'specs', coalesce((
      select jsonb_agg(jsonb_build_object('key', s.key, 'value', s.value, 'unit', s.unit) order by s.key)
      from spec s where s.engine_id = v.id), '[]'::jsonb),
    'guides', coalesce((
      select jsonb_agg(jsonb_build_object(
        'slug', ag.slug, 'category', c.slug, 'title', ag.title, 'summary', ag.summary,
        'difficulty', ag.difficulty, 'duration_min', ag.duration_min, 'diy_allowed', ag.diy_allowed,
        'safety_notes', ag.safety_notes, 'version', ag.version,
        'steps', coalesce((
          select jsonb_agg(jsonb_build_object(
            'step_no', st.step_no, 'title', st.title, 'body_md', st.body_md, 'warning', st.warning,
            'media', (select mj.j from media_json mj where mj.id = st.media_id)) order by st.step_no)
          from guide_step st where st.guide_id = ag.id), '[]'::jsonb),
        'tools', coalesce((
          select jsonb_agg(jsonb_build_object('name', t.name, 'icon', t.icon, 'note', gt.note) order by t.name)
          from guide_tool gt join tool t on t.id = gt.tool_id where gt.guide_id = ag.id), '[]'::jsonb),
        'parts', coalesce((
          select jsonb_agg(jsonb_build_object('part_type', p.part_type, 'spec', p.spec, 'quantity', p.quantity)
                 order by p.id)
          from guide_part p where p.guide_id = ag.id), '[]'::jsonb)
      ) order by c.sort, ag.difficulty, ag.title)
      from ag join category c on c.id = ag.category_id), '[]'::jsonb),
    'warning_lights', coalesce((
      select jsonb_agg(jsonb_build_object(
        'iso_code', w.iso_code, 'name', w.name, 'color', w.color, 'severity', w.severity,
        'meaning', w.meaning, 'what_to_do', w.what_to_do, 'can_drive', w.can_drive,
        'media', (select mj.j from media_json mj where mj.id = w.svg_media_id),
        'notes', coalesce((
          select jsonb_agg(wv.note order by wv.id) from warning_light_variant wv
          where wv.warning_light_id = w.id and (
               (wv.scope = 'engine'        and wv.scope_id = v.id)
            or (wv.scope = 'engine_family' and wv.scope_id = v.engine_family_id)
            or (wv.scope = 'generation'    and wv.scope_id = v.gen_id)
            or (wv.scope = 'model'         and wv.scope_id = v.model_id)
            or (wv.scope = 'brand'         and wv.scope_id = v.brand_id))), '[]'::jsonb)
      ) order by w.severity desc, w.name)
      from warning_light w), '[]'::jsonb),
    'symptoms', coalesce((
      select jsonb_agg(jsonb_build_object(
        'slug', sy.slug, 'title', sy.title, 'category', c.slug,
        'nodes', coalesce((
          select jsonb_agg(jsonb_build_object(
            'id', n.id, 'parent_id', n.parent_id, 'sort', n.sort, 'question', n.question,
            'answer_label', n.answer_label, 'check_text', n.check_text,
            'result_guide', (select ag.slug from ag where ag.id = n.result_guide_id),
            'escalate', n.escalate) order by n.parent_id nulls first, n.sort, n.id)
          from diag_node n where n.symptom_id = sy.id), '[]'::jsonb),
        'handover', coalesce((
          select jsonb_agg(jsonb_build_object('label', h.label, 'hint', h.hint) order by h.sort, h.id)
          from handover_item h where h.symptom_id = sy.id), '[]'::jsonb)
      ) order by sy.title)
      from symptom sy join category c on c.id = sy.category_id), '[]'::jsonb)
  )
  from v
$$;

grant execute on function public.applicable_guide_ids(bigint), public.get_content_release(),
  public.get_catalog(), public.get_vehicle_bundle(text) to anon, authenticated;
