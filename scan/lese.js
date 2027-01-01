// Liest Text aus einem Foto, direkt auf dem Gerät. Tesseract (Apache 2.0), Sprachdaten Deutsch (MIT)
'use strict';
let bereit=null;
const entpacken=b=>new Response(new Blob([b]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer().then(x=>new Uint8Array(x));
function laden(weg,holen){return bereit=bereit||(async()=>{
  const [K,w,d]=await Promise.all([TesseractCore,holen(weg+'kern.wasm'),holen(weg+'deu.dat').then(entpacken)]),T=await K({wasmBinary:w,print(){},printErr(){}});
  T.FS.writeFile('deu.traineddata',d);const a=new T.TessBaseAPI();if(a.Init(null,'deu',1))throw Error('init');return{T,a}})().catch(e=>{bereit=null;throw e})}
// Helligkeit ausgleichen: Jeder Punkt wird mit seiner Umgebung verglichen. Hilft bei Schatten und Glanz
function glatt(g,b,h){
  const S=new Float64Array((b+1)*(h+1)),r=Math.max(12,Math.round(Math.min(b,h)/22)),o=new Uint8Array(b*h);
  for(let y=0;y<h;y++){let z=0;for(let x=0;x<b;x++){z+=g[y*b+x];S[(y+1)*(b+1)+x+1]=S[y*(b+1)+x+1]+z}}
  for(let y=0;y<h;y++){const a=Math.max(0,y-r),c=Math.min(h,y+r+1);for(let x=0;x<b;x++){const l=Math.max(0,x-r),m=Math.min(b,x+r+1),s=(S[c*(b+1)+m]-S[a*(b+1)+m]-S[c*(b+1)+l]+S[a*(b+1)+l])/((c-a)*(m-l));o[y*b+x]=Math.max(0,Math.min(255,128+(g[y*b+x]-s)*1.6+60))}}
  return o;
}
// Ein Durchgang. art 6: eine Tabelle, art 4: Spalten mit verschiedenen Größen, art 11: einzelne Textstellen
function gang({T,a},g,b,h,art){
  const k=new TextEncoder().encode('P5 '+b+' '+h+' 255\n'),p=new Uint8Array(k.length+g.length);p.set(k);p.set(g,k.length);T.FS.writeFile('/input',p);
  a.SetVariable('tessedit_pageseg_mode',String(art));a.SetVariable('user_defined_dpi','300');a.SetVariable('preserve_interword_spaces','1');
  if(a.SetImageFile(1,0)===1)throw Error('bild');a.Recognize(null);
  const W=[];for(const z of a.GetTSVText(0).split('\n')){const t=z.split('\t');if(t[0]==='5'&&t[11]&&t[11].trim()&&+t[10]>=0)W.push({x:+t[6],y:+t[7],b:+t[8],h:+t[9],c:+t[10],t:t[11].trim()})}
  return W;
}
if(typeof importScripts==='function'){
  importScripts('kern.js');
  onmessage=async e=>{const{nr,g,b,h,art,weg}=e.data;try{const M=await laden(weg,async u=>{const r=await fetch(u);if(!r.ok)throw Error('laden');return new Uint8Array(await r.arrayBuffer())});postMessage({nr,da:1});postMessage({nr,w:gang(M,glatt(g,b,h),b,h,art)})}catch(x){postMessage({nr,f:String(x&&x.message||x)})}};
}else if(typeof module==='object')module.exports={laden,gang,glatt};
