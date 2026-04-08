-- ============================================================
-- 13_system.sql
-- Notificações, webhooks, event log, metafields e settings
-- ============================================================

-- ============================================================
-- Notificações in-app e multicanal
-- ============================================================

create table public.notifications (
  id          uuid primary key default uuid_generate_v7(),
  profile_id  uuid not null references public.profiles(id) on delete cascade,
  store_id    uuid not null references public.stores(id) on delete cascade,

  type        text not null,                                 -- 'order_confirmed', 'order_shipped', 'review_request', 'payment_received'
  title       text not null,
  body        text,
  data        jsonb not null default '{}'::jsonb,            -- payload: deeplinks, IDs, etc.

  channel     text not null default 'in_app'
                check (channel in ('in_app', 'email', 'push', 'sms', 'whatsapp')),

  is_read     boolean not null default false,
  sent_at     timestamptz,
  read_at     timestamptz,
  created_at  timestamptz not null default now()
);

comment on table public.notifications is 'Notificações para clientes e staff. Multicanal: in-app, email, push, SMS, WhatsApp.';

-- ============================================================
-- Webhook endpoints
-- URLs externas que recebem eventos do sistema
-- ============================================================

create table public.webhook_endpoints (
  id          uuid primary key default uuid_generate_v7(),
  store_id    uuid not null references public.stores(id) on delete cascade,
  url         text not null,                                 -- URL de destino
  events      text[] not null,                               -- {'order.created', 'payment.confirmed', 'product.updated'}
  secret      text not null,                                 -- chave HMAC para validação
  description text,
  is_active   boolean not null default true,
  last_triggered_at timestamptz,
  failure_count     integer not null default 0,              -- falhas consecutivas (circuit breaker)
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

comment on table public.webhook_endpoints is 'Endpoints de webhook. O sistema envia eventos para essas URLs (ex: ERP, CRM).';
comment on column public.webhook_endpoints.secret is 'Chave HMAC-SHA256 para o destino validar a autenticidade do webhook.';
comment on column public.webhook_endpoints.failure_count is 'Falhas consecutivas. Após N falhas, o webhook pode ser desativado automaticamente.';

-- ============================================================
-- Event log — audit trail global
-- Registra tudo que acontece no sistema
-- ============================================================

create table public.event_log (
  id          uuid primary key default uuid_generate_v7(),
  store_id    uuid not null references public.stores(id) on delete cascade,

  event_type  text not null,                                 -- 'order.created', 'product.updated', 'payment.confirmed'
  entity_type text not null,                                 -- 'order', 'product', 'payment', 'customer'
  entity_id   uuid,                                          -- ID da entidade afetada

  actor_id    uuid references public.profiles(id) on delete set null,
  actor_type  text not null default 'system'
                check (actor_type in ('customer', 'admin', 'staff', 'system', 'webhook', 'cron')),

  description text,                                          -- descrição human-readable
  payload     jsonb not null default '{}'::jsonb,            -- dados completos do evento
  changes     jsonb,                                         -- diff: {"field": {"old": "x", "new": "y"}}
  ip_address  inet,

  created_at  timestamptz not null default now()
);

comment on table public.event_log is 'Audit trail global. Registra todas as ações do sistema para rastreabilidade.';
comment on column public.event_log.changes is 'Diff das mudanças: {"status": {"old": "pending", "new": "confirmed"}}.';

-- ============================================================
-- Metafields — extensibilidade Shopify-style
-- Permite adicionar campos customizados a qualquer entidade
-- ============================================================

create table public.metafields (
  id          uuid primary key default uuid_generate_v7(),
  store_id    uuid not null references public.stores(id) on delete cascade,

  owner_type  text not null,                                 -- 'product', 'variant', 'order', 'customer', 'collection', 'store'
  owner_id    uuid not null,                                 -- ID da entidade dona

  namespace   text not null,                                 -- agrupamento lógico: 'custom', 'specs', 'seo'
  key         text not null,                                 -- nome do campo: 'care_instructions', 'warranty_months'
  value       jsonb not null,                                -- valor flexível

  type        text not null default 'string'                 -- tipo do valor para validação no front
                check (type in (
                  'string', 'integer', 'number', 'boolean',
                  'date', 'datetime', 'json', 'rich_text',
                  'url', 'color', 'file_reference',
                  'product_reference', 'collection_reference'
                )),

  description text,                                          -- descrição do campo (para o admin)
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),

  constraint metafield_unique unique (store_id, owner_type, owner_id, namespace, key)
);

comment on table public.metafields is 'Metafields Shopify-style. Adiciona campos customizados a qualquer entidade sem alterar o schema.';
comment on column public.metafields.namespace is 'Agrupamento lógico. Ex: "specs" para especificações técnicas, "seo" para dados de SEO.';
comment on column public.metafields.type is 'Tipo semântico do valor — usado pelo frontend para renderizar o input correto.';

-- ============================================================
-- Configurações da loja
-- Key-value store para todas as configurações
-- ============================================================

create table public.store_settings (
  id          uuid primary key default uuid_generate_v7(),
  store_id    uuid not null references public.stores(id) on delete cascade,
  key         text not null,                                 -- chave da configuração
  value       jsonb not null,                                -- valor
  group_name  text not null default 'general',               -- agrupamento: 'general', 'checkout', 'shipping', 'tax', 'emails', 'seo'
  description text,
  updated_by  uuid references public.profiles(id) on delete set null,
  updated_at  timestamptz not null default now(),

  constraint store_settings_unique unique (store_id, key)
);

comment on table public.store_settings is 'Configurações key-value da loja. Agrupadas por categoria para o painel admin.';
