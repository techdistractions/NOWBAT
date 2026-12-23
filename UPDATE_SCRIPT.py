from pathlib import Path
p=Path(__file__).resolve().parent/'SCRIPT.TXT'
b=p.read_bytes(); nl=b'\r\n' if b'\r\n' in b else b'\n'
old=b'This'+nl+b'is not a DOS child exit code. Saving/closing is the child\'s responsibility.'
new=nl.join([b'This is not a DOS child exit code. Saving/closing is the child\'s responsibility.',b'0.0.57 tracks the module name and its prelaunch reference count.',b'USER message retrieval is deferred during SHELLWAIT; cooperative Yield',b'continues. There is no internal timeout. Use a separate witness for',b'application success; avoid concurrent launches with the same module name.'])
if new not in b:
 if b.count(old)!=1: raise SystemExit('SCRIPT.TXT baseline mismatch')
 b=b.replace(old,new); p.write_bytes(b)
