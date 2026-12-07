 "use client";
import "@livekit/components-styles";
import {useEffect,useState} from "react";
import {LiveKitRoom,VideoConference,RoomAudioRenderer} from "@livekit/components-react";
import {useParams,useRouter} from "next/navigation";
import {supabaseBrowser} from "@/lib/supabase-browser";
export default function VideoRoom(){
 const params=useParams<{callId:string}>(); const router=useRouter(); const callId=params.callId;
 const [token,T]=useState(""); const [url,U]=useState(""); const [msg,M]=useState("Connecting securely…"); const [caller,C]=useState(false); const [balance,B]=useState<number|null>(null); const [ready,R]=useState(false);
 useEffect(()=>{let stopped=false;let heartbeat:any;
  async function run(){try{
   const {data:{session}}=await supabaseBrowser().auth.getSession();if(!session)throw new Error("Please log in.");
   const headers={"Content-Type":"application/json","Authorization":"Bearer "+session.access_token};
   const consent=window.confirm("Join this video call? By joining, you consent to live video. The caller pays 5 tokens per started minute. You can leave at any time.");
   if(!consent){router.push("/chat");return}
   const res=await fetch("/api/livekit/token",{method:"POST",headers,body:JSON.stringify({callId,consent:true})});
   const data=await res.json();if(!res.ok)throw new Error(data.error||"Unable to join call.");
   if(stopped)return;T(data.token);U(data.url);C(!!data.isCaller);R(true);M(data.isCaller?"You are paying 5 tokens per started minute.":"The other participant is paying 5 tokens per started minute.");
   if(data.isCaller){
    heartbeat=setInterval(async()=>{
     try{const h=await fetch("/api/calls/heartbeat",{method:"POST",headers,body:JSON.stringify({callId})});const result=await h.json();
      if(typeof result.balance==="number")B(result.balance);
      if(!h.ok||result.status!=="active"){M(result.error||"Call ended.");clearInterval(heartbeat);router.push("/chat");}
     }catch{M("Connection lost. Rejoin only if the call is still active.");clearInterval(heartbeat);}
    },15000);
   }
  }catch(e:any){M(e.message||"Could not connect.");}}
  run();return()=>{stopped=true;if(heartbeat)clearInterval(heartbeat)};
 },[callId,router]);
 async function leave(){try{const {data:{session}}=await supabaseBrowser().auth.getSession();if(session)await fetch("/api/calls/end",{method:"POST",headers:{"Content-Type":"application/json","Authorization":"Bearer "+session.access_token},body:JSON.stringify({callId})})}finally{router.push("/chat")}}
 if(!ready)return <main className="shell"><div className="card"><h1>Video call</h1><p>{msg}</p><button className="btn secondary" onClick={()=>router.push("/chat")}>Back to chat</button></div></main>;
 return <main className="shell"><div className="card"><div className="row" style={{justifyContent:"space-between"}}><div><h1>Cutie Meow video call 📹</h1><p className="muted">{msg}{balance!==null?" · Balance: "+balance+" tokens":""}</p></div><button className="btn secondary" onClick={leave}>End call</button></div><LiveKitRoom serverUrl={url} token={token} connect={true} video={true} audio={true} onDisconnected={leave}><VideoConference/><RoomAudioRenderer/></LiveKitRoom><p className="muted">Caller billing: 5 tokens per started minute. The server checks the balance and stops the call when funds are insufficient.</p></div></main>
}