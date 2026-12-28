// mkcpio.js keluar.cpio.gz  berkas=tujuan[:mode] ...   (membuat initramfs newc, termasuk node perangkat)
import {readFileSync,writeFileSync} from 'fs';const [out,...a]=process.argv.slice(2);const parts=[];let ino=1;
const ent=(name,mode,data=Buffer.alloc(0),maj=0,min=0)=>{const h=x=>x.toString(16).padStart(8,'0');const n=Buffer.from(name+'\0');const hd='070701'+[ino++,mode,0,0,1,0,data.length,0,0,maj,min,n.length,0].map(h).join('');let b=Buffer.concat([Buffer.from(hd),n]);b=Buffer.concat([b,Buffer.alloc((4-b.length%4)%4)]);parts.push(b,data,Buffer.alloc((4-data.length%4)%4))};
for(const d of ['bin','dev','proc','sys','tmp','mod'])ent(d,0o40755);ent('dev/console',0o20600,undefined,5,1);ent('dev/null',0o20666,undefined,1,3);
for(const x of a){const [src,dst]=x.split('=');ent(dst,0o100755,readFileSync(src))}ent('TRAILER!!!',0);writeFileSync(out,Bun.gzipSync(Buffer.concat(parts)));
