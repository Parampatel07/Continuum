const {chromium}=require('playwright');const fs=require('fs');
(async()=>{
 const E=JSON.parse(fs.readFileSync('events.json'));
 const b=await chromium.launch();const pg=await b.newPage({viewport:{width:1000,height:600},deviceScaleFactor:1});
 await pg.goto('file://'+process.cwd()+'/page.html');
 const st={lines:[],caption:'',active:'L'};const frames=[];let n=0;
 async function shot(ms){const f=`f${String(n++).padStart(4,'0')}.png`;await pg.evaluate(s=>window.render(s),st);await pg.screenshot({path:'frames/'+f});frames.push([f,ms]);}
 fs.mkdirSync('frames',{recursive:true});
 for(const e of E){
  if(e.caption!==undefined){st.caption=e.caption;continue;}
  st.active=e.pane;
  if(e.typed){
   const line={pane:e.pane,kind:e.kind,text:'',cursor:true};st.lines.push(line);
   const step=Math.max(2,Math.ceil(e.text.length/18));
   for(let i=0;i<e.text.length;i+=step){line.text=e.text.slice(0,i+step);await shot(45);}
   line.cursor=false;await shot(e.hold);
  } else {st.lines.push({pane:e.pane,kind:e.kind,text:e.text});await shot(e.hold);}
 }
 fs.writeFileSync('frames.json',JSON.stringify(frames));await b.close();console.log(frames.length,'frames');
})();
