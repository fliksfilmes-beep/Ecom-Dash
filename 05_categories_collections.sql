-- ============================================================
-- 05_categories_collections.sql
-- Categorias hierárquicas com ltree + Coleções (Shopify-style)
-- ============================================================

-- ============================================================
-- Categorias hierárquicas
-- Usa ltree para consultas eficientes em árvore:
-- "roupas" → "roupas.masculino" → "roupas.masculino.camisetas"
-- ============================================================

create table public.categories (
  id          uuid primary key default uuid_generate_v7(),
  store_id    uuid not null references public.stores(id) on delete cascade,
  name        text not null,
  slug        text not null,
  description text,
  parent_id   uuid references public.categories(id) on delete set null,
  path        extensions.ltree,                            -- caminho hierárquico
  image_url   text,
  position    integer not null default 0,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),

  constraint categories_slug_per_store unique (store_id, slug)
);

comment on table public.categories is 'Categorias hierárquicas com ltree. Permite queries como "todos os filhos de roupas".';
comment on column public.categories.path is 'Caminho ltree (ex: roupas.masculino.camisetas). Permite consultas hierárquicas eficientes.';

-- Índice GiST para consultas ltree (ancestrais, descendentes)
create index idx_categories_path on public.categories using gist (path);

-- ============================================================
-- Produto ↔ Categoria (N:N)
-- ============================================================

create table public.product_categories (
  product_id  uuid not null references public.products(id) on delete cascade,
  category_id uuid not null references public.categories(id) on delete cascade,
  store_id    uuid not null references public.stores(id) on delete cascade,
  position    integer not null default 0,
  primary key (product_id, category_id)
);

-- ============================================================
-- Coleções (Shopify-style: manuais e inteligentes/smart)
-- Manual: produtos adicionados à mão
-- Smart: produtos incluídos automaticamente por regras
-- ============================================================

create table public.collections (
  id              uuid primary key default uuid_generate_v7(),
  store_id        uuid not null references public.stores(id) on delete cascade,
  title           text not null,
  slug            text not null,
  description     text,
  type            text not null default 'manual'
                    check (type in ('manual', 'smart')),
  image_url       text,
  seo_title       text,
  seo_description text,
  match_condition text default 'all'
                    check (match_condition in ('all', 'any')),  -- smart: AND ou OR das regras
  is_active       boolean not null default true,
  published_at    timestamptz,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),

  constraint collections_slug_per_store unique (store_id, slug)
);

comment on table public.collections is 'Coleções de produtos. Manuais (curadoria) ou Smart (regras automáticas).';
comment on column public.collections.match_condition is 'Para smart collections: "all" = todas as regras devem bater; "any" = qualquer uma.';

-- ============================================================
-- Produtos em coleções manuais (N:N)
-- ============================================================

create table public.collection_products (
  collection_id uuid not null references public.collections(id) on delete cascade,
  product_id    uuid not null references public.products(id) on delete cascade,
  store_id      uuid not null references public.stores(id) on delete cascade,
  position      integer not null default 0,
  primary key (collection_id, product_id)
);

-- ============================================================
-- Regras de smart collections
-- Ex: "Todos os produtos onde vendor = 'Nike' E preço > 100"
-- ============================================================

create table public.collection_rules (
  id            uuid primary key default uuid_generate_v7(),
  collection_id uuid not null references public.collections(id) on delete cascade,
  store_id      uuid not null references public.stores(id) on delete cascade,
  field         text not null,                             -- 'product_type', 'vendor', 'tag', 'price', 'compare_at_price', 'title'
  operator      text not null                              -- 'equals', 'not_equals', 'contains', 'not_contains', 'starts_with',
                  check (operator in (                     -- 'ends_with', 'greater_than', 'less_than'
                    'equals', 'not_equals',
                    'contains', 'not_contains',
                    'starts_with', 'ends_with',
                    'greater_than', 'less_than',
                    'is_set', 'is_not_set'
                  )),
  value         text,                                      -- valor da comparação
  created_at    timestamptz not null default now()
);

comment on table public.collection_rules is 'Regras para smart collections. Definem quais produtos entram automaticamente.';
