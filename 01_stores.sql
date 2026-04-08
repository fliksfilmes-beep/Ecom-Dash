-- ============================================================
-- 01_stores.sql
-- Tabela de lojas — fundação SaaS-ready
-- Mesmo com uma única loja agora, o store_id em todas as tabelas
-- facilita a transição para multi-tenant no futuro.
-- ============================================================

create table public.stores (
  id          uuid primary key default uuid_generate_v7(),
  name        text not null,
  slug        text unique not null,
  domain      text unique,                              -- domínio customizado (futuro SaaS)
  logo_url    text,
  description text,
  email       text not null,
  phone       text,
  currency    text not null default 'BRL',
  locale      text not null default 'pt-BR',
  timezone    text not null default 'America/Sao_Paulo',
  address     jsonb,                                     -- endereço da loja (CNPJ, etc)
  settings    jsonb not null default '{}'::jsonb,        -- configs gerais da loja
  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

comment on table public.stores is 'Lojas do sistema. Cada loja é um tenant isolado. Para single-tenant, haverá apenas 1 registro.';
comment on column public.stores.settings is 'Configurações gerais em JSON: checkout, SEO, notificações, etc.';
