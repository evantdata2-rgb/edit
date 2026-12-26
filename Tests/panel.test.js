"use strict";
// Optional: npm install playwright; chromium installed separately, or run npx playwright install chromium.
const {chromium}=require("playwright"),assert=require("node:assert/strict"),path=require("node:path"),{pathToFileURL}=require("node:url");
(async()=>{
 const browser=await chromium.launch({headless:true,...(process.env.CHROMIUM?{executablePath:process.env.CHROMIUM}:{})});
 try{
 const page=await browser.newPage({viewport:{width:720,height:780},deviceScaleFactor:1});
 const errors=[];page.on("pageerror",e=>errors.push(e.message));
 await page.addInitScript(()=>{
  window.messages=[];window.webkit={messageHandlers:{host:{postMessage(m){
   window.messages.push(m);
   if(m.type==="ready") setTimeout(()=>window.receive({type:"host",connected:true,valid:true,name:"FCP mock",seconds:5}),0);
   if(m.type==="demo")setTimeout(()=>window.receive({type:"files",demo:true,files:[{name:"Sample.mp4",url:"file:///sample.mp4",n:25,d:1,w:640,h:360,frames:200,audio:0}]}),0);
   if(m.type==="scan")setTimeout(()=>window.receive({type:"scanDone",segments:[{i:0,start:25,end:100}]}),0);
  }}}};
 });
 await page.goto(pathToFileURL(path.resolve(__dirname,"../Resources/index.html")).href);
 await page.click("#demo");await page.waitForFunction(()=>document.querySelector("#count").textContent==="10");
 assert.equal(await page.textContent("#duration"),"30.00s");
 await page.fill("#command","ഓരോ ക്ലിപ്പും 2 സെക്കൻഡ്");await page.click("#apply");
 assert.equal(await page.textContent("#duration"),"20.00s");
 await page.fill("#command","go to 12 seconds");await page.click("#apply");assert.equal(await page.inputValue("#seek"),"12");
 await page.click("#jump");assert(await page.evaluate(()=>messages.some(m=>m.type==="seek"&&m.seconds===12)));
 await page.click("#scan");await page.waitForFunction(()=>document.querySelector("#count").textContent==="1");
 assert.equal(await page.textContent("#duration"),"3.00s");
 await page.click("#save");assert(await page.evaluate(()=>messages.some(m=>m.type==="save")));
 await page.click("#demo");await page.waitForFunction(()=>document.querySelector("#count").textContent==="10");
 assert.deepEqual(errors,[]);
 if(process.env.PREVIEW)await page.screenshot({path:process.env.PREVIEW,fullPage:true});
 console.log("PASS: browser-based panel interaction with mocked native bridge (not FCP runtime)");
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
