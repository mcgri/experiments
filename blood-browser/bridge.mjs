import {spawn} from 'node:child_process'
import {createInterface} from 'node:readline'
import fs from 'node:fs'
const child=spawn('./engine',[],{stdio:['ignore','ignore','inherit','pipe','pipe'],env:{PATH:'/usr/bin:/bin'}})
child.on('exit',code=>process.exit(code||0))
let id=0, buffer='', pending=new Map()
child.stdio[4].setEncoding('utf8').on('data',chunk=>{
 buffer+=chunk
 while(buffer.includes('\0')){
 const pos=buffer.indexOf('\0'), msg=JSON.parse(buffer.slice(0,pos))
 buffer=buffer.slice(pos+1)
 pending.get(msg.id)?.(msg);pending.delete(msg.id)
 }
})
function send(method,params={},sessionId){
 return new Promise((resolve,reject)=>{
 const key=++id
 pending.set(key,m=>m.error?reject(Error(method+JSON.stringify(m.error))):resolve(m.result))
 child.stdio[3].write(JSON.stringify({id:key,method,params,sessionId})+'\0')
 })
}
async function open(i){
 const {targetId}=await send('Target.createTarget',{url:'about:blank'})
 const {sessionId}=await send('Target.attachToTarget',{targetId,flatten:true})
 const call=(method,params)=>send(method,params,sessionId)
 await call('Emulation.setDeviceMetricsOverride',{width:960,height:640,deviceScaleFactor:1,mobile:false})
 await call('Page.navigate',{url:'data:text/html;base64,'+Buffer.from(fs.readFileSync('page.html','utf8').replaceAll('INDEX',i)).toString('base64')})
 return call
}
const pages=[]
async function run(line){
 const [cmd,...args]=line.split(' ')
 if(cmd==='open') pages.push(await open(pages.length+1))
 const c=pages[+args[0]||0],x=+args[1],y=+args[2]
 if(cmd==='click')for(const type of ['mousePressed','mouseReleased'])
 await c('Input.dispatchMouseEvent',{type,x,y,button:'left',clickCount:1})
 if(cmd==='scroll')await c('Runtime.evaluate',{expression:'window.scrollBy(0,'+x+')'})
 if(cmd==='type')await c('Input.insertText',{text:Buffer.from(args[1],'base64').toString()})
 if(cmd==='delete')await c('Runtime.evaluate',{expression:'document.activeElement.value=document.activeElement.value.slice(0,-1)'})
 if(cmd==='check')console.error(await c('Runtime.evaluate',{expression:'[document.querySelector("button").innerText,document.querySelector("input").value,scrollY].join(",")'}))
 if(cmd==='open'){
 const status=await c('Runtime.evaluate',{expression:'document.querySelectorAll("article").length'})
 if(status.result.value!==60)throw Error(JSON.stringify(status))
 }
 const {data}=await c('Page.captureScreenshot',{format:'png'})
 console.log(data)
}
try{for await(const line of createInterface({input:process.stdin}))await run(line)}
finally{child.kill()}
