#!/bin/bash
# Signe tout le systeme avec des cles privees propres a cette image. BlissOS est signe avec les cles d'essai d'AOSP, que tout le monde possede : une application malveillante signee avec elles aurait les droits du systeme.
# Une cle neuve remplace chaque cle d'essai. Les cles vivent en memoire, ne sont jamais ecrites sur un disque ni affichees, et sont detruites a la fin : personne, pas meme HALK, ne pourra signer une application comme le systeme.
# Une nouvelle version de HALK remplace l'image entiere ; elle a donc ses propres cles.
set -euo pipefail; set +x; cd "$(dirname "$0")/.."; A=${1:-arbre}; R=$PWD/rapport; mkdir -p "$R"; S=${ANDROID_HOME:-/usr/local/lib/android/sdk}; B=$(ls -d "$S"/build-tools/3*/ | sort -V | tail -1); umask 077
K=$(mktemp -d /dev/shm/halk.XXXXXX); W=$(mktemp -d); detruit(){ find "${K:?}" -type f -exec shred -u {} +; rmdir "${K:?}"; }; trap detruit EXIT
L=$A/system/etc/security/halk-signatures.txt; T=$W/anciennes # avec les cles d'une fabrication precedente, quand une image d'essai part d'une autre
cat > "$T" <<'C'
c8a2e9bccf597c2fb6dc66bee293fc13f2fc47ec77bc6b2b0d52c11f51192ab8 platform
a40da80a59d170caa950cf15c18c454d47a39b26989d8b640ecd745ba71bf5dc testkey
465983f7791f2abeb43ea2cbdc7f21a8260b72bc08a55c839fc1a43bc741a81e media
28bbfe4a7b97e74681dc55c2fbb6ccb8d6c74963733f6af6ae74d8c3a6e879fd shared
e1dbadce60dc080d15b58a014b0dcf9400e24de23fa00b287a5a982bfebda2ee networkstack
c97c5176edc415d188eb1f33246e956920f399857ec9112a7c1e9dd9c0793637 connectivity
936ef217719fcd1c387ae1f67addfdc53119c6097faec6867bfcbec14a2578de osulogin
6ef8a09a1c719adcc9be004ee627a4b37cc7955f2f6e64e6b07d068f7798d384 wifi
C
if sudo test -f "$L"; then sudo cat "$L" >> "$T"; fi
for r in $(awk '{print $2}' "$T" | sort -u); do openssl req -x509 -newkey rsa:3072 -sha256 -days 18250 -nodes -subj "/O=HALK/CN=HALK $r" -keyout "$K/$r.pem" -out "$K/$r.crt" 2>/dev/null; openssl pkcs8 -topk8 -nocrypt -outform DER -in "$K/$r.pem" -out "$K/$r.pk8"; echo "$(openssl x509 -in "$K/$r.crt" -outform DER | sha256sum | cut -d' ' -f1) $r"; done > "$W/nouvelles"
sudo find "$A" -name '*.apk' -type f | sort > "$W/liste"
cat > "$W/un.sh" <<'U'
#!/bin/bash
# signe une application ; ecrit « role chemin »
set -uo pipefail; a=$1; D=$(mktemp -d "$W/a.XXXXXX"); lit(){ "$B/apksigner" verify --print-certs --min-sdk-version 32 "$1" 2>/dev/null | grep -oE 'certificate SHA-256 digest: [0-9a-f]+' | head -1 | awk '{print $NF}'; }
sudo cat "$a" > "$D/o"; h=$(lit "$D/o"); [ -n "$h" ] || h=$(awk -v a="$a" '$1==a{print $2}' corriges.txt); r=$(awk -v h="$h" 'h!="" && $1==h{print $2; exit}' "$T"); [ -n "$r" ] || { : > "$D/o"; echo "garde $a ${h:-ancienne-signature}"; exit 0; }
"$B/zipalign" -f -p 4 "$D/o" "$D/z" && "$B/apksigner" sign --key "$K/$r.pk8" --cert "$K/$r.crt" --min-sdk-version 32 --v1-signing-enabled false --v2-signing-enabled true --v3-signing-enabled true --v4-signing-enabled false --out "$D/s" "$D/z" && [ "$(lit "$D/s")" = "$(awk -v r="$r" '$2==r{print $1}' "$W/nouvelles")" ] && sudo install -o 0 -g 0 -m 644 "$D/s" "$a" && echo "$r $a" || echo "ECHEC $a"
: > "$D/o"; : > "$D/z"; : > "$D/s"
U
export A B K W T; xargs -P 4 -I{} bash "$W/un.sh" {} < "$W/liste" | sort > "$W/fait"
cut -d' ' -f1 "$W/fait" | sort | uniq -c; if grep '^ECHEC' "$W/fait"; then exit 1; fi; grep '^garde' "$W/fait"; [ "$(wc -l < "$W/fait")" = "$(wc -l < "$W/liste")" ]; grep -q '^platform .*framework-res.apk' "$W/fait"; grep -q '^platform .*HalkShell.apk' "$W/fait"; for n in Settings DocumentsUI Gallery2 Launcher3QuickStep; do grep -qE "^(platform|testkey) .*/$n.apk" "$W/fait" || { echo "non signe : $n"; exit 1; }; done
# les domaines SELinux des applications du systeme dependent de leur signature
for f in $(sudo find "$A/system" -name '*mac_permissions.xml'); do sudo python3 - "$f" "$K" <<'P'
import re, subprocess, sys
f, K = sys.argv[1:]; s = open(f).read(); n = 0; role = {'platform': 'platform', 'media': 'media', 'network_stack': 'networkstack'}
def der(r): return subprocess.run(['openssl', 'x509', '-in', f'{K}/{r}.crt', '-outform', 'DER'], capture_output=True, check=True).stdout.hex()
def remplace(m):
    global n; n += 1; return re.sub(r'signature="[0-9a-fA-F]+"', f'signature="{der(role[re.search(chr(60) + "seinfo value=.([a-z_]+)", m[0])[1]])}"', m[0])
s = re.sub(r'<signer signature="[0-9a-fA-F]+".*?</signer>', remplace, s, flags=re.S); open(f, 'w').write(s); print(f, ':', n, 'signature(s) remplacee(s)')
P
done
# mises a jour d'Android : plus aucune cle connue n'est acceptee
python3 -c "import sys, zipfile; zipfile.ZipFile(sys.argv[1], 'w').write(sys.argv[2], 'halk.x509.pem')" "$W/otacerts.zip" "$K/testkey.crt"; sudo install -o 0 -g 0 -m 644 "$W/otacerts.zip" "$A/system/etc/security/otacerts.zip"
sudo install -o 0 -g 0 -m 644 "$W/nouvelles" "$L"; install -m 644 "$W/nouvelles" "$R/signatures.txt"; echo "SYSTEME SIGNE AVEC DES CLES PRIVEES, DETRUITES"
