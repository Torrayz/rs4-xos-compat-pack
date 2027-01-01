// bun tests/profile.js: rebuild module/rs4_*.conf from the vendor's own game profile (needs root to read it).
// Stored form: each character + (column % 10); results above 'z' wrap by 91.
const map=(s,f)=>s.split('\n').map(l=>[...l].map((c,i)=>String.fromCharCode(f(c.charCodeAt(0),i%10))).join('')).join('\n');
const enc=s=>Buffer.from(map(s,(c,i)=>c+i>122?c+i-91:c+i),'latin1');
const dec=b=>map(b.toString('latin1'),(c,i)=>c-i<32?c-i+91:c-i);
const raw=Buffer.from(Bun.spawnSync(['su','-c','cat /vendor/etc/thermal/thermal_policy_08.conf']).stdout);
const base=dec(raw);if(!enc(base).equals(raw)||/[^\x20-\x7e\n]/.test(base))throw 'vendor profile not understood';
const make=(name,v)=>{let t=base;for(const [a,b] of [['min_target_tj= 60000',`min_target_tj= ${v.min}`],['trip_tpcb= 48000',`trip_tpcb= ${v.trip}`],['target_tpcb= 51000',`target_tpcb= ${v.target}`],['threshold= [52000, 56000, 58000, 80000]',`threshold= [${v.warn.join(', ')}]`]]){if(t.split(a).length!==2)throw a;t=t.replace(a,b)}const o=enc(t);if(dec(o)!==t)throw name;return Bun.write(`module/${name}`,o)};
// Performance sets the minimum TJ target to the 85 C maximum and shifts SKIN warnings.
await make('rs4_game.conf',{min:85000,trip:58000,target:62000,warn:[58000,60000,64000,80000]});
// Balanced: between the vendor profile (48/51 C, down to 60 C) and the one above.
await make('rs4_lite.conf',{min:70000,trip:50000,target:54000,warn:[54000,56000,58000,80000]});
console.log('profiles written');
