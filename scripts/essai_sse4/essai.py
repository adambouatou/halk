#!/usr/bin/env python3
"""Verifie sans_sse4.py : chaque instruction est executee pour de vrai puis dans sa forme remplacee, sur des milliers de valeurs au hasard ; registres, drapeaux, memoire et pile doivent etre identiques."""
import os, random, subprocess, sys
random.seed(26); D = os.path.dirname(os.path.abspath(__file__)); W = sys.argv[1]; os.makedirs(W, exist_ok=True)
G = 'rax rcx rdx rbx rbp rsi rdi r8 r9 r10 r11 r12 r13 r14 r15'.split(); d32 = lambda r: 'e' + r[1:] if r[1] in 'abcds' and r[-1] in 'xpi' and not r[1].isdigit() else r + 'd'
b8 = lambda r: {'rax': 'al', 'rcx': 'cl', 'rdx': 'dl', 'rbx': 'bl', 'rbp': 'bpl', 'rsi': 'sil', 'rdi': 'dil'}.get(r, r + 'b')
X = [f'%xmm{i}' for i in range(16)]
def mem(): # adresse dans Z (zone alignee), par differents chemins ; rend (preparation, operande)
    k = random.randrange(5); o = 16 * random.randrange(4)
    if k == 0: return '', f'Z+{o}(%rip)', ()
    r, q = random.sample([g for g in G if g != 'rbx'], 2)
    if k == 1: return f'lea Z(%rip),%{r}\n', f'{o}(%{r})', (r,)
    if k == 2: return f'lea Z(%rip),%{r}\n mov $4,%{d32(q)}\n', f'{o}(%{r},%{q},4)', (r, q)
    if k == 3: return f'lea Z(%rip),%{r}\n', f'(%{r})', (r,)
    return '', f'{o + 48}(%rsp)', ()
T = []
def cas(op, src, dst, prep=''): T.append((prep, f'{op} {src},{dst}'))
xx = 'ptest pblendvb blendvps blendvpd pcmpeqq pcmpgtq packusdw pmuldq pmulld'.split() + [f'p{m}{t}' for m in ('min', 'max') for t in ('sb', 'sd', 'uw', 'ud')] + [f'pmov{s}{t}' for s in ('sx', 'zx') for t in ('bw', 'bd', 'bq', 'wd', 'wq', 'dq')]
for op in xx:
    for _ in range(14):
        v = '%xmm0,' if 'blendv' in op else ''; a, b = random.choice(X), random.choice(X); cas(op + ' ' + v if v else op, a, b); p, m, _r = mem(); cas(op + ' ' + v if v else op, m, b, p)
    cas(op + (' %xmm0,' if 'blendv' in op else ''), '%xmm3', '%xmm3')
for op, n in (('blendps', 16), ('blendpd', 4), ('pblendw', 256), ('insertps', 256)):
    for i in range(n if n < 32 else 60):
        i = i if n < 32 else random.randrange(n); a, b = random.choice(X), random.choice(X); cas(f'{op} ${i},', a, b); p, m, _r = mem(); cas(f'{op} ${i},', m, b, p)
for op in ('roundss', 'roundsd', 'roundps', 'roundpd'):
    for v in (1, 2, 3, 4, 9, 10, 11, 12) * 4: a, b = random.choice(X), random.choice(X); cas(f'{op} ${v},', a, b); p, m, _r = mem(); cas(f'{op} ${v},', m, b, p)
for op, n, f in (('pextrb', 16, d32), ('pextrd', 4, d32), ('pextrq', 2, str), ('extractps', 4, d32), ('pextrw', 8, None)):
    for i in list(range(n)) * 3:
        if f: cas(f'{op} ${i},', random.choice(X), '%' + f(random.choice(G)))
        p, m, _r = mem(); cas(f'{op} ${i},', random.choice(X), m, p)
for op, n, f in (('pinsrb', 16, d32), ('pinsrd', 4, d32), ('pinsrq', 2, str)):
    for i in list(range(n)) * 3: cas(f'{op} ${i},', '%' + f(random.choice(G)), random.choice(X)); p, m, _r = mem(); cas(f'{op} ${i},', m, random.choice(X), p)
for _ in range(60):
    for op, f in (('popcntl', d32), ('popcntq', str)): cas(op, '%' + f(random.choice(G)), '%' + f(random.choice(G))); p, m, _r = mem(); cas(op, m, '%' + f(random.choice(G)), p)
for _ in range(20): p, m, _r = mem(); cas('movntdqa', m, random.choice(X), p)
# suites de plusieurs instructions, avec ou sans instruction ordinaire derriere ; registres libres ou non apres
def corps(k):
    p, i = T[k]; l = [i]
    if k % 3 == 0 and not p: l += [T[random.randrange(len(T))] for _ in range(0)]
    if k % 4 == 1 and not p: l += ['popcntq %rdi,%rdi', 'pmulld %xmm5,%xmm6', 'ptest %xmm6,%xmm7']
    if k % 4 == 2: l += ['movaps %xmm1,%xmm15', 'xorps %xmm14,%xmm14', 'mov %rsi,%r11'] # rend des registres libres
    if k % 8 == 4 and not p: l += ['popcntl %esi,%eax', 'jz 1f', '1: nop'] # rien ne peut suivre : l'instruction d'avant doit partir avec
    if k % 4 == 3: l += ['lea Z(%rip),%r8']
    return p + '\n '.join(l)
S = ['.text']
for k in range(len(T)):
    S += [f'.globl t{k}\n.type t{k},@function\nt{k}:\n.cfi_startproc'] + [f'push %{r}' for r in ('rbx', 'rbp', 'r12', 'r13', 'r14', 'r15')] + ['sub $4096,%rsp', 'and $-64,%rsp', 'mov OLD(%rip),%rax', 'mov %rsp,SP(%rip)']
    S += [f'movups E+{16 * i}(%rip),%xmm0\nmovups %xmm0,{16 * i - 128}(%rsp)' for i in range(16)] + [f'movups E+{256 + 16 * i}(%rip),%xmm{i}' for i in range(16)]
    S += ['push $0x246\npopf'] if k % 2 else ['push $0x8d7\npopf']
    S += [f'movups E+112(%rip),%xmm15\nmovups %xmm15,-16(%rsp)\nmovups E+{256 + 240}(%rip),%xmm15'] + [f'mov E+{512 + 8 * i}(%rip),%{r}' for i, r in enumerate(G)] + [corps(k)]
    S += [f'mov %{r},F+{512 + 8 * i}(%rip)' for i, r in enumerate(G)] + [f'movups %xmm{i},F+{256 + 16 * i}(%rip)' for i in range(16)] + [f'movups {16 * i - 128}(%rsp),%xmm0\nmovups %xmm0,F+{16 * i}(%rip)' for i in range(16)]
    S += ['pushf\npop %rax\nmov %rax,F+632(%rip)\nmov SP(%rip),%rax\nsub %rsp,%rax\nmov %rax,F+640(%rip)', 'lea 4096(%rsp),%rsp', 'mov BASE(%rip),%rsp'] + [f'pop %{r}' for r in ('r15', 'r14', 'r13', 'r12', 'rbp', 'rbx')] + [f'ret\n.cfi_endproc\n.size t{k},.-t{k}']
txt = '\n'.join(S).replace('sub $4096,%rsp', 'mov %rsp,BASE(%rip)\nsub $4096,%rsp')
open(W + '/t.s', 'w').write(txt + '\n.section .data\n.p2align 6\n.globl E,F,Z\n.hidden E,F,Z\nE: .zero 1024\nF: .zero 1024\nZ: .zero 256\nOLD: .quad 0\nSP: .quad 0\nBASE: .quad 0\n.globl adr\n.type adr,@function\n.text\nadr: lea E(%rip),%rax\nret\n.globl nb\n.data\nnb: .long ' + str(len(T)) + '\n.section .note.x,"a",@note\n.long 4,4,1\n.asciz "abc"\n.long 0\n.section .note.GNU-stack,"",@progbits\n')
subprocess.run(['gcc', '-shared', '-nostdlib', '-o', W + '/a.so', W + '/t.s', '-Wl,-z,noexecstack'], check=True); subprocess.run(['cp', W + '/a.so', W + '/b.so'], check=True)
print(subprocess.run([sys.executable, D + '/../sans_sse4.py', W + '/b.so'], capture_output=True, text=True).stdout)
open(W + '/n.txt', 'w').write('\n'.join(i for p, i in T))
subprocess.run(['gcc', '-O1', '-o', W + '/h', D + '/essai.c', '-ldl'], check=True); r = subprocess.run([W + '/h', W + '/a.so', W + '/b.so', W + '/n.txt', '3000']); sys.exit(r.returncode)
