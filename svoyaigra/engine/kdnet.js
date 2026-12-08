
/* ===================== СВЯЗЬ ПРЕЗЕНТАЦИИ И ПУЛЬТА (общая часть) ===================== */
const KD={
 brokers:[["wss://public.cloud.shiftr.io",{username:"public",password:"public"}],["wss://broker.emqx.io:8084/mqtt",{}],["wss://broker.hivemq.com:8884/mqtt",{}]],
 adminPub:GAME.adminPub,salt:GAME.adminSalt,iter:120000,
 pult:GAME.site+GAME.id+"/pult.html",
 media:{api:"https://api.github.com/repos/"+GAME.repo+"/contents/"+GAME.id+"/media",site:GAME.site+GAME.id+"/media/"},
 reacts:["👏","😂","😮","🔥","❤️","👍","🤔","😱","🎉","🙏"]};
const KDenc=new TextEncoder(),KDdec=new TextDecoder();
function kdB64(u){let s="";for(let i=0;i<u.length;i+=8192)s+=String.fromCharCode.apply(null,u.subarray(i,i+8192));return btoa(s)}
function kdUb64(s){const b=atob(s),u=new Uint8Array(b.length);for(let i=0;i<b.length;i++)u[i]=b.charCodeAt(i);return u}
function kdHex(u){return Array.from(u,x=>x.toString(16).padStart(2,"0")).join("")}
function kdRid(n){const a="abcdefghijkmnpqrstuvwxyz23456789",r=nacl.randomBytes(n);let s="";for(const x of r)s+=a[x%a.length];return s}
function kdRoom(room){const h=nacl.hash(KDenc.encode("kd-room:"+room));return {topic:"kd2/"+kdHex(h.subarray(0,12)),key:h.slice(32,64)}}
function kdSeal(o,key){const n=nacl.randomBytes(24),c=nacl.secretbox(KDenc.encode(JSON.stringify(o)),n,key),u=new Uint8Array(24+c.length);u.set(n);u.set(c,24);return kdB64(u)}
function kdOpen(s,key){try{const u=kdUb64(s),m=nacl.secretbox.open(u.subarray(24),u.subarray(0,24),key);return m?JSON.parse(KDdec.decode(m)):null}catch(e){return null}}
function kdBox(o,peerPub,mySec){const n=nacl.randomBytes(24);return {n:kdB64(n),c:kdB64(nacl.box(KDenc.encode(JSON.stringify(o)),n,peerPub,mySec))}}
function kdUnbox(x,peerPub,mySec){try{const m=nacl.box.open(kdUb64(x.c),kdUb64(x.n),peerPub,mySec);return m?JSON.parse(KDdec.decode(m)):null}catch(e){return null}}
function kdBrokerList(){const p=new URLSearchParams(location.search).get("broker");if(!p)return KD.brokers;const k=KD.brokers.find(b=>b[0]===p);return [[p,k?k[1]:{}]]}
function kdClean(s,n){return String(s||"").replace(/[\u0000-\u001f<>]/g,"").replace(/\s+/g," ").trim().slice(0,n)}
