// Ramene un coeur a la vitesse d'un Atom N450 : l'occupe une part fixe de chaque milliseconde. usage : frein coeur dix-milliemes_laisses
#define _GNU_SOURCE
#include <sched.h>
#include <stdlib.h>
#include <time.h>
#include <stdio.h>
#include <sys/mman.h>
static long long t(){struct timespec s;clock_gettime(CLOCK_MONOTONIC,&s);return s.tv_sec*1000000000LL+s.tv_nsec;}
int main(int n,char**v){cpu_set_t c;CPU_ZERO(&c);CPU_SET(atoi(v[1]),&c);sched_setaffinity(0,sizeof c,&c);struct sched_param p={60};if(sched_setscheduler(0,SCHED_FIFO,&p)){perror("fifo");return 1;}mlockall(MCL_CURRENT);
 long long laisse=atoi(v[2])*100LL,d=t();for(;;){d+=1000000;while(t()<d-laisse);struct timespec s={d/1000000000,d%1000000000};clock_nanosleep(CLOCK_MONOTONIC,TIMER_ABSTIME,&s,0);}}
