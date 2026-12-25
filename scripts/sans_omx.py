# Retire des manifestes VINTF les services absents (OMX, thermique) : Android les attendrait sans fin
import re,sys,pathlib
for f in pathlib.Path(sys.argv[1]).rglob('*.xml'):
    n=t=f.read_text()
    for h in ('media\\.omx','thermal'):
        n=re.sub(r'<hal\b[^>]*>(?:(?!</hal>).)*?<name>android\.hardware\.'+h+r'</name>.*?</hal>\s*','',n,flags=re.S)
    if n!=t: f.write_text(n) if '<hal' in n else f.unlink(); print('declarations retirees de',f)
