import {NextResponse} from 'next/server';
// Bloqueado deliberadamente: no hay proveedor contratado ni firma verificada.
export async function POST(){return NextResponse.json({error:'Integración de pagos no configurada. No se ha confirmado ningún cobro.'},{status:501})}
