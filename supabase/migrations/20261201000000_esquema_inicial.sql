-- Esquema do backend no Supabase (issue #60): substitui as colecoes do
-- Firestore (`trechos`, `relatos`, `presenca`) e as `firestore.rules`.
--
-- As regras de acesso viraram politicas de RLS e os horarios passaram a ser
-- definidos pelo servidor em triggers (no Firestore as regras conferiam
-- `criadoEm == request.time`; aqui o banco simplesmente ignora o que o
-- cliente mandar e grava `now()`).
--
-- O login continua anonimo: o usuario anonimo do Supabase Auth tem papel
-- `authenticated` e um `auth.uid()` proprio, igual ao Auth anonimo do Firebase.

-- ---------------------------------------------------------------------------
-- Formato canonico do trechoId.
--
-- O texto abaixo e IDENTICO ao de:
--   app      -> lib/geo/trecho_id.dart      (TrechoId.padraoRegex)
--   pipeline -> tools/pipeline/trechos.py   (PADRAO_TRECHO_ID)
-- O teste de contrato em tools/pipeline/test_pipeline.py le os tres arquivos e
-- falha se qualquer um divergir.
-- ---------------------------------------------------------------------------
create or replace function public.trecho_id_valido(id text)
returns boolean
language sql
immutable
as $$
  select id ~ '^(gers:([0-9a-f]{32}|[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})(@[0-9.]+:[0-9.]+)?|gh:[0-9a-z]{6,9})$';
$$;

-- ---------------------------------------------------------------------------
-- trechos: base viaria (Overture Maps / ids GERS).
--
-- Quem escreve e a pipeline (tools/pipeline) com a chave de servico, que
-- ignora o RLS. O cliente so le: geometria e nome da via nao podem ser
-- forjados por um usuario.
-- ---------------------------------------------------------------------------
create table public.trechos (
  id                text primary key check (public.trecho_id_valido(id)),
  via               text,
  classe            text,
  municipio         text,
  uf                text,
  -- lista de vertices [[lat, lng], ...], na ordem da via
  geometria         jsonb not null default '[]'::jsonb,
  centroide_lat     double precision not null,
  centroide_lng     double precision not null,
  -- geohash de precisao 6: indice da consulta por proximidade
  geohash_consulta  text not null,
  release           text,
  atualizado_em     timestamptz
);

create index trechos_geohash_consulta_idx on public.trechos (geohash_consulta);

alter table public.trechos enable row level security;

create policy "trechos: qualquer um le"
  on public.trechos for select
  to anon, authenticated
  using (true);

-- ---------------------------------------------------------------------------
-- relatos: a unica tabela de dados em que o cliente escreve.
-- ---------------------------------------------------------------------------
create table public.relatos (
  id                uuid primary key default gen_random_uuid(),
  uid               uuid not null default auth.uid(),
  trecho_id         text not null check (public.trecho_id_valido(trecho_id)),
  tipo              text not null check (tipo in ('vaga', 'lotado', 'saindo')),
  lat               double precision not null check (lat between -90 and 90),
  lng               double precision not null check (lng between -180 and 180),
  -- geohash de precisao 9 (~5 m) do ponto relatado
  geohash           text not null,
  -- geohash de precisao 6: indice da consulta por proximidade
  geohash_consulta  text not null,
  precisao_m        double precision,
  -- issue #58: opcional; quando vem, inteiro nao-negativo
  quantidade_vagas  integer check (quantidade_vagas is null or quantidade_vagas >= 0),
  criado_em         timestamptz not null default now(),
  -- validade de 20 min (validadeRelatoPadrao no app)
  expira_em         timestamptz not null default now() + interval '20 minutes'
);

-- consulta do mapa: celulas da cobertura + janela de validade, mais recente
-- primeiro (equivale ao indice composto do `firestore.indexes.json`)
create index relatos_consulta_idx
  on public.relatos (geohash_consulta, criado_em desc);
create index relatos_expira_em_idx on public.relatos (expira_em);

-- o horario e sempre o do servidor, qualquer que seja o enviado pelo cliente
create or replace function public.relatos_horario_do_servidor()
returns trigger
language plpgsql
as $$
begin
  new.criado_em := now();
  new.expira_em := now() + interval '20 minutes';
  return new;
end;
$$;

create trigger relatos_horario_do_servidor
  before insert on public.relatos
  for each row execute function public.relatos_horario_do_servidor();

alter table public.relatos enable row level security;

create policy "relatos: usuario logado le"
  on public.relatos for select
  to authenticated
  using (true);

create policy "relatos: usuario cria so em nome proprio"
  on public.relatos for insert
  to authenticated
  with check (uid = auth.uid());

-- sem politica de update/delete: relato nao se edita nem se apaga pelo app

-- ---------------------------------------------------------------------------
-- presencas: onde cada usuario esta agora (issue #50).
-- ---------------------------------------------------------------------------
create table public.presencas (
  uid               uuid primary key default auth.uid(),
  lat               double precision not null check (lat between -90 and 90),
  lng               double precision not null check (lng between -180 and 180),
  -- geohash de precisao 5 (precisaoGeohashPresenca no app)
  geohash_consulta  text not null,
  atualizado_em     timestamptz not null default now()
);

create index presencas_geohash_consulta_idx
  on public.presencas (geohash_consulta);

create or replace function public.presencas_horario_do_servidor()
returns trigger
language plpgsql
as $$
begin
  new.atualizado_em := now();
  return new;
end;
$$;

create trigger presencas_horario_do_servidor
  before insert or update on public.presencas
  for each row execute function public.presencas_horario_do_servidor();

alter table public.presencas enable row level security;

create policy "presencas: usuario logado le"
  on public.presencas for select
  to authenticated
  using (true);

create policy "presencas: usuario grava so a propria"
  on public.presencas for insert
  to authenticated
  with check (uid = auth.uid());

create policy "presencas: usuario atualiza so a propria"
  on public.presencas for update
  to authenticated
  using (uid = auth.uid())
  with check (uid = auth.uid());

create policy "presencas: usuario apaga so a propria"
  on public.presencas for delete
  to authenticated
  using (uid = auth.uid());

-- ---------------------------------------------------------------------------
-- Acesso da API (PostgREST) as tabelas. Explicito porque projeto novo pode
-- vir sem o "grant automatico" para tabelas novas; o que cada usuario pode
-- ver ou gravar continua decidido pelas politicas de RLS acima.
-- ---------------------------------------------------------------------------
grant usage on schema public to anon, authenticated;
grant select on public.trechos to anon, authenticated;
grant select, insert on public.relatos to authenticated;
grant select, insert, update, delete on public.presencas to authenticated;

-- ---------------------------------------------------------------------------
-- Tempo real: o mapa assina relatos e presencas (o RLS vale tambem aqui).
-- ---------------------------------------------------------------------------
alter publication supabase_realtime add table public.relatos, public.presencas;

-- ---------------------------------------------------------------------------
-- Limpeza (substitui a politica de TTL do Firestore): a cada 5 min apaga
-- relato vencido e presenca parada ha mais de 10 min (ttlPresencaPadrao).
-- A consulta do app ja ignora o que venceu; isto so evita a tabela crescer.
-- ---------------------------------------------------------------------------
create extension if not exists pg_cron;

select cron.schedule(
  'limpar-relatos-e-presencas',
  '*/5 * * * *',
  $$
    delete from public.relatos where expira_em < now() - interval '1 hour';
    delete from public.presencas where atualizado_em < now() - interval '10 minutes';
  $$
);
