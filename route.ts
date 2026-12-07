import {NextResponse} from "next/server";
import {randomUUID} from "crypto";
import {requireUser} from "@/lib/auth";
import {supabaseAdmin} from "@/lib/supabase-admin";
export async function POST(req:Request){
 try{
  const user=await requireUser(req); const {calleeId}=await req.json();
  if(typeof calleeId!=="string"||calleeId===user.id) return NextResponse.json({error:"Choose another registered friend."},{status:400});
  const {data:callee}=await supabaseAdmin.from("profiles").select("id").eq("id",calleeId).maybeSingle();
  if(!callee) return NextResponse.json({error:"Friend not found."},{status:404});
  const room="cm-"+randomUUID().replaceAll("-","");
  const {data,error}=await supabaseAdmin.from("video_calls").insert({caller_id:user.id,callee_id:calleeId,room_name:room,status:"ringing"}).select("id,status").single();
  if(error) throw error;
  return NextResponse.json({callId:data.id,status:data.status});
 }catch(e:any){return NextResponse.json({error:e.message||"Could not create call."},{status:e.message==="UNAUTHENTICATED"?401:500})}
}