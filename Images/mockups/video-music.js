// Música y efectos originales del tráiler, sintetizados con Web Audio. 120 pulsos por minuto, igual que los rebotes.
// Con sfx (una función que recibe los instrumentos y efectos) solo suena eso, durante dur segundos: scripts/build-sounds.py.
async function renderMusic(sfx,dur=45){
 const R=48000,c=new OfflineAudioContext(2,R*dur,R),N=c.createBuffer(1,R*4,R),nd=N.getChannelData(0);
 let sd=7;const rn=()=>(sd=(sd*16807)%2147483647)/2147483647;for(let i=0;i<nd.length;i++)nd[i]=rn()*2-1;
 const out=c.createDynamicsCompressor();out.threshold.value=-14;out.ratio.value=4;out.attack.value=.004;out.release.value=.18;const drive=c.createGain(),lim=c.createDynamicsCompressor();drive.gain.value=2;lim.threshold.value=-5;lim.knee.value=2;lim.ratio.value=20;lim.attack.value=.001;lim.release.value=.09;out.connect(drive).connect(lim).connect(c.destination);
 const music=c.createGain(),fx=c.createGain(),verb=c.createConvolver(),wet=c.createGain();music.gain.setValueAtTime(.4,0);music.gain.setValueAtTime(1.1,9);music.gain.setValueAtTime(2.5,15.9);music.gain.setValueAtTime(1.1,27.98);music.gain.setValueAtTime(2.2,36.98);music.gain.setValueAtTime(1.1,39.98);fx.gain.setValueAtTime(.4,0);fx.gain.setValueAtTime(.55,9);fx.gain.setValueAtTime(.36,28.6);fx.gain.setValueAtTime(.55,31.65);wet.gain.value=.3;
 const ir=c.createBuffer(2,R*2.2,R);for(let ch=0;ch<2;ch++){const d=ir.getChannelData(ch);for(let i=0;i<d.length;i++)d[i]=(rn()*2-1)*Math.pow(1-i/d.length,3.2)}verb.buffer=ir;
 music.connect(out);fx.connect(out);verb.connect(wet).connect(out);
 const hz=m=>440*2**((m-69)/12);
 function env(t,a,d,v,to,send=0,pan=0){const g=c.createGain(),p=c.createStereoPanner();p.pan.value=pan;g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(v,t+a);g.gain.exponentialRampToValueAtTime(.0004,t+a+d);g.connect(p).connect(to);if(send){const s=c.createGain();s.gain.value=send;p.connect(s).connect(verb)}return g}
 function osc(type,f,t,dur,dest,f2,curve=dur){const o=c.createOscillator();o.type=type;o.frequency.setValueAtTime(f,t);if(f2)o.frequency.exponentialRampToValueAtTime(f2,t+curve);o.connect(dest);o.start(t);o.stop(t+dur+.05);return o}
 function filt(type,f,q,dest){const b=c.createBiquadFilter();b.type=type;b.frequency.value=f;b.Q.value=q;b.connect(dest);return b}
 function noise(t,dur,type,f,q,v,{a=.003,f2,to=fx,send=0,pan=0}={}){const g=env(t,a,dur-a,v,to,send,pan),b=filt(type,f,q,g);if(f2){b.frequency.setValueAtTime(f,t);b.frequency.exponentialRampToValueAtTime(f2,t+dur)}const s=c.createBufferSource();s.buffer=N;s.loop=true;s.connect(b);s.start(t,rn()*3);s.stop(t+dur+.05)}
 // instrumentos
 const box=(m,t,v=.2,d=1.6)=>{const f=hz(m);osc('sine',f,t,d,env(t,.002,d,v,music,.7));osc('sine',f*3.01,t,.5,env(t,.002,.45,v*.28,music,.5));osc('sine',f*6.2,t,.12,env(t,.001,.1,v*.14,music,.3))};
 const lead=(m,t,d,v=.085)=>{const e=env(t,.006,d*1.25,v,music,.35,.12);osc('square',hz(m),t,d*1.3,filt('lowpass',3200,.8,e));const e2=env(t,.006,d*1.1,v*.7,music,.2,-.25);osc('triangle',hz(m)*1.004,t,d*1.2,e2)};
 const bass=(m,t,d=.22,v=.3)=>{const e=env(t,.005,d,v,music);osc('triangle',hz(m),t,d,e);osc('sawtooth',hz(m),t,d,filt('lowpass',420,1,env(t,.005,d,v*.45,music)))};
 const pad=(ms,t,d,v=.05,type='sawtooth',cut=900)=>ms.forEach((m,i)=>{const g=c.createGain(),p=c.createStereoPanner();p.pan.value=(i%3-1)*.5;g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(v,t+Math.min(.4,d*.25));g.gain.setValueAtTime(v,t+d*.75);g.gain.linearRampToValueAtTime(.0001,t+d+.25);g.connect(p).connect(music);p.connect(verb);const b=filt('lowpass',cut,.6,g);for(const x of[.997,1.003])osc(type,hz(m)*x,t,d+.3,b)});
 const stab=(ms,t,v=.05)=>ms.forEach((m,i)=>osc('sawtooth',hz(m),t,.16,filt('lowpass',2400,1,env(t,.004,.15,v,music,.25,(i-1)*.4))));
 const kick=(t,v=.75)=>osc('sine',150,t,.28,env(t,.002,.26,v,music),44,.12),snare=(t,v=.3)=>{noise(t,.17,'highpass',1700,.7,v,{to:music,send:.15});osc('triangle',220,t,.1,env(t,.001,.09,v*.8,music),150)},hat=(t,v=.09,d=.05)=>noise(t,d,'highpass',7500,.7,v,{to:music,pan:.25}),crash=(t,v=.26,d=1.8)=>noise(t,d,'highpass',4200,.5,v,{to:music,send:.4});
 const boom=(t,v=.9)=>{osc('sine',95,t,1.6,env(t,.004,1.5,v,fx,.3),30,.7);noise(t,.8,'lowpass',500,.6,v*.6,{send:.5})};
 // efectos
 const click=t=>{noise(t,.03,'bandpass',3200,2,.7);osc('square',1500,t,.03,env(t,.001,.025,.12,fx))},boing=(t,a=190,b=880,v=.3)=>{const e=env(t,.006,.34,v,fx,.25);osc('sine',a,t,.36,e,b,.26);osc('triangle',a*2,t,.3,env(t,.004,.2,v*.25,fx),b*2,.26)};
 const flap=(t,v=.2,pan=0)=>noise(t,.1,'bandpass',620,1.1,v,{a:.02,f2:260,pan}),whoosh=(t,d,v=.3,a=300,b=2600)=>noise(t,d,'bandpass',a,.9,v,{a:d*.6,f2:b,send:.2});
 const chirp=(t,f=2300,v=.09,pan=.15)=>osc('sine',f,t,.09,env(t,.006,.085,v,fx,.35,pan),f*1.45,.07),spark=(t,ms,v=.1,s=.055)=>ms.forEach((m,i)=>box(m,t+i*s,v,.8));
 function gurgle(t,d,f0,v=.5){const e=env(t,.03,d,v,fx,.25),trem=c.createGain();trem.gain.value=.55;trem.connect(e);osc('sine',27,t,d,(()=>{const g=c.createGain();g.gain.value=.45;g.connect(trem.gain);return g})());
  for(const [f,q,k] of[[520,5,1],[1250,7,.7],[2500,8,.3]]){const g=c.createGain();g.gain.value=k;g.connect(trem);const b=filt('bandpass',f,q,g);b.frequency.setValueAtTime(f*.7,t);b.frequency.linearRampToValueAtTime(f*1.25,t+d*.45);b.frequency.linearRampToValueAtTime(f*.8,t+d);const o=osc('sawtooth',f0,t,d,b,f0*1.5,d*.5);o.frequency.exponentialRampToValueAtTime(f0*.8,t+d)}}
 function roar(t){const sh=c.createWaveShaper();sh.curve=Float32Array.from({length:257},(_,i)=>Math.tanh((i-128)/128*5));const g=c.createGain();g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(.15,t+.18);g.gain.setValueAtTime(.15,t+.8);g.gain.exponentialRampToValueAtTime(.001,t+1.75);const lp=filt('lowpass',900,1.2,g);sh.connect(lp);g.connect(fx);g.connect(verb);for(const f of[58,61.5,87]){const o=osc('sawtooth',f,t,1.8,sh,f*1.45,.4);o.frequency.exponentialRampToValueAtTime(f*.6,t+1.7)}noise(t,1.6,'bandpass',420,.8,.5,{a:.2,f2:170,send:.4})}
 const wind=(t,d,v,f=500,f2=700)=>noise(t,d,'bandpass',f,.8,v,{a:d*.45,f2});

 if(sfx){music.gain.setValueAtTime(1,0);fx.gain.setValueAtTime(1,0);sfx({box,boom,boing,flap,whoosh,chirp,spark,gurgle,noise,osc,env,fx,hz})}else{
 // 0-9: cajita de música
 wind(0,9,.05);
 [[.5,76],[1,79],[1.5,84],[2.5,83],[3,79],[3.5,76],[4,77],[4.5,81],[5,84],[6,83],[6.5,79],[7.5,74],[8,71]].forEach(([t,m])=>box(m,t));
 [[.5,48,55],[2.5,43,55],[4,41,53],[6,43,50]].forEach(([t,a,b])=>{box(a+12,t,.13,2);box(b+12,t+.5,.09,1.6);box(b+16,t+1,.07,1.4)});pad([60,64,67],.4,3.4,.012,'triangle');pad([57,60,65],4,1.9,.012,'triangle');pad([55,59,65],6,2.4,.013,'triangle');
 for(let t=4.6;t<5.8;t+=.11)flap(t,.13,mix(-.15,.35,(t-4.6)/1.2));for(let t=3.9;t<8.4;t+=.22)flap(t+.05,t>6.7?.2:.08,.45);
 osc('sine',420,5.8,.12,env(5.8,.003,.11,.22,fx),190,.1);whoosh(6.75,1.2,.16);chirp(7.1,900,.16,-.1);chirp(7.2,1250,.16,-.1);
 // 9-13: la guarida
 boom(9);roar(11.2);boom(11.2,1);noise(9,4,'lowpass',180,.7,.35,{a:.4});pad([38,45,50,56],9,2.1,.07,'sawtooth',520);pad([37,44,49,55,61],11.2,1.5,.085,'sawtooth',900);[9.5,10,10.5,10.75].forEach(t=>osc('sine',70,t,.3,env(t,.003,.28,.5,music,.3),42,.15));
 [10.1,10.35].forEach((t,i)=>chirp(t,1900-250*i,.05,-.5));for(let i=0;i<14;i++)noise(9.2+rn()*3.4,.03,'bandpass',1800+rn()*2500,3,.12);
 // 13-16: silencio, el clic y el salto
 wind(13,3,.16,380,900);gurgle(13.72,.32,210);gurgle(14.02,.55,250);click(14.75);boing(14.86,150,1000,.4);noise(14.86,.25,'lowpass',900,.7,.3);whoosh(14.95,1.05,.3,250,5200);for(let i=0;i<8;i++)snare(15+i*.125,.03+.024*i);
 // un compás de ritmo (1 s = 2 pulsos) con bajo y acordes
 function groove(t,root,ch,full=1){kick(t);kick(t+.5,.6);snare(t+.5,.28*full);for(let k=0;k<4;k++){hat(t+k*.25+.125,.05);hat(t+k*.25,k%2?.1:.05,k%2?.09:.04);bass(root+(k%2?12:0),t+k*.25)}stab(ch,t+.25,.045*full);stab(ch,t+.75,.045*full)}
 const CH={C:[36,[60,64,67]],G:[43,[59,62,67]],Am:[45,[60,64,69]],F:[41,[60,65,69]],Dm:[38,[57,62,65]]};
 // 16-28: la subida, un acorde por zona
 const MEL=[['C',[76,0,79,76,84,83,79,76]],['G',[74,0,79,83,86,0,83,79]],['Am',[76,81,84,0,88,86,84,81]],['F',[77,0,81,84,89,88,84,81]],['Dm',[74,77,81,0,86,84,81,77]],['G',[79,83,86,83,91,89,86,83]]];
 crash(16);MEL.forEach(([k,m],z)=>{const t=16+z*2,[r,ch]=CH[k];groove(t,r,ch);groove(t+1,r,ch);pad(ch,t,2,.018);m.forEach((n,i)=>n&&lead(n,t+i*.25,m[i+1]===0?.45:.22));if(z){noise(t,.35,'highpass',5000,.5,.12,{to:music})}
  for(let j=0;j<4;j++){const s=t+j*.5,i=z*4+j;if(i===14)continue;osc('sine',hz(ch[j%3]+12),s,.16,env(s,.002,.15,.17,fx,.15,.3*Math.sin(i*2)),hz(ch[j%3]+24),.1)}});
 spark(23,[84,88,91,96,100],.16);chirp(23.05,700,.18);[27.5,27.625,27.75,27.875].forEach((t,i)=>snare(t,.16+.05*i));
 // 28-34: falla, cae y Pepe llega
 crash(28,.2);kick(28);pad([57,60,64],28,.55,.05);boing(28.02,300,900,.2);osc('sine',1500,28.65,3,(()=>{const g=c.createGain();g.gain.setValueAtTime(0,28.65);g.gain.linearRampToValueAtTime(.16,28.8);g.gain.setValueAtTime(.16,31.4);g.gain.linearRampToValueAtTime(.0001,31.68);g.connect(fx);g.connect(verb);return g})(),170,3);
 noise(28.7,3,'bandpass',500,.7,.3,{a:2.6,f2:2600});for(let t=29.3,d=.5;t<31.6;t+=d,d=Math.max(.09,d*.84))osc('sine',120,t,.18,env(t,.003,.16,.25+.12*(t-29.3),music),55,.1);
 for(let t=31.2;t<33.9;t+=t<32.2?.075:.13)flap(t,t<31.7?.2:.13,mix(-.5,0,clamp((t-31.2)/.5)));chirp(31.35,2100,.13,-.3);chirp(31.47,2500,.13,-.2);
 boom(31.7,.45);crash(31.7,.14,1.6);spark(31.7,[65,69,72,77,81,84],.15,.045);pad([53,60,65,69],31.7,1.2,.05,'triangle',1500);pad([55,59,62,67],32.95,.95,.05,'triangle',1500);[[32.2,81],[32.45,84],[32.7,88],[33,86],[33.25,83],[33.5,79]].forEach(([t,m])=>box(m,t,.2,1));
 // 34-37: la pluma y el salto extra
 const half=(t,k)=>{const [r,ch]=CH[k];kick(t);hat(t+.25,.1);bass(r,t);bass(r+12,t+.25);stab(ch,t+.25)};half(34,'Am');half(34.5,'Am');half(35,'F');boing(34.02,250,700,.18);spark(34.75,[79,84,88,91],.17);
 osc('sine',900,35.4,.33,env(35.4,.05,.3,.1,fx),330,.33);click(35.75);boing(35.78,190,1250,.42);crash(35.78,.2);whoosh(35.8,.9,.24);spark(35.8,[72,76,79,84,88,91,96],.12,.05);half(36,'F');snare(36.25,.2);half(36.5,'G');snare(36.75,.25);[84,83,81,79].forEach((m,i)=>lead(m,36+i*.25,.22));
 // 37-40: en vuelo
 crash(37,.18);[['F',[81,84,89,84]],['G',[83,86,91,86]],['Am',[84,88,93,91]]].forEach(([k,m],i)=>{const t=37+i,[r,ch]=CH[k];groove(t,r,ch);pad(ch,t,1,.022);m.forEach((n,j)=>lead(n,t+j*.25,.22))});for(let t=37.1;t<39.9;t+=.55)flap(t,.2,-.45);wind(37,3,.1);[39.5,39.625,39.75,39.875].forEach((t,i)=>snare(t,.16+.06*i));
 // 40-45: el logo y el remate
 boom(40,.5);crash(40,.28,2.4);pad([48,55,60,64,67],40,1.6,.05);stab([72,76,79,84],40,.07);spark(40.15,[84,88,91,96],.12);[[41,76],[41.5,79]].forEach(([t,m])=>box(m,t));for(let t=40.85;t<43.4;t+=.13)flap(t,.08,.35);
 chirp(41.9,1500,.13,.3);chirp(42.05,2100,.13,.3);[[42.6,79],[42.8,81],[43,83],[43.2,86]].forEach(([t,m])=>box(m,t,.15,.6));
 osc('sine',420,43.4,.12,env(43.4,.003,.11,.25,fx),190,.1);kick(43.4,.5);[48,60,64,67,72,76,84].forEach((m,i)=>box(m,43.4+i*.03,.17,1.4));chirp(43.6,2200,.12);chirp(43.72,2700,.12);chirp(43.86,2400,.1);gurgle(43.95,.3,280,.28);}
 const b=await c.startRendering();let pk=0;for(let ch=0;ch<2;ch++)for(const v of b.getChannelData(ch))pk=Math.max(pk,Math.abs(v));
 const F=b.length-R*.45;for(let ch=0;ch<2;ch++){const d=b.getChannelData(ch);for(let i=0;i<d.length;i++)d[i]*=.84/pk*(i>F?Math.max(0,1-(i-F)/(R*.4)):1)}
 return b}
function wav(b){const n=b.length,v=new DataView(new ArrayBuffer(44+n*4)),s=(o,x)=>[...x].forEach((k,i)=>v.setUint8(o+i,k.charCodeAt(0)));s(0,'RIFF');v.setUint32(4,36+n*4,true);s(8,'WAVEfmt ');v.setUint32(16,16,true);v.setUint16(20,1,true);v.setUint16(22,2,true);v.setUint32(24,b.sampleRate,true);v.setUint32(28,b.sampleRate*4,true);v.setUint16(32,4,true);v.setUint16(34,16,true);s(36,'data');v.setUint32(40,n*4,true);const l=b.getChannelData(0),r=b.getChannelData(1);for(let i=0;i<n;i++){v.setInt16(44+i*4,l[i]*32767,true);v.setInt16(46+i*4,r[i]*32767,true)}return v.buffer}
