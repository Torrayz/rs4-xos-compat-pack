/* memtest: uji integritas halaman (stress) dan biaya page fault (bench). Tanpa libc, syscall langsung. */
typedef unsigned long u64; typedef long s64;
static inline long sc(long n,long a,long b,long c,long d,long e,long f){register long x8 __asm__("x8")=n;register long x0 __asm__("x0")=a;register long x1 __asm__("x1")=b;register long x2 __asm__("x2")=c;register long x3 __asm__("x3")=d;register long x4 __asm__("x4")=e;register long x5 __asm__("x5")=f;__asm__ volatile("svc #0":"+r"(x0):"r"(x8),"r"(x1),"r"(x2),"r"(x3),"r"(x4),"r"(x5):"memory","cc");return x0;}
#define S1(n,a) sc(n,(long)(a),0,0,0,0,0)
static u64 len(const char*s){u64 n=0;while(s[n])n++;return n;}
static void out(const char*s){sc(64,1,(long)s,len(s),0,0,0);}
static void num(u64 v){char b[24];int i=23;b[i]=0;do{b[--i]='0'+v%10;v/=10;}while(v);out(b+i);}
static u64 now(void){long t[2];sc(113,1,(long)t,0,0,0,0);return (u64)t[0]*1000000000ul+(u64)t[1];}
static u64 atoi_(const char*s){u64 v=0;while(*s>='0'&&*s<='9')v=v*10+(u64)(*s++-'0');return v;}
static u64 rs;static u64 rnd(void){rs^=rs<<13;rs^=rs>>7;rs^=rs<<17;return rs;}
static u64 mix(u64 a,u64 b,u64 c){u64 x=a*0x9E3779B97F4A7C15ul^b*0xC2B2AE3D27D4EB4Ful^c*0x165667B19E3779F9ul;x^=x>>29;x*=0xBF58476D1CE4E5B9ul;return x^(x>>32);}
static void fill(u64*p,u64 id,u64 pg,u64 gen){p[0]=gen;for(int i=1;i<512;i+=37)p[i]=mix(id,pg*64+(u64)i,gen);p[511]=mix(id,pg,gen^7);}
static int bad(u64*p,u64 id,u64 pg){u64 g=p[0];for(int i=1;i<512;i+=37)if(p[i]!=mix(id,pg*64+(u64)i,g))return 1;return p[511]!=mix(id,pg,g^7);}
static u64*map(u64 mb){long r=sc(222,0,(long)(mb<<20),3,0x22,-1,0);if(r<0&&r>-4096)return 0;sc(233,r,(long)(mb<<20),15,0,0,0);return (u64*)r;}
static long fork_(void){return sc(220,17,0,0,0,0,0);}
static int child(u64 id,u64 mb,u64 end){u64*m=map(mb);if(!m)return 2;u64 n=mb*256;rs=id*7919+now();for(u64 i=0;i<n;i++)fill(m+i*512,id,i,1);u64 gen=2,err=0,ops=0;
 while(now()<end&&!err){for(int k=0;k<4000;k++){u64 i=rnd()%n;u64*p=m+i*512;if(bad(p,id,i))err++;if(k&1)fill(p,id,i,gen);ops++;}gen++;
  if((gen&3)==0){long c=fork_();if(c==0){u64 e=0;for(int k=0;k<1500;k++){u64 i=rnd()%n;u64*p=m+i*512;if(bad(p,id,i))e++;fill(p,id,i,gen+99);if(bad(p,id,i))e++;}S1(94,e?1:0);}int st=0;if(c>0){sc(260,c,(long)&st,0,0,0,0);if(st)err++;}}}
 for(u64 i=0;i<n;i++)if(bad(m+i*512,id,i))err++;sc(215,(long)m,(long)(mb<<20),0,0,0,0);return err?1:0;}
int cmain(long*sp){long ac=sp[0];char**av=(char**)(sp+1);sc(167,41,1,0,0,0,0);
 if(ac>1&&av[1][0]=='b'){u64 rounds=ac>2?atoi_(av[2]):20,mb=ac>3?atoi_(av[3]):32,best=~0ul,sum=0;for(u64 r=0;r<rounds;r++){u64 t=now();u64*m=map(mb);u64 n=mb*256;for(u64 i=0;i<n;i++)((volatile u64*)m)[i*512]=i;sc(215,(long)m,(long)(mb<<20),0,0,0,0);t=now()-t;t/=n;if(t<best)best=t;sum+=t;}out("ns_per_halaman rata=");num(sum/rounds);out(" terbaik=");num(best);out("\n");return 0;}
 u64 sec=ac>2?atoi_(av[2]):10,mb=ac>3?atoi_(av[3]):100,np=ac>4?atoi_(av[4]):4;u64 end=now()+sec*1000000000ul;for(u64 i=0;i<np;i++){if(fork_()==0)S1(94,child(i+1,mb,end));}
 u64 f=0;for(u64 i=0;i<np;i++){int st=0;sc(260,-1,(long)&st,0,0,0,0);if(st){f++;out("anak gagal status=");num((u64)st);out("\n");}}out(f?"INTEGRITAS RUSAK\n":"integritas data: UTUH\n");return f?1:0;}
__asm__(".globl _start\n_start:\n\tmov x29,#0\n\tmov x30,#0\n\tmov x0,sp\n\tand sp,x0,#-16\n\tbl cmain\n\tmov x8,#94\n\tsvc #0\n");
