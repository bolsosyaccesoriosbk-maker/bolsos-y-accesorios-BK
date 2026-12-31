# Bolsos y Accesorios BK

Tienda colombiana en español desarrollada con Next.js (App Router), TypeScript, CSS adaptable y Supabase. Marca: Bolsos y Accesorios BK, lujo y exclusividad. **Estado: versión inicial para pruebas; no está lista para aceptar pagos reales.**

## Ejecutar
1. Instalar Node.js 22 LTS (o compatible) y ejecutar `npm install`.
2. Copiar `.env.example` a `.env.local`.
3. Ejecutar `npm run dev` y abrir http://localhost:3000. Sin Supabase se muestra un catálogo ficticio, el carrito funciona localmente y el pedido de prueba no persiste datos personales. No hay credenciales admin predeterminadas.
4. `npm run check` y `npm run build` para validar.

## Base de datos y administrador
1. En un proyecto Supabase nuevo, ejecutar `supabase/001_schema.sql` en SQL Editor. Opcional: `supabase/002_demo.sql` para insertar productos y cupón ficticios; desactívalos antes de publicar.
2. Configurar las tres variables de Supabase de `.env.example` en el entorno privado. La clave de servicio nunca se sube a GitHub y nunca debe usar el prefijo NEXT_PUBLIC.
3. Crear un usuario administrador desde Authentication > Users. Copiar su UUID y ejecutar en SQL Editor (sustituir el marcador):
   ```sql
   insert into public.administrators(user_id) values ('UUID_DEL_USUARIO');
   ```
4. Ir a /login e iniciar sesión. El servidor comprueba la membresía en administrators en todas las rutas privadas. Configure el dominio y las Redirect URLs de Auth para /auth/callback. Pruebe recuperación de contraseña.
5. En /admin > Configuración, cargar logotipo e imágenes, establecer el WhatsApp comercial autorizado, Instagram, Facebook, email, tarifas de envío, políticas y color de acento. Las redes pendientes no se publican; el teléfono se configura en la base de datos y no se incluye en este repositorio público. Verifica todas las fotos y descripciones de inventario.
6. El catálogo y administración utilizan Supabase Storage. Las imágenes de productos son públicas. El bucket de comprobantes es privado, reservado para una integración futura.

## Pedidos y pagos
El flujo permite solicitudes de pedido de prueba sin cobros. Si Supabase está configurado, el administrador puede probar pedidos con datos ficticios mediante ENABLE_ORDER_REQUESTS=true en un entorno de prueba. La función SQL calcula precios, descuentos y envío en el servidor, agrupa cantidades y comprueba inventario; el id de solicitud evita que un reintento duplique un pedido. El inventario se descuenta en una transacción al confirmar el estado de pago manual. Los pedidos pendientes no reservan inventario, por lo que se debe verificar disponibilidad antes de aceptar dinero. Las solicitudes públicas necesitan limitación de frecuencia y controles antiabuso antes de producción. La transición de reembolso registra un estado, no mueve dinero ni repone automáticamente inventario.

Los pagos electrónicos, comprobantes, datos bancarios, conciliaciones y desembolsos NO están implementados. La ruta webhook devuelve 501 y jamás confirma un pago. El proveedor queda por definir. Antes de una futura integración se requiere una cuenta comercial administrada por una persona autorizada, un entorno de pruebas, verificación de firma de webhooks oficiales, idempotencia por identificador externo, conciliación de importes, referencias y moneda y revisión de seguridad. No almacenar tarjetas, CVV ni credenciales bancarias. No publicar claves; no activar cobros por cambiar una variable.

Opcional: RESEND_API_KEY y MAIL_FROM permiten intentar enviar una confirmación de solicitud desde el servidor. Hace falta un remitente verificado; falta confirmar funcionamiento en entorno real, reintentos y notificaciones de estados.

## Publicación
Importar este repositorio en un alojamiento que permita ejecutar Next.js del lado servidor (por ejemplo Vercel). Configurar variables de entorno allí, aplicar el SQL y comprobar /, /admin y /login en HTTPS. GitHub Pages no ejecuta el backend de esta aplicación. GitHub almacena código, no es una publicación de la tienda. Mantener ENABLE_ORDER_REQUESTS=false mientras se valida privacidad, políticas comerciales, seguridad y pruebas de integración. No introducir datos reales en las pruebas.

## Funcionalidades iniciales
- Catálogo, búsqueda y filtros, detalle de modelo y galería por color.
- Variantes con precio y stock; carrito persistente en navegador; compra de prueba.
- Admin autenticado: crear/editar/ocultar productos, fotos y variantes, pedidos y guía, clientes por historial, cupones, configuración, resumen y CSV.
- RLS activada y tablas privadas sin acceso directo anónimo. Logs administrativos básicos.
- Imagen editorial generada para diseño, no representa inventario real. Los productos demo se muestran como ilustraciones; reemplazarlos por fotos propias.

## Pendientes antes de producción
Integrar y probar proveedor de pagos autorizado; carga/revisión segura de comprobantes, cuenta de cliente e historial autenticado, registro independiente de categorías y clientes, indexación/URL individual por producto, descuentos y cotización de envío en tiempo real, notificaciones de guía, informes paginados y conciliados, validación integral de datos, políticas revisadas, protección antiabuso, reserva/expiración de inventario, pruebas de concurrencia y seguridad, accesibilidad y tests de extremo a extremo. Los informes actuales usan hasta 300 pedidos recientes y fechas UTC. La gestión de productos desactiva los modelos en lugar de eliminarlos para preservar historial. Las variantes existentes se conservan con stock cero. No se implementa reembolso real.
