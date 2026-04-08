-- ============================================================
-- 02_profiles_addresses.sql
-- Perfis de usuário e endereços
-- ============================================================

create table public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  store_id    uuid not null references public.stores(id) on delete cascade,
  full_name   text,
  phone       text,
  cpf         text,
  avatar_url  text,
  is_active   boolean not null default true,
  metadata    jsonb not null default '{}'::jsonb,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),

  constraint profiles_cpf_unique unique (store_id, cpf)
);

comment on table public.profiles is 'Perfil estendido do usuário. PK é o mesmo ID do auth.users.';
comment on column public.profiles.cpf is 'CPF do cliente — único por loja.';
comment on column public.profiles.metadata is 'Dados extras flexíveis (data de nascimento, preferências, etc).';

-- ============================================================

create table public.addresses (
  id              uuid primary key default uuid_generate_v7(),
  profile_id      uuid not null references public.profiles(id) on delete cascade,
  store_id        uuid not null references public.stores(id) on delete cascade,
  label           text,                                    -- "Casa", "Trabalho"
  type            text not null default 'shipping'
                    check (type in ('shipping', 'billing', 'both')),
  recipient_name  text,
  street          text not null,
  number          text,
  complement      text,
  neighborhood    text,
  city            text not null,
  state           text not null,
  postal_code     text not null,
  country_code    text not null default 'BR',
  is_default      boolean not null default false,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

comment on table public.addresses is 'Endereços de entrega e cobrança dos clientes.';
