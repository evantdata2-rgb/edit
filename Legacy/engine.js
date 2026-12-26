"use strict";
function plan(files,o){
 if(!files.length) throw Error("Choose footage first.");
 let {n,d,w,h}=files[0], k=0, items=[];
 let integer=(x,min=0)=>{if(!Number.isSafeInteger(x)||x<min)throw Error("Check numeric settings.");return x};
 let fps=Math.round(n/d), speed=integer(o.speed,1), head=integer(o.head), tail=integer(o.tail), fixed=integer(o.fixed);
 const tc=s=>{
 let a=s.split(":").map(Number);
 if(!/^\d+:\d\d:\d\d:\d\d$/.test(s)||a[1]>59||a[2]>59||a[3]>=fps)throw Error("Invalid non-drop timecode: "+s);
 return ((a[0]*60+a[1])*60+a[2])*fps+a[3]
 };
 function add(i,start,end){
 let f=files[i];
 if(f.n!==n||f.d!==d||f.w!==w||f.h!==h)throw Error("Use matching frame rates and dimensions.");
 if(end>f.frames||start>=end)throw Error("Invalid range in "+f.name);
 start+=head;
 let max=Math.floor((end-tail-start)*100/speed),len=fixed||max;
 if(len<1||len>max)throw Error("Insufficient footage: "+f.name);
 items.push({i,start,len,offset:k});k+=len;
 }
 if(o.ranges.trim()){
 if(files.length!==1)throw Error("Ranges require one source.");
 for(let line of o.ranges.trim().split(/\r?\n/)){
 if(!line.trim())continue;
 let pair=line.trim().split(/\s*[-,]\s*/);
 if(pair.length!==2)throw Error("Use IN - OUT, one range per line.");
 add(0,tc(pair[0]),tc(pair[1]));
 }
 }else files.forEach((f,i)=>add(i,0,f.frames));
 const t=(v,q=1)=>v===0?"0s":(v*d)+"/"+(n*q)+"s";
 const esc=s=>s.replaceAll("&","&amp;").replaceAll('"',"&quot;").replaceAll("<","&lt;").replaceAll(">","&gt;");
 let sources=[...new Set(files)];let resources=sources.map((f,i)=>'<asset id="a'+i+'" name="'+esc(f.name)+'" start="0s" duration="'+t(f.frames)+'" hasVideo="1" format="r1"'+(f.audio?' hasAudio="1" audioSources="1" audioChannels="'+f.audio+'"':'')+'><media-rep kind="original-media" src="'+esc(f.url)+'"/></asset>').join("\n");
 let clips=items.map(({i,start,len,offset})=>{
 let map=speed===100?'':'<timeMap frameSampling="'+(o.flow?'optical-flow':'floor')+'"><timept time="0s" value="'+t(start)+'" interp="linear"/><timept time="'+t(len)+'" value="'+t(start*100+len*speed,100)+'" interp="linear"/></timeMap>';
 return '<asset-clip ref="a'+sources.indexOf(files[i])+'" name="'+esc(files[i].name)+'" offset="'+t(offset)+'" start="'+t(map?0:start)+'" duration="'+t(len)+'">'+map+'</asset-clip>'
 }).join("\n");
 let xml='<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE fcpxml>\n<fcpxml version="1.11"><resources><format id="r1" frameDuration="'+t(1)+'" width="'+w+'" height="'+h+'"/>\n'+resources+'</resources><project name="HIJLAN Draft '+Date.now()+'"><sequence format="r1" duration="'+t(k)+'" tcStart="0s" tcFormat="NDF"><spine>\n'+clips+'</spine></sequence></project></fcpxml>';
 return {items,xml,seconds:k*d/n};
}
if(typeof module!=="undefined")module.exports=plan;
