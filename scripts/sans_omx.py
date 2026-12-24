# Retire la declaration du service OMX des manifestes VINTF
import re,sys,pathlib
for f in pathlib.Path(sys.argv[1]).rglob('*.xml'):
    t=f.read_text(); n=re.sub(r'<hal\b[^>]*>(?:(?!</hal>).)*?<name>android\.hardware\.media\.omx</name>.*?</hal>\s*','',t,flags=re.S)
    if n!=t: f.write_text(n); print('OMX retire de',f)
