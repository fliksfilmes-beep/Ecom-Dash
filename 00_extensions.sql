-- ============================================================
-- 00_extensions.sql
-- Extensões PostgreSQL necessárias para o sistema de e-commerce
-- ============================================================

-- UUIDv7: chaves primárias ordenadas por tempo (melhor performance em índices)
create extension if not exists pg_uuidv7 schema extensions;

-- ltree: categorias hierárquicas (árvore de categorias)
create extension if not exists ltree schema extensions;

-- pg_trgm: busca por similaridade (autocomplete, "você quis dizer?")
create extension if not exists pg_trgm schema extensions;

-- unaccent: busca sem acentos ("camiseta" encontra "Camiséta")
create extension if not exists unaccent schema extensions;

-- moddatetime: auto-update de updated_at (nativo do Supabase)
create extension if not exists moddatetime schema extensions;
