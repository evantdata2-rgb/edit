"use strict";
// Frame-based, non-destructive planning. No source file is modified.
(function(root){
function int(v,name,min=0,max=Number.MAX_SAFE_INTEGER){
 if(!Number.isSafeInteger(v)||v<min||v>max)throw Error("Invalid "+name+".");
 return v;
}
const escapeXML=s=>String(s).replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f]/g,"").replaceAll("&","&amp;").replaceAll('"',"&quot;").replaceAll("<","&lt;").replaceAll(">","&gt;");
const gcd=(a,b)=>b?gcd(b,a%b):Math.abs(a);
function rational(a,b){if(!Number.isSafeInteger(a)||!Number.isSafeInteger(b)||b<=0)throw Error("Timeline exceeds safe time precision.");if(!a)return"0s";let g=gcd(a,b);return (a/g)+"/"+(b/g)+"s"}
function plan(files,o={}){
 if(!Array.isArray(files)||!files.length)throw Error("Choose source media first.");
 if(files.length>10000)throw Error("Maximum 10,000 sources.");
 const {n,d,w,h}=files[0],fps=Math.round(n/d);
 int(n,"frame rate",1);int(d,"frame rate denominator",1);int(w,"width",1);int(h,"height",1);
 const head=int(o.head??0,"start trim"),tail=int(o.tail??0,"end trim"),fixed=int(o.fixed??0,"output frames"),speed=int(o.speed??100,"speed",1,400);
 const t=(frames,den=1)=>rational(frames*d,n*den);
 const items=[];let k=0;
 function add(i,start,end){
   const f=files[i];
   if(f.n!==n||f.d!==d||f.w!==w||f.h!==h)throw Error("Use matching frame rates and dimensions.");
   int(f.frames,"source duration",1);int(start,"IN frame",0,f.frames);int(end,"OUT frame",1,f.frames);
   if(!f.url.startsWith("file:"))throw Error("Only local file URLs are supported.");
   start+=head;const available=end-tail-start,max=Math.floor(available*100/speed),len=fixed||max;
   if(len<1||len>max||available<=0)throw Error("Insufficient footage: "+f.name);
   if(items.length>=10000)throw Error("Maximum 10,000 cuts.");
   items.push({i,start,len,offset:k,sourceEnd:start+len*speed/100});k=int(k+len,"timeline frames");
 }
 function tc(s){
  let a=s.trim().split(":").map(Number);
  if(!/^\d+:\d\d:\d\d:\d\d$/.test(s.trim())||a[1]>59||a[2]>59||a[3]>=fps)throw Error("Invalid non-drop timecode: "+s);
  return int(((a[0]*60+a[1])*60+a[2])*fps+a[3],"timecode");
 }
 if((o.ranges||"").trim()){
  if(files.length!==1)throw Error("Typed timecode ranges require one source.");
  for(const line of o.ranges.trim().split(/\r?\n/)){if(!line.trim())continue;let p=line.trim().split(/\s*[-–,]\s*/);if(p.length!==2)throw Error("Use IN – OUT, one range per line.");add(0,tc(p[0]),tc(p[1]));}
 }else if(o.segments){
  if(!o.segments.length)throw Error("No qualifying audio-active segments found.");
  for(const s of o.segments){add(int(s.i,"source index",0,files.length-1),s.start,s.end)}
 }else files.forEach((f,i)=>add(i,0,f.frames));
 const sources=[],byURL=new Map();
 for(const f of files){if(!byURL.has(f.url)){byURL.set(f.url,sources.length);sources.push(f);}}
 const resources=sources.map((f,i)=>'<asset id="a'+i+'" name="'+escapeXML(f.name)+'" start="0s" duration="'+t(f.frames)+'" hasVideo="1" format="r1"'+(f.audio?' hasAudio="1" audioSources="1" audioChannels="'+int(f.audio,"audio channels",1,2)+'"':'')+'><media-rep kind="original-media" src="'+escapeXML(f.url)+'"/></asset>').join("\n");
 const clips=items.map(({i,start,len,offset})=>{
  const f=files[i];const map=speed===100?'':'<timeMap frameSampling="'+(o.flow?'optical-flow':'floor')+'"><timept time="0s" value="'+t(start)+'" interp="linear"/><timept time="'+t(len)+'" value="'+t(start*100+len*speed,100)+'" interp="linear"/></timeMap>';
  return '<asset-clip ref="a'+byURL.get(f.url)+'" name="'+escapeXML(f.name)+'" offset="'+t(offset)+'" start="'+t(map?0:start)+'" duration="'+t(len)+'">'+map+'</asset-clip>';
 }).join("\n");
 const title=escapeXML((o.title||"HIJLAN Draft").trim().slice(0,100)||"HIJLAN Draft");
 const xml='<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE fcpxml>\n<fcpxml version="1.11"><resources><format id="r1" frameDuration="'+t(1)+'" width="'+w+'" height="'+h+'"/>\n'+resources+'</resources><project name="'+title+'"><sequence format="r1" duration="'+t(k)+'" tcStart="0s" tcFormat="NDF"><spine>\n'+clips+'</spine></sequence></project></fcpxml>';
 return {items,xml,seconds:k*d/n,frames:k};
}
// Explicit command grammar: parse first; user reviews the resulting draft.
function command(raw,fps=25){
 let s=raw.trim().toLowerCase().replace(/[൦-൯]/g,c=>String(c.charCodeAt(0)-0x0d66)).replace(/\s+/g," ");
 let patch={}, action;
 const number=(rx)=>{const m=s.match(rx);return m?Number(m[1]):null;};
 let a=number(/(?:trim start|start trim|ആദ്യത്തെ|ആദ്യ|തുടക്കത്തിൽ)\s*(\d+)\s*(?:frames?|ഫ്രെയിം(?:സ്|കൾ)?)/);
 let b=number(/(?:trim end|end trim|അവസാനത്തെ|അവസാനം)\s*(\d+)\s*(?:frames?|ഫ്രെയിം(?:സ്|കൾ)?)/);
 let c=number(/(?:each|every|ഓരോ ക്ലിപ്പും|ഓരോ ക്ലിപ്പ്)\s*(\d+(?:\.\d+)?)\s*(?:seconds?|sec|സെക്കൻഡ്|സെക്കന്റ്|സെക്കന്റ്‌സ്)/);
 let d=number(/(?:speed|വേഗം|സ്പീഡ്)\s*(\d+)\s*(?:%|percent|ശതമാനം)?/);
 if(a!==null)patch.head=a;if(b!==null)patch.tail=b;if(c!==null)patch.fixed=Math.round(c*fps);if(d!==null)patch.speed=d;
 if(/optical flow|ഒപ്റ്റിക്കൽ ഫ്ലോ/.test(s))patch.flow=true;
 let seek=number(/^(?:go to|seek|പ്ലേഹെഡ്|പ്ലേഹെഡ് നീക്കുക)\s*(\d+(?:\.\d+)?)\s*(?:seconds?|sec|സെക്കൻഡ്|സെക്കന്റ്)?$/);
 if(seek!==null)action={type:"seek",seconds:seek};
 if(/^(?:remove silence|silence removal|നിശബ്ദത നീക്കുക|നിശ്ശബ്ദത നീക്കുക)$/.test(s))action={type:"scan"};
 if(/^(?:reset|റീസെറ്റ്)$/.test(s))action={type:"reset"};
 if(!Object.keys(patch).length&&!action)throw Error("Command not recognized. Use the examples below.");
 return {patch,action};
}
const api={plan,command,rational};
if(typeof module!=="undefined"&&module.exports)module.exports=api;else Object.assign(root,api);
})(typeof window!=="undefined"?window:globalThis);
