-- Opcional. Crea modelos ficticios editables y ocultables desde administración.
insert into public.products(id,sku,name,category,description,material,dimensions,price,original,featured) values
('aaaaaaaa-0000-4000-8000-000000000001','DEMO-001','Éloise','Bolsos de mano','Producto ficticio de prueba','Material de ejemplo','28 × 22 × 12 cm',129900,159900,true),
('aaaaaaaa-0000-4000-8000-000000000002','DEMO-002','Siena','Carteras','Producto ficticio de prueba','Material de ejemplo','19 × 10 × 3 cm',79900,null,true),
('aaaaaaaa-0000-4000-8000-000000000003','DEMO-003','Amélie','Bolsos de hombro','Producto ficticio de prueba','Material de ejemplo','31 × 23 × 11 cm',149900,189900,true)
on conflict do nothing;
insert into public.variants(product_id,name,hex,stock) values
('aaaaaaaa-0000-4000-8000-000000000001','Caramelo','#a77743',8),
('aaaaaaaa-0000-4000-8000-000000000001','Negro','#25211f',4),
('aaaaaaaa-0000-4000-8000-000000000002','Beige','#bbab95',6),
('aaaaaaaa-0000-4000-8000-000000000003','Chocolate','#654633',5),
('aaaaaaaa-0000-4000-8000-000000000003','Marfil','#e4d7bf',0)
on conflict do nothing;
insert into public.coupons(code,kind,value) values('BIENVENIDA10','percent',10) on conflict do nothing;
