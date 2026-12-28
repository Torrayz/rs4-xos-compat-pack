// APK Signature Scheme v2 for a throwaway test app: bun sign.js in.apk out.apk key.pem cert.pem
import { createHash, createSign, createPublicKey } from 'node:crypto';
const [input, output, keyFile, certFile] = process.argv.slice(2);
const apk = Buffer.from(await Bun.file(input).arrayBuffer()), key = await Bun.file(keyFile).text(), cert = await Bun.file(certFile).text();
const end = apk.lastIndexOf(Buffer.from([0x50, 0x4b, 5, 6])), dir = apk.readUInt32LE(end + 16);
const u32 = n => { const b = Buffer.alloc(4); b.writeUInt32LE(n); return b; }, u64 = n => { const b = Buffer.alloc(8); b.writeBigUInt64LE(BigInt(n)); return b; };
const lp = (...all) => { const b = Buffer.concat(all); return Buffer.concat([u32(b.length), b]); }, sha = (...all) => createHash('sha256').update(Buffer.concat(all)).digest();
const chunks = [];
for (const part of [apk.subarray(0, dir), apk.subarray(dir, end), apk.subarray(end)]) for (let at = 0; at < part.length; at += 1048576) { const c = part.subarray(at, at + 1048576); chunks.push(sha(Buffer.from([0xa5]), u32(c.length), c)); }
const digest = sha(Buffer.from([0x5a]), u32(chunks.length), ...chunks), alg = u32(0x0103);
const der = Buffer.from(cert.replace(/-----[^-]+-----|\s/g, ''), 'base64'), spki = createPublicKey(cert).export({ type: 'spki', format: 'der' });
const signed = Buffer.concat([lp(lp(alg, lp(digest))), lp(lp(der)), lp()]);
const signature = createSign('RSA-SHA256').update(signed).sign(key);
const value = lp(lp(lp(signed), lp(lp(alg, lp(signature))), lp(spki)));
const pair = Buffer.concat([u64(value.length + 4), u32(0x7109871a), value]), size = pair.length + 24;
const block = Buffer.concat([u64(size), pair, u64(size), Buffer.from('APK Sig Block 42')]);
const tail = Buffer.from(apk.subarray(end)); tail.writeUInt32LE(dir + block.length, 16);
await Bun.write(output, Buffer.concat([apk.subarray(0, dir), block, apk.subarray(dir, end), tail]));
