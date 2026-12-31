// Regenerate using the pinned Godot version, from the repository root:
// SPINNING_RANDOM_TAPE=/tmp/spinning-rng.json "$GODOT_BIN" --headless --path native --script tests/web_random_tape.gd
// node native/tests/generate_web_physics.cjs /tmp/spinning-rng.json
// Runs original Web movement/pad/collision functions, without rendering or audio.
const fs=require('fs'),vm=require('vm'),crypto=require('crypto'),path=require('path');
const html=fs.readFileSync(path.resolve(__dirname,'../../www/index.html'),'utf8');
const tape=JSON.parse(fs.readFileSync(process.argv[2],'utf8'));
function declaration(name){const line=html.split('\n').find(l=>l.startsWith('const '+name+'='));if(!line)throw Error(name);return line;}
function func(name,next){return html.slice(html.indexOf('function '+name+'('),html.indexOf('function '+next+'('));}
const rules=func('trigger','step')+func('step','collide')+func('collide','model');
const code=`
${declaration('ARENAS')}
${declaration('TYPES')}
const tape=${JSON.stringify(tape)};
let randomIndex=0; Math.random=()=>{if(randomIndex>=tape.length)throw Error('tape exhausted');return tape[randomIndex++]};
let me,cpu,A,state,stop=0,spark,elapsed,winner,impacts;
const navigator={};const $=()=>({textContent:''});
function impact(x,y,j){impacts++;if(j>1.2)stop=.07}
const pads=[-Math.PI/2,Math.PI/6,Math.PI*5/6].map((a,i)=>({x:Math.cos(a)*.5,y:Math.sin(a)*.5,cd:0,fx:['boost','jump','steal'][i]}));
${rules}
function top(x,p,k,side){return {x,y:0,vx:.5*side,vy:Math.sign(p)*1.1*side,w:Math.abs(p),dir:Math.sign(p),a:0,air:0,cd:0,out:false,ft:0,T:TYPES[k]}}
function frame(){
 const dt=1/60;elapsed+=dt;
 if(state==='drop'){me.a+=me.dir*me.w*dt*2;cpu.a+=cpu.dir*cpu.w*dt*2;if(elapsed>=.6){state='fight';impact(me.x,me.y,.4);impact(cpu.x,cpu.y,.4)}}
 if(state==='fight'){if(stop>0)stop-=dt;else for(let i=0;i<6&&state==='fight';i++){step(me,dt/6);step(cpu,dt/6);trigger(me,cpu);trigger(cpu,me);collide();if(me.out||cpu.out||!me.w||!cpu.w){state='done';const a=me.out||!me.w,b=cpu.out||!cpu.w;winner=a&&b?-1:a?1:0}}}
 else if(state==='done'){step(me,dt);step(cpu,dt)}
 pads.forEach(p=>p.cd=Math.max(0,p.cd-dt));
}
function snapshot(o){return [o.x,o.y,o.vx,o.vy,o.w,o.a,o.air,o.cd,o.out,o.ft||0]}
const fixtures=[];
for(let arena=0;arena<3;arena++)for(let kind=0;kind<4;kind++)for(const dir of [-1,1]){
 A=ARENAS[arena];me=top(-.66,32,kind,1);cpu=top(.62,28*dir,(kind+1)%4,-1);state='drop';elapsed=0;stop=0;winner=-2;randomIndex=0;impacts=0;pads.forEach(p=>p.cd=0);
 const trace=[];
 for(let n=1;n<=180;n++){frame();if([1,35,36,45,60,90,120,180].includes(n))trace.push({frame:n,phase:state,winner,tops:[snapshot(me),snapshot(cpu)],pads:pads.map(p=>p.cd)})}
 fixtures.push({arena,kinds:[kind,(kind+1)%4],powers:[32,28*dir],trace});
}
JSON.stringify(fixtures);
`;
const fixtures=JSON.parse(vm.runInNewContext(code,{}, {timeout:5000}));
fs.mkdirSync(path.join(__dirname,'fixtures'),{recursive:true});
fs.writeFileSync(path.join(__dirname,'fixtures/web-physics.json'),JSON.stringify({description:'Golden 60 Hz frames from actual www/index.html step/trigger/collide; collision RNG seed 47, visual/audio callbacks suppressed.',source_sha256:crypto.createHash('sha256').update(html).digest('hex'),seed:47,cases:fixtures},null,2)+'\n');
console.log('Extracted original Web physics: '+fixtures.length+' rounds / '+fixtures.reduce((n,f)=>n+f.trace.length,0)+' checkpoints');
