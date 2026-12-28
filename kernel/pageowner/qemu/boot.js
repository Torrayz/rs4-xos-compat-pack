import {readFileSync,writeFileSync} from 'fs';const b=readFileSync(process.argv[2]);const u=o=>b.readUInt32LE(o);
const ks=u(8),rs=u(12),osv=u(16),hs=u(20),ver=u(40);console.log('magic',b.toString('latin1',0,8),'v'+ver,'kernel',ks,'ramdisk',rs,'header',hs,'cmdline:',JSON.stringify(b.toString('latin1',44,44+1536).replace(/\0+$/,'')));
const k=b.subarray(4096,4096+ks);console.log('magic kernel',k.subarray(0,8).toString('hex'),'ARMd',k.toString('latin1',0x38,0x3c));writeFileSync(process.argv[3],k);
