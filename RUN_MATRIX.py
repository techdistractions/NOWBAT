import sys, subprocess, zipfile, json, tempfile, shutil
from pathlib import Path
root=Path(__file__).resolve().parent
nbroot=Path(sys.argv[1]).resolve()
lanes=sys.argv[2:] or ['WIN1','WIN2','WIN3C','WIN3S']
assert all(l in ('WIN1','WIN2','WIN3C','WIN3S') for l in lanes)
output=nbroot/'OUTPUT.ZIP'; results=[]
with tempfile.TemporaryDirectory() as td:
    temp=Path(td)
    jobs=[(lane,case) for lane in lanes for case in (2,3)]
    for lane,case in jobs:
        candidate=root/'DIST'/('WIN300' if lane=='WIN3S' else 'WIN101')/'NOWBAT.EXE'
        output.unlink(missing_ok=True)
        rc=subprocess.call([sys.executable,str(nbroot/'NOWN16/TESTS/REAL32/LOADPROBE.py'),'--lane',lane,'--case',str(case),'--nowbat',str(candidate)],cwd=nbroot)
        row={'lane':lane,'case':case,'exit_code':rc,'archive':output.is_file()}; results.append(row)
        if output.is_file(): shutil.move(str(output),str(temp/(lane+str(case)+'.zip')))
    with zipfile.ZipFile(output,'w',zipfile.ZIP_DEFLATED) as z:
        z.writestr('MATRIX.JSON',json.dumps(results,indent=2))
        for lane,case in jobs:
            p=temp/(lane+str(case)+'.zip')
            if p.is_file():
                with zipfile.ZipFile(p) as src:
                    for n in src.namelist(): z.writestr(lane+'/CASE'+str(case)+'/'+n,src.read(n))
        for n in ('LOADER_BUILD.LOG','SRC/WAS.ASM','SRC/WASUI.ASM','HOST/packdist.py','LOADPROBE.py','RUN_MATRIX.py'):
            z.write(root/n,'NOWBAT/'+n)
    with zipfile.ZipFile(output) as z: assert z.testzip() is None
print('Evidence:',output)
raise SystemExit(int(any(r['exit_code'] or not r['archive'] for r in results)))
