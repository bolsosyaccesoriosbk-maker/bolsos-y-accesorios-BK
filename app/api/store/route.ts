import {NextResponse} from 'next/server';import {catalog} from '@/lib/db';
export const dynamic='force-dynamic';export async function GET(){try{return NextResponse.json(await catalog())}catch{return NextResponse.json({error:'Catálogo no disponible'},{status:503})}}
