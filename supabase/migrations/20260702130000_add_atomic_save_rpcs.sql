-- Reliability fix: saveAll() in school_provider.dart persisted templates by
-- deleting every template for the school and re-inserting them one HTTP call
-- at a time (~2N+1 sequential round trips from a classroom browser). Each
-- statement committed separately, so a dropped connection mid-save lost the
-- teacher's entire template library, template IDs churned on every save
-- (nulling active_timeline.template_id and the weekly_schedules day pointers
-- via their SET NULL FKs mid-save), and the 20s display poll could read the
-- half-saved state. custom_themes had the same delete-then-reinsert pattern.
--
-- These RPCs do the whole save in one transaction: upsert by id (existing
-- templates/themes keep their ids), replace tasks, prune rows absent from the
-- payload. SECURITY INVOKER so all statements run under the caller's RLS
-- policies; the user_can_edit_school guard up front just turns RLS's silent
-- filtering into a clear error.

create or replace function public.save_school_templates(
  p_school_id uuid,
  p_templates jsonb
)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $function$
declare
  v_template jsonb;
  v_client_id text;
  v_id uuid;
  v_keep uuid[] := '{}';
  v_id_map jsonb := '{}'::jsonb;
  v_position int := 0;
begin
  if p_templates is null or jsonb_typeof(p_templates) <> 'array' then
    raise exception 'p_templates must be a JSON array';
  end if;

  if not private.user_can_edit_school(p_school_id) then
    raise exception 'Not allowed to edit this classroom';
  end if;

  for v_template in select * from jsonb_array_elements(p_templates) loop
    v_client_id := v_template->>'id';
    v_id := case
      when v_client_id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
        then v_client_id::uuid
      else null
    end;

    if v_id is not null then
      update templates set
        name = coalesce(v_template->>'name', 'Untitled'),
        start_time = coalesce(v_template->>'start_time', '08:00'),
        end_time = coalesce(v_template->>'end_time', '10:30'),
        position = v_position,
        settings_json = v_template->'settings_json',
        current_theme = v_template->>'current_theme',
        end_card_json = v_template->'end_card_json'
      where id = v_id and school_id = p_school_id;
      -- Unknown id (or an id belonging to another school): treat as new.
      if not found then
        v_id := null;
      end if;
    end if;

    if v_id is null then
      insert into templates
        (school_id, name, start_time, end_time, position,
         settings_json, current_theme, end_card_json)
      values
        (p_school_id,
         coalesce(v_template->>'name', 'Untitled'),
         coalesce(v_template->>'start_time', '08:00'),
         coalesce(v_template->>'end_time', '10:30'),
         v_position,
         v_template->'settings_json',
         v_template->>'current_theme',
         v_template->'end_card_json')
      returning id into v_id;
      v_id_map := v_id_map || jsonb_build_object(v_client_id, v_id::text);
    end if;

    v_keep := v_keep || v_id;
    v_position := v_position + 1;

    -- Tasks have no cross-table references; wholesale replace is fine.
    delete from tasks where template_id = v_id;
    insert into tasks
      (template_id, sort_order, type, content, duration, image_url, icon,
       width, height, break_after, transition_scale)
    select
      v_id,
      t.ord - 1,
      coalesce(t.task->>'type', 'text'),
      coalesce(t.task->>'content', 'New Task'),
      coalesce((t.task->>'duration')::int, 30),
      t.task->>'image_url',
      t.task->>'icon',
      coalesce((t.task->>'width')::int, 200),
      coalesce((t.task->>'height')::int, 160),
      coalesce((t.task->>'break_after')::boolean, false),
      coalesce((t.task->>'transition_scale')::float8, 1.0)
    from jsonb_array_elements(coalesce(v_template->'tasks', '[]'::jsonb))
      with ordinality as t(task, ord);
  end loop;

  delete from templates
  where school_id = p_school_id
    and not (id = any(v_keep));

  return v_id_map;
end;
$function$;

revoke execute on function public.save_school_templates(uuid, jsonb) from public;
grant execute on function public.save_school_templates(uuid, jsonb) to authenticated;

create or replace function public.save_custom_themes(
  p_school_id uuid,
  p_themes jsonb
)
returns void
language plpgsql
security invoker
set search_path = public
as $function$
declare
  v_theme jsonb;
  v_id uuid;
  v_keep uuid[] := '{}';
begin
  if p_themes is null or jsonb_typeof(p_themes) <> 'array' then
    raise exception 'p_themes must be a JSON array';
  end if;

  if not private.user_can_edit_school(p_school_id) then
    raise exception 'Not allowed to edit this classroom';
  end if;

  for v_theme in select * from jsonb_array_elements(p_themes) loop
    -- Theme ids are client-generated UUIDs (theme_editor_modal.dart).
    v_id := (v_theme->>'id')::uuid;

    update custom_themes set
      name = coalesce(v_theme->>'name', 'Custom Theme'),
      card_bg = v_theme->>'card_bg',
      card_border = v_theme->>'card_border',
      card_border_width = v_theme->>'card_border_width',
      page_bg = v_theme->>'page_bg',
      page_gradient = v_theme->>'page_gradient',
      font_family = v_theme->>'font_family',
      dot_completed = v_theme->>'dot_completed',
      dot_current = v_theme->>'dot_current',
      dot_upcoming = v_theme->>'dot_upcoming',
      emoji = v_theme->>'emoji'
    where id = v_id and school_id = p_school_id;

    if not found then
      insert into custom_themes
        (id, school_id, name, card_bg, card_border, card_border_width,
         page_bg, page_gradient, font_family,
         dot_completed, dot_current, dot_upcoming, emoji)
      values
        (v_id, p_school_id,
         coalesce(v_theme->>'name', 'Custom Theme'),
         v_theme->>'card_bg',
         v_theme->>'card_border',
         v_theme->>'card_border_width',
         v_theme->>'page_bg',
         v_theme->>'page_gradient',
         v_theme->>'font_family',
         v_theme->>'dot_completed',
         v_theme->>'dot_current',
         v_theme->>'dot_upcoming',
         v_theme->>'emoji');
    end if;

    v_keep := v_keep || v_id;
  end loop;

  delete from custom_themes
  where school_id = p_school_id
    and not (id = any(v_keep));
end;
$function$;

revoke execute on function public.save_custom_themes(uuid, jsonb) from public;
grant execute on function public.save_custom_themes(uuid, jsonb) to authenticated;
