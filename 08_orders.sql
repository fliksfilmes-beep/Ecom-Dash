-- ============================================================
-- 08_orders.sql
-- Pedidos, itens de pedido e histórico de status
-- Modelo Shopify: status geral + financial_status + fulfillment_status
-- ============================================================

create table public.orders (
  id                  uuid primary key default uuid_generate_v7(),
  store_id            uuid not null references public.stores(id) on delete cascade,
  order_number        bigint generated always as identity unique,  -- #1001, #1002...
  profile_id          uuid references public.profiles(id) on delete set null,
  email               text not null,                           -- snapshot do email no momento do pedido
  phone               text,

  -- Status triplo (padrão Shopify)
  status              text not null default 'pending'
                        check (status in ('pending', 'confirmed', 'processing', 'shipped', 'delivered', 'cancelled', 'returned')),
  financial_status    text not null default 'pending'
                        check (financial_status in ('pending', 'authorized', 'paid', 'partially_paid', 'refunded', 'partially_refunded', 'voided')),
  fulfillment_status  text not null default 'unfulfilled'
                        check (fulfillment_status in ('unfulfilled', 'partially_fulfilled', 'fulfilled')),

  -- Valores monetários (todos em BRL, numeric para precisão)
  subtotal            numeric(12,2) not null default 0,        -- soma dos itens
  shipping_total      numeric(12,2) not null default 0,        -- frete
  discount_total      numeric(12,2) not null default 0,        -- descontos aplicados
  tax_total           numeric(12,2) not null default 0,        -- impostos
  total               numeric(12,2) not null,                  -- valor final cobrado

  -- Endereços snapshot (copiados no momento do pedido para histórico)
  shipping_address    jsonb,
  billing_address     jsonb,

  -- Detalhes do envio
  shipping_method     text,                                    -- "PAC", "Sedex", etc.
  estimated_delivery  timestamptz,                             -- previsão de entrega

  -- Descontos
  coupon_code         text,                                    -- cupom aplicado
  discount_details    jsonb,                                   -- detalhes do desconto

  -- Meta
  notes               text,                                    -- observações do cliente
  internal_notes      text,                                    -- notas internas (staff only)
  metadata            jsonb not null default '{}'::jsonb,
  source              text default 'web'                       -- 'web', 'admin', 'api', 'pos'
                        check (source in ('web', 'admin', 'api', 'pos', 'import')),
  ip_address          inet,                                    -- IP do cliente (para fraude)

  -- Timestamps
  confirmed_at        timestamptz,
  paid_at             timestamptz,
  shipped_at          timestamptz,
  delivered_at        timestamptz,
  cancelled_at        timestamptz,
  cancel_reason       text,
  closed_at           timestamptz,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

comment on table public.orders is 'Pedidos da loja. Usa status triplo (geral + financeiro + fulfillment) como o Shopify.';
comment on column public.orders.order_number is 'Número sequencial human-friendly (#1001, #1002). Auto-incremento.';
comment on column public.orders.shipping_address is 'Snapshot do endereço no momento do pedido — nunca muda mesmo se o cliente editar o perfil.';

-- ============================================================
-- Itens do pedido (snapshot completo para histórico)
-- ============================================================

create table public.order_items (
  id                 uuid primary key default uuid_generate_v7(),
  order_id           uuid not null references public.orders(id) on delete cascade,
  store_id           uuid not null references public.stores(id) on delete cascade,
  variant_id         uuid references public.product_variants(id) on delete set null,
  product_id         uuid references public.products(id) on delete set null,

  -- Snapshots (preservam histórico mesmo se o produto for editado/removido)
  product_title      text not null,
  variant_title      text,
  sku                text,
  image_url          text,

  -- Valores
  quantity           integer not null check (quantity > 0),
  unit_price         numeric(12,2) not null,                -- preço unitário no momento
  discount_amount    numeric(12,2) not null default 0,      -- desconto aplicado neste item
  tax_amount         numeric(12,2) not null default 0,      -- imposto deste item
  total              numeric(12,2) not null,                -- (qty * unit_price) - discount + tax

  -- Fulfillment
  fulfillment_status text not null default 'unfulfilled'
                       check (fulfillment_status in ('unfulfilled', 'fulfilled', 'returned')),
  fulfilled_quantity integer not null default 0,
  returned_quantity  integer not null default 0,

  -- Meta
  properties         jsonb not null default '{}'::jsonb,     -- personalização: gravação, tamanho especial, etc.
  created_at         timestamptz not null default now()
);

comment on table public.order_items is 'Itens de um pedido. Todos os dados do produto são copiados como snapshot imutável.';
comment on column public.order_items.product_title is 'Snapshot do título. Se o produto for renomeado depois, o pedido mantém o nome original.';

-- ============================================================
-- Histórico de status do pedido (audit trail)
-- ============================================================

create table public.order_status_history (
  id          uuid primary key default uuid_generate_v7(),
  order_id    uuid not null references public.orders(id) on delete cascade,
  store_id    uuid not null references public.stores(id) on delete cascade,
  field       text not null default 'status'               -- qual campo mudou: 'status', 'financial_status', 'fulfillment_status'
                check (field in ('status', 'financial_status', 'fulfillment_status')),
  from_value  text,                                         -- valor anterior
  to_value    text not null,                                -- novo valor
  notes       text,
  created_by  uuid references public.profiles(id) on delete set null,  -- null = sistema/webhook
  created_at  timestamptz not null default now()
);

comment on table public.order_status_history is 'Histórico de todas as mudanças de status de um pedido. Audit trail imutável.';
