-- ============================================================
-- 06_inventory.sql
-- Inventário multi-localização (Shopify-style)
-- Variant → InventoryItem → InventoryLevel (por localização)
-- ============================================================

-- ============================================================
-- Localizações de estoque
-- Ex: "Galpão SP", "Loja Centro", "Estoque Dropship"
-- ============================================================

create table public.inventory_locations (
  id                     uuid primary key default uuid_generate_v7(),
  store_id               uuid not null references public.stores(id) on delete cascade,
  name                   text not null,
  address                jsonb,                            -- endereço completo da localização
  is_active              boolean not null default true,
  fulfills_online_orders boolean not null default true,    -- atende pedidos online?
  priority               integer not null default 0,       -- prioridade para alocação automática
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now()
);

comment on table public.inventory_locations is 'Locais físicos de estoque. Uma loja pode ter múltiplos galpões, lojas físicas, etc.';

-- ============================================================
-- Itens de inventário (bridge: variante → sistema de estoque)
-- Relação 1:1 com product_variants
-- ============================================================

create table public.inventory_items (
  id                uuid primary key default uuid_generate_v7(),
  variant_id        uuid not null references public.product_variants(id) on delete cascade,
  store_id          uuid not null references public.stores(id) on delete cascade,
  requires_shipping boolean not null default true,
  tracked           boolean not null default true,           -- rastrear estoque? (false = quantidade infinita)
  cost              numeric(12,2),                           -- custo unitário
  country_of_origin text,                                    -- país de origem
  hs_code           text,                                    -- código aduaneiro (comércio internacional)
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),

  constraint inventory_items_variant_unique unique (variant_id)
);

comment on table public.inventory_items is 'Item de inventário — ponte entre variante e estoque. 1:1 com product_variants.';
comment on column public.inventory_items.tracked is 'Quando false, o estoque não é controlado (ex: produto digital).';

-- ============================================================
-- Níveis de estoque por localização
-- Qual a quantidade de cada item em cada localização?
-- ============================================================

create table public.inventory_levels (
  id                uuid primary key default uuid_generate_v7(),
  inventory_item_id uuid not null references public.inventory_items(id) on delete cascade,
  location_id       uuid not null references public.inventory_locations(id) on delete cascade,
  store_id          uuid not null references public.stores(id) on delete cascade,
  available         integer not null default 0,              -- disponível para venda
  reserved          integer not null default 0,              -- reservado em carrinhos/pedidos pendentes
  incoming          integer not null default 0,              -- a caminho (purchase orders)
  damaged           integer not null default 0,              -- avariado
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),

  constraint inventory_level_unique unique (inventory_item_id, location_id),
  constraint inventory_available_non_negative check (available >= 0),
  constraint inventory_reserved_non_negative check (reserved >= 0)
);

comment on table public.inventory_levels is 'Nível de estoque de um item em uma localização específica.';
comment on column public.inventory_levels.available is 'Quantidade disponível para venda. Não pode ser negativa.';
comment on column public.inventory_levels.reserved is 'Quantidade reservada por pedidos pendentes/carrinhos.';

-- ============================================================
-- Movimentações de estoque (audit log de todas as mudanças)
-- ============================================================

create table public.inventory_movements (
  id                 uuid primary key default uuid_generate_v7(),
  inventory_level_id uuid not null references public.inventory_levels(id) on delete cascade,
  store_id           uuid not null references public.stores(id) on delete cascade,
  quantity           integer not null,                       -- positivo = entrada, negativo = saída
  reason             text not null
                       check (reason in (
                         'purchase',       -- compra/reposição
                         'sale',           -- venda (saída)
                         'return',         -- devolução (entrada)
                         'adjustment',     -- ajuste manual
                         'transfer_in',    -- transferência recebida
                         'transfer_out',   -- transferência enviada
                         'damaged',        -- avaria
                         'correction'      -- correção de contagem
                       )),
  reference_type     text,                                   -- 'order', 'transfer', 'manual'
  reference_id       uuid,                                   -- ID do pedido, transferência, etc.
  notes              text,
  created_by         uuid references public.profiles(id) on delete set null,
  created_at         timestamptz not null default now()
);

comment on table public.inventory_movements is 'Log imutável de todas as movimentações de estoque. Audit trail completo.';
