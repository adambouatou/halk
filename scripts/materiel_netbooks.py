#!/usr/bin/env python3
"""Verifie que le noyau HALK a un pilote pour chaque composant des netbooks Atom N450 a N570 les plus repandus (identifiants PCI et USB publics).
usage : materiel_netbooks.py <dossier des modules>"""
import fnmatch, glob, os, re, sys
D = sys.argv[1]; V = glob.glob(D + '/*/modules.alias'); V = os.path.dirname(V[0]) if V else D
A = [l.split() for l in open(V + '/modules.alias') if l.startswith('alias ')]; A = [(x[1], x[2]) for x in A]
b = open(V + '/modules.builtin.modinfo', 'rb').read().split(b'\0') if os.path.exists(V + '/modules.builtin.modinfo') else []
for l in b:
    m = re.match(rb'([^.]+)\.alias=(.*)', l)
    if m: A.append((m[2].decode(), m[1].decode() + ' (integre)'))
NOMS = {os.path.basename(f).split('.ko')[0].replace('-', '_') for f in glob.glob(V + '/**/*.ko*', recursive=True)}; NOMS |= {os.path.basename(l.strip()).split('.ko')[0].replace('-', '_') for l in open(V + '/modules.builtin')} if os.path.exists(V + '/modules.builtin') else set()
def pci(i, classe='000000', sv='00001043', sd='000083AC'): v, d = i.split(':'); return f'pci:v0000{v.upper()}d0000{d.upper()}sv{sv}sd{sd}bc{classe[:2]}sc{classe[2:4]}i{classe[4:]}'
def usb(i, dc='00', ic='FF'): v, d = i.split(':'); return f'usb:v{v.upper()}p{d.upper()}d0100dc{dc}dsc00dp00ic{ic}isc01ip01in00'
L = [('Graphiques N4xx, N5xx', pci('8086:a011', '030000')), ('Graphiques D4xx', pci('8086:a001', '030000')), ('Son NM10', pci('8086:27d8', '040300')), ('Disque AHCI', pci('8086:27c1', '010601')), ('Disque IDE', pci('8086:27c0', '01018F')), ('USB 2 EHCI', pci('8086:27cc', '0C0320')), ('USB 1 UHCI', pci('8086:27c8', '0C0300')), ('SMBus', pci('8086:27da', '0C0500')), ('Puce NM10', pci('8086:27bc', '060100')),
 ('Wi-Fi Atheros AR9285 (Eee PC, Acer, Samsung)', pci('168c:002b', '028000')), ('Wi-Fi Atheros AR9287', pci('168c:002e', '028000')), ('Wi-Fi Atheros AR9485', pci('168c:0032', '028000')), ('Wi-Fi Atheros AR5007', pci('168c:001c', '020000')), ('Wi-Fi Broadcom BCM4313 (Acer, HP)', pci('14e4:4727', '028000')), ('Wi-Fi Broadcom BCM4312 (HP, Dell)', pci('14e4:4315', '028000')), ('Wi-Fi Realtek RTL8191SE (Toshiba, Samsung)', pci('10ec:8172', '028000')), ('Wi-Fi Realtek RTL8188CE', pci('10ec:8176', '028000')), ('Wi-Fi Ralink RT3090 (Eee PC, MSI)', pci('1814:3090', '028000')), ('Wi-Fi Ralink RT5390', pci('1814:5390', '028000')), ('Wi-Fi Ralink RT2790', pci('1814:0781', '028000')), ('Wi-Fi Intel 1000', pci('8086:0083', '028000', '00008086', '00001305')), ('Wi-Fi Realtek USB RTL8187', usb('0bda:8187')),
 ('Reseau Atheros AR8132 (Eee PC)', pci('1969:1062', '020000')), ('Reseau Atheros AR8152 (Acer)', pci('1969:2060', '020000')), ('Reseau Atheros AR8152 v2', pci('1969:2062', '020000')), ('Reseau Atheros AR8131', pci('1969:1063', '020000')), ('Reseau Realtek RTL810x (HP, Toshiba, MSI)', pci('10ec:8136', '020000')), ('Reseau Realtek RTL8168', pci('10ec:8168', '020000')), ('Reseau Marvell 88E8040 (Samsung)', pci('11ab:4354', '020000')), ('Reseau JMicron', pci('197b:0260', '020000')), ('Reseau Broadcom BCM4401', pci('14e4:170c', '020000')),
 ('Lecteur de cartes JMicron', pci('197b:2382', '080501')), ('Lecteur de cartes Realtek USB', usb('0bda:0158', ic='08')), ('Lecteur de cartes Realtek RTS5139', usb('0bda:0139')), ('Lecteur de cartes ENE', usb('0cf2:6250')), ('Webcam', 'usb:v0C45p62C0d0100dcEFdsc02dp01ic0Eisc01ip00in00'), ('Bluetooth', 'usb:v0A5Cp2151d0100dcE0dsc01dp01icE0isc01ip01in00'), ('Cle USB', usb('0951:1666', ic='08').replace('isc01ip01', 'isc06ip50')), ('Souris, clavier USB', 'usb:v046DpC077d0100dc00dsc00dp00ic03isc01ip02in00')]
M = [('Touches et veille Asus Eee PC', 'eeepc_wmi eeepc_laptop asus_laptop'), ('Acer', 'acer_wmi'), ('Samsung', 'samsung_laptop'), ('MSI', 'msi_wmi msi_laptop'), ('Lenovo', 'ideapad_laptop'), ('Toshiba', 'toshiba_acpi'), ('HP', 'hp_wmi'), ('Dell', 'dell_laptop dell_wmi'), ('Luminosite, batterie, capot (ACPI)', 'video battery ac button'), ('Temperature', 'coretemp'), ('Pave tactile, clavier', 'psmouse atkbd i8042'), ('Vitesse du processeur', 'acpi_cpufreq')]
manque = 0
for n, a in L:
    r = sorted({m for p, m in A if fnmatch.fnmatchcase(a, p)}); manque += not r; print(('BON   ' if r else 'MANQUE'), n, ':', ', '.join(r[:4]) or a)
for n, m in M:
    r = [x for x in m.split() if x in NOMS]; print('BON   ' if r else 'ABSENT', n, ':', ', '.join(r) or m); manque += not r
print(f'{len(L) + len(M) - manque} sur {len(L) + len(M)} trouves')
