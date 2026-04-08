-- ============================================================
-- 14_indexes.sql
-- Índices para performance: FKs, busca, full-text search
-- PostgreSQL NÃO cria índices em FKs automaticamente!
-- ============================================================

-- =====================================================
-- FOREIGN KEY INDEXES
-- Essenciais para JOINs e ON DELETE CASCADE (10-100x)
-- =====================================================

-- Profiles & Addresses
create index idx_profiles_store_id on public.profiles(store_id);
create index idx_addresses_profile_id on public.addresses(profile_id);
create index idx_addresses_store_id on public.addresses(store_id);

-- RBAC
create index idx_roles_store_id on public.roles(store_id);
create index idx_role_permissions_role_id on public.role_permissions(role_id);
create index idx_role_permissions_permission_id on public.role_permissions(permission_id);
create index idx_staff_accounts_profile_id on public.staff_accounts(profile_id);
create index idx_staff_accounts_store_id on public.staff_accounts(store_id);
create index idx_staff_accounts_role_id on public.staff_accounts(role_id);

-- Catálogo
create index idx_products_store_id on public.products(store_id);
create index idx_product_options_product_id on public.product_options(product_id);
create index idx_product_options_store_id on public.product_options(store_id);
create index idx_product_option_values_option_id on public.product_option_values(option_id);
create index idx_product_variants_product_id on public.product_variants(product_id);
create index idx_product_variants_store_id on public.product_variants(store_id);
create index idx_product_images_product_id on public.product_images(product_id);
create index idx_product_images_variant_id on public.product_images(variant_id);
create index idx_product_images_store_id on public.product_images(store_id);

-- Categorias & Coleções
create index idx_categories_store_id on public.categories(store_id);
create index idx_categories_parent_id on public.categories(parent_id);
create index idx_product_categories_product_id on public.product_categories(product_id);
create index idx_product_categories_category_id on public.product_categories(category_id);
create index idx_collections_store_id on public.collections(store_id);
create index idx_collection_products_collection_id on public.collection_products(collection_id);
create index idx_collection_products_product_id on public.collection_products(product_id);
create index idx_collection_rules_collection_id on public.collection_rules(collection_id);

-- Inventário
create index idx_inventory_locations_store_id on public.inventory_locations(store_id);
create index idx_inventory_items_variant_id on public.inventory_items(variant_id);
create index idx_inventory_items_store_id on public.inventory_items(store_id);
create index idx_inventory_levels_item_id on public.inventory_levels(inventory_item_id);
create index idx_inventory_levels_location_id on public.inventory_levels(location_id);
create index idx_inventory_levels_store_id on public.inventory_levels(store_id);
create index idx_inventory_movements_level_id on public.inventory_movements(inventory_level_id);
create index idx_inventory_movements_store_id on public.inventory_movements(store_id);

-- Carrinho
create index idx_carts_store_id on public.carts(store_id);
create index idx_carts_profile_id on public.carts(profile_id);
create index idx_carts_session_id on public.carts(session_id);
create index idx_cart_items_cart_id on public.cart_items(cart_id);
create index idx_cart_items_variant_id on public.cart_items(variant_id);

-- Pedidos
create index idx_orders_store_id on public.orders(store_id);
create index idx_orders_profile_id on public.orders(profile_id);
create index idx_order_items_order_id on public.order_items(order_id);
create index idx_order_items_variant_id on public.order_items(variant_id);
create index idx_order_items_product_id on public.order_items(product_id);
create index idx_order_status_history_order_id on public.order_status_history(order_id);

-- Pagamentos
create index idx_payments_order_id on public.payments(order_id);
create index idx_payments_store_id on public.payments(store_id);
create index idx_refunds_payment_id on public.refunds(payment_id);
create index idx_refunds_order_id on public.refunds(order_id);
create index idx_refunds_store_id on public.refunds(store_id);

-- Envio & Fulfillment
create index idx_shipping_zones_store_id on public.shipping_zones(store_id);
create index idx_shipping_rates_zone_id on public.shipping_rates(zone_id);
create index idx_shipping_rates_store_id on public.shipping_rates(store_id);
create index idx_fulfillments_order_id on public.fulfillments(order_id);
create index idx_fulfillments_store_id on public.fulfillments(store_id);
create index idx_fulfillments_location_id on public.fulfillments(location_id);
create index idx_fulfillment_items_fulfillment_id on public.fulfillment_items(fulfillment_id);
create index idx_fulfillment_items_order_item_id on public.fulfillment_items(order_item_id);

-- Marketing
create index idx_coupons_store_id on public.coupons(store_id);
create index idx_coupon_usage_coupon_id on public.coupon_usage(coupon_id);
create index idx_coupon_usage_order_id on public.coupon_usage(order_id);
create index idx_coupon_usage_profile_id on public.coupon_usage(profile_id);
create index idx_discount_rules_store_id on public.discount_rules(store_id);

-- Engajamento
create index idx_reviews_product_id on public.reviews(product_id);
create index idx_reviews_profile_id on public.reviews(profile_id);
create index idx_reviews_store_id on public.reviews(store_id);
create index idx_reviews_order_id on public.reviews(order_id);
create index idx_wishlists_profile_id on public.wishlists(profile_id);
create index idx_wishlists_product_id on public.wishlists(product_id);
create index idx_wishlists_store_id on public.wishlists(store_id);

-- Sistema
create index idx_notifications_profile_id on public.notifications(profile_id);
create index idx_notifications_store_id on public.notifications(store_id);
create index idx_webhook_endpoints_store_id on public.webhook_endpoints(store_id);
create index idx_event_log_store_id on public.event_log(store_id);
create index idx_event_log_actor_id on public.event_log(actor_id);
create index idx_metafields_store_id on public.metafields(store_id);
create index idx_store_settings_store_id on public.store_settings(store_id);

-- =====================================================
-- BUSINESS LOGIC INDEXES
-- Consultas frequentes do dia a dia
-- =====================================================

-- Produtos ativos (índice parcial — só indexa os ativos)
create index idx_products_active on public.products(store_id, status)
  where status = 'active';

-- Produtos por slug (busca de URL)
create index idx_products_slug on public.products(slug);

-- Tags de produtos (GIN para busca em array)
create index idx_products_tags on public.products using gin(tags);

-- Pedidos por status (dashboard)
create index idx_orders_status on public.orders(store_id, status);
create index idx_orders_financial_status on public.orders(store_id, financial_status);
create index idx_orders_fulfillment_status on public.orders(store_id, fulfillment_status);
create index idx_orders_created_at on public.orders(store_id, created_at desc);

-- Pagamentos por status
create index idx_payments_status on public.payments(store_id, status);
create index idx_payments_gateway_id on public.payments(gateway_payment_id)
  where gateway_payment_id is not null;

-- Cupons por código (lookup rápido no checkout)
create index idx_coupons_code on public.coupons(store_id, code);
create index idx_coupons_active on public.coupons(store_id, is_active, starts_at, ends_at)
  where is_active = true;

-- Notificações não lidas (badge no front)
create index idx_notifications_unread on public.notifications(profile_id, is_read)
  where is_read = false;

-- Event log por entidade (ver histórico de um pedido/produto)
create index idx_event_log_entity on public.event_log(entity_type, entity_id);
create index idx_event_log_created_at on public.event_log(store_id, created_at desc);

-- Metafields por owner (buscar metafields de um produto)
create index idx_metafields_owner on public.metafields(owner_type, owner_id);

-- Inventário: estoque baixo (alertas no dashboard)
create index idx_inventory_levels_low_stock on public.inventory_levels(store_id, available)
  where available <= 5;

-- Reviews: rating para ordenação
create index idx_reviews_rating on public.reviews(product_id, rating desc, created_at desc)
  where is_visible = true;

-- =====================================================
-- FULL TEXT SEARCH (busca de produtos sem ElasticSearch)
-- Usa dicionário português para stemming
-- =====================================================

-- Coluna computada para busca textual
alter table public.products add column if not exists search_vector tsvector
  generated always as (
    setweight(to_tsvector('portuguese', coalesce(title, '')), 'A') ||
    setweight(to_tsvector('portuguese', coalesce(description, '')), 'B') ||
    setweight(to_tsvector('portuguese', coalesce(vendor, '')), 'C') ||
    setweight(to_tsvector('portuguese', coalesce(product_type, '')), 'C') ||
    setweight(to_tsvector('portuguese', coalesce(array_to_string(tags, ' '), '')), 'C')
  ) stored;

-- Índice GIN para full-text search
create index idx_products_search on public.products using gin(search_vector);

-- Índice trigram para busca fuzzy (autocomplete, "você quis dizer?")
create index idx_products_title_trgm on public.products using gin(title extensions.gin_trgm_ops);

comment on column public.products.search_vector is 'Coluna computada para full-text search em português. Pesos: A=título, B=descrição, C=vendor/tags.';
