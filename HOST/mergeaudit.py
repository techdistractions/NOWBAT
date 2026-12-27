from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
old=Path('_LOCAL/NOWBAT1_AUDIT.ZIP')
new=Path('OUTPUT.ZIP')
tmp=Path('_LOCAL/COMBINED.ZIP')
with ZipFile(tmp,'w',ZIP_DEFLATED) as dst:
    for prefix,src in [('NOWBAT1',old),('NOWBAT3',new)]:
        with ZipFile(src) as z:
            for item in z.infolist():
                dst.writestr(prefix+'/'+item.filename.replace(chr(92),'/'),z.read(item))
with ZipFile(tmp) as z:
    assert z.testzip() is None
tmp.replace(new)
old.unlink()
