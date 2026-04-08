-- ============================================================
-- 11_marketing.sql
-- Cupons e regras de desconto automáticas
-- ============================================================

-- ============================================================
-- Cupons de desconto
-- ============================================================

create table public.coupons (
  id                  uuid primary key default uuid_generate_v7(),
  store_id            uuid not null references public.stores(id) on delete cascade,
  code                text not null,                           -- "PROMO10", "FRETEGRATIS"
  description         text,

  -- Tipo de desconto
  discount_type       text not null
                        check (discount_type in ('percentage', 'fixed_amount', 'free_shipping')),
  discount_value      numeric(12,2) not null,                  -- % ou valor fixo
  max_discount_amount numeric(12,2),                           -- teto do desconto (para %)

  -- Condições
  min_order_value     numeric(12,2),                           -- valor mínimo do pedido
  min_quantity        integer,                                 -- quantidade mínima de itens

  -- Limites de uso
  usage_limit         integer,                                 -- limite global de usos
  usage_count         integer not null default 0,              -- usos até agora
  per_customer_limit  integer not null default 1,              -- máximo por cliente

  -- Escopo: onde o cupom se aplica
  applies_to          text not null default 'all'
                        check (applies_to in ('all', 'specific_products', 'specific_collections', 'specific_categories')),
  applicable_ids      uuid[],                                  -- IDs dos recursos alvo

  -- Exclusões
  exclude_sale_items  boolean not null default false,           -- não aplicar em itens já em promoção?

  -- Validade
  starts_at           timestamptz not null default now(),
  ends_at             timestamptz,

  -- Combinação
  is_combinable       boolean not null default false,           -- pode combinar com outros cupons?

  is_active           boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),

  constraint coupons_code_per_store unique (store_id, code)
);

comment on table public.coupons is 'Cupons de desconto. Suporta %, valor fixo e frete grátis com condições configuráveis.';
comment on column public.coupons.applicable_ids is 'IDs dos produtos, coleções ou categorias onde o cupom é válido (quando applies_to != "all").';
comment on column public.coupons.is_combinable is 'Se false, este cupom não pode ser usado junto com outros.';

-- ============================================================
-- Uso de cupons (rastreamento)
-- ============================================================

create table public.coupon_usage (
  id              uuid primary key default uuid_generate_v7(),
  coupon_id       uuid not null references public.coupons(id) on delete cascade,
  order_id        uuid not null references public.orders(id) on delete cascade,
  profile_id      uuid not null references public.profiles(id) on delete cascade,
  store_id        uuid not null references public.stores(id) on delete cascade,
  discount_amount numeric(12,2) not null,                    -- quanto economizou
  created_at      timestamptz not null default now(),

  constraint coupon_usage_per_order unique (coupon_id, order_id)  -- 1 uso por cupom por pedido
);

comment on table public.coupon_usage is 'Registro de uso de cupons. Usado para enforcement dos limites de uso.';

-- ============================================================
-- Regras de desconto automáticas
-- Aplicadas automaticamente no checkout sem código
-- Ex: "10% off em compras acima de R$200", "Compre 3 Leve 4"
-- ============================================================

create table public.discount_rules (
  id          uuid primary key default uuid_generate_v7(),
  store_id    uuid not null references public.stores(id) on delete cascade,
  name        text not null,                                 -- "10% em Compras de +R$200"
  description text,

  -- Tipo de desconto
  type        text not null
                check (type in ('percentage', 'fixed_amount', 'buy_x_get_y', 'free_shipping')),
  value       numeric(12,2),                                 -- % ou valor fixo

  -- Condições (flexíveis via JSONB)
  conditions  jsonb not null default '{}'::jsonb,
  -- Exemplos de conditions:
  -- { "min_order_value": 200 }
  -- { "min_quantity": 3, "buy_quantity": 3, "get_quantity": 1 }
  -- { "product_ids": ["..."], "category_ids": ["..."] }
  -- { "customer_tags": ["vip"], "first_purchase_only": true }

  -- Escopo
  applies_to  text not null default 'order'
                check (applies_to in ('order', 'specific_products', 'specific_collections', 'shipping')),
  target_ids  uuid[],                                        -- IDs alvo

  -- Prioridade (ordem de aplicação quando múltiplas regras colidem)
  priority    integer not null default 0,
  is_stackable boolean not null default false,               -- combinável com outros descontos?

  -- Validade
  starts_at   timestamptz not null default now(),
  ends_at     timestamptz,

  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

comment on table public.discount_rules is 'Descontos automáticos aplicados sem código. Condições e regras definidas em JSONB.';
comment on column public.discount_rules.priority is 'Ordem de avaliação. Menor número = maior prioridade.';
comment on column public.discount_rules.conditions is 'Condições flexíveis em JSON para matching: valor mínimo, quantidade, primeira compra, etc.';
