import 'server-only';
import {cookies} from 'next/headers';
import {createServerClient} from '@supabase/ssr';
import {createClient} from '@supabase/supabase-js';
import {defaults,demo,Product,Settings} from './model';
export function configured(){return !!(process.env.NEXT_PUBLIC_SUPABASE_URL&&process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY&&process.env.SUPABASE_SERVICE_ROLE_KEY)}
export function db(){if(!configured())throw Error('Supabase no configurado');return createClient(process.env.NEXT_PUBLIC_SUPABASE_URL!,process.env.SUPABASE_SERVICE_ROLE_KEY!,{auth:{persistSession:false,autoRefreshToken:false}})}
export async function session(){const jar=await cookies();return createServerClient(process.env.NEXT_PUBLIC_SUPABASE_URL!,process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,{cookies:{getAll:()=>jar.getAll(),setAll(changes){try{changes.forEach(({name,value,options})=>jar.set(name,value,options))}catch{}}}})}
export async function admin(){if(!configured())return null;const s=await session();const {data:{user}}=await s.auth.getUser();if(!user)return null;const {data,error}=await s.from('administrators').select('user_id').eq('user_id',user.id).maybeSingle();return !error&&data?user:null}
export async function catalog():Promise<{products:Product[];settings:Settings;demoMode:boolean;acceptOrders:boolean}>{if(!configured())return {products:demo,settings:defaults,demoMode:true,acceptOrders:false};const client=db();const [p,s]=await Promise.all([client.from('products').select('*,variants(*)').eq('active',true).order('created_at',{ascending:false}),client.from('store_settings').select('data').eq('id',1).single()]);if(p.error||s.error)throw Error('No se pudo cargar el catálogo');return {products:p.data as Product[],settings:{...defaults,...s.data.data},demoMode:false,acceptOrders:process.env.ENABLE_ORDER_REQUESTS==='true'}}
