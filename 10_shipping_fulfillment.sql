-- ============================================================
-- 10_shipping_fulfillment.sql
-- Zonas de envio, taxas de frete e fulfillment (Shopify-style)
-- ============================================================

-- ============================================================
-- Zonas de envio
-- Agrupam regiões para definir taxas de frete
-- ============================================================

create table public.shipping_zones (
  id              uuid primary key default uuid_generate_v7(),
  store_id        uuid not null references public.stores(id) on delete cascade,
  name            text not null,                             -- "Sudeste", "Todo Brasil", "São Paulo Capital"
  countries       text[] not null default '{"BR"}',          -- códigos ISO dos países
  states          text[],                                    -- UFs: {"SP", "RJ", "MG"}
  postal_code_ranges jsonb,                                  -- [{"from": "01000-000", "to": "09999-999"}]
  is_active       boolean not null default true,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

comment on table public.shipping_zones is 'Zonas de envio agrupam regiões geográficas para definição de taxas de frete.';

-- ============================================================
-- Taxas de frete por zona
-- ============================================================

create table public.shipping_rates (
  id                uuid primary key default uuid_generate_v7(),
  zone_id           uuid not null references public.shipping_zones(id) on delete cascade,
  store_id          uuid not null references public.stores(id) on delete cascade,
  name              text not null,                           -- "PAC", "Sedex", "Frete Grátis"
  description       text,
  type              text not null default 'flat_rate'
                      check (type in ('flat_rate', 'weight_based', 'price_based', 'free', 'calculated')),
  price             numeric(12,2),                           -- valor fixo (flat_rate)

  -- Condições baseadas em peso
  min_weight        numeric(8,3),
  max_weight        numeric(8,3),

  -- Condições baseadas em valor do pedido
  min_order_value   numeric(12,2),
  max_order_value   numeric(12,2),

  -- Prazo estimado
  estimated_days_min integer,
  estimated_days_max integer,

  -- Tabela de faixas (para weight_based e price_based)
  rate_tiers        jsonb,                                   -- [{"min": 0, "max": 5, "price": 15.00}, ...]

  is_active         boolean not null default true,
  position          integer not null default 0,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

comment on table public.shipping_rates is 'Taxas de frete por zona. Suporta valores fixos, por peso, por preço e frete grátis.';
comment on column public.shipping_rates.rate_tiers is 'Faixas de preço para cálculo dinâmico: [{"min_weight": 0, "max_weight": 5, "price": 15.00}]';

-- ============================================================
-- Fulfillments (despachos) — Shopify-style
-- Um pedido pode ter múltiplos fulfillments (envio parcial)
-- ============================================================

create table public.fulfillments (
  id              uuid primary key default uuid_generate_v7(),
  order_id        uuid not null references public.orders(id) on delete cascade,
  store_id        uuid not null references public.stores(id) on delete cascade,
  location_id     uuid references public.inventory_locations(id) on delete set null,

  status          text not null default 'pending'
                    check (status in ('pending', 'in_transit', 'out_for_delivery', 'delivered', 'failed', 'cancelled', 'returned')),

  -- Rastreamento
  tracking_number text,
  tracking_url    text,
  carrier         text,                                    -- "Correios", "Jadlog", "Loggi", "Lalamove"
  carrier_code    text,                                    -- código padronizado da transportadora

  -- Timestamps
  shipped_at      timestamptz,
  delivered_at    timestamptz,
  cancelled_at    timestamptz,
  estimated_delivery timestamptz,

  notes           text,
  metadata        jsonb not null default '{}'::jsonb,
  created_by      uuid references public.profiles(id) on delete set null,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

comment on table public.fulfillments is 'Despachos de pedidos. Um pedido pode ter múltiplos fulfillments (envio parcial/múltiplas origens).';

-- ============================================================
-- Itens do fulfillment
-- Quais order_items foram incluídos neste despacho?
-- ============================================================

create table public.fulfillment_items (
  id              uuid primary key default uuid_generate_v7(),
  fulfillment_id  uuid not null references public.fulfillments(id) on delete cascade,
  order_item_id   uuid not null references public.order_items(id) on delete cascade,
  store_id        uuid not null references public.stores(id) on delete cascade,
  quantity        integer not null check (quantity > 0),

  constraint fulfillment_item_unique unique (fulfillment_id, order_item_id)
);

comment on table public.fulfillment_items is 'Itens incluídos em um fulfillment. Permite saber exatamente quais itens foram despachados em cada envio.';
