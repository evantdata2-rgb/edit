"use strict";
// Deterministic mock DOM and WK message bridge. No browser or native FCP needed.
const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const root=path.join(__dirname,"../Resources");
class Element {
 constructor(){this.value="";this.textContent="";this.checked=false;this.disabled=false;this.children=[];this.style={};this.classList={toggle(){}}}
 get valueAsNumber(){return this.value===""?NaN:Number(this.value)}
 append(...elements){this.children.push(...elements)}
 replaceChildren(){this.children=[]}
 click(){if(!this.disabled)this.onclick?.()}
}
const html=fs.readFileSync(path.join(root,"index.html"),"utf8"),elements={};
for(const m of html.matchAll(/<[^>]+id="([^"]+)"[^>]*>/g)){let e=new Element();let v=m[0].match(/\bvalue="([^"]*)"/);if(v)e.value=v[1];e.disabled=/\bdisabled\b/.test(m[0]);elements[m[1]]=e}
const messages=[];
const sandbox={console,document:{getElementById:k=>elements[k],createElement:()=>new Element(),addEventListener(){}},window:{webkit:{messageHandlers:{host:{postMessage:m=>messages.push(m)}}}}};sandbox.window.window=sandbox.window;
vm.createContext(sandbox);
vm.runInContext(fs.readFileSync(path.join(root,"engine.js"),"utf8"),sandbox);
sandbox.plan=sandbox.window.plan;sandbox.command=sandbox.window.command;
vm.runInContext(fs.readFileSync(path.join(root,"panel.js"),"utf8"),sandbox);
assert(messages.some(m=>m.type==="ready"));
const recv=sandbox.window.receive;
recv({type:"host",connected:true,valid:true,name:"FCP Mock",seconds:3});assert(!elements.jump.disabled);
recv({type:"files",demo:true,files:[{name:"Sample.mp4",url:"file:///tmp/sample.mp4",n:25,d:1,w:640,h:360,frames:200,audio:0}]});
assert.equal(elements.count.textContent,10);assert.equal(elements.duration.textContent,"30.00s");
assert(messages.some(m=>m.type==="draft"&&m.xml.includes("<asset-clip")));
elements.command.value="ഓരോ ക്ലിപ്പും 2 സെക്കൻഡ്";elements.apply.click();assert.equal(elements.duration.textContent,"20.00s");
elements.command.value="go to 12 seconds";elements.apply.click();assert.equal(elements.seek.value,12);
assert(!messages.some(m=>m.type==="seek"));elements.jump.click();assert(messages.some(m=>m.type==="seek"&&m.seconds===12));
elements.scan.click();assert(messages.some(m=>m.type==="scan"));assert(!elements.pause.disabled);
elements.pause.click();assert(messages.some(m=>m.type==="pause"));elements.pause.click();assert(messages.some(m=>m.type==="resume"));
recv({type:"scanDone",segments:[{i:0,start:25,end:100}]});assert.equal(elements.duration.textContent,"3.00s");
elements.save.click();assert(messages.some(m=>m.type==="save"));
elements.mic.click();assert(messages.some(m=>m.type==="mic"));recv({type:"voice",text:"speed 60"});assert.equal(elements.command.value,"speed 60");
console.log("PASS: mock panel/bridge interaction, demo, command review, seek, scan, pause/resume, save and microphone routes");
