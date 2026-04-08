-- ============================================================
-- 07_cart.sql
-- Carrinho de compras com suporte a clientes anônimos
-- ============================================================

create table public.carts (
  id          uuid primary key default uuid_generate_v7(),
  store_id    uuid not null references public.stores(id) on delete cascade,
  profile_id  uuid references public.profiles(id) on delete set null,  -- null = carrinho anônimo
  session_id  text,                                        -- ID da sessão para anônimos
  notes       text,                                        -- observações do cliente
  coupon_code text,                                        -- cupom aplicado no carrinho
  expires_at  timestamptz default (now() + interval '7 days'),  -- expiração automática
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

comment on table public.carts is 'Carrinho de compras. Suporta clientes logados (profile_id) e anônimos (session_id).';
comment on column public.carts.expires_at is 'Carrinhos expiram em 7 dias por padrão. Pode ser ajustado.';

-- ============================================================
-- Itens do carrinho
-- ============================================================

create table public.cart_items (
  id          uuid primary key default uuid_generate_v7(),
  cart_id     uuid not null references public.carts(id) on delete cascade,
  store_id    uuid not null references public.stores(id) on delete cascade,
  variant_id  uuid not null references public.product_variants(id) on delete cascade,
  quantity    integer not null default 1
                check (quantity > 0),
  unit_price  numeric(12,2) not null,                      -- preço no momento da adição
  metadata    jsonb not null default '{}'::jsonb,           -- personalização, gravação, etc.
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),

  constraint cart_item_unique unique (cart_id, variant_id)  -- 1 registro por variante por carrinho
);

comment on table public.cart_items is 'Itens no carrinho. Cada variante aparece no máximo 1 vez — a quantidade é incrementada.';
