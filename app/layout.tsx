import type {Metadata} from 'next';import './globals.css';
export const metadata:Metadata={title:'Bolsos y Accesorios BK',description:'Lujo y exclusividad. Bolsos, carteras y accesorios en Colombia.'};
export default function Layout({children}:{children:React.ReactNode}){return <html lang="es-CO"><body>{children}</body></html>}
