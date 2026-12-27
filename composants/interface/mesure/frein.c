// Ramene deux coeurs a la vitesse d'un Atom N450 : un seul coeur reel, deux fils. Chaque fil a toute la vitesse s'il est seul,
// et 63 % quand les deux travaillent (PassMark : 279 avec un fil, 352 avec deux). Reparti sur des periodes de 2 ms ; les valeurs sont reglees par essai.sh.
// usage : frein coeur1 fil1 coeur2 fil2 microsecondes_seul microsecondes_a_deux (sur 2 ms)
#define _GNU_SOURCE
#include <fcntl.h>
#include <pthread.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
static int coeur[2],fd[2];static long long seul,deux;static volatile long long use[2];
static long long t(){struct timespec s;clock_gettime(CLOCK_MONOTONIC,&s);return s.tv_sec*1000000000LL+s.tv_nsec;}
static long long lu(int i){char b[80]={0};return pread(fd[i],b,79,0)>0?atoll(b):0;}
static void*tourne(void*a){int i=(long)a;cpu_set_t c;CPU_ZERO(&c);CPU_SET(coeur[i],&c);pthread_setaffinity_np(pthread_self(),sizeof c,&c);struct sched_param p={60};if(pthread_setschedparam(pthread_self(),SCHED_FIFO,&p)){puts("fifo refuse");exit(1);}
 long long d=(t()/1000000+2)*1000000,av=lu(i);for(;;){long long laisse=use[!i]>deux/3?deux:seul;d+=2000000;while(t()<d-laisse);struct timespec s={d/1000000000,d%1000000000};clock_nanosleep(CLOCK_MONOTONIC,TIMER_ABSTIME,&s,0);long long v=lu(i);use[i]=v-av;av=v;}}
int main(int n,char**v){if(n<7)return 1;seul=atoi(v[5])*1000LL;deux=atoi(v[6])*1000LL;for(int i=0;i<2;i++){char f[64];coeur[i]=atoi(v[1+i*2]);snprintf(f,64,"/proc/%s/schedstat",v[2+i*2]);fd[i]=open(f,O_RDONLY);if(fd[i]<0){perror(f);return 1;}}
 mlockall(MCL_CURRENT);pthread_t q[2];for(long i=0;i<2;i++)pthread_create(q+i,0,tourne,(void*)i);pthread_join(q[0],0);}
