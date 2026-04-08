-- ============================================================
-- 09_payments.sql
-- Pagamentos e reembolsos — integração Abacate Pay
-- ============================================================

create table public.payments (
  id                  uuid primary key default uuid_generate_v7(),
  order_id            uuid not null references public.orders(id) on delete cascade,
  store_id            uuid not null references public.stores(id) on delete cascade,

  -- Gateway
  gateway             text not null default 'abacate_pay',   -- 'abacate_pay', 'manual', futuro: 'stripe', etc.
  gateway_payment_id  text,                                  -- ID da transação no Abacate Pay
  gateway_charge_id   text,                                  -- ID do charge/cobrança
  gateway_checkout_url text,                                 -- URL de checkout do gateway (se aplicável)

  -- Método
  method              text not null
                        check (method in ('pix', 'credit_card', 'debit_card', 'boleto', 'wallet', 'manual', 'other')),

  -- Status
  status              text not null default 'pending'
                        check (status in ('pending', 'processing', 'paid', 'failed', 'cancelled', 'expired', 'refunded')),

  -- Valores
  amount              numeric(12,2) not null,                -- valor cobrado
  fee                 numeric(12,2) default 0,               -- taxa do gateway
  net_amount          numeric(12,2),                         -- valor líquido (amount - fee)

  -- PIX específico
  pix_qr_code         text,                                  -- QR Code PIX (copia e cola)
  pix_qr_code_image   text,                                  -- URL da imagem do QR Code
  pix_expiration      timestamptz,                           -- expiração do PIX

  -- Detalhes
  installments        integer default 1,                     -- parcelas (cartão)
  card_last_digits    text,                                  -- últimos 4 dígitos do cartão
  card_brand          text,                                  -- bandeira: visa, mastercard, etc.

  -- Resposta completa do gateway (para debugging e audit)
  gateway_response    jsonb not null default '{}'::jsonb,
  webhook_payload     jsonb,                                 -- payload do webhook recebido

  -- Timestamps
  authorized_at       timestamptz,
  paid_at             timestamptz,
  failed_at           timestamptz,
  expired_at          timestamptz,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

comment on table public.payments is 'Registros de pagamento. Gateway principal: Abacate Pay. Suporta PIX, cartão e boleto.';
comment on column public.payments.gateway_response is 'Resposta completa do gateway em JSON. Essencial para debugging e disputas.';
comment on column public.payments.net_amount is 'Valor líquido recebido após taxas do gateway.';

-- ============================================================
-- Reembolsos
-- ============================================================

create table public.refunds (
  id                  uuid primary key default uuid_generate_v7(),
  payment_id          uuid not null references public.payments(id) on delete cascade,
  order_id            uuid not null references public.orders(id) on delete cascade,
  store_id            uuid not null references public.stores(id) on delete cascade,

  amount              numeric(12,2) not null,                -- valor estornado
  reason              text,                                  -- motivo do estorno
  status              text not null default 'pending'
                        check (status in ('pending', 'processing', 'processed', 'failed')),

  -- Gateway
  gateway_refund_id   text,                                  -- ID do estorno no gateway
  gateway_response    jsonb not null default '{}'::jsonb,

  -- Itens devolvidos (opcional, para estornos parciais)
  refund_items        jsonb,                                 -- [{"order_item_id": "...", "quantity": 1, "amount": 50.00}]
  restock             boolean not null default false,         -- devolver ao estoque?

  -- Meta
  notes               text,
  created_by          uuid references public.profiles(id) on delete set null,
  processed_at        timestamptz,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

comment on table public.refunds is 'Reembolsos de pagamentos. Suporta estornos parciais com itens específicos.';
comment on column public.refunds.restock is 'Se true, os itens devolvidos são automaticamente retornados ao estoque.';
