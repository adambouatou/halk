// Note chaque arret du serveur lui-meme (la machine louee est arretee par son proprietaire) : un fil par coeur, plus prioritaire que tout, se reveille chaque milliseconde.
// Un reveil en retard de plus de 4 ms ne peut venir ni d'Android ni de HALK. Sortie : heure, coeur, retard en ms
#define _GNU_SOURCE
#include <pthread.h>
#include <sched.h>
#include <stdio.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
static void*tourne(void*a){int i=(long)a;cpu_set_t c;CPU_ZERO(&c);CPU_SET(i,&c);pthread_setaffinity_np(pthread_self(),sizeof c,&c);struct sched_param p={80};if(pthread_setschedparam(pthread_self(),SCHED_FIFO,&p)){puts("fifo refuse");return 0;}
 struct timespec s,m,r;clock_gettime(CLOCK_MONOTONIC,&s);for(;;){s.tv_nsec+=1000000;if(s.tv_nsec>=1000000000){s.tv_nsec-=1000000000;s.tv_sec++;}clock_nanosleep(CLOCK_MONOTONIC,TIMER_ABSTIME,&s,0);clock_gettime(CLOCK_MONOTONIC,&m);
  double e=(m.tv_sec-s.tv_sec)*1e3+(m.tv_nsec-s.tv_nsec)/1e6;if(e>4){clock_gettime(CLOCK_REALTIME,&r);printf("%ld.%06ld %d %.1f\n",r.tv_sec,r.tv_nsec/1000,i,e);fflush(stdout);}if(e>1)s=m;}}
int main(){mlockall(MCL_CURRENT);pthread_t q;long n=sysconf(_SC_NPROCESSORS_ONLN);for(long i=0;i<n;i++)pthread_create(&q,0,tourne,(void*)i);pthread_join(q,0);}
