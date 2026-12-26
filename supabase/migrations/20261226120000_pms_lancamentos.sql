-- Lançamentos de cada apto (extrato da conta no TOTVS), enviados pelo script do PMS.
-- Gestores veem tudo; o hóspede vê o consumo do próprio apto pela função guest_lancamentos. Nomes de hóspedes não são guardados.
create table if not exists public.pms_lancamentos (
  id text primary key,                 -- billingAccountItemId do TOTVS
  uh text not null,
  reservation_code text,
  reservation_item_code text,
  data timestamptz,
  item text not null default '',
  quantidade text,
  categoria text,
  tipo text,
  tipo_id integer,
  valor numeric(12,2) not null default 0,
  estornado boolean not null default false,
  diaria boolean not null default false,
  produto boolean not null default false,
  origem text,
  conta_tipo text,
  titular boolean not null default false,
  lancado_por text,
  lancado_em timestamptz,
  atualizado_em timestamptz not null default now()
);
create index if not exists pms_lancamentos_uh_idx on public.pms_lancamentos (uh);
alter table public.pms_lancamentos enable row level security;
drop policy if exists "Gestores veem os lançamentos" on public.pms_lancamentos;
create policy "Gestores veem os lançamentos" on public.pms_lancamentos for select
  using (public.has_role(auth.uid(), 'gestor'::app_role));

create table if not exists public.pms_lancamentos_sync (
  id integer primary key default 1 check (id = 1),
  sincronizado_em timestamptz not null default now(),
  quartos integer not null default 0,
  itens integer not null default 0
);
alter table public.pms_lancamentos_sync enable row level security;
drop policy if exists "Gestores veem a sync dos lançamentos" on public.pms_lancamentos_sync;
create policy "Gestores veem a sync dos lançamentos" on public.pms_lancamentos_sync for select
  using (public.has_role(auth.uid(), 'gestor'::app_role));

-- p_quartos: [{uh, reservation_code, reservation_item_code, itens:[{id, data, item, ...}]}]
-- p_completo: true quando todos os aptos foram lidos (aí apaga quem não veio = já saiu)
create or replace function public.pms_salvar_lancamentos(p_chave text, p_quartos jsonb, p_completo boolean default false)
returns integer
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  q jsonb;
  i jsonb;
  n integer := 0;
  nq integer := 0;
  uhs text[] := '{}';
begin
  if not exists (select 1 from public.pms_chave where hash = encode(extensions.digest(coalesce(p_chave, ''), 'sha256'), 'hex')) then
    raise exception 'Chave inválida';
  end if;
  for q in select * from jsonb_array_elements(coalesce(p_quartos, '[]'::jsonb)) loop
    nq := nq + 1;
    uhs := uhs || (q ->> 'uh');
    -- o extrato do apto vem inteiro: troca tudo o que havia dele
    delete from public.pms_lancamentos where uh = q ->> 'uh';
    for i in select * from jsonb_array_elements(coalesce(q -> 'itens', '[]'::jsonb)) loop
      insert into public.pms_lancamentos (
        id, uh, reservation_code, reservation_item_code, data, item, quantidade, categoria, tipo, tipo_id, valor,
        estornado, diaria, produto, origem, conta_tipo, titular, lancado_por, lancado_em, atualizado_em)
      values (
        i ->> 'id', q ->> 'uh', q ->> 'reservation_code', q ->> 'reservation_item_code',
        nullif(i ->> 'data', '')::timestamptz, coalesce(i ->> 'item', ''), i ->> 'quantidade', i ->> 'categoria', i ->> 'tipo',
        nullif(i ->> 'tipo_id', '')::int, coalesce(nullif(i ->> 'valor', '')::numeric, 0),
        coalesce((i ->> 'estornado')::boolean, false), coalesce((i ->> 'diaria')::boolean, false),
        coalesce((i ->> 'produto')::boolean, false), i ->> 'origem', i ->> 'conta_tipo',
        coalesce((i ->> 'titular')::boolean, false), i ->> 'lancado_por',
        nullif(i ->> 'lancado_em', '')::timestamptz, now())
      on conflict (id) do update set
        uh = excluded.uh, reservation_code = excluded.reservation_code,
        reservation_item_code = excluded.reservation_item_code, data = excluded.data, item = excluded.item,
        quantidade = excluded.quantidade,
        categoria = excluded.categoria, tipo = excluded.tipo, tipo_id = excluded.tipo_id, valor = excluded.valor,
        estornado = excluded.estornado, diaria = excluded.diaria, produto = excluded.produto,
        origem = excluded.origem, conta_tipo = excluded.conta_tipo, titular = excluded.titular,
        lancado_por = excluded.lancado_por, lancado_em = excluded.lancado_em, atualizado_em = now();
      n := n + 1;
    end loop;
  end loop;
  if p_completo and nq > 0 then
    delete from public.pms_lancamentos where not (uh = any(uhs));
  end if;
  insert into public.pms_lancamentos_sync (id, sincronizado_em, quartos, itens)
  values (1, now(), nq, n)
  on conflict (id) do update set sincronizado_em = now(), quartos = excluded.quartos, itens = excluded.itens;
  return n;
end;
$$;
revoke all on function public.pms_salvar_lancamentos(text, jsonb, boolean) from public;
grant execute on function public.pms_salvar_lancamentos(text, jsonb, boolean) to anon, authenticated;

-- Consumo detalhado para o hóspede: só o do próprio apto e da própria reserva.
-- Não mostra diárias, pagamentos/créditos nem lançamentos estornados.
create or replace function public.guest_lancamentos(p_guest_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  st record;
  achou boolean := false;
  v_itens jsonb;
  v_total numeric;
  v_sync timestamptz;
begin
  for st in
    select s.reservation_code, s.uh
    from public.guests g
    join public.pms_stays s on g.pms_stay_key = s.reservation_code || '|' || s.uh
    where g.id = p_guest_id
    limit 1
  loop
    achou := true;
  end loop;
  if not achou then
    return jsonb_build_object('available', false);
  end if;

  with meus as (
    select l.* from public.pms_lancamentos l
    where public.normalizar_uh(l.uh) = public.normalizar_uh(st.uh)
      and (
        l.reservation_item_code is null and l.reservation_code is null
        or upper(split_part(coalesce(l.reservation_item_code, l.reservation_code), '-', 1)) = upper(split_part(st.reservation_code, '-', 1))
        or upper(split_part(coalesce(l.reservation_code, ''), '-', 1)) = upper(split_part(st.reservation_code, '-', 1))
      )
      and not l.estornado
      and not l.diaria
      -- no TOTVS o consumo é "Débito" com valor negativo; desconto é "Débito" positivo (entra abatendo)
      -- créditos/pagamentos e estornos ficam de fora
      and l.tipo ilike 'd_bito'
      and (l.valor < 0 or l.item ilike '%desconto%')
  )
  select
    coalesce(jsonb_agg(jsonb_build_object(
      'data', m.data, 'item', m.item, 'quantidade', m.quantidade, 'valor', -m.valor,
      'origem', m.origem, 'categoria', m.categoria
    ) order by m.data desc nulls last), '[]'::jsonb),
    coalesce(sum(-m.valor), 0)
  into v_itens, v_total
  from meus m;

  select sincronizado_em into v_sync from public.pms_lancamentos_sync where id = 1;

  return jsonb_build_object(
    'available', v_sync is not null,
    'synced_at', v_sync,
    'total', v_total,
    'itens', v_itens
  );
end;
$$;
revoke all on function public.guest_lancamentos(uuid) from public;
grant execute on function public.guest_lancamentos(uuid) to anon, authenticated;
