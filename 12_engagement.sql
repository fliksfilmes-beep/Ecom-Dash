-- ============================================================
-- 12_engagement.sql
-- Avaliações de produtos e lista de desejos (wishlists)
-- ============================================================

-- ============================================================
-- Avaliações / Reviews
-- ============================================================

create table public.reviews (
  id            uuid primary key default uuid_generate_v7(),
  product_id    uuid not null references public.products(id) on delete cascade,
  profile_id    uuid not null references public.profiles(id) on delete cascade,
  store_id      uuid not null references public.stores(id) on delete cascade,
  order_id      uuid references public.orders(id) on delete set null,  -- prova de compra

  rating        smallint not null check (rating between 1 and 5),
  title         text,
  comment       text,

  -- Moderação
  is_verified   boolean not null default false,              -- compra verificada automaticamente
  is_visible    boolean not null default true,               -- moderação: ocultar review
  moderation_status text not null default 'approved'
                  check (moderation_status in ('pending', 'approved', 'rejected')),

  -- Engajamento
  helpful_count integer not null default 0,                  -- votos de "foi útil"
  images        text[],                                      -- URLs de imagens enviadas pelo cliente

  -- Resposta do lojista
  reply         text,
  replied_at    timestamptz,
  replied_by    uuid references public.profiles(id) on delete set null,

  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),

  constraint review_per_order unique (product_id, profile_id, order_id)
);

comment on table public.reviews is 'Avaliações de produtos. Suporta moderação, resposta do lojista e imagens.';
comment on column public.reviews.is_verified is 'True se o cliente realmente comprou o produto (verificação via order_id).';
comment on column public.reviews.reply is 'Resposta oficial do lojista à avaliação.';

-- ============================================================
-- Lista de desejos (Wishlists)
-- ============================================================

create table public.wishlists (
  id          uuid primary key default uuid_generate_v7(),
  profile_id  uuid not null references public.profiles(id) on delete cascade,
  product_id  uuid not null references public.products(id) on delete cascade,
  store_id    uuid not null references public.stores(id) on delete cascade,
  variant_id  uuid references public.product_variants(id) on delete set null,  -- variante específica (opcional)
  notes       text,                                          -- nota pessoal do cliente
  created_at  timestamptz not null default now(),

  constraint wishlist_unique unique (profile_id, product_id, store_id)
);

comment on table public.wishlists is 'Lista de desejos dos clientes. Um produto por vez por loja.';
