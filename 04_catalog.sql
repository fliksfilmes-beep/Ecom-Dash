-- ============================================================
-- 04_catalog.sql
-- Catálogo de productos: products, options, variants, images
-- Modelo Shopify: Product → Options → Variants → Inventory
-- ============================================================

create table public.products (
  id                uuid primary key default uuid_generate_v7(),
  store_id          uuid not null references public.stores(id) on delete cascade,
  title             text not null,
  slug              text not null,
  description       text,                                    -- texto puro ou markdown
  description_html  text,                                    -- HTML renderizado para storefront
  vendor            text,                                    -- marca/fabricante
  product_type      text,                                    -- tipo: "Camiseta", "Eletrônico"
  status            text not null default 'draft'
                      check (status in ('draft', 'active', 'archived')),
  tags              text[] not null default '{}',            -- tags para busca e filtro
  seo_title         text,
  seo_description   text,
  avg_rating        numeric(2,1) default 0,                  -- denormalizado para performance
  review_count      integer not null default 0,              -- denormalizado
  has_variants      boolean not null default false,          -- produto simples ou com variantes?
  metadata          jsonb not null default '{}'::jsonb,
  published_at      timestamptz,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),

  constraint products_slug_per_store unique (store_id, slug)
);

comment on table public.products is 'Catálogo de produtos. Um produto é o container — as variantes são os itens vendáveis.';
comment on column public.products.has_variants is 'Se false, o produto tem apenas 1 variante "default". Simplifica a lógica do front.';
comment on column public.products.tags is 'Array de tags para busca, filtro e smart collections.';

-- ============================================================
-- Opções do produto (Shopify-style: "Tamanho", "Cor", "Material")
-- Um produto pode ter até 3 opções (limite Shopify)
-- ============================================================

create table public.product_options (
  id          uuid primary key default uuid_generate_v7(),
  product_id  uuid not null references public.products(id) on delete cascade,
  store_id    uuid not null references public.stores(id) on delete cascade,
  name        text not null,                               -- "Tamanho", "Cor"
  position    integer not null default 0,                  -- ordem de exibição

  constraint product_options_unique unique (product_id, name)
);

comment on table public.product_options is 'Eixos de variação de um produto. Ex: "Tamanho" e "Cor" para uma camiseta.';

-- ============================================================
-- Valores das opções ("P", "M", "G" / "Azul", "Vermelho")
-- ============================================================

create table public.product_option_values (
  id          uuid primary key default uuid_generate_v7(),
  option_id   uuid not null references public.product_options(id) on delete cascade,
  store_id    uuid not null references public.stores(id) on delete cascade,
  value       text not null,                               -- "P", "Azul", etc.
  position    integer not null default 0,

  constraint option_values_unique unique (option_id, value)
);

comment on table public.product_option_values is 'Valores possíveis de uma opção. Ex: para opção "Cor" → "Azul", "Vermelho", "Preto".';

-- ============================================================
-- Variantes do produto (SKU vendável — como Shopify)
-- Cada combinação de opções gera uma variante.
-- Ex: Camiseta P/Azul, Camiseta M/Azul, Camiseta P/Vermelho...
-- ============================================================

create table public.product_variants (
  id                uuid primary key default uuid_generate_v7(),
  product_id        uuid not null references public.products(id) on delete cascade,
  store_id          uuid not null references public.stores(id) on delete cascade,
  sku               text,                                    -- código SKU
  barcode           text,                                    -- EAN / GTIN
  title             text not null default 'Default',         -- "P / Azul" (auto-gerado)
  price             numeric(12,2) not null,                  -- preço de venda
  compare_at_price  numeric(12,2),                           -- preço "de" (riscado)
  cost_price        numeric(12,2),                           -- custo de aquisição
  weight            numeric(8,3),                            -- peso em kg
  weight_unit       text not null default 'kg',
  dimensions        jsonb,                                   -- { "length": 30, "width": 20, "height": 10, "unit": "cm" }
  option_values     jsonb not null default '{}'::jsonb,      -- { "Tamanho": "P", "Cor": "Azul" }
  is_active         boolean not null default true,
  requires_shipping boolean not null default true,
  is_taxable        boolean not null default true,
  position          integer not null default 0,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),

  constraint variants_sku_per_store unique (store_id, sku)
);

comment on table public.product_variants is 'Variantes vendáveis de um produto. Cada variante tem preço, SKU e estoque próprio.';
comment on column public.product_variants.option_values is 'Snapshot das opções selecionadas. Ex: {"Tamanho": "P", "Cor": "Azul"}.';
comment on column public.product_variants.compare_at_price is 'Preço original "de" — quando preenchido, indica promoção.';

-- ============================================================
-- Imagens do produto
-- Podem ser do produto inteiro ou específicas de uma variante
-- ============================================================

create table public.product_images (
  id          uuid primary key default uuid_generate_v7(),
  product_id  uuid not null references public.products(id) on delete cascade,
  store_id    uuid not null references public.stores(id) on delete cascade,
  variant_id  uuid references public.product_variants(id) on delete set null,  -- imagem de variante (opcional)
  url         text not null,                               -- URL no Supabase Storage
  alt_text    text,                                        -- acessibilidade + SEO
  width       integer,
  height      integer,
  position    integer not null default 0,
  created_at  timestamptz not null default now()
);

comment on table public.product_images is 'Imagens dos produtos. Armazenadas no Supabase Storage, referenciadas por URL.';
