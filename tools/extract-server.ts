// One-off asset extraction helper (development tool, not shipped with the app).
// Serves a page that crops the approved brand sheets into PNG assets with
// transparent backgrounds, then writes them into assets/.
import { serve } from "bun";

const root = process.cwd();
const lightPath = `${root}/.cloud-attachments/b3e1a3307d22b1f5f37656d6660537a4f2a10ccee5e1a847e50e33276c079a91.webp`;
const darkPath = `${root}/.cloud-attachments/cd7d635920018ac5eb0fcfcecb91a2b088915021f97e6ac51dd5793e1fafe759.webp`;

const lightB64 = Buffer.from(await Bun.file(lightPath).arrayBuffer()).toString("base64");
const darkB64 = Buffer.from(await Bun.file(darkPath).arrayBuffer()).toString("base64");

const targets: Record<string, string> = {
  symbol_light: `${root}/assets/branding/shared/symbol_light.png`,
  symbol_dark: `${root}/assets/branding/shared/symbol_dark.png`,
  icon_light: `${root}/assets/icons/arvion_icon.png`,
  icon_dark: `${root}/assets/icons/arvion_icon_dark.png`,
};

const page = `<!doctype html>
<html><head><meta charset="utf-8"><title>extract</title></head>
<body style="margin:0;background:#111;color:#ddd;font:13px system-ui">
<canvas id="canvas"></canvas>
<img id="light" src="data:image/webp;base64,${lightB64}" style="display:none">
<img id="dark" src="data:image/webp;base64,${darkB64}" style="display:none">
<script>
async function load(id){const i=document.getElementById(id);await i.decode();return i;}
function bbox(ctx,w,h,x0,y0,x1,y1,pred){
  const d=ctx.getImageData(x0,y0,x1-x0,y1-y0).data;
  let minX=1e9,minY=1e9,maxX=-1,maxY=-1;
  for(let y=0;y<y1-y0;y++)for(let x=0;x<x1-x0;x++){
    const o=(y*(x1-x0)+x)*4;
    if(d[o+3]>40&&pred(d[o],d[o+1],d[o+2])){
      const gx=x+x0, gy=y+y0;
      if(gx<minX)minX=gx; if(gy<minY)minY=gy; if(gx>maxX)maxX=gx; if(gy>maxY)maxY=gy;
    }
  }
  return {x:minX,y:minY,w:maxX-minX+1,h:maxY-minY+1};
}
// Crop a region, drop the sheet background, scale up smoothly.
function cropKeyed(img,box,scale,keyWhite){
  const pad=1;
  const w=(box.w+pad*2)*scale, h=(box.h+pad*2)*scale;
  const c=document.createElement('canvas'); c.width=w; c.height=h;
  const x=c.getContext('2d');
  x.imageSmoothingQuality='high';
  x.drawImage(img, box.x-pad, box.y-pad, box.w+pad*2, box.h+pad*2, 0,0,w,h);
  const data=x.getImageData(0,0,w,h); const d=data.data;
  for(let i=0;i<d.length;i+=4){
    const r=d[i],g=d[i+1],b=d[i+2];
    const l=(r+g+b)/3;
    const near = keyWhite ? l : 255-l;
    if(near>245) d[i+3]=0;
    else if(near>228) d[i+3]=Math.round(d[i+3]*(245-near)/17);
  }
  x.putImageData(data,0,0);
  return c;
}
function symbolWhite(src,size){
  const c=document.createElement('canvas'); c.width=size; c.height=size;
  const x=c.getContext('2d');
  const ratio=src.width/src.height;
  let w=size*0.58, h=w/ratio;
  if(h>size*0.58){h=size*0.58; w=h*ratio;}
  x.drawImage(src,(size-w)/2,(size-h)/2,w,h);
  x.globalCompositeOperation='source-in';
  x.fillStyle='#ffffff'; x.fillRect(0,0,size,size);
  return c;
}
function appIcon(sym,size,from,to){
  const c=document.createElement('canvas'); c.width=size; c.height=size;
  const x=c.getContext('2d');
  const r=size*0.22;
  x.beginPath();
  x.moveTo(r,0); x.lineTo(size-r,0); x.quadraticCurveTo(size,0,size,r);
  x.lineTo(size,size-r); x.quadraticCurveTo(size,size,size-r,size);
  x.lineTo(r,size); x.quadraticCurveTo(0,size,0,size-r);
  x.lineTo(0,r); x.quadraticCurveTo(0,0,r,0); x.closePath();
  const g=x.createLinearGradient(0,0,size,size); g.addColorStop(0,from); g.addColorStop(1,to);
  x.fillStyle=g; x.fill();
  const white=symbolWhite(sym,size);
  x.drawImage(white,0,0);
  return c;
}
window.extract=async()=>{
  const light=await load('light'); const dark=await load('dark');
  const lc=document.createElement('canvas'); lc.width=light.width; lc.height=light.height;
  const lx=lc.getContext('2d'); lx.drawImage(light,0,0);
  const dc=document.createElement('canvas'); dc.width=dark.width; dc.height=dark.height;
  const dx=dc.getContext('2d'); dx.drawImage(dark,0,0);
  const isBlue=(r,g,b)=>b>150&&b-r>55&&g>70;
  const lbl=bbox(lx,light.width,light.height,0,0,470,170,isBlue);
  const dbl=bbox(dx,dark.width,dark.height,520,0,dark.width,170,isBlue);
  const sLight=cropKeyed(light,lbl,4,true);
  const sDark=cropKeyed(dark,dbl,4,false);
  const out={
    symbol_light:sLight.toDataURL('image/png'),
    symbol_dark:sDark.toDataURL('image/png'),
    icon_light:appIcon(sLight,512,'#1E7BFF','#0057C8').toDataURL('image/png'),
    icon_dark:appIcon(sDark,512,'#4DA6FF','#0A5BB5').toDataURL('image/png'),
    meta:{light:lbl,dark:dbl,sheet:[light.width,light.height]},
  };
  const res=await fetch('/save',{method:'POST',body:JSON.stringify(out)});
  return {status:res.status,meta:out.meta};
};
</script></body></html>`;

serve({
  port: 5599,
  async fetch(req) {
    const url = new URL(req.url);
    if (url.pathname === "/save" && req.method === "POST") {
      const payload = (await req.json()) as Record<string, any>;
      const written: string[] = [];
      for (const [key, target] of Object.entries(targets)) {
        const dataUrl = payload[key] as string | undefined;
        if (!dataUrl?.startsWith("data:image/png;base64,")) continue;
        const bytes = Buffer.from(dataUrl.split(",")[1], "base64");
        await Bun.write(target, bytes);
        written.push(`${key} -> ${bytes.length} bytes`);
      }
      return Response.json({ written, meta: payload.meta });
    }
    return new Response(page, { headers: { "content-type": "text/html; charset=utf-8" } });
  },
});

console.log("extract server on http://localhost:5599");
