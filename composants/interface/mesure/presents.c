/* Pages de chaque fichier presentes en memoire (mincore). */
#define _GNU_SOURCE
#include <ftw.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
static int f(const char *p, const struct stat *s, int t, struct FTW *w) {
  if (t != FTW_F || !s->st_size) return 0;
  int d = open(p, O_RDONLY | O_NOATIME); if (d < 0) return 0;
  void *m = mmap(0, s->st_size, PROT_READ, MAP_SHARED, d, 0); close(d); if (m == MAP_FAILED) return 0;
  size_t n = (s->st_size + 4095) / 4096, k = 0; unsigned char *v = malloc(n);
  if (!mincore(m, s->st_size, v)) for (size_t i = 0; i < n; i++) k += v[i] & 1;
  if (k) printf("%zu %zu %s\n", k * 4, n * 4, p);
  free(v); munmap(m, s->st_size); return 0; }
int main(int c, char **a) { for (int i = 1; i < c; i++) nftw(a[i], f, 32, FTW_PHYS); }
