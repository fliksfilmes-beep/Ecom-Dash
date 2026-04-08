-- ============================================================
-- 15_rls.sql
-- Row Level Security — políticas de acesso para todas as tabelas
-- Padrão: (select auth.uid()) para cache (5-10x mais rápido)
-- ============================================================

-- =====================================================
-- HELPERS
-- =====================================================

-- Verificar se é o dono do perfil
create or replace function public.is_own_profile()
returns boolean
language sql
security definer
set search_path = ''
stable
as $$
  select (select auth.uid()) is not null;
$$;

-- Verificar se é cliente da loja (tem profile nessa store)
create or replace function public.is_customer_of_store(p_store_id uuid)
returns boolean
language sql
security definer
set search_path = ''
stable
as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid())
      and store_id = p_store_id
  );
$$;

-- =====================================================
-- STORES
-- =====================================================
alter table public.stores enable row level security;

-- Qualquer um pode ver lojas ativas (storefront público)
create policy stores_select on public.stores
  for select using (is_active = true);

-- Apenas staff pode gerenciar
create policy stores_manage on public.stores
  for all to authenticated
  using ((select public.is_staff(id)));

-- =====================================================
-- PROFILES
-- =====================================================
alter table public.profiles enable row level security;

-- Usuário vê apenas o próprio perfil
create policy profiles_select_own on public.profiles
  for select to authenticated
  using (id = (select auth.uid()));

-- Staff vê perfis de clientes da loja
create policy profiles_select_staff on public.profiles
  for select to authenticated
  using ((select public.has_permission(store_id, 'customers.read')));

-- Usuário edita apenas o próprio
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- Inserção via trigger de auth.users
create policy profiles_insert on public.profiles
  for insert to authenticated
  with check (id = (select auth.uid()));

-- =====================================================
-- ADDRESSES
-- =====================================================
alter table public.addresses enable row level security;

create policy addresses_own on public.addresses
  for all to authenticated
  using (profile_id = (select auth.uid()))
  with check (profile_id = (select auth.uid()));

create policy addresses_staff on public.addresses
  for select to authenticated
  using ((select public.has_permission(store_id, 'customers.read')));

-- =====================================================
-- PRODUCTS (público para leitura, staff para escrita)
-- =====================================================
alter table public.products enable row level security;

-- Qualquer um pode ver produtos ativos (storefront)
create policy products_select_public on public.products
  for select using (status = 'active' and published_at <= now());

-- Staff vê todos os produtos (incluindo drafts)
create policy products_select_staff on public.products
  for select to authenticated
  using ((select public.has_permission(store_id, 'products.read')));

-- Staff gerencia produtos
create policy products_manage on public.products
  for insert to authenticated
  with check ((select public.has_permission(store_id, 'products.write')));

create policy products_update on public.products
  for update to authenticated
  using ((select public.has_permission(store_id, 'products.write')));

create policy products_delete on public.products
  for delete to authenticated
  using ((select public.has_permission(store_id, 'products.delete')));

-- =====================================================
-- PRODUCT OPTIONS, OPTION VALUES, IMAGES
-- =====================================================
alter table public.product_options enable row level security;
alter table public.product_option_values enable row level security;
alter table public.product_images enable row level security;

-- Leitura pública
create policy product_options_select on public.product_options for select using (true);
create policy option_values_select on public.product_option_values for select using (true);
create policy product_images_select on public.product_images for select using (true);

-- Staff gerencia
create policy product_options_manage on public.product_options
  for all to authenticated
  using ((select public.has_permission(store_id, 'products.write')));

create policy option_values_manage on public.product_option_values
  for all to authenticated
  using ((select public.has_permission(store_id, 'products.write')));

create policy product_images_manage on public.product_images
  for all to authenticated
  using ((select public.has_permission(store_id, 'products.write')));

-- =====================================================
-- PRODUCT VARIANTS
-- =====================================================
alter table public.product_variants enable row level security;

create policy variants_select on public.product_variants for select using (true);

create policy variants_manage on public.product_variants
  for all to authenticated
  using ((select public.has_permission(store_id, 'products.write')));

-- =====================================================
-- CATEGORIES & COLLECTIONS
-- =====================================================
alter table public.categories enable row level security;
alter table public.product_categories enable row level security;
alter table public.collections enable row level security;
alter table public.collection_products enable row level security;
alter table public.collection_rules enable row level security;

-- Leitura pública
create policy categories_select on public.categories for select using (is_active = true);
create policy product_categories_select on public.product_categories for select using (true);
create policy collections_select on public.collections for select using (is_active = true);
create policy collection_products_select on public.collection_products for select using (true);
create policy collection_rules_select on public.collection_rules for select using (true);

-- Staff gerencia
create policy categories_manage on public.categories
  for all to authenticated using ((select public.has_permission(store_id, 'products.write')));

create policy product_categories_manage on public.product_categories
  for all to authenticated using ((select public.has_permission(store_id, 'products.write')));

create policy collections_manage on public.collections
  for all to authenticated using ((select public.has_permission(store_id, 'products.write')));

create policy collection_products_manage on public.collection_products
  for all to authenticated using ((select public.has_permission(store_id, 'products.write')));

create policy collection_rules_manage on public.collection_rules
  for all to authenticated using ((select public.has_permission(store_id, 'products.write')));

-- =====================================================
-- INVENTORY
-- =====================================================
alter table public.inventory_locations enable row level security;
alter table public.inventory_items enable row level security;
alter table public.inventory_levels enable row level security;
alter table public.inventory_movements enable row level security;

create policy inv_locations_select on public.inventory_locations
  for select to authenticated
  using ((select public.has_permission(store_id, 'inventory.read')));

create policy inv_locations_manage on public.inventory_locations
  for all to authenticated
  using ((select public.has_permission(store_id, 'inventory.write')));

create policy inv_items_select on public.inventory_items
  for select to authenticated
  using ((select public.has_permission(store_id, 'inventory.read')));

create policy inv_items_manage on public.inventory_items
  for all to authenticated
  using ((select public.has_permission(store_id, 'inventory.write')));

create policy inv_levels_select on public.inventory_levels
  for select to authenticated
  using ((select public.has_permission(store_id, 'inventory.read')));

create policy inv_levels_manage on public.inventory_levels
  for all to authenticated
  using ((select public.has_permission(store_id, 'inventory.write')));

create policy inv_movements_select on public.inventory_movements
  for select to authenticated
  using ((select public.has_permission(store_id, 'inventory.read')));

create policy inv_movements_insert on public.inventory_movements
  for insert to authenticated
  with check ((select public.has_permission(store_id, 'inventory.write')));

-- =====================================================
-- CARTS (dono ou anônimo via session)
-- =====================================================
alter table public.carts enable row level security;
alter table public.cart_items enable row level security;

-- Dono do carrinho ou anônimo por session (usando request header)
create policy carts_own on public.carts
  for all using (
    profile_id = (select auth.uid())
    or (profile_id is null and session_id = current_setting('request.headers', true)::json->>'x-session-id')
  );

create policy cart_items_own on public.cart_items
  for all using (
    exists (
      select 1 from public.carts c
      where c.id = cart_id
        and (c.profile_id = (select auth.uid())
          or (c.profile_id is null and c.session_id = current_setting('request.headers', true)::json->>'x-session-id'))
    )
  );

-- Acesso anônimo (anon role) para carrinhos
create policy carts_anon on public.carts
  for all to anon
  using (
    profile_id is null
    and session_id = current_setting('request.headers', true)::json->>'x-session-id'
  );

create policy cart_items_anon on public.cart_items
  for all to anon
  using (
    exists (
      select 1 from public.carts c
      where c.id = cart_id
        and c.profile_id is null
        and c.session_id = current_setting('request.headers', true)::json->>'x-session-id'
    )
  );

-- =====================================================
-- ORDERS
-- =====================================================
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.order_status_history enable row level security;

-- Cliente vê os próprios pedidos
create policy orders_customer on public.orders
  for select to authenticated
  using (profile_id = (select auth.uid()));

-- Staff vê todos os pedidos da loja
create policy orders_staff_select on public.orders
  for select to authenticated
  using ((select public.has_permission(store_id, 'orders.read')));

-- Staff gerencia pedidos
create policy orders_staff_manage on public.orders
  for all to authenticated
  using ((select public.has_permission(store_id, 'orders.write')));

-- Order items: segue a política do pedido pai
create policy order_items_customer on public.order_items
  for select to authenticated
  using (
    exists (select 1 from public.orders o where o.id = order_id and o.profile_id = (select auth.uid()))
  );

create policy order_items_staff on public.order_items
  for all to authenticated
  using ((select public.has_permission(store_id, 'orders.read')));

-- Status history
create policy order_history_customer on public.order_status_history
  for select to authenticated
  using (
    exists (select 1 from public.orders o where o.id = order_id and o.profile_id = (select auth.uid()))
  );

create policy order_history_staff on public.order_status_history
  for all to authenticated
  using ((select public.has_permission(store_id, 'orders.read')));

-- =====================================================
-- PAYMENTS & REFUNDS
-- =====================================================
alter table public.payments enable row level security;
alter table public.refunds enable row level security;

-- Cliente vê pagamentos dos próprios pedidos
create policy payments_customer on public.payments
  for select to authenticated
  using (
    exists (select 1 from public.orders o where o.id = order_id and o.profile_id = (select auth.uid()))
  );

create policy payments_staff on public.payments
  for all to authenticated
  using ((select public.has_permission(store_id, 'payments.read')));

create policy refunds_customer on public.refunds
  for select to authenticated
  using (
    exists (select 1 from public.orders o where o.id = order_id and o.profile_id = (select auth.uid()))
  );

create policy refunds_staff on public.refunds
  for all to authenticated
  using ((select public.has_permission(store_id, 'payments.refund')));

-- =====================================================
-- SHIPPING & FULFILLMENT
-- =====================================================
alter table public.shipping_zones enable row level security;
alter table public.shipping_rates enable row level security;
alter table public.fulfillments enable row level security;
alter table public.fulfillment_items enable row level security;

-- Zonas e taxas: leitura pública (exibir no checkout)
create policy shipping_zones_select on public.shipping_zones for select using (is_active = true);
create policy shipping_rates_select on public.shipping_rates for select using (is_active = true);

-- Staff gerencia
create policy shipping_zones_manage on public.shipping_zones
  for all to authenticated using ((select public.has_permission(store_id, 'shipping.write')));

create policy shipping_rates_manage on public.shipping_rates
  for all to authenticated using ((select public.has_permission(store_id, 'shipping.write')));

-- Fulfillment: cliente vê dos próprios pedidos
create policy fulfillments_customer on public.fulfillments
  for select to authenticated
  using (
    exists (select 1 from public.orders o where o.id = order_id and o.profile_id = (select auth.uid()))
  );

create policy fulfillments_staff on public.fulfillments
  for all to authenticated
  using ((select public.has_permission(store_id, 'shipping.write')));

create policy fulfillment_items_customer on public.fulfillment_items
  for select to authenticated
  using (
    exists (
      select 1 from public.fulfillments f
      join public.orders o on o.id = f.order_id
      where f.id = fulfillment_id and o.profile_id = (select auth.uid())
    )
  );

create policy fulfillment_items_staff on public.fulfillment_items
  for all to authenticated
  using ((select public.has_permission(store_id, 'shipping.write')));

-- =====================================================
-- MARKETING (Coupons, Discounts)
-- =====================================================
alter table public.coupons enable row level security;
alter table public.coupon_usage enable row level security;
alter table public.discount_rules enable row level security;

-- Cupons ativos são legíveis no checkout (para validação)
create policy coupons_select on public.coupons
  for select using (is_active = true);

create policy coupons_manage on public.coupons
  for all to authenticated
  using ((select public.has_permission(store_id, 'marketing.write')));

create policy coupon_usage_own on public.coupon_usage
  for select to authenticated
  using (profile_id = (select auth.uid()));

create policy coupon_usage_staff on public.coupon_usage
  for all to authenticated
  using ((select public.has_permission(store_id, 'marketing.read')));

create policy discount_rules_select on public.discount_rules
  for select using (is_active = true);

create policy discount_rules_manage on public.discount_rules
  for all to authenticated
  using ((select public.has_permission(store_id, 'marketing.write')));

-- =====================================================
-- ENGAGEMENT (Reviews, Wishlists)
-- =====================================================
alter table public.reviews enable row level security;
alter table public.wishlists enable row level security;

-- Reviews visíveis são públicos
create policy reviews_select on public.reviews
  for select using (is_visible = true and moderation_status = 'approved');

-- Staff vê todas (incluindo pendentes/rejeitadas)
create policy reviews_staff on public.reviews
  for select to authenticated
  using ((select public.has_permission(store_id, 'products.read')));

-- Cliente cria review dos próprios pedidos
create policy reviews_insert on public.reviews
  for insert to authenticated
  with check (profile_id = (select auth.uid()));

-- Cliente edita próprias reviews
create policy reviews_update_own on public.reviews
  for update to authenticated
  using (profile_id = (select auth.uid()));

-- Staff pode moderar
create policy reviews_moderate on public.reviews
  for update to authenticated
  using ((select public.has_permission(store_id, 'products.write')));

-- Wishlists: apenas o dono
create policy wishlists_own on public.wishlists
  for all to authenticated
  using (profile_id = (select auth.uid()))
  with check (profile_id = (select auth.uid()));

-- =====================================================
-- SYSTEM (Notifications, Webhooks, Events, Metafields, Settings)
-- =====================================================
alter table public.notifications enable row level security;
alter table public.webhook_endpoints enable row level security;
alter table public.event_log enable row level security;
alter table public.metafields enable row level security;
alter table public.store_settings enable row level security;

-- Notificações: apenas o dono
create policy notifications_own on public.notifications
  for all to authenticated
  using (profile_id = (select auth.uid()));

-- Webhooks: apenas staff com settings
create policy webhooks_manage on public.webhook_endpoints
  for all to authenticated
  using ((select public.has_permission(store_id, 'settings.write')));

-- Event log: apenas leitura para staff
create policy event_log_staff on public.event_log
  for select to authenticated
  using ((select public.has_permission(store_id, 'settings.read')));

-- Metafields de produtos: leitura pública
create policy metafields_select_product on public.metafields
  for select using (owner_type in ('product', 'variant', 'collection'));

-- Staff gerencia todos os metafields
create policy metafields_manage on public.metafields
  for all to authenticated
  using ((select public.has_permission(store_id, 'products.write')));

-- Settings: staff com permissão
create policy settings_select on public.store_settings
  for select to authenticated
  using ((select public.has_permission(store_id, 'settings.read')));

create policy settings_manage on public.store_settings
  for all to authenticated
  using ((select public.has_permission(store_id, 'settings.write')));

-- =====================================================
-- RBAC tables (roles, permissions, staff_accounts)
-- =====================================================
alter table public.permissions enable row level security;
alter table public.roles enable row level security;
alter table public.role_permissions enable row level security;
alter table public.staff_accounts enable row level security;

-- Permissions: leitura pública (para exibir no admin)
create policy permissions_select on public.permissions for select using (true);

-- Roles: leitura para staff da loja
create policy roles_select on public.roles
  for select to authenticated
  using ((select public.has_permission(store_id, 'staff.read')));

create policy roles_manage on public.roles
  for all to authenticated
  using ((select public.has_permission(store_id, 'staff.write')));

create policy role_permissions_select on public.role_permissions
  for select to authenticated using (true);

create policy role_permissions_manage on public.role_permissions
  for all to authenticated
  using (
    exists (
      select 1 from public.roles r
      where r.id = role_id
        and (select public.has_permission(r.store_id, 'staff.write'))
    )
  );

-- Staff: o próprio se vê + staff managers
create policy staff_select_own on public.staff_accounts
  for select to authenticated
  using (profile_id = (select auth.uid()));

create policy staff_select_admin on public.staff_accounts
  for select to authenticated
  using ((select public.has_permission(store_id, 'staff.read')));

create policy staff_manage on public.staff_accounts
  for all to authenticated
  using ((select public.has_permission(store_id, 'staff.write')));
