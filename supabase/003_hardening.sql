-- Refuerza permisos explícitos para proyectos con Data API opt-in.
-- Ya incluido en la migración de Supabase del proyecto bolsos BK.
begin;
revoke all on public.administrators from anon, authenticated;
grant select on public.administrators to authenticated;
grant select, insert, update, delete on public.administrators, public.products, public.variants, public.store_settings, public.coupons, public.orders, public.payments, public.audit_log to service_role;
grant usage, select on sequence public.audit_log_id_seq to service_role;
create index if not exists payments_order_idx on public.payments(order_id);
create index if not exists audit_log_actor_idx on public.audit_log(actor);
commit;
