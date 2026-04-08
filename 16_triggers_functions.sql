-- ============================================================
-- 16_triggers_functions.sql
-- Triggers e Functions automáticas do sistema
-- ============================================================

-- =====================================================
-- FUNCTION: auto-update de updated_at
-- Aplicada a todas as tabelas com updated_at
-- =====================================================

create or replace function public.handle_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- Aplicar trigger de updated_at em todas as tabelas relevantes
do $$
declare
  t text;
begin
  for t in
    select unnest(array[
      'stores', 'profiles', 'addresses', 'roles', 'staff_accounts',
      'products', 'product_variants', 'product_options',
      'categories', 'collections',
      'inventory_locations', 'inventory_items', 'inventory_levels',
      'carts', 'cart_items',
      'orders', 'order_items',
      'payments', 'refunds',
      'shipping_zones', 'shipping_rates', 'fulfillments',
      'coupons', 'discount_rules',
      'reviews',
      'webhook_endpoints', 'metafields'
    ])
  loop
    execute format(
      'create trigger set_updated_at before update on public.%I
       for each row execute function public.handle_updated_at()',
      t
    );
  end loop;
end;
$$;

-- =====================================================
-- FUNCTION: criar perfil automaticamente no signup
-- Disparado quando um novo auth.user é criado
-- =====================================================

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_store_id uuid;
begin
  -- Pega a store_id do metadata ou usa a primeira loja ativa
  v_store_id := coalesce(
    (new.raw_app_meta_data->>'store_id')::uuid,
    (select id from public.stores where is_active = true order by created_at limit 1)
  );

  insert into public.profiles (id, store_id, full_name, avatar_url)
  values (
    new.id,
    v_store_id,
    coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name'),
    new.raw_user_meta_data->>'avatar_url'
  );

  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- =====================================================
-- FUNCTION: atualizar avg_rating e review_count do produto
-- Disparado ao inserir/atualizar/deletar review
-- =====================================================

create or replace function public.handle_review_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_product_id uuid;
begin
  -- Define qual product_id usar (new para insert/update, old para delete)
  v_product_id := coalesce(new.product_id, old.product_id);

  update public.products set
    avg_rating = coalesce(
      (select round(avg(rating)::numeric, 1)
       from public.reviews
       where product_id = v_product_id and is_visible = true and moderation_status = 'approved'),
      0
    ),
    review_count = (
      select count(*)
      from public.reviews
      where product_id = v_product_id and is_visible = true and moderation_status = 'approved'
    )
  where id = v_product_id;

  return coalesce(new, old);
end;
$$;

create trigger on_review_change
  after insert or update or delete on public.reviews
  for each row execute function public.handle_review_change();

-- =====================================================
-- FUNCTION: verificar review é de compra verificada
-- Marca is_verified = true se o cliente realmente comprou
-- =====================================================

create or replace function public.handle_review_verify()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.order_id is not null then
    -- Verifica se o pedido existe, é do cliente e contém o produto
    if exists (
      select 1 from public.orders o
      join public.order_items oi on oi.order_id = o.id
      where o.id = new.order_id
        and o.profile_id = new.profile_id
        and oi.product_id = new.product_id
        and o.financial_status = 'paid'
    ) then
      new.is_verified := true;
    end if;
  end if;

  return new;
end;
$$;

create trigger on_review_verify
  before insert on public.reviews
  for each row execute function public.handle_review_verify();

-- =====================================================
-- FUNCTION: registrar no event_log automaticamente
-- Helper para triggers que logam mudanças
-- =====================================================

create or replace function public.log_event(
  p_store_id uuid,
  p_event_type text,
  p_entity_type text,
  p_entity_id uuid,
  p_description text default null,
  p_payload jsonb default '{}'::jsonb,
  p_changes jsonb default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.event_log (store_id, event_type, entity_type, entity_id, actor_id, actor_type, description, payload, changes)
  values (
    p_store_id,
    p_event_type,
    p_entity_type,
    p_entity_id,
    (select auth.uid()),
    case when (select auth.uid()) is not null then
      case when (select public.is_staff(p_store_id)) then 'staff' else 'customer' end
    else 'system'
    end,
    p_description,
    p_payload,
    p_changes
  );
end;
$$;

-- =====================================================
-- FUNCTION: log automático de mudança de status do pedido
-- =====================================================

create or replace function public.handle_order_status_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Status geral
  if old.status is distinct from new.status then
    insert into public.order_status_history (order_id, store_id, field, from_value, to_value, created_by)
    values (new.id, new.store_id, 'status', old.status, new.status, (select auth.uid()));

    perform public.log_event(
      new.store_id, 'order.status_changed', 'order', new.id,
      format('Status: %s → %s', old.status, new.status),
      jsonb_build_object('order_number', new.order_number),
      jsonb_build_object('status', jsonb_build_object('old', old.status, 'new', new.status))
    );
  end if;

  -- Status financeiro
  if old.financial_status is distinct from new.financial_status then
    insert into public.order_status_history (order_id, store_id, field, from_value, to_value, created_by)
    values (new.id, new.store_id, 'financial_status', old.financial_status, new.financial_status, (select auth.uid()));
  end if;

  -- Status de fulfillment
  if old.fulfillment_status is distinct from new.fulfillment_status then
    insert into public.order_status_history (order_id, store_id, field, from_value, to_value, created_by)
    values (new.id, new.store_id, 'fulfillment_status', old.fulfillment_status, new.fulfillment_status, (select auth.uid()));
  end if;

  -- Timestamps automáticos
  if new.status = 'confirmed' and old.status != 'confirmed' then
    new.confirmed_at := now();
  end if;
  if new.financial_status = 'paid' and old.financial_status != 'paid' then
    new.paid_at := now();
  end if;
  if new.status = 'cancelled' and old.status != 'cancelled' then
    new.cancelled_at := now();
  end if;

  return new;
end;
$$;

create trigger on_order_status_change
  before update on public.orders
  for each row execute function public.handle_order_status_change();

-- =====================================================
-- FUNCTION: log criação de pedido
-- =====================================================

create or replace function public.handle_order_created()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.log_event(
    new.store_id, 'order.created', 'order', new.id,
    format('Pedido #%s criado — R$ %s', new.order_number, new.total),
    jsonb_build_object('order_number', new.order_number, 'total', new.total, 'email', new.email)
  );
  return new;
end;
$$;

create trigger on_order_created
  after insert on public.orders
  for each row execute function public.handle_order_created();

-- =====================================================
-- FUNCTION: reservar estoque ao confirmar pedido
-- Decrementa available e incrementa reserved
-- =====================================================

create or replace function public.handle_inventory_reserve()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_inventory_item_id uuid;
  v_inventory_level_id uuid;
  v_tracked boolean;
begin
  -- Busca o inventory_item da variante
  select ii.id, ii.tracked into v_inventory_item_id, v_tracked
  from public.inventory_items ii
  where ii.variant_id = new.variant_id;

  -- Se não rastreia estoque, ignora
  if v_tracked is not true then
    return new;
  end if;

  -- Busca o inventory_level com estoque disponível
  select id into v_inventory_level_id
  from public.inventory_levels
  where inventory_item_id = v_inventory_item_id
    and available >= new.quantity
  order by available desc  -- pega a localização com mais estoque
  limit 1;

  if v_inventory_level_id is null then
    raise exception 'Estoque insuficiente para a variante % (precisa de % unidades)', new.variant_id, new.quantity;
  end if;

  -- Reserva o estoque
  update public.inventory_levels set
    available = available - new.quantity,
    reserved = reserved + new.quantity
  where id = v_inventory_level_id;

  -- Registra a movimentação
  insert into public.inventory_movements (inventory_level_id, store_id, quantity, reason, reference_type, reference_id)
  values (v_inventory_level_id, new.store_id, -new.quantity, 'sale', 'order', new.order_id);

  return new;
end;
$$;

create trigger on_order_item_reserve
  after insert on public.order_items
  for each row execute function public.handle_inventory_reserve();

-- =====================================================
-- FUNCTION: incrementar usage_count do cupom
-- =====================================================

create or replace function public.handle_coupon_used()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.coupons
  set usage_count = usage_count + 1
  where id = new.coupon_id;

  return new;
end;
$$;

create trigger on_coupon_used
  after insert on public.coupon_usage
  for each row execute function public.handle_coupon_used();

-- =====================================================
-- FUNCTION: validar cupom antes de aplicar
-- Chamada via RPC pelo frontend antes do checkout
-- =====================================================

create or replace function public.validate_coupon(
  p_store_id uuid,
  p_code text,
  p_profile_id uuid default null,
  p_order_value numeric default 0
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_coupon record;
  v_usage_count integer;
begin
  -- Busca o cupom
  select * into v_coupon
  from public.coupons
  where store_id = p_store_id
    and code = upper(p_code)
    and is_active = true;

  if v_coupon is null then
    return jsonb_build_object('valid', false, 'error', 'Cupom não encontrado');
  end if;

  -- Verifica validade temporal
  if v_coupon.starts_at > now() then
    return jsonb_build_object('valid', false, 'error', 'Cupom ainda não está ativo');
  end if;

  if v_coupon.ends_at is not null and v_coupon.ends_at < now() then
    return jsonb_build_object('valid', false, 'error', 'Cupom expirado');
  end if;

  -- Verifica limite global
  if v_coupon.usage_limit is not null and v_coupon.usage_count >= v_coupon.usage_limit then
    return jsonb_build_object('valid', false, 'error', 'Cupom esgotado');
  end if;

  -- Verifica limite por cliente
  if p_profile_id is not null and v_coupon.per_customer_limit is not null then
    select count(*) into v_usage_count
    from public.coupon_usage
    where coupon_id = v_coupon.id and profile_id = p_profile_id;

    if v_usage_count >= v_coupon.per_customer_limit then
      return jsonb_build_object('valid', false, 'error', 'Você já usou este cupom o máximo de vezes');
    end if;
  end if;

  -- Verifica valor mínimo
  if v_coupon.min_order_value is not null and p_order_value < v_coupon.min_order_value then
    return jsonb_build_object('valid', false, 'error', format('Valor mínimo do pedido: R$ %s', v_coupon.min_order_value));
  end if;

  -- Calcula desconto
  return jsonb_build_object(
    'valid', true,
    'coupon_id', v_coupon.id,
    'discount_type', v_coupon.discount_type,
    'discount_value', v_coupon.discount_value,
    'max_discount_amount', v_coupon.max_discount_amount,
    'calculated_discount', case
      when v_coupon.discount_type = 'percentage' then
        least(
          p_order_value * (v_coupon.discount_value / 100),
          coalesce(v_coupon.max_discount_amount, p_order_value)
        )
      when v_coupon.discount_type = 'fixed_amount' then
        least(v_coupon.discount_value, p_order_value)
      when v_coupon.discount_type = 'free_shipping' then 0
      else 0
    end
  );
end;
$$;

comment on function public.validate_coupon is 'Valida um cupom e retorna o valor calculado do desconto. Chamada via RPC.';

-- =====================================================
-- FUNCTION: limpar carrinhos expirados
-- Pode ser agendada via pg_cron ou Edge Function
-- =====================================================

create or replace function public.cleanup_expired_carts()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer;
begin
  with deleted as (
    delete from public.carts
    where expires_at < now()
    returning id
  )
  select count(*) into v_count from deleted;

  return v_count;
end;
$$;

comment on function public.cleanup_expired_carts is 'Remove carrinhos expirados. Agendar via pg_cron ou cron externo.';
