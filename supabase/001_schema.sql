-- Ejecutar una vez en un proyecto Supabase nuevo. No incluye usuarios ni claves.
begin;
create extension if not exists pgcrypto;
create table public.administrators(user_id uuid primary key references auth.users(id) on delete cascade);
create table public.products(id uuid primary key default gen_random_uuid(),sku text unique not null,name text not null,category text not null,description text not null default '',material text not null default '',dimensions text not null default '',price integer not null check(price>=0),original integer check(original>=0),active boolean not null default true,featured boolean not null default false,created_at timestamptz not null default now());
create table public.variants(id uuid primary key default gen_random_uuid(),product_id uuid not null references public.products(id) on delete cascade,name text not null,hex text not null check(hex ~ '^#[0-9A-Fa-f]{6}$'),stock integer not null check(stock>=0),price integer check(price>=0),images text[] not null default '{}',unique(product_id,name));
create table public.store_settings(id integer primary key check(id=1),data jsonb not null);
insert into public.store_settings values(1,'{"brand":"Bolsos y Accesorios BK","tagline":"Lujo y exclusividad","shipping":12000,"freeShipping":200000,"accent":"#a88752","heroTitle":"Elegancia sin esfuerzo.","heroText":"Piezas que elevan cada momento.","heroImage":"/hero.jpg","logo":"","whatsapp":"","instagram":"","facebook":"","email":"","banner":"","policies":"Políticas pendientes de publicación."}');
create table public.coupons(code text primary key,kind text not null check(kind in ('percent','fixed')),value integer not null check(value>0),active boolean not null default true,ends_at timestamptz,check(kind<>'percent' or value<=100));
create table public.orders(id uuid primary key default gen_random_uuid(),request_id uuid unique not null,number text unique not null,customer jsonb not null,items jsonb not null,subtotal integer not null check(subtotal>=0),discount integer not null check(discount>=0),shipping integer not null check(shipping>=0),total integer not null check(total>=0),status text not null default 'pending' check(status in('pending','paid','preparing','shipped','delivered','cancelled','refunded')),tracking text not null default '',created_at timestamptz not null default now(),paid_at timestamptz);
create table public.payments(id uuid primary key default gen_random_uuid(),order_id uuid not null references public.orders(id),provider text not null default 'manual',external_id text unique,status text not null default 'pending',amount integer not null check(amount>=0),fee integer,proof_path text,created_at timestamptz default now());
create table public.audit_log(id bigint generated always as identity primary key,actor uuid references auth.users(id),action text not null,details jsonb,created_at timestamptz not null default now());
create index variants_product_idx on public.variants(product_id);
create index orders_status_idx on public.orders(status,created_at desc);
alter table public.administrators enable row level security;
alter table public.products enable row level security;
alter table public.variants enable row level security;
alter table public.store_settings enable row level security;
alter table public.coupons enable row level security;
alter table public.orders enable row level security;
alter table public.payments enable row level security;
alter table public.audit_log enable row level security;
-- Lectura limitada del rol propio. Los demás accesos pasan por las rutas del servidor.
create policy own_admin_role on public.administrators for select to authenticated using(user_id=auth.uid());
revoke all on public.products,public.variants,public.store_settings,public.coupons,public.orders,public.payments,public.audit_log from anon,authenticated;
grant select on public.administrators to authenticated;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('product-images','product-images',true,5000000,array['image/jpeg','image/png','image/webp']) on conflict(id) do nothing;
insert into storage.buckets(id,name,public) values('payment-proofs','payment-proofs',false) on conflict(id) do nothing;

-- Presupuesto del servidor, agrupación de variantes, bloqueo ordenado y reserva no vinculante.
-- La unidad se descuenta únicamente al marcar el pedido pagado.
create function public.create_order(p_request uuid,p_items jsonb,p_coupon text,p_customer jsonb) returns jsonb language plpgsql set search_path=public as $$
declare
 o orders%rowtype; rec record; v record; c coupons%rowtype; sub bigint:=0; dis bigint:=0; ship bigint; total_amount bigint; order_lines jsonb:='[]'; settings jsonb; number_value text;
begin
 perform pg_advisory_xact_lock(hashtextextended(p_request::text,0));
 select * into o from orders where request_id=p_request;
 if found then return jsonb_build_object('number',o.number,'total',o.total,'created',false); end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)<1 or jsonb_array_length(p_items)>30 then raise exception 'Carrito inválido'; end if;
 for rec in select (x->>'variant_id')::uuid id,sum((x->>'quantity')::integer) quantity from jsonb_array_elements(p_items) x group by 1 order by 1 loop
   if rec.quantity<1 or rec.quantity>20 then raise exception 'Cantidad inválida'; end if;
   select va.id,va.stock,va.name color,coalesce(va.price,p.price) unit_price,p.name,p.active into v from variants va join products p on p.id=va.product_id where va.id=rec.id for update of va;
   if not found or not v.active or v.stock<rec.quantity then raise exception 'Inventario insuficiente'; end if;
   sub:=sub+v.unit_price::bigint*rec.quantity;
   order_lines:=order_lines||jsonb_build_array(jsonb_build_object('variant_id',v.id,'name',v.name,'color',v.color,'quantity',rec.quantity,'price',v.unit_price));
 end loop;
 if coalesce(trim(p_coupon),'')<>'' then
   select * into c from coupons where code=upper(trim(p_coupon)) and active and (ends_at is null or ends_at>now());
   if not found then raise exception 'Cupón inválido'; end if;
   dis:=case when c.kind='percent' then round(sub*c.value/100.0) else least(sub,c.value) end;
 end if;
 select data into settings from store_settings where id=1;
 ship:=case when (settings->>'freeShipping') is not null and sub>=(settings->>'freeShipping')::bigint then 0 else coalesce((settings->>'shipping')::bigint,12000) end;
 total_amount:=sub-dis+ship;
 if total_amount>2147483647 then raise exception 'Total inválido'; end if;
 number_value:='BK-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,12));
 insert into orders(request_id,number,customer,items,subtotal,discount,shipping,total) values(p_request,number_value,p_customer,order_lines,sub,dis,ship,total_amount) returning * into o;
 return jsonb_build_object('number',o.number,'total',o.total,'created',true);
end $$;
-- Transiciones idempotentes, con bloqueo de orden y de inventario. No procesa cobros.
create function public.transition_order(p_id uuid,p_status text,p_tracking text,p_actor uuid) returns void language plpgsql set search_path=public as $$
declare o orders%rowtype; rec record; available_units integer;
begin
 if not exists(select 1 from administrators where user_id=p_actor) then raise exception 'No autorizado'; end if;
 select * into o from orders where id=p_id for update;
 if not found then raise exception 'Pedido inexistente'; end if;
 if o.status=p_status then update orders set tracking=coalesce(p_tracking,tracking) where id=p_id; return; end if;
 if not ((o.status='pending' and p_status in('paid','cancelled')) or (o.status='paid' and p_status in('preparing','refunded')) or (o.status='preparing' and p_status in('shipped','refunded')) or (o.status='shipped' and p_status in('delivered','refunded')) or (o.status='delivered' and p_status='refunded')) then raise exception 'Transición no permitida'; end if;
 if p_status='paid' then
   for rec in select (x->>'variant_id')::uuid id,sum((x->>'quantity')::int) qty from jsonb_array_elements(o.items) x group by 1 order by 1 loop
     select stock into available_units from variants where id=rec.id for update;
     if not found or available_units<rec.qty then raise exception 'Inventario insuficiente'; end if;
     update variants set stock=stock-rec.qty where id=rec.id;
   end loop;
   insert into payments(order_id,provider,status,amount) values(p_id,'manual','confirmed',o.total);
 end if;
 if p_status='refunded' then update payments set status='refunded' where order_id=p_id; end if;
 update orders set status=p_status,tracking=coalesce(p_tracking,tracking),paid_at=case when p_status='paid' then now() else paid_at end where id=p_id;
 insert into audit_log(actor,action,details) values(p_actor,'order_transition',jsonb_build_object('id',p_id,'from',o.status,'to',p_status));
end $$;
-- Guarda producto y variantes dentro de una transacción.
create function public.save_product(p jsonb,p_actor uuid) returns uuid language plpgsql set search_path=public as $$
declare pid uuid:=(p->>'id')::uuid; v jsonb; vid uuid;
begin
 if not exists(select 1 from administrators where user_id=p_actor) then raise exception 'No autorizado'; end if;
 insert into products(id,sku,name,category,description,material,dimensions,price,original,active,featured)
 values(pid,p->>'sku',p->>'name',p->>'category',p->>'description',p->>'material',p->>'dimensions',(p->>'price')::int,(p->>'original')::int,(p->>'active')::bool,(p->>'featured')::bool)
 on conflict(id) do update set sku=excluded.sku,name=excluded.name,category=excluded.category,description=excluded.description,material=excluded.material,dimensions=excluded.dimensions,price=excluded.price,original=excluded.original,active=excluded.active,featured=excluded.featured;
 for v in select value from jsonb_array_elements(p->'variants') loop
   vid:=(v->>'id')::uuid;
   if exists(select 1 from variants where id=vid and product_id<>pid) then raise exception 'Variante inválida'; end if;
   insert into variants(id,product_id,name,hex,stock,price,images) values(vid,pid,v->>'name',v->>'hex',(v->>'stock')::int,(v->>'price')::int,array(select jsonb_array_elements_text(v->'images')))
   on conflict(id) do update set name=excluded.name,hex=excluded.hex,stock=excluded.stock,price=excluded.price,images=excluded.images;
 end loop;
 -- Conserva las referencias de pedidos: las variantes retiradas quedan con stock cero.
 update variants set stock=0 where product_id=pid and not exists(select 1 from jsonb_array_elements(p->'variants') x where (x->>'id')::uuid=variants.id);
 insert into audit_log(actor,action,details) values(p_actor,'product_save',jsonb_build_object('id',pid));
 return pid;
end $$;
revoke execute on function public.create_order(uuid,jsonb,text,jsonb),public.transition_order(uuid,text,text,uuid),public.save_product(jsonb,uuid) from public,anon,authenticated;
grant execute on function public.create_order(uuid,jsonb,text,jsonb),public.transition_order(uuid,text,text,uuid),public.save_product(jsonb,uuid) to service_role;
commit;
