"""Independent Watcom Win16 loader probe; no production compiler rebuild."""
import argparse, datetime, json, os, re, shutil, subprocess, traceback, zipfile
from pathlib import Path
import WIN3PROBE as p
m,b,c=p.m,p.b,p.c

def build(root,watcom,lane):
    watcom=Path(watcom).resolve(); exe=watcom/'binnt/wcl.exe'
    if not exe.is_file(): raise FileNotFoundError(exe)
    env=os.environ.copy(); env.update(WATCOM=str(watcom),INCLUDE=str(watcom/'h')+';'+str(watcom/'h/win'),PATH=str(exe.parent)+';'+env.get('PATH',''))
    out=root/'BUILD'; out.mkdir(); src=Path(__file__).with_suffix('')
    if lane in ('WIN1','WIN2'):
        tools=watcom.parent
        with (out/'BUILD.LOG').open('wb') as log:
            for name in ('PARENT','WORKER'):
                for ext in ('.ASM','.RSP'):
                    shutil.copy2(src/(name+ext),out/(name+ext))
                subprocess.run([str(tools/'JWASM.EXE'),'-q','-omf','-Fo'+name+'.OBJ',name+'.ASM'],cwd=out,stdout=log,stderr=subprocess.STDOUT,check=True)
                subprocess.run([str(tools/'NBJWLINK.EXE'),'@'+name+'.RSP'],cwd=out,stdout=log,stderr=subprocess.STDOUT,check=True)
                m.header(out/(name+'.EXE'))
        return out
    with (out/'BUILD.LOG').open('wb') as log:
        for name in ('PARENT','WORKER'):
            shutil.copy2(src/(name+'.C'),out/(name+'.C'))
            subprocess.run([str(exe),'-0','-ms','-bt=windows','-l=windows','-fe='+name+'.EXE',name+'.C'],cwd=out,env=env,stdout=log,stderr=subprocess.STDOUT,check=True)
            m.header(out/(name+'.EXE'))
    return out

def script(icon):
    return '\r\n'.join(['SHOWICON='+icon,r'CHDIR "C:\WORK"',r'LOGFILE "C:\WORK\NATIVE.LOG"','LOG "COMPILE_START"','LOGCLOSE',r'SHELLWAIT "C:\WORK\PARENT.EXE"','IF %RESULT% NE 0 THEN GOTO FAILED',r'LOGFILE "C:\WORK\NATIVE.LOG"','LOG "SCRIPT_COMPLETE"','LOGCLOSE','GOTO EXITWIN',':FAILED',r'LOGFILE "C:\WORK\NATIVE.LOG"','LOG "SCRIPT_FAIL"','LOGCLOSE',':EXITWIN',r'LOGFILE "C:\WORK\EXIT.LOG"','LOG "SHUTDOWN_REQUESTED"','LOGCLOSE','SHUTDOWN',''])

def run(args):
    root=b.ROOT/'_LOCAL/LOADPROBE'/datetime.datetime.now().strftime('%Y%m%d_%H%M%S_%f'); root.mkdir(parents=True)
    result={'cases':[],'scope':'independent native loader diagnostic'}
    try:
        out=build(root,args.watcom,args.lane); result['headers']={n:m.header(out/(n+'.EXE')) for n in ('PARENT','WORKER')}
        cfg=b.settings(); lane='WIN3C' if args.lane.startswith('WIN3') else args.lane; fixture,db,nb=c.lane_paths(cfg,lane); nb=Path(nb).with_name('NOWBAT1.EXE')
        result['lane']=args.lane
        if args.nowbat: nb=Path(args.nowbat).resolve()
        if not nb.is_file(): raise FileNotFoundError(nb)
        if args.nowbat:
            candidate=out/('NOWBAT3.EXE' if args.lane=='WIN3S' else 'NOWBAT1.EXE'); shutil.copy2(nb,candidate); nb=candidate
        result['nowbat_sha256']=__import__('hashlib').sha256(nb.read_bytes()).hexdigest()
        for i,method in enumerate(('DIRECT','ICON','HEADLESS'),1):
            if args.case and i!=args.case: continue
            row={'case':i,'method':method,'status':'FAIL'}; result['cases'].append(row); guest=root/str(i)
            try:
                work=c.stage_lane(guest,fixture,nb,b.NOWN/'DIST'/('WIN3' if lane=='WIN3C' else 'WIN1'),'', 'WIN300' if lane=='WIN3C' else 'WIN101',lane)
                for f in work.rglob('*'):
                    if f.is_file(): f.unlink()
                for name in ('PARENT','WORKER'):
                    dest=work/(name+'.EXE'); shutil.copy2(out/(name+'.EXE'),dest)
                row['probe_headers']={n:m.header(work/(n+'.EXE')) for n in ('PARENT','WORKER')}
                conf=guest/'SINGLE.CONF'
                if lane=='WIN3C':
                    text=p.config_for(conf.read_text('ascii'),'REAL8086','NOWBAT',3000)
                    if args.lane=='WIN3S': text=text.replace('cputype=8086','cputype=386').replace(r'WIN /R C:\TOOLS\NOWBAT1.EXE',r'WIN /S C:\TOOLS\NOWBAT3.EXE')
                else:
                    text=c.configure_lane(conf.read_text('ascii'),lane)
                    text=re.sub(r'(?im)^cputype\s*=.*$', 'cputype=8086',text)
                if i!=1:
                    expected='NOWBAT3.EXE' if args.lane=='WIN3S' else 'NOWBAT1.EXE'
                    if expected not in text or (args.lane=='WIN3S' and 'WIN /S ' not in text): raise ValueError('Unexpected startup command')
                if i==1:
                    text=re.sub(r'(?im)^(DX-CAPTURE /V .*?)(?:C:\\TOOLS\\NOWBAT[13]\.EXE)(?:[^\r\n]*)$',lambda match:match.group(1)+r'C:\WORK\PARENT.EXE',text)
                    if not re.search(r'(?im)^DX-CAPTURE /V .*C:\\WORK\\PARENT\.EXE$',text): raise ValueError('Direct startup command not installed')
                else:
                    (work/'TEST.WAS').write_bytes(script('YES' if i==2 else 'NO').encode('ascii'))
                    for alias in (guest/'WAS.WAS',work/'WAS.WAS'): shutil.copy2(work/'TEST.WAS',alias)
                    shutil.copy2(nb,guest/'TOOLS'/nb.name)
                conf.write_text(text,'ascii'); print('CASE',i,method,flush=True)
                row['execution']=m.direct_launch(guest,db,20,True)
                parent=b.text(work/'PARENT.LOG'); worker=b.text(work/'WORKER.LOG'); row.update(parent=parent,worker=worker)
                row['checks']={'parent_pass':'PARENT_PASS' in parent,'two_workers':worker.count('WORKER_START')==2 and worker.count('WORKER_EXIT')==2,'two_unloads':all(x in parent for x in ('UNLOAD1','UNLOAD2'))}
                if i!=1:
                    row['checks'].update(script_complete='SCRIPT_COMPLETE' in b.text(work/'NATIVE.LOG'), shutdown_requested='SHUTDOWN_REQUESTED' in b.text(work/'EXIT.LOG'), windows_return=(work/'RETURN.OK').is_file(), no_watchdog=not row['execution'].get('host_killed',True), exit_zero=row['execution'].get('exit_code')==0, avi=any(f.stat().st_size>0 for f in guest.rglob('*.avi')))
                row['status']='PASS' if all(row['checks'].values()) else 'FAIL'; print(row['status'],flush=True)
            except Exception: row['error']=traceback.format_exc(); print(row['error'])
    except Exception: result['error']=traceback.format_exc(); print(result['error'])
    finally:
        tmp=b.ROOT/'OUTPUT.NEW'
        with zipfile.ZipFile(tmp,'w',zipfile.ZIP_DEFLATED) as z:
            z.writestr('LOADPROBE/RESULT.JSON',json.dumps(result,indent=2))
            for f in root.rglob('*'):
                if f.is_file() and (any(x in f.relative_to(root).parts for x in ('BUILD','WORK','capture')) or f.name in ('DOSBOX.LOG','SINGLE.CONF','SWWAIT.DAT')): z.write(f,'LOADPROBE/'+f.relative_to(root).as_posix())
        with zipfile.ZipFile(tmp) as z:
            if z.testzip(): raise RuntimeError('Evidence CRC failure')
        tmp.replace(b.ROOT/'OUTPUT.ZIP'); print('Evidence:',b.ROOT/'OUTPUT.ZIP')
    return 2 if result.get('error') or any(r['status']!='PASS' for r in result['cases']) else 0
if __name__=='__main__':
    a=argparse.ArgumentParser(); a.add_argument('--nowbat'); a.add_argument('--lane',choices=('WIN1','WIN2','WIN3C','WIN3S'),default='WIN3C'); a.add_argument('--case',type=int,choices=(1,2,3)); a.add_argument('--watcom',default=r'C:\Retro\Dosbox-X\CDrive\TOOLS\Owatcom'); raise SystemExit(run(a.parse_args()))
