import {NextResponse} from "next/server";
import {AccessToken} from "livekit-server-sdk";
import {requireUser} from "@/lib/auth";
import {supabaseAdmin} from "@/lib/supabase-admin";
export async function POST(req:Request){
 try{
  const user=await requireUser(req); const {callId,consent}=await req.json();
  if(consent!==true||typeof callId!=="string") return NextResponse.json({error:"Call ID and explicit consent are required."},{status:400});
  const {data:call,error}=await supabaseAdmin.from("video_calls").select("id,caller_id,callee_id,room_name,status").eq("id",callId).maybeSingle();
  if(error||!call) return NextResponse.json({error:"Call not found."},{status:404});
  if(user.id!==call.caller_id&&user.id!==call.callee_id) return NextResponse.json({error:"You are not invited to this call."},{status:403});
  if(call.status!=="active") return NextResponse.json({error:"The call is not active."},{status:409});
  if(!process.env.LIVEKIT_API_KEY||!process.env.LIVEKIT_API_SECRET||!process.env.LIVEKIT_URL) throw new Error("Live video is not configured.");
  const at=new AccessToken(process.env.LIVEKIT_API_KEY,process.env.LIVEKIT_API_SECRET,{identity:user.id,ttl:"15m"});
  at.addGrant({room:call.room_name,roomJoin:true,canPublish:true,canSubscribe:true});
  return NextResponse.json({token:await at.toJwt(),url:process.env.LIVEKIT_URL,isCaller:user.id===call.caller_id});
 }catch(e:any){return NextResponse.json({error:e.message||"Could not create video token."},{status:e.message==="UNAUTHENTICATED"?401:500})}
}