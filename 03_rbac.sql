-- ============================================================
-- 03_rbac.sql
-- Role-Based Access Control (RBAC)
-- Inspirado no Shopify: papéis com permissões granulares
-- ============================================================

-- Permissões disponíveis no sistema
create table public.permissions (
  id          uuid primary key default uuid_generate_v7(),
  code        text unique not null,              -- 'products.read', 'orders.write'
  name        text not null,                     -- nome legível
  group_name  text not null,                     -- agrupamento: 'products', 'orders', 'payments'
  description text,
  created_at  timestamptz not null default now()
);

comment on table public.permissions is 'Lista de permissões granulares do sistema (ex: products.read, orders.write).';

-- Papéis/roles
create table public.roles (
  id          uuid primary key default uuid_generate_v7(),
  store_id    uuid not null references public.stores(id) on delete cascade,
  name        text not null,                     -- 'Administrador', 'Gerente de Produtos'
  description text,
  is_system   boolean not null default false,    -- roles padrão não editáveis
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),

  constraint roles_name_per_store unique (store_id, name)
);

comment on table public.roles is 'Papéis de acesso. Cada loja pode criar seus próprios papéis além dos padrão do sistema.';

-- Associação role <-> permissions (N:N)
create table public.role_permissions (
  role_id       uuid not null references public.roles(id) on delete cascade,
  permission_id uuid not null references public.permissions(id) on delete cascade,
  primary key (role_id, permission_id)
);

-- Staff accounts: vincula profile a um role dentro de uma loja
create table public.staff_accounts (
  id          uuid primary key default uuid_generate_v7(),
  profile_id  uuid not null references public.profiles(id) on delete cascade,
  store_id    uuid not null references public.stores(id) on delete cascade,
  role_id     uuid not null references public.roles(id) on delete restrict,
  is_owner    boolean not null default false,     -- dono da loja (bypass de todas as permissões)
  is_active   boolean not null default true,
  invited_at  timestamptz,
  accepted_at timestamptz,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),

  constraint staff_per_store unique (profile_id, store_id)
);

comment on table public.staff_accounts is 'Contas de staff/admin vinculadas a uma loja. Um profile pode ser staff de múltiplas lojas (SaaS).';
comment on column public.staff_accounts.is_owner is 'Dono da loja — tem todas as permissões automaticamente.';

-- ============================================================
-- Seed: permissões padrão do sistema
-- ============================================================
insert into public.permissions (code, name, group_name, description) values
  -- Dashboard
  ('dashboard.read',        'Ver dashboard',            'dashboard',   'Acesso ao painel principal'),
  -- Produtos
  ('products.read',         'Ver produtos',             'products',    'Listar e visualizar produtos'),
  ('products.write',        'Gerenciar produtos',       'products',    'Criar, editar e arquivar produtos'),
  ('products.delete',       'Excluir produtos',         'products',    'Excluir produtos permanentemente'),
  -- Pedidos
  ('orders.read',           'Ver pedidos',              'orders',      'Listar e visualizar pedidos'),
  ('orders.write',          'Gerenciar pedidos',        'orders',      'Atualizar status, adicionar notas'),
  ('orders.cancel',         'Cancelar pedidos',         'orders',      'Cancelar e estornar pedidos'),
  -- Clientes
  ('customers.read',        'Ver clientes',             'customers',   'Listar e visualizar clientes'),
  ('customers.write',       'Gerenciar clientes',       'customers',   'Editar dados de clientes'),
  -- Inventário
  ('inventory.read',        'Ver estoque',              'inventory',   'Visualizar níveis de estoque'),
  ('inventory.write',       'Gerenciar estoque',        'inventory',   'Ajustar estoque, transferências'),
  -- Finanças
  ('payments.read',         'Ver pagamentos',           'payments',    'Visualizar pagamentos e transações'),
  ('payments.refund',       'Emitir reembolsos',        'payments',    'Processar estornos e reembolsos'),
  -- Marketing
  ('marketing.read',        'Ver cupons/descontos',     'marketing',   'Visualizar campanhas de marketing'),
  ('marketing.write',       'Gerenciar marketing',      'marketing',   'Criar/editar cupons e descontos'),
  -- Envio
  ('shipping.read',         'Ver envios',               'shipping',    'Visualizar fulfillments e rastreio'),
  ('shipping.write',        'Gerenciar envios',         'shipping',    'Criar fulfillments, despachar'),
  -- Configurações
  ('settings.read',         'Ver configurações',        'settings',    'Visualizar configurações da loja'),
  ('settings.write',        'Gerenciar configurações',  'settings',    'Alterar configurações da loja'),
  -- Relatórios
  ('analytics.read',        'Ver relatórios',           'analytics',   'Acessar relatórios e analytics'),
  -- Staff
  ('staff.read',            'Ver equipe',               'staff',       'Visualizar membros da equipe'),
  ('staff.write',           'Gerenciar equipe',         'staff',       'Convidar, editar papéis, remover staff')
on conflict (code) do nothing;

-- ============================================================
-- Função helper: verificar se o usuário tem uma permissão
-- ============================================================
create or replace function public.has_permission(
  p_store_id uuid,
  p_permission_code text
)
returns boolean
language sql
security definer
set search_path = ''
stable
as $$
  select exists (
    select 1
    from public.staff_accounts sa
    join public.role_permissions rp on rp.role_id = sa.role_id
    join public.permissions p on p.id = rp.permission_id
    where sa.profile_id = (select auth.uid())
      and sa.store_id = p_store_id
      and sa.is_active = true
      and (sa.is_owner = true or p.code = p_permission_code)
  );
$$;

comment on function public.has_permission is 'Verifica se o usuário autenticado tem uma permissão específica em uma loja. Owners retornam true para qualquer permissão.';

-- ============================================================
-- Função helper: verificar se o usuário é staff de uma loja
-- ============================================================
create or replace function public.is_staff(p_store_id uuid)
returns boolean
language sql
security definer
set search_path = ''
stable
as $$
  select exists (
    select 1
    from public.staff_accounts
    where profile_id = (select auth.uid())
      and store_id = p_store_id
      and is_active = true
  );
$$;

comment on function public.is_staff is 'Verifica se o usuário autenticado é um membro ativo da equipe de uma loja.';
