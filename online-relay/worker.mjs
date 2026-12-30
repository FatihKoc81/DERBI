// Private casual match relay: the host is the simulation authority, not this transport.
// No account, chat, gameplay logging, player directory, or public matchmaking.
const ROOM = /^[A-F0-9]{20}$/;
const TOKEN = /^[a-f0-9]{64}$/;
const MAX_AGE_MS = 2 * 60 * 60 * 1000;
const MAX_PACKET = 32768;
const finite = (v, max=1e6) => typeof v==="number"&&Number.isFinite(v)&&Math.abs(v)<=max;
const vec3 = a => Array.isArray(a)&&a.length===3&&a.every(v=>finite(v,100000));
const nodeID = v => typeof v==="string"&&/^(?:T[01]_(?:[0-9]|10)|Hakem|Yardimci[01])?$/.test(v);
const brief = (v,n=80)=>typeof v==="string"&&v.length<=n;
function validState(s){
  if(!s||typeof s!=="object"||!brief(s.state,25)||!finite(s.st)||!finite(s.clock)||!finite(s.half,4)||!Array.isArray(s.score)||s.score.length!==2||!s.score.every(v=>finite(v,1000))||
    !Array.isArray(s.added)||s.added.length!==4||!s.added.every(v=>finite(v,1000))||!Array.isArray(s.dir)||s.dir.length!==2||!s.dir.every(v=>finite(v,1))||
    !Array.isArray(s.players)||s.players.length>25||![s.ball,s.bv,s.camera,s.rot].every(vec3)||!finite(s.fov,180)||!nodeID(s.holder)||!nodeID(s.taker)||
    !Array.isArray(s.controlled)||s.controlled.length!==2||!s.controlled.every(nodeID)||!brief(s.restart,30)||!finite(s.restart_team,1)||
    !Array.isArray(s.charge)||s.charge.length!==2||!s.charge.every(v=>finite(v,10))||!Array.isArray(s.charging)||s.charging.length!==2||!s.charging.every(v=>brief(v,40)))return false;
  return s.players.every(a=>Array.isArray(a)&&a.length===17&&nodeID(a[0])&&!!a[0]&&vec3(a[1])&&vec3(a[2])&&finite(a[3])&&brief(a[4],40)&&[5,6,7,8,9,11,16].every(i=>finite(a[i]))&&brief(a[10],100)&&typeof a[12]==="boolean"&&[13,14,15].every(i=>brief(a[i],40)));
}
const bytes = new TextEncoder();
const fail = (status, msg) => new Response(msg, {status});
const hex = b => [...new Uint8Array(b)].map(n=>n.toString(16).padStart(2,"0")).join("");
const digest = async t => hex(await crypto.subtle.digest("SHA-256", bytes.encode(t)));
const send = (ws, m) => { if(ws.readyState===1) ws.send(JSON.stringify(m)); };

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/derbi/health" && request.method === "GET")
      return new Response(JSON.stringify({service:"derbi-online-relay",protocol:1}),{headers:{"content-type":"application/json"}});
    const code = url.pathname.match(/^\/derbi\/v1\/rooms\/([A-F0-9]{20})$/)?.[1];
    if (!code || !ROOM.test(code) || request.method!=="GET") return fail(404,"Not found");
    if (request.headers.get("Upgrade")?.toLowerCase()!=="websocket") return fail(426,"WebSocket required");
    return env.ROOMS.get(env.ROOMS.idFromName(code)).fetch(request);
  }
};
export class DerbiRoom {
  constructor(ctx) { this.ctx=ctx; this.state=null; }
  async fetch(req) {
    if(this.ctx.getWebSockets().length>=4) return fail(429,"Room busy");
    const [client,server] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(server);
    server.serializeAttachment({seat:-1, opened:Date.now(), count:0, second:0});
    send(server,{t:"hello_required",v:1});
    return new Response(null,{status:101,webSocket:client});
  }
  peers() { return this.ctx.getWebSockets().filter(w=>w.readyState===1 && w.deserializeAttachment()?.seat>=0); }
  peer(seat) { return this.peers().find(w=>w.deserializeAttachment().seat===seat); }
  async load() { if(this.state===null) this.state=await this.ctx.storage.get("room")||{created:0,seats:[null,null],started:false}; return this.state; }
  async save(s) { await this.ctx.storage.put("room",s); this.state=s; }
  announce() {
    const n=this.peers().length;
    for(const p of this.peers()) send(p,{t:"presence",connected:n,started:!!this.state?.started});
  }
  reject(ws,msg){ send(ws,{t:"error",message:msg}); ws.close(1008,"room policy"); }
  async webSocketMessage(ws,raw) {
    const a=ws.deserializeAttachment();
    if(!a || typeof raw!=="string" || bytes.encode(raw).length>MAX_PACKET) return this.reject(ws,"invalid_packet");
    const now=Date.now(), sec=Math.floor(now/1000);
    a.count=a.second===sec?a.count+1:1; a.second=sec;
    if(a.count>42) return this.reject(ws,"rate_limit");
    ws.serializeAttachment(a);
    let m;try{m=JSON.parse(raw);}catch{return this.reject(ws,"invalid_json");}
    if(!m || typeof m!=="object" || typeof m.t!=="string") return this.reject(ws,"invalid_packet");
    if(a.seat<0){
      if(now-a.opened>15000 || m.t!=="hello" || m.v!==1 || ![0,1].includes(m.seat) || !TOKEN.test(m.token??""))return this.reject(ws,"invalid_hello");
      const seat=m.seat, hash=await digest(m.token);
      // Serialize room creation and seat reservation, including concurrent rejoin races.
      const result=await this.ctx.blockConcurrencyWhile(async()=>{
        const s=await this.load();
        if(s.created && now-s.created>MAX_AGE_MS) return "room_expired";
        if(s.seats[seat] && s.seats[seat]!==hash) return "seat_taken";
        if(seat===0&&!s.created){s.created=now; await this.ctx.storage.setAlarm(now+MAX_AGE_MS);}
        if(seat===1&&!s.seats[0]) return "room_not_found";
        if(seat===1&&!s.seats[1]&&!this.peer(0)) return "host_offline";
        if(!s.seats[seat]){s.seats[seat]=hash; await this.save(s);}
        const old=this.peer(seat);
        if(old && old!==ws){const oa=old.deserializeAttachment();oa.seat=-1;old.serializeAttachment(oa);old.close(1008,"session replaced");}
        a.seat=seat; a.seq=-1; ws.serializeAttachment(a);
        return null;
      });
      if(result)return this.reject(ws,result);
      send(ws,{t:"welcome",seat,v:1,started:!!this.state.started});
      this.announce(); return;
    }
    const s=await this.load();
    if(now-s.created>MAX_AGE_MS)return this.reject(ws,"room_expired");
    if(m.t==="ping"&&Number.isFinite(m.stamp))return send(ws,{t:"pong",stamp:m.stamp});
    if(m.t==="leave"){
      for(const p of this.peers()){if(p!==ws) send(p,{t:"ended"}); try{p.close(1000,"room ended");}catch{}}
      await this.ctx.storage.deleteAll();this.state=null;return;
    }
    if(m.t==="start"){
      if(a.seat!==0||!this.peer(1)||s.started||!m.config||!Number.isInteger(m.config.home)||!Number.isInteger(m.config.away)||m.config.home<0||m.config.away<0||m.config.home===m.config.away||m.config.home>20000||m.config.away>20000)return this.reject(ws,"invalid_start");
      s.started=true;s.config={home:m.config.home,away:m.config.away};
      await this.save(s);
      for(const p of this.peers())send(p,{t:"start",config:s.config});
      return;
    }
    if(m.t==="resume"){
      if(!s.started)return;
      if(a.seat===0)send(ws,{t:"resume",config:s.config});
      else send(ws,{t:"resume",config:s.config});
      return;
    }
    if(!s.started)return this.reject(ws,"not_started");
    if(m.t==="input"){
      if(a.seat!==1||!Number.isSafeInteger(m.seq)||m.seq<=a.seq||!Array.isArray(m.stick)||m.stick.length!==2||!m.stick.every(v=>typeof v==="number"&&Number.isFinite(v)&&Math.abs(v)<=1)||!Number.isInteger(m.buttons)||m.buttons<0||m.buttons>65535||!Number.isInteger(m.pressed)||m.pressed<0||m.pressed>65535||!Number.isInteger(m.released)||m.released<0||m.released>65535)return this.reject(ws,"invalid_input");
      a.seq=m.seq;ws.serializeAttachment(a);
      const host=this.peer(0); if(host)send(host,{t:"input",seq:m.seq,stick:m.stick,buttons:m.buttons,pressed:m.pressed,released:m.released});return;
    }
    if(m.t==="state"){
      if(a.seat!==0||!Number.isSafeInteger(m.seq)||m.seq<=a.seq||!validState(m.snapshot))return this.reject(ws,"invalid_state");
      a.seq=m.seq; ws.serializeAttachment(a);
      const guest=this.peer(1); if(guest)send(guest,{t:"state",seq:m.seq,snapshot:m.snapshot});return;
    }
    return this.reject(ws,"unauthorized_message");
  }
  async webSocketClose(ws){await this.load();this.announce();}
  async webSocketError(ws){try{ws.close(1011,"transport error");}catch{}await this.load();this.announce();}
  async alarm(){for(const ws of this.ctx.getWebSockets())try{ws.close(1000,"room expired");}catch{}await this.ctx.storage.deleteAll();this.state=null;}
}
