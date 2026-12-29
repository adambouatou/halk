#!/usr/bin/env python3
"""Programmes d'Android sans SSE4 : les Atom des netbooks (N270 a N2800) n'ont ni SSE4.1, ni SSE4.2, ni POPCNT.
Le noyau HALK calcule ces instructions a leur place, mais chaque appel au noyau coute environ mille fois plus que l'instruction.
Ici, chaque instruction concernee est remplacee dans le fichier par un saut vers un petit morceau de code equivalent (SSE2/SSSE3), ajoute a la fin du programme.
Rien d'autre ne change : meme taille, memes adresses. Ce qui n'est pas traite reste calcule par le noyau.
usage : sans_sse4.py <fichier...>      reecrit chaque fichier sur place et affiche un bilan"""
import io, struct, sys
from iced_x86 import *
from elftools.elf.elffile import ELFFile
from elftools.dwarf.callframe import FDE

C, R = Code, Register
large = lambda d: 0 if not d else 1 if -128 <= d < 128 else 8 # taille du deplacement
XMM = [getattr(R, f'XMM{i}') for i in range(16)]
G64 = [R.RAX, R.RCX, R.RDX, R.RBX, R.RSP, R.RBP, R.RSI, R.RDI] + [getattr(R, f'R{i}') for i in range(8, 16)]
G32 = [R.EAX, R.ECX, R.EDX, R.EBX, R.ESP, R.EBP, R.ESI, R.EDI] + [getattr(R, f'R{i}D') for i in range(8, 16)]
G8 = [R.AL, R.CL, R.DL, R.BL, R.SPL, R.BPL, R.SIL, R.DIL] + [getattr(R, f'R{i}L') for i in range(8, 16)]
APPEL_G = [R.RAX, R.RCX, R.RDX, R.RSI, R.RDI, R.R8, R.R9, R.R10, R.R11]
g32 = lambda r: G32[G64.index(r)]
g8 = lambda r: G8[G64.index(r)]
plein = lambda r: RegisterExt.full_register(r)

class Rien(Exception): pass

class Code_:
    """Assemble un remplacement : instructions, registres de travail, constantes."""
    def __init__(s, ip, fixes, vivants): s.l = []; s.ip = ip; s.pool = fixes; s.vivants = vivants; s.pris = set(); s.sauve = []; s.S = 0
    # --- registres de travail
    def prend(s, *r): s.pris |= {plein(x) if x not in XMM else x for x in r}
    def x(s):
        for r in reversed(XMM):
            if r not in s.pris and r not in s.vivants: s.pris.add(r); return r
        for r in reversed(XMM):
            if r not in s.pris: s.pris.add(r); s.sauve.append(r); return r
        raise Rien
    def g(s):
        for r in APPEL_G:
            if r not in s.pris and r not in s.vivants: s.pris.add(r); return r
        for r in APPEL_G:
            if r not in s.pris: s.pris.add(r); s.sauve.append(r); return r
        raise Rien
    # --- instructions
    def rr(s, c, a, b): s.l.append(Instruction.create_reg_reg(c, a, b))
    def rri(s, c, a, b, i): s.l.append(Instruction.create_reg_reg_i32(c, a, b, i))
    def ri(s, c, a, i): s.l.append(Instruction.create_reg_i32(c, a, i))
    def rm(s, c, a, m): s.l.append(('rm', c, a, m))
    def mr(s, c, m, a): s.l.append(('mr', c, m, a))
    def rmi(s, c, a, m, i): s.l.append(('rmi', c, a, m, i))
    def k(s, c, a, v): s.l.append(Instruction.create_reg_mem(c, a, MemoryOperand(R.RIP, R.NONE, 1, s.pool(v), 8)))
    def xx(s, nom, a, b):
        """operation entre registres XMM, ou avec une constante de 16 octets"""
        c = OPS[nom]
        if isinstance(b, bytes): s.k(c, a, b)
        else: s.rr(c, a, b)
    def mov(s, a, b):
        if a != b: s.rr(C.MOVDQA_XMM_XMMM128, a, b)
    def rend(s):
        """mise en place finale : sauvegarde des registres occupes, puis code, puis remise en etat"""
        S = 128 + 16 * len(s.sauve) if s.sauve else 0; r = []; st = lambda i: MemoryOperand(R.RSP, R.NONE, 1, 16 * i, large(16 * i))
        if S: r.append(Instruction.create_reg_mem(C.LEA_R64_M, R.RSP, MemoryOperand(R.RSP, R.NONE, 1, -S, large(-S))))
        for i, q in enumerate(s.sauve): r.append(Instruction.create_mem_reg(C.MOVDQU_XMMM128_XMM if q in XMM else C.MOV_RM64_R64, st(i), q))
        for o in s.l:
            if isinstance(o, Instruction): r.append(o)
            elif o[0] == 'rm': r.append(Instruction.create_reg_mem(o[1], o[2], o[3].op(S)))
            elif o[0] == 'mr': r.append(Instruction.create_mem_reg(o[1], o[2].op(S), o[3]))
            else: r.append(Instruction.create_reg_mem_i32(o[1], o[2], o[3].op(S), o[4]))
        for i, q in enumerate(s.sauve): r.append(Instruction.create_reg_mem(C.MOVDQU_XMM_XMMM128 if q in XMM else C.MOV_R64_RM64, q, st(i)))
        if S: r.append(Instruction.create_reg_mem(C.LEA_R64_M, R.RSP, MemoryOperand(R.RSP, R.NONE, 1, S, large(S))))
        return r

class Mem:
    """operande en memoire de l'instruction d'origine"""
    def __init__(s, i): s.i = i
    def op(s, S):
        i = s.i; seg = i.segment_prefix
        if i.is_ip_rel_memory_operand: return MemoryOperand(R.RIP, R.NONE, 1, i.ip_rel_memory_address, 8, False, seg)
        d = i.memory_displacement; d = d - (1 << 64) if d >> 63 else d
        if i.memory_base == R.RSP: d += S
        if not -2**31 <= d < 2**31: raise Rien
        return MemoryOperand(i.memory_base, i.memory_index, i.memory_index_scale, d, 8 if i.memory_base == R.NONE else large(d), False, seg)

OPS = {n.lower(): getattr(C, n + '_XMM_XMMM128') for n in ('PAND PANDN POR PXOR PCMPEQB PCMPEQW PCMPEQD PCMPGTB PCMPGTW PCMPGTD PSHUFB PUNPCKLBW PUNPCKLWD PUNPCKLDQ PUNPCKLQDQ PUNPCKHQDQ PACKSSDW PADDW PADDD PSUBD PSUBQ PADDQ PSUBUSW PMULUDQ MOVDQA').split()}
u32x4 = lambda v: struct.pack('<4I', *[v & 0xffffffff] * 4)
masque = lambda f: bytes(255 if f(i) else 0 for i in range(16))

def melange(c, d, src, m):
    """d = d hors du masque, src dans le masque ; m et src sont abimes"""
    c.xx('pand', src, m); c.xx('pandn', m, d); c.xx('por', m, src); c.mov(d, m)

def source(c, i, n=1):
    """copie de l'operande source (registre ou memoire alignee) dans un registre de travail"""
    t = c.x();
    if i.op_kind(n) == OpKind.MEMORY: c.rm(C.MOVDQA_XMM_XMMM128, t, Mem(i))
    else: c.mov(t, i.op_register(n))
    return t

def etend(taille_src, taille_dst, signe):
    n = 16 // taille_dst
    def f(c, i):
        d = i.op0_register; lus = n * taille_src
        def charge(t):
            if i.op_kind(1) != OpKind.MEMORY: c.mov(t, i.op_register(1)); return
            if lus == 8: c.rm(C.MOVQ_XMM_XMMM64, t, Mem(i))
            elif lus == 4: c.rm(C.MOVD_XMM_RM32, t, Mem(i))
            else: c.rr(C.PXOR_XMM_XMMM128, t, t); c.rmi(C.PINSRW_XMM_R32M16_IMM8, t, Mem(i), 0)
        charge(d)
        if not signe: c.xx('pshufb', d, bytes((j // taille_dst) * taille_src + j % taille_dst if j % taille_dst < taille_src else 0x80 for j in range(16))); return
        if taille_dst < 8: # octets places en haut, puis decalage avec signe
            c.xx('pshufb', d, bytes((j // taille_dst) * taille_src + j % taille_dst - (taille_dst - taille_src) if j % taille_dst >= taille_dst - taille_src else 0x80 for j in range(16)))
            c.ri(C.PSRAW_XMM_IMM8 if taille_dst == 2 else C.PSRAD_XMM_IMM8, d, 8 * (taille_dst - taille_src)); return
        if taille_src < 4: # deux entiers de 32 bits avec signe, dans les deux premieres cases
            c.xx('pshufb', d, bytes((j // 4) * taille_src + j % 4 - (4 - taille_src) if j < 8 and j % 4 >= 4 - taille_src else 0x80 for j in range(16))); c.ri(C.PSRAD_XMM_IMM8, d, 32 - 8 * taille_src)
        t = c.x(); c.mov(t, d); c.ri(C.PSRAD_XMM_IMM8, t, 31); c.xx('punpckldq', d, t)
    return f

def selon_xmm0(genre):
    def f(c, i):
        d = i.op0_register; c.prend(R.XMM0); s = source(c, i); m = c.x()
        if genre == 'b': c.rr(C.PXOR_XMM_XMMM128, m, m); c.xx('pcmpgtb', m, R.XMM0)
        else:
            if genre == 'pd': c.rri(C.PSHUFD_XMM_XMMM128_IMM8, m, R.XMM0, 0xF5)
            else: c.mov(m, R.XMM0)
            c.ri(C.PSRAD_XMM_IMM8, m, 31)
        melange(c, d, s, m)
    return f

def fixe(octets): # melange choisi d'avance : blendps, blendpd, pblendw
    def f(c, i):
        d = i.op0_register; v = i.immediate8; m = masque(lambda j: v >> (j // octets) & 1)
        if i.op1_kind == OpKind.REGISTER and i.op1_register == d: return
        s = source(c, i); c.xx('pand', s, m); c.xx('pand', d, bytes(255 - x for x in m)); c.xx('por', d, s)
    return f

def ptest(c, i):
    a = i.op0_register; t = c.x(); z = c.x(); g = c.g(); c.prend(a); meme = i.op1_kind == OpKind.REGISTER and i.op1_register == a
    def op(nom, t):
        if i.op1_kind == OpKind.MEMORY: c.rm(OPS[nom], t, Mem(i))
        else: c.rr(OPS[nom], t, i.op1_register)
    c.rr(C.PXOR_XMM_XMMM128, z, z); c.mov(t, a); op('pand', t); c.xx('pcmpeqb', t, z); c.rr(C.PMOVMSKB_R32_XMM, g32(g), t)
    if meme: c.ri(C.XOR_RM32_IMM32, g32(g), 0xffff); c.l.append(Instruction.create(C.STC)); return
    h = c.g(); c.mov(t, a); op('pandn', t); c.xx('pcmpeqb', t, z); c.rr(C.PMOVMSKB_R32_XMM, g32(h), t)
    c.l.append(Instruction.create_reg_mem(C.LEA_R32_M, g32(h), MemoryOperand(h, R.NONE, 1, 1, 1))); c.ri(C.XOR_RM32_IMM32, g32(g), 0xffff); c.ri(C.BT_RM32_IMM8, g32(h), 16)

def pcmpeqq(c, i):
    d = i.op0_register
    if i.op1_kind == OpKind.MEMORY: c.rm(OPS['pcmpeqd'], d, Mem(i))
    else: c.rr(OPS['pcmpeqd'], d, i.op1_register)
    t = c.x(); c.rri(C.PSHUFD_XMM_XMMM128_IMM8, t, d, 0xB1); c.xx('pand', d, t)

def pcmpgtq(c, i):
    d = i.op0_register; b = source(c, i); t = c.x(); u = c.x()
    c.mov(t, b); c.xx('psubq', t, d); c.mov(u, d); c.xx('pcmpeqd', u, b); c.xx('pand', t, u); c.xx('pcmpgtd', d, b); c.xx('por', d, t); c.rri(C.PSHUFD_XMM_XMMM128_IMM8, d, d, 0xF5); c.ri(C.PSRAD_XMM_IMM8, d, 31)

def packusdw(c, i):
    d = i.op0_register; b = source(c, i); t = c.x()
    for v in (d, b): c.mov(t, v); c.ri(C.PSRAD_XMM_IMM8, t, 31); c.xx('pandn', t, v); c.xx('psubd', t, u32x4(0x8000)); c.mov(v, t)
    c.xx('packssdw', d, b); c.xx('paddw', d, struct.pack('<8H', *[0x8000] * 8))

def pmuldq(c, i):
    d = i.op0_register; b = source(c, i); t = c.x(); u = c.x()
    c.mov(t, d); c.ri(C.PSRAD_XMM_IMM8, t, 31); c.xx('pand', t, b); c.mov(u, b); c.ri(C.PSRAD_XMM_IMM8, u, 31); c.xx('pand', u, d); c.xx('paddd', t, u)
    c.ri(C.PSLLQ_XMM_IMM8, t, 32); c.xx('pmuludq', d, b); c.xx('psubd', d, t)

def pmulld(c, i):
    d = i.op0_register; b = source(c, i); t = c.x()
    c.rri(C.PSHUFD_XMM_XMMM128_IMM8, t, d, 0xF5); c.xx('pmuludq', d, b); c.rri(C.PSHUFD_XMM_XMMM128_IMM8, b, b, 0xF5); c.xx('pmuludq', t, b)
    c.rri(C.PSHUFD_XMM_XMMM128_IMM8, d, d, 0xE8); c.rri(C.PSHUFD_XMM_XMMM128_IMM8, t, t, 0xE8); c.xx('punpckldq', d, t)

def borne(maxi, genre):
    def f(c, i):
        d = i.op0_register
        if i.op1_kind == OpKind.REGISTER and i.op1_register == d: return
        b = source(c, i); t = c.x()
        if genre == 'uw':
            c.mov(t, d); c.xx('psubusw', t, b)
            if maxi: c.xx('paddw', t, b); c.mov(d, t)
            else: c.rr(C.PSUBW_XMM_XMMM128, d, t)
            return
        if genre == 'ud': # comparaison sans signe : on retourne le bit de signe des deux cotes
            u = c.x(); c.mov(t, d); c.xx('pxor', t, u32x4(0x80000000)); c.mov(u, b); c.xx('pxor', u, u32x4(0x80000000));
            if maxi: c.xx('pcmpgtd', u, t); m = u # b > d : prendre b
            else: c.xx('pcmpgtd', t, u); m = t
        else:
            g = 'pcmpgtb' if genre == 'sb' else 'pcmpgtd'
            if maxi: c.mov(t, b); c.xx(g, t, d)
            else: c.mov(t, d); c.xx(g, t, b)
            m = t
        melange(c, d, b, m)
    return f

def alignee(c, i): c.rm(C.MOVDQA_XMM_XMMM128, i.op0_register, Mem(i))

def pextr(n):
    def f(c, i):
        x = i.op1_register; v = i.immediate8 % (16 // n); mem = i.op0_kind == OpKind.MEMORY
        if n == 2: # pextrw vers la memoire
            g = c.g(); c.rri(C.PEXTRW_R32_XMM_IMM8, g32(g), x, v)
            if not mem: c.rr(C.MOV_R32_RM32, g32(plein(i.op0_register)), g32(g)); return
            c.mr(C.MOV_RM16_R16, Mem(i), RG16[g]); return
        if n == 1:
            g = c.g() if mem else plein(i.op0_register); t = x
            if v: t = c.x(); c.mov(t, x); c.ri(C.PSRLDQ_XMM_IMM8, t, v)
            c.rr(C.MOVD_RM32_XMM, g32(g), t)
            if mem: c.mr(C.MOV_RM8_R8, Mem(i), g8(g))
            else: c.rr(C.MOVZX_R32_RM8, g32(g), g8(g))
            return
        t = x
        if v: t = c.x(); c.rri(C.PSHUFD_XMM_XMMM128_IMM8, t, x, v if n == 4 else 0xEE)
        if mem: c.mr(C.MOVD_RM32_XMM if n == 4 else C.MOVQ_XMMM64_XMM, Mem(i), t)
        elif n == 4: c.rr(C.MOVD_RM32_XMM, g32(plein(i.op0_register)), t)
        else: c.rr(C.MOVQ_RM64_XMM, i.op0_register, t)
    return f
RG16 = {r: q for r, q in zip(G64, [R.AX, R.CX, R.DX, R.BX, R.SP, R.BP, R.SI, R.DI] + [getattr(R, f'R{i}W') for i in range(8, 16)])}

def pinsr(n):
    def f(c, i):
        d = i.op0_register; v = i.immediate8 % (16 // n); mem = i.op1_kind == OpKind.MEMORY
        if n == 8 and mem: c.rm(C.MOVHPS_XMM_M64 if v else C.MOVLPS_XMM_M64, d, Mem(i)); return
        t = c.x()
        if n == 1:
            g = c.g()
            if mem: c.rm(C.MOVZX_R32_RM8, g32(g), Mem(i))
            else: c.rr(C.MOVZX_R32_RM8, g32(g), g8(plein(i.op1_register)))
            c.rr(C.MOVD_XMM_RM32, t, g32(g))
        elif n == 4: c.rm(C.MOVD_XMM_RM32, t, Mem(i)) if mem else c.rr(C.MOVD_XMM_RM32, t, i.op1_register)
        else:
            c.rr(C.MOVQ_XMM_RM64, t, i.op1_register)
            if v: c.xx('punpcklqdq', d, t)
            else: c.rr(C.MOVSD_XMM_XMMM64, d, t)
            return
        if v: c.ri(C.PSLLDQ_XMM_IMM8, t, v * n)
        c.xx('pand', d, masque(lambda j: j // n != v)); c.xx('por', d, t)
    return f

def insertps(c, i):
    d = i.op0_register; v = i.immediate8; e = v >> 4 & 3; z = v & 15; t = c.x()
    if i.op1_kind == OpKind.MEMORY: c.rm(C.MOVSS_XMM_XMMM32, t, Mem(i))
    else: c.rri(C.PSHUFD_XMM_XMMM128_IMM8, t, i.op1_register, v >> 6); c.xx('pand', t, masque(lambda j: j < 4))
    if e: c.ri(C.PSLLDQ_XMM_IMM8, t, 4 * e)
    c.xx('pand', d, masque(lambda j: j // 4 != e)); c.xx('por', d, t)
    if z: c.xx('pand', d, masque(lambda j: not z >> (j // 4) & 1))

def popcnt(c, i):
    d = i.op0_register; grand = d in G64
    if not grand and d not in G32: raise Rien
    D = plein(d); t = c.g(); T = t if grand else g32(t)
    if grand: rm, sh, ad, su = C.MOV_R64_RM64, C.SHR_RM64_IMM8, C.ADD_R64_RM64, C.SUB_R64_RM64; et = lambda r, v: c.k(C.AND_R64_RM64, r, struct.pack('<2Q', v * 0x0101010101010101, 0))
    else: rm, sh, ad, su = C.MOV_R32_RM32, C.SHR_RM32_IMM8, C.ADD_R32_RM32, C.SUB_R32_RM32; et = lambda r, v: c.ri(C.AND_RM32_IMM32, r, struct.unpack('<i', bytes([v] * 4))[0])
    if i.op1_kind == OpKind.MEMORY: c.rm(rm, d, Mem(i))
    elif i.op1_register != d: c.rr(rm, d, i.op1_register)
    c.rr(rm, T, d); c.ri(sh, T, 1); et(T, 0x55); c.rr(su, d, T); c.rr(rm, T, d); c.ri(sh, T, 2); et(d, 0x33); et(T, 0x33); c.rr(ad, d, T)
    c.rr(rm, T, d); c.ri(sh, T, 4); c.rr(ad, d, T); et(d, 0x0f)
    if grand: c.k(C.IMUL_R64_RM64, d, struct.pack('<2Q', 0x0101010101010101, 0)); c.ri(sh, d, 56)
    else: c.rri(C.IMUL_R32_RM32_IMM32, d, d, 0x01010101); c.ri(sh, d, 24)
    c.rr(C.TEST_RM32_R32, g32(D), g32(D))

def arrondi(genre):
    simple = genre[1] == 's'; seul = genre[0] == 's'; n = 4 if simple else 8; f = '<4I' if simple else '<2Q'; q = lambda v: struct.pack(f, *[v] * (16 // n))
    signe = q(1 << (8 * n - 1)); un = q(0x3F800000 if simple else 0x3FF0000000000000); grand = q(0x4B000000 if simple else 0x4330000000000000)
    K = {k: getattr(C, f'{k}P{genre[1].upper()}_XMM_XMMM128') for k in ('ADD', 'SUB')}; CMP = getattr(C, f'CMPP{genre[1].upper()}_XMM_XMMM128_IMM8')
    def f(c, i):
        d = i.op0_register; v = i.immediate8 & 7; mode = 4 if v & 4 else v
        if mode == 0: raise Rien # au plus proche quel que soit le reglage : rare, laisse au noyau
        x = c.x()
        if i.op1_kind != OpKind.MEMORY: c.mov(x, i.op1_register)
        elif seul: c.rm(C.MOVSS_XMM_XMMM32 if simple else C.MOVSD_XMM_XMMM64, x, Mem(i))
        else: c.rm(C.MOVDQA_XMM_XMMM128, x, Mem(i))
        if seul: c.xx('pand', x, masque(lambda j: j < n)) # la voisine ne doit rien declencher
        k = c.x(); r = c.x(); m = c.x()
        c.mov(k, x); c.xx('pand', k, signe); c.xx('por', k, grand); c.mov(r, x); c.rr(K['ADD'], r, k); c.rr(K['SUB'], r, k) # entier le plus proche
        if mode in (1, 2): # vers le bas : r > x, enlever 1 ; vers le haut : r < x, ajouter 1
            if mode == 1: c.mov(m, x); c.rri(CMP, m, r, 1)
            else: c.mov(m, r); c.rri(CMP, m, x, 1)
            c.xx('pand', m, un); c.rr(K['SUB' if mode == 1 else 'ADD'], r, m)
        elif mode == 3: # vers zero : compare sans les signes
            a = c.x(); c.mov(a, x); c.xx('por', a, signe); c.mov(m, r); c.xx('por', m, signe); c.rri(CMP, m, a, 1); c.xx('pand', m, un); c.mov(a, x); c.xx('pand', a, signe); c.xx('por', m, a)
            # la ou rien n'est a enlever, m ne vaut que le signe : -0 ou 0, sans effet
            c.rr(K['SUB'], r, m)
        c.mov(k, x); c.xx('pand', k, signe); c.xx('por', r, k) # le signe d'un zero est garde
        c.mov(k, x); c.xx('pand', k, bytes(a ^ b for a, b in zip(signe, b'\xff' * 16))); c.rr(C.MOVDQA_XMM_XMMM128, m, k); c.k(C.MOVDQU_XMM_XMMM128, k, grand); c.rri(CMP, m, k, 1) # m : assez petit pour avoir une partie decimale
        c.rr(C.PXOR_XMM_XMMM128, k, k); c.rr(K['ADD'], x, k); c.xx('pand', r, m); c.xx('pandn', m, x); c.xx('por', r, m)
        if seul: c.rr(C.MOVSS_XMM_XMMM32 if simple else C.MOVSD_XMM_XMMM64, d, r)
        else: c.mov(d, r)
    return f

FAIT = {'ROUNDSS_XMM_XMMM32_IMM8': arrondi('ss'), 'ROUNDSD_XMM_XMMM64_IMM8': arrondi('sd'), 'ROUNDPS_XMM_XMMM128_IMM8': arrondi('ps'), 'ROUNDPD_XMM_XMMM128_IMM8': arrondi('pd'), 'PTEST_XMM_XMMM128': ptest, 'PBLENDVB_XMM_XMMM128': selon_xmm0('b'), 'BLENDVPS_XMM_XMMM128': selon_xmm0('ps'), 'BLENDVPD_XMM_XMMM128': selon_xmm0('pd'),
    'PCMPEQQ_XMM_XMMM128': pcmpeqq, 'PCMPGTQ_XMM_XMMM128': pcmpgtq, 'PACKUSDW_XMM_XMMM128': packusdw, 'PMULDQ_XMM_XMMM128': pmuldq, 'PMULLD_XMM_XMMM128': pmulld, 'MOVNTDQA_XMM_M128': alignee,
    'BLENDPS_XMM_XMMM128_IMM8': fixe(4), 'BLENDPD_XMM_XMMM128_IMM8': fixe(8), 'PBLENDW_XMM_XMMM128_IMM8': fixe(2),
    'PEXTRB_R32M8_XMM_IMM8': pextr(1), 'PEXTRB_R64M8_XMM_IMM8': pextr(1), 'PEXTRW_R32M16_XMM_IMM8': pextr(2), 'PEXTRW_R64M16_XMM_IMM8': pextr(2), 'PEXTRD_RM32_XMM_IMM8': pextr(4), 'PEXTRQ_RM64_XMM_IMM8': pextr(8), 'EXTRACTPS_RM32_XMM_IMM8': pextr(4), 'EXTRACTPS_R64M32_XMM_IMM8': pextr(4),
    'PINSRB_XMM_R32M8_IMM8': pinsr(1), 'PINSRB_XMM_R64M8_IMM8': pinsr(1), 'PINSRD_XMM_RM32_IMM8': pinsr(4), 'PINSRQ_XMM_RM64_IMM8': pinsr(8), 'INSERTPS_XMM_XMMM32_IMM8': insertps, 'POPCNT_R32_RM32': popcnt, 'POPCNT_R64_RM64': popcnt}
for a, b, n, m in ((1, 2, 'BW', 64), (1, 4, 'BD', 32), (1, 8, 'BQ', 16), (2, 4, 'WD', 64), (2, 8, 'WQ', 32), (4, 8, 'DQ', 64)): FAIT[f'PMOVSX{n}_XMM_XMMM{m}'] = etend(a, b, True); FAIT[f'PMOVZX{n}_XMM_XMMM{m}'] = etend(a, b, False)
for n in ('SB', 'SD', 'UW', 'UD'): FAIT[f'PMIN{n}_XMM_XMMM128'] = borne(False, n.lower()); FAIT[f'PMAX{n}_XMM_XMMM128'] = borne(True, n.lower())
FAIT = {getattr(C, k): v for k, v in FAIT.items()}
SSE4 = (CpuidFeature.SSE4_1, CpuidFeature.SSE4_2, CpuidFeature.POPCNT)
est_sse4 = lambda i: any(f in SSE4 for f in i.cpuid_features())

FABRIQUE = InstructionInfoFactory()
def vivants(suite):
    """registres dont la valeur sert encore apres l'instruction (dans le doute : oui)"""
    lus, ecrits = set(), set(); arret = None
    for i in suite[:40]:
        u = FABRIQUE.info(i); fc = i.flow_control
        for r in u.used_registers():
            q = r.register if r.register in XMM else plein(r.register)
            if YMM.get(q): q = YMM[q]
            if r.access in (OpAccess.READ, OpAccess.READ_WRITE, OpAccess.COND_READ, OpAccess.READ_COND_WRITE) and q not in ecrits: lus.add(q)
        if fc == FlowControl.RETURN: arret = 'ret'; break
        if fc in (FlowControl.CALL, FlowControl.INDIRECT_CALL): arret = 'appel'; break
        if fc != FlowControl.NEXT: arret = 'saut'; break
        for r in u.used_registers():
            if r.access == OpAccess.WRITE and (r.register in XMM or r.register in G64 or r.register in G32): ecrits.add(r.register if r.register in XMM else plein(r.register))
    tous = set(XMM) | set(APPEL_G)
    if arret == 'ret': morts = tous - {R.XMM0, R.XMM1, R.RAX, R.RDX}
    elif arret == 'appel': morts = set(XMM[8:]) | {R.R11} # le reste peut etre un parametre
    else: morts = set()
    return lus | (tous - ecrits - morts)
YMM = {getattr(R, f'{p}{i}'): XMM[i] for p in ('YMM', 'ZMM') for i in range(16)}

def fonctions(e):
    """morceaux de code surs d'etre du code : ceux que decrivent les tables de deroulement"""
    r = []; d = e.get_dwarf_info(relocate_dwarf_sections=False)
    if not d.has_EH_CFI(): return r
    for x in d.EH_CFI_entries():
        if isinstance(x, FDE) and x['address_range']: r.append((x['initial_location'], x['address_range']))
    return sorted(set(r))

def traite(chemin, bilan):
    brut = bytearray(open(chemin, 'rb').read())
    if brut[:5] != b'\x7fELF\x02' or struct.unpack_from('<H', brut, 18)[0] != 62: return None
    e = ELFFile(io.BytesIO(bytes(brut))); seg = [p for p in e.iter_segments() if p['p_type'] == 'PT_LOAD']; notes = [k for k, p in enumerate(e.iter_segments()) if p['p_type'] == 'PT_NOTE']
    if any(p['p_vaddr'] >= HAUT for p in seg) or not notes or not seg: return None
    off = lambda a: next((a - p['p_vaddr'] + p['p_offset'] for p in seg if p['p_flags'] & 1 and p['p_vaddr'] <= a < p['p_vaddr'] + p['p_filesz']), None)
    fin = max(p['p_vaddr'] + p['p_memsz'] for p in seg); base = (fin + 0xffff) & ~0xfff; sites = []; vus = set(); reste = 0
    for a, n in fonctions(e):
        o = off(a)
        if o is None or off(a + n - 1) is None: continue
        q = bytes(brut[o:o + n])
        if not any(m in q for m in (b'\x0f\x38', b'\x0f\x3a', b'\x0f\xb8')): continue
        D = Decoder(64, q, ip=a); L = list(D)
        if any(i.is_invalid for i in L) or not L or L[-1].next_ip != a + n: reste += sum(est_sse4(i) for i in L); continue
        cibles = {i.near_branch_target for i in L if i.op_count and i.op0_kind == OpKind.NEAR_BRANCH64}; table = any(i.flow_control == FlowControl.INDIRECT_BRANCH for i in L)
        k = 0
        while k < len(L):
            i = L[k]
            if i.ip in vus or not est_sse4(i): k += 1; continue
            if i.code not in FAIT: reste += 1; bilan[i.code] = bilan.get(i.code, 0) + 1; k += 1; continue
            # instructions SSE4 qui se suivent : un seul saut. Les suivantes restent en place, au cas ou un saut calcule y mene.
            j = k + 1
            while j < len(L) and j < k + 24 and est_sse4(L[j]) and L[j].code in FAIT and L[j].ip not in cibles: j += 1
            suite = []; avant = []; place = i.len
            if place < 5: # il manque un octet pour le saut : l'instruction suivante part avec
                if j == k + 1:
                    if j < len(L) and L[j].ip not in cibles and not table and L[j].flow_control == FlowControl.NEXT and not est_sse4(L[j]): suite = [L[j]]; place += L[j].len
                elif not table: place += L[k + 1].len
                if place < 5 and k and not table and i.ip not in cibles and i.ip != a and L[k - 1].flow_control == FlowControl.NEXT and L[k - 1].ip not in vus and not est_sse4(L[k - 1]) and L[k - 1].next_ip == i.ip: avant = [L[k - 1]]; place += L[k - 1].len; suite = []
                if place < 5: reste += j - k; k = j; continue
            sites.append(((avant or L[k:])[0].ip, place, L[k:j], avant, suite, L[j + len(suite):])); vus.update(x.ip for x in L[k - len(avant):j + len(suite)]); k = j + len(suite)
    if not sites: return (0, reste, 0)
    pool = {}; POOL = 4096
    def const(v):
        if v not in pool: pool[v] = base + 16 * len(pool); assert len(pool) * 16 <= POOL
        return pool[v]
    E = Encoder(64); corps = bytearray(); n = 0
    for ip, place, groupe, avant, suite, apres in sites:
        depart = base + POOL + len(corps); pc = depart; morceau = bytearray(); fait = 0
        try:
            for x in avant: pc += E.encode(x, pc); morceau += E.take_buffer()
            for z, i in enumerate(groupe):
                c = Code_(ip, const, vivants(groupe[z + 1:] + suite + apres))
                for q in range(i.op_count):
                    if i.op_kind(q) == OpKind.REGISTER: c.prend(i.op_register(q))
                    elif i.op_kind(q) == OpKind.MEMORY: c.prend(*[x for x in (i.memory_base, i.memory_index) if x not in (R.NONE, R.RIP)])
                FAIT[i.code](c, i)
                for x in c.rend(): pc += E.encode(x, pc); morceau += E.take_buffer()
                fait += 1
        except Rien: # pas assez de registres : le noyau s'en charge
            reste += len(groupe); continue
        for x in suite: pc += E.encode(x, pc); morceau += E.take_buffer()
        retour = groupe[-1].next_ip if not suite else suite[-1].next_ip
        morceau += b'\xe9' + struct.pack('<i', retour - (pc + 5)); corps += morceau; corps += b'\xcc' * (-len(corps) % 16)
        o = off(ip); brut[o:o + 5] = b'\xe9' + struct.pack('<i', depart - (ip + 5)); brut[o + 5:o + place] = b'\xcc' * (place - 5); n += fait
    if not n: return (0, reste, 0)
    ajout = b''.join(pool) .ljust(POOL, b'\0') + bytes(corps); brut += b'\0' * (-len(brut) % 4096); pos = len(brut); brut += ajout
    # le nouveau morceau prend la place d'une note dans la table des segments ; les segments charges restent tries par adresse
    ph, es, nb = e['e_phoff'], e['e_phentsize'], e['e_phnum']; T = [bytes(brut[ph + es * k:ph + es * (k + 1)]) for k in range(nb)]
    T.pop(notes[-1]); neuf = struct.pack('<IIQQQQQQ', 1, 5, pos, base, base, len(ajout), len(ajout), 4096); d = max(k for k, t in enumerate(T) if struct.unpack_from('<I', t)[0] == 1); T.insert(d + 1, neuf); brut[ph:ph + es * nb] = b''.join(T)
    open(chemin, 'r+b').write(brut); return (n, reste, len(ajout))
HAUT = 1 << 40

if __name__ == '__main__':
    tot = [0, 0, 0, 0]; bilan = {}
    for f in sys.argv[1:]:
        try: r = traite(f, bilan)
        except Exception as x: print(f'LAISSE TEL QUEL {f} : {type(x).__name__} {x}'); continue
        if r and (r[0] or r[1]): print(f'{r[0]:6d} remplacees, {r[1]:5d} laissees au noyau, {r[2] // 1024:5d} Ko : {f}', flush=True); tot = [a + b for a, b in zip(tot, (1, *r))]
    noms = {getattr(C, k): k for k in dir(C) if k.isupper()}
    print(f'TOTAL {tot[0]} fichiers, {tot[1]} instructions remplacees, {tot[2]} laissees au noyau, {tot[3] // 1024} Ko ajoutes'); print('laissees :', sorted(((v, noms.get(k, k)) for k, v in bilan.items()), reverse=True)[:12])
