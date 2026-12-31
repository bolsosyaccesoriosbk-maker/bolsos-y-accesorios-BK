import {catalog} from '@/lib/db';import Store from '@/components/Store';
export const dynamic='force-dynamic';
export default async function Page(){try{return <Store {...await catalog()}/>}catch{return <main className="container section"><h1>Bolsos y Accesorios BK</h1><p>El catálogo está temporalmente no disponible. Inténtalo nuevamente.</p></main>}}
