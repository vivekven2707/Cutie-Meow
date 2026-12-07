import {NextResponse} from "next/server";
import {requireUser} from "@/lib/auth";
import {supabaseAdmin} from "@/lib/supabase-admin";
export async function POST(req:Request){
 try{
  const user=await requireUser(req); const {callId}=await req.json();
  if(typeof callId!=="string") return NextResponse.json({error:"Call ID required."},{status:400});
  const {data,error}=await supabaseAdmin.rpc("accept_video_call",{p_call_id:callId,p_user_id:user.id});
  if(error) throw error;
  if(data?.status==="insufficient_tokens") return NextResponse.json({error:"The caller does not have enough tokens to start this call.",...data},{status:402});
  return NextResponse.json(data);
 }catch(e:any){return NextResponse.json({error:e.message||"Could not accept call."},{status:e.message==="UNAUTHENTICATED"?401:400})}
}