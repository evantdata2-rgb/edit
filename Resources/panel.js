"use strict";
const el=id=>document.getElementById(id),send=(type,data={})=>window.webkit?.messageHandlers?.host?.postMessage({type,...data});
let files=[],draft=null,segments=null,busy=false,paused=false,hostReady=false,transcribing=false;
const fields=["head","tail","fixed","speed"];
function status(message,error=false){el("status").textContent=message;el("status").classList.toggle("error",error)}
function opts(){return {title:el("title").value,ranges:el("ranges").value,flow:el("flow").checked,...Object.fromEntries(fields.map(k=>[k,el(k).valueAsNumber])),segments:segments??undefined}}
function setBusy(v){busy=v;el("scan").disabled=v||!files.length;el("pause").disabled=!v;el("stop").disabled=!v;el("pick").disabled=v;el("demo").disabled=v;el("reset").disabled=v;el("clearScan").disabled=v;drawSources()}
function clearScan(){segments=null;el("progress").value=0;el("scanInfo").textContent="Review proposed cuts before import. Audio-level detection, not speech understanding."}
function reset(){for(const k of fields)el(k).value=k==="speed"?100:0;el("flow").checked=false;el("ranges").value="";clearScan();refresh()}
function drawSources(){el("transcribe").disabled=transcribing||!files.length;el("sourceCount").textContent=files.length+" files";el("sources").replaceChildren();files.forEach((f,i)=>{let row=document.createElement("div");row.className="clip";let number=document.createElement("small");number.textContent=i+1;let name=document.createElement("span");name.textContent=f.name;name.title=f.name;let actions=document.createElement("div");for(const [label,delta] of [["↑",-1],["↓",1],["×",0]]){let b=document.createElement("button");b.textContent=label;b.title=delta===0?"Remove":delta===-1?"Move up":"Move down";b.disabled=busy||(delta!==0&&(i+delta<0||i+delta>=files.length));b.onclick=()=>{clearScan();if(delta===0)files.splice(i,1);else [files[i],files[i+delta]]=[files[i+delta],files[i]];drawSources();refresh()};actions.append(b)}row.append(number,name,actions);el("sources").append(row)})}
function refresh(){
 draft=null;el("save").disabled=true;el("copy").disabled=true;el("scan").disabled=busy||!files.length;send("draft",{xml:""});
 for(const k of ["strip","cuts"])el(k).replaceChildren();el("count").textContent="0";el("duration").textContent="0.00s";el("rate").textContent="—";
 if(!files.length){status("Choose media or load the sample.");return}
 try{draft=plan(files,opts());el("count").textContent=draft.items.length;el("duration").textContent=draft.seconds.toFixed(2)+"s";el("rate").textContent=(files[0].n/files[0].d).toFixed(3);
 for(const [i,c] of draft.items.entries()){let b=document.createElement("i");b.style.flex=c.len;b.title=files[c.i].name;el("strip").append(b);let row=document.createElement("div");row.className="clip";let n=document.createElement("small");n.textContent=i+1;let label=document.createElement("span");label.textContent=files[c.i].name;let time=document.createElement("small");time.textContent="IN "+c.start+"f · "+c.len+"f";row.append(n,label,time);el("cuts").append(row)}
 el("save").disabled=false;el("copy").disabled=false;send("draft",{xml:draft.xml});status(el("speed").value==="100"?"Draft ready for review.":"Retiming is experimental; check the imported result.");
 }catch(e){status(e.message,true)}
}
window.receive=r=>{
 switch(r.type){
 case "files": files=r.files;reset();if(r.demo){files=Array(10).fill(files[0]);el("head").value=5;el("fixed").value=75;refresh()}drawSources();setBusy(false);break;
 case "host":hostReady=r.connected&&r.valid;el("host").textContent=r.connected?"Connected · "+r.name:"Final Cut Pro not connected";el("playhead").textContent=r.valid?"Playhead "+Number(r.seconds).toFixed(3)+"s":"No active sequence";el("jump").disabled=!hostReady;break;
 case "status":status(r.message,r.error);break;
 case "progress":el("progress").value=r.progress;el("scanInfo").textContent=r.message;break;
 case "scanDone":paused=false;el("pause").textContent="Pause";setBusy(false);segments=r.segments;el("ranges").value="";el("fixed").value=0;el("head").value=0;el("tail").value=0;el("progress").value=1;el("scanInfo").textContent=segments.length+" proposed audio-active ranges. Review the draft.";refresh();break;
 case "scanStopped":paused=false;el("pause").textContent="Pause";setBusy(false);status(r.message,r.error);break;
 case "transcript":el("transcript").value=r.text;el("copyTranscript").disabled=!r.text;break;
 case "transcribeState":transcribing=r.active;el("transcribe").disabled=r.active||!files.length;el("transcribeStop").disabled=!r.active;el("transcribeInfo").textContent=r.message;if(r.error)status(r.message,true);break;
 case "voice":el("command").value=r.text;break;
 case "voiceState":el("mic").disabled=r.recording;el("micStop").disabled=!r.recording;if(r.message)status(r.message,r.error);break;
 case "preset":if(r.values){for(const k of fields)el(k).value=r.values[k];el("flow").checked=r.values.flow;clearScan();refresh();status("Preset loaded.")}else status("No saved preset.");break;
 }
};
el("pick").onclick=()=>send("pick");el("demo").onclick=()=>send("demo");el("reset").onclick=reset;el("slow").onclick=()=>{el("speed").value=60;el("flow").checked=true;refresh()};el("three").onclick=()=>{if(files.length){el("fixed").value=Math.round(3*files[0].n/files[0].d);refresh()}};
el("save").onclick=()=>draft&&send("save");el("copy").onclick=()=>draft&&send("copy");el("jump").onclick=()=>{if(hostReady)send("seek",{seconds:el("seek").valueAsNumber})};
el("scan").onclick=()=>{if(busy)return;const threshold=el("threshold").valueAsNumber,gap=el("gap").valueAsNumber;if(!Number.isFinite(threshold)||threshold< -70||threshold> -6||!Number.isFinite(gap)||gap<.2||gap>10){status("Check threshold and minimum silence.",true);return}setBusy(true);el("progress").value=0;send("scan",{files,threshold,gap})};
el("pause").onclick=()=>{paused=!paused;send(paused?"pause":"resume");el("pause").textContent=paused?"Resume":"Pause"};el("stop").onclick=()=>send("stop");el("clearScan").onclick=()=>{clearScan();refresh()};
el("transcribe").onclick=()=>{if(files.length&&!transcribing){el("transcript").value="";el("copyTranscript").disabled=true;send("transcribe",{url:files[0].url,locale:el("locale").value})}};el("transcribeStop").onclick=()=>send("transcribeStop");el("copyTranscript").onclick=()=>send("copyTranscript",{text:el("transcript").value});
el("mic").onclick=()=>send("mic");el("micStop").onclick=()=>send("micStop");
el("presetSave").onclick=()=>send("presetSave",{values:Object.fromEntries([...fields.map(k=>[k,el(k).valueAsNumber]),["flow",el("flow").checked]])});el("presetLoad").onclick=()=>send("presetLoad");
el("apply").onclick=()=>{try{const c=command(el("command").value,files.length?files[0].n/files[0].d:25);if(c.action&&Object.keys(c.patch).length)throw Error("Use one action or edit settings per command.");if(c.action?.type==="seek"){if(!hostReady)throw Error("Open an FCP project first.");el("seek").value=c.action.seconds;status("Review target, then click Go to.");return}if(c.action?.type==="scan"){if(!busy&&files.length)el("scan").click();else throw Error("Choose source media first.");return}if(c.action?.type==="reset"){if(busy)throw Error("Stop analysis first.");reset();return}for(const [k,v] of Object.entries(c.patch)){if(k==="flow")el(k).checked=v;else el(k).value=v}refresh()}catch(e){status(e.message,true)}};
document.addEventListener("input",e=>{if([...fields,"title","flow","ranges"].includes(e.target.id)){if(e.target.id==="ranges"&&el("ranges").value.trim())segments=null;refresh()}});
send("ready");refresh();
