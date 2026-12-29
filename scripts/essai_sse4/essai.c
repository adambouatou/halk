#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
static uint64_t g=88172645463325252ull; static uint64_t al(void){ g^=g<<13; g^=g>>7; g^=g<<17; return g; }
static uint64_t val(void){ static const uint64_t S[]={0,~0ull,0x8000000080000000ull,0x7fffffff7fffffffull,0x00ff00ff00ff00ffull,0x8000000000000000ull,1,0x0000ffff00010000ull,0x3f8000004b000000ull,0xbf000000be99999aull,0x4afffffdcafffffdull,0x3fe0000000000000ull,0xbfe0000000000000ull,0xc33000000000000full,0x7fa000017fc00001ull,0x7ff0000000000001ull,0x4012000040200000ull,0xc0091eb851eb851full}; uint64_t a=al(); return a%5<2?S[(a>>8)%18]:a%5==2?al()&al()&al():al(); }
int main(int c,char**v){ void*a=dlopen(v[1],RTLD_NOW|RTLD_LOCAL),*b=dlopen(v[2],RTLD_NOW|RTLD_LOCAL); if(!a||!b){puts(dlerror());return 2;} int n=*(int*)dlsym(a,"nb"),N=atoi(v[4]),bad=0; uint8_t*A=((uint8_t*(*)(void))dlsym(a,"adr"))(),*B=((uint8_t*(*)(void))dlsym(b,"adr"))();
 char*noms[20000]; FILE*f=fopen(v[3],"r"); static char l[20000][120]; for(int i=0;i<n;i++) if(fgets(l[i],120,f)) noms[i]=l[i];
 for(int k=0;k<n;k++){ char s[16]; sprintf(s,"t%d",k); void(*p)(void)=dlsym(a,s),(*q)(void)=dlsym(b,s); int raison=0; for(int t=0;t<N&&!raison;t++){ uint64_t*E=(uint64_t*)A; for(int i=0;i<128;i++) E[i]=val(); uint64_t*Z=(uint64_t*)(A+2048); for(int i=0;i<32;i++) Z[i]=val(); if(t%7==0) memcpy(E+34,E+32,16); if(t%11==0) memset(E+32,0,256);
   memcpy(B,A,1024); memcpy(B+2048,A+2048,256); p(); q(); uint64_t*x=(uint64_t*)(A+1024),*y=(uint64_t*)(B+1024); long da=B-A;
   for(int i=0;i<79&&!raison;i++) if(x[i]!=y[i]&&(uint64_t)(y[i]-x[i])!=(uint64_t)da) raison=1+i; uint64_t fm=0x8d5&~0x14ull; if((x[79]^y[79])&(fm|0x400)) raison=200; if(x[80]!=y[80]) raison=300; if(memcmp(A+2048,B+2048,256)) raison=400; }
  if(raison){ bad++; if(bad<25) printf("DIFFERENT (%d) %s",raison,noms[k]); } }
 printf("%d instructions essayees %d fois chacune : %d differences\n",n,N,bad); return bad!=0; }
