-- One-time setup for editing the site from the admin screen.
-- Supabase dashboard -> SQL Editor -> paste all of this -> Run. Safe to run again.

-- One row holds everything the admin screen edits (certifications keep their own table).
create table if not exists public.site_content (
  id         integer primary key default 1 check (id = 1),
  data       jsonb not null,
  updated_at timestamptz not null default now()
);

-- Visitors can read it. Nobody can write to it directly.
alter table public.site_content enable row level security;
drop policy if exists "Anyone can read site content" on public.site_content;
create policy "Anyone can read site content" on public.site_content for select to anon, authenticated using (true);
revoke all on public.site_content from anon, authenticated;
grant select on public.site_content to anon, authenticated;

-- The only way to save. The password is checked by the sign-in function the site already uses.
create or replace function public.admin_save_content(p_password text, p_data jsonb)
returns timestamptz
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  saved_at timestamptz := now();
begin
  if public.create_admin_session(p_password) is null then
    raise exception 'Wrong admin password';
  end if;
  if p_data is null or jsonb_typeof(p_data) <> 'object' or length(p_data::text) > 2000000 then
    raise exception 'Content is missing or too large';
  end if;
  insert into public.site_content (id, data, updated_at) values (1, p_data, saved_at)
  on conflict (id) do update set data = excluded.data, updated_at = excluded.updated_at;
  return saved_at;
end;
$$;
revoke all on function public.admin_save_content(text, jsonb) from public;
grant execute on function public.admin_save_content(text, jsonb) to anon, authenticated;

notify pgrst, 'reload schema';
