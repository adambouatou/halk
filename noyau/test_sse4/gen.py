# Genere un test SSE4.1/4.2/POPCNT : chaque instruction, registre et memoire, resultats condenses
import sys
b64=sys.argv[1]=='64'; T=[]
X=lambda n,m=16,imm=None:T.append((n,'x',m,imm))
for n in 'pblendvb blendvps blendvpd'.split(): X(n)
for n in 'ptest pcmpeqq pcmpgtq packusdw pminsb pminsd pminuw pminud pmaxsb pmaxsd pmaxuw pmaxud pmulld pmuldq phminposuw'.split(): X(n)
for n,m in zip('bw bd bq wd wq dq'.split(),(8,4,2,8,4,8)): X('pmovsx'+n,m);X('pmovzx'+n,m)
R=range(16)
for n,m in (('roundps',16),('roundpd',16),('roundss',4),('roundsd',8)): X(n,m,R)
for n in 'blendps blendpd pblendw dppd'.split(): X(n,16,range(0,256,5))
X('dpps',16,range(0,256,3));X('mpsadbw',16,range(8));X('insertps',4,range(0,256,7))
for n in 'pcmpestrm pcmpestri pcmpistrm pcmpistri'.split(): X(n,16,range(128))
for n,s in (('pextrb','b'),('pextrw','w'),('pextrd','l'),('extractps','l'))+((('pextrq','q'),) if b64 else ()): T.append((n,'ex',s,range(16)))
for n,s in (('pinsrb','b'),('pinsrd','l'))+((('pinsrq','q'),) if b64 else ()): T.append((n,'in',s,range(16)))
for s in 'bwl'+('q' if b64 else ''): T.append(('crc32'+s,'g',s,None))
for s in 'wl'+('q' if b64 else ''): T.append(('popcnt'+s,'g',s,None))
o=open(sys.argv[2],'w'); P=o.write
P('''#include <stdio.h>
#include <string.h>
#include <stdint.h>
#include <time.h>
typedef struct{uint8_t b[16];}__attribute__((aligned(16))) V;
static uint64_t s=0x9e3779b97f4a7c15ull,h,tot=0xcbf29ce484222325ull;static uint64_t rnd(void){s^=s<<13;s^=s>>7;s^=s<<17;return s;}
static void mix(const void*p,int n){const uint8_t*c=p;while(n--){h^=*c++;h*=0x100000001b3ull;}}
static const uint32_t F[]={0,0x80000000,0x3f000000,0xbf000000,0x3fc00000,0x40200000,0xc0200000,0x3f7fffff,0x4b000001,0x7f800000,0xff800000,0x7fc00000,0x7fa00000,1,0x4a800001,0x3effffff,0x3f800000};
static const uint64_t D[]={0,0x8000000000000000ull,0x3fe0000000000000ull,0xbfe0000000000000ull,0x3ff8000000000000ull,0x4004000000000000ull,0x4330000000000001ull,0x7ff0000000000000ull,0x7ff4000000000000ull,1,0x3fdfffffffffffffull,0xc00c000000000000ull};
static void fill(V*v,int k){uint32_t*d=(void*)v->b;uint64_t*q=(void*)v->b;int i;q[0]=rnd();q[1]=rnd();
switch(k&7){case 1:for(i=0;i<16;i++)v->b[i]=97+(v->b[i]&3);break;case 2:for(i=0;i<16;i++)v->b[i]=97+(v->b[i]&3);v->b[rnd()&15]=0;break;case 3:for(i=0;i<4;i++)d[i]=F[rnd()%17];break;case 4:q[0]=D[rnd()%12];q[1]=D[rnd()%12];break;case 5:for(i=0;i<8;i++)((uint16_t*)v->b)[i]&=0x103;break;case 6:for(i=0;i<4;i++)d[i]=0x3f000000u+(d[i]&0x87ffffff);break;}}
static void fin(const char*n){printf("%-12s %016llx\\n",n,(unsigned long long)h);tot=(tot^h)*0x100000001b3ull;}
static void nans(V*v){for(int i=0;i<4;i++){uint32_t x;memcpy(&x,v->b+4*i,4);if((x&0x7fffffff)>0x7f800000)x=0x7fc00000;memcpy(v->b+4*i,&x,4);}}
static void nand(V*v){for(int i=0;i<2;i++){uint64_t x;memcpy(&x,v->b+8*i,8);if((x<<1)>(0x7ffull<<53))x=0x7ff8ull<<48;memcpy(v->b+8*i,&x,8);}}
''')
regs='"xmm0","xmm1","xmm2"'+(',"xmm9","xmm12"' if b64 else ''); A='r' if b64 else 'e'
MASK={'ptest':0x8d5,'pcmpestrm':0x8d5,'pcmpestri':0x8d5,'pcmpistrm':0x8d5,'pcmpistri':0x8d5}
names=[]
for idx,(n,kind,m,imm) in enumerate(T):
    f=f't{idx}'; names.append((f,n)); P(f'static void {f}(void){{int k;h=0xcbf29ce484222325ull;V buf[3];\n')
    for im in (imm if imm is not None else [None]):
        I=f'${im}, ' if im is not None else ''; X0=', ' if 0 else ''
        its=24 if imm is None else 6 if len(imm)>=64 else 12
        P(f'for(k=0;k<{its};k++){{V a,b,z,o,o0;uint32_t csr=(k%5==4)?0x1f80|((k&3)<<13):0x1f80,cs2;unsigned long ax=rnd()%20,dx=rnd()%20,cx=rnd(),fl=0;fill(&a,k);fill(&b,k+(k&8?1:0));fill(&z,0);\n')
        if kind=='x':
            src=[('%%xmm1','%%xmm2')]+([('%%xmm9','%%xmm12')] if b64 else [])
            for d,sr in src+[('%%xmm1','M')]:
                op='%[u]' if sr=='M' else sr; ld='' if sr=='M' else f'movdqu %[b],{sr};'
                need16 = m==16
                P('{unsigned long a2=ax,d2=dx,c2=cx;V*u=&buf[1];memcpy((char*)u+%s,&b,16);'%('0' if need16 else '3'))
                P(f'asm volatile("ldmxcsr %[cs];movdqu %[z],%%xmm0;movdqu %[a],{d};{ld}{n} {I}{op},{d};pushf;pop %[fl];movdqu {d},%[o];movdqu %%xmm0,%[o0];stmxcsr %[cs2]":[o]"=m"(o),[o0]"=m"(o0),[cs2]"=m"(cs2),[fl]"=&S"(fl),"+a"(a2),"+d"(d2),"+c"(c2):[a]"m"(a),[b]"m"(b),[z]"m"(z),[cs]"m"(csr),[u]"m"(*(V*)((char*)u+{0 if need16 else 3})):{regs},"cc");\n')
                P(f'fl&={MASK.get(n,0)};{'nan'+n[-1]+'(&o);' if n[:2]=='dp' else ''}mix(&o,16);mix(&o0,16);mix(&c2,sizeof c2);mix(&fl,4);cs2&={0x3d if n[:2]=='dp' else 0x3f};mix(&cs2,4);}}\n')
        elif kind=='ex':
            r='%k[g]' if n!='pextrq' else '%[g]'
            P(f'{{unsigned long g=cx;memset(buf,0x5a,sizeof buf);asm volatile("movdqu %[a],%%xmm1;{n} {I}%%xmm1,{r};{n} {I}%%xmm1,%[u]":[g]"+r"(g),[u]"+m"(*(V*)((char*)buf+5)):[a]"m"(a):"xmm1");mix(&g,sizeof g);mix(buf,48);}}\n')
        elif kind=='in':
            r='%k[g]' if n!='pinsrq' else '%[g]'
            P(f'asm volatile("movdqu %[a],%%xmm1;{n} {I}{r},%%xmm1;movdqu %%xmm1,%[o];{n} {I}%[b],%%xmm1;movdqu %%xmm1,%[o0]":[o]"=m"(o),[o0]"=m"(o0):[a]"m"(a),[b]"m"(b),[g]"r"(cx):"xmm1");mix(&o,16);mix(&o0,16);\n')
        else:
            sz={'b':'b','w':'w','l':'k','q':'q'}[m]; crc=n[:3]=='crc'; dst=('k' if m!='q' else 'q') if crc else sz
            P(f'{{unsigned long g=dx*0x12345671ul,f2=0;if(!(k%5))cx=0;asm volatile("{n} %{sz}[c],%{dst}[g];{n} %[b],%{dst}[g];pushf;pop %[f]":[g]"+d"(g),[f]"=&S"(f2):[c]"c"(cx),[b]"m"(b):"cc");f2&={0 if crc else 0x8d5};mix(&g,sizeof g);mix(&f2,4);}}\n')
            if m=='b': P('{unsigned long g=dx,c=cx;asm volatile("crc32b %%ch,%%edx":"+d"(g):"c"(c));mix(&g,sizeof g);}\n')
        P('}\n')
    P('}\n')
P('int main(void){\n'); [P(f'{f}();fin("{n}");\n') for f,n in names]
P('''printf("HALK-SSE4 TOTAL %016llx, %d instructions\\n",(unsigned long long)tot,'''+str(len(T))+''');
struct timespec a,b;unsigned long g=1;clock_gettime(CLOCK_MONOTONIC,&a);for(int i=0;i<200000;i++)asm volatile("popcntl %k1,%k0;addl $1,%k1":"=&r"(g),"+r"(s)::"cc");clock_gettime(CLOCK_MONOTONIC,&b);printf("HALK-SSE4 cout %.0f ns par popcnt isole\\n",((b.tv_sec-a.tv_sec)*1e9+(b.tv_nsec-a.tv_nsec))/200000);return 0;}
''')
