"""SNAP regression using existing NOWN16 fixture staging."""
import argparse, struct, sys, datetime, json, shutil, hashlib, re, zipfile, traceback
from pathlib import Path
def check_bmp(path,w,h,depth):
 try:
  d=path.read_bytes()
  magic,size,offset,header,width,height,planes,bpp,compression=struct.unpack_from('<2sI4xIIiiHHI',d)
  stride=((width*depth+31)//32)*4
  return (magic==b'BM' and size==len(d) and header==40 and width>0 and height>0 and (w is None or width==w) and (h is None or height==h) and (planes,bpp,compression)==(1,depth,0) and offset==54+4*(1<<depth) and len(d)==offset+stride*height)
 except (OSError,struct.error): return False

repo=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser()
parser.add_argument("root",nargs="?",default=r"C:\dev\NOWN16-WORK")
parser.add_argument("--lane",choices=("WIN1","WIN2","WIN3C"))
args=parser.parse_args()
nbroot=Path(args.root).resolve()
sys.path.insert(0,str(nbroot/'NOWN16/TESTS/REAL32'))
import WIN3PROBE as p
m,b,c=p.m,p.b,p.c
root=nbroot/'_LOCAL/SNAP64'/datetime.datetime.now().strftime('%Y%m%d_%H%M%S_%f'); root.mkdir(parents=True)
result={'cycles':3000,'watchdog_seconds':30,'cases':[]}
nb=repo/'DIST/WIN101/NOWBAT.EXE'
for lane in ((args.lane,) if args.lane else ('WIN1','WIN2','WIN3C')):
 for name,cmd,depth in [('AUTO1','SNAP',1),('SAFE1','SNAPSAFE',1),('AUTO4','SNAP',4),('SAFE4','SNAPSAFE',4)]:
  row={'lane':lane,'capture':name,'depth':depth,'status':'FAIL'}; result['cases'].append(row); guest=root/lane/name
  try:
   fixture,db,_=c.lane_paths(b.settings(),lane)
   work=c.stage_lane(guest,fixture,nb,b.NOWN/'DIST'/('WIN3' if lane=='WIN3C' else 'WIN1'),'', 'WIN101',lane)
   for f in work.rglob('*'):
    if f.is_file(): f.unlink()
   shutil.copy2(nb,guest/'TOOLS/NOWBAT1.EXE')
   row['sha256']=hashlib.sha256(nb.read_bytes()).hexdigest()
   lines=[r'CHDIR "C:\WORK"',r'LOGFILE "C:\WORK\NATIVE.LOG"','SHOWICON=YES','WAIT 1200',f'LOG "BEFORE_{name}"',f'{cmd} "{name}.BMP" BPP={depth}',f'LOG "AFTER_{name}=%RESULT%"']
   lines += ['LOG "CONTROL_COMPLETE"','SHOWICON=NO','LOG "SHUTDOWN_REQUESTED"','LOGCLOSE','SHUTDOWN','']
   (work/'TEST.WAS').write_bytes('\r\n'.join(lines).encode('ascii'))
   for alias in (guest/'WAS.WAS',work/'WAS.WAS'): shutil.copy2(work/'TEST.WAS',alias)
   conf=guest/'SINGLE.CONF'; text=conf.read_text('ascii')
   text=p.config_for(text,'REAL8086','NOWBAT',3000) if lane=='WIN3C' else c.configure_lane(text,lane)
   text=re.sub(r'(?im)^cycles\s*=.*$','cycles=3000',text); text=re.sub(r'(?im)^cputype\s*=.*$','cputype=8086',text)
   text=text.replace('NOWBAT3.EXE','NOWBAT1.EXE')
   conf.write_text(text,'ascii'); print(lane,flush=True)
   row['execution']=m.direct_launch(guest,db,30,True)
   log=b.text(work/'NATIVE.LOG')
   f=work/(name+'.BMP')
   row['captures']={name:check_bmp(f,None,None,depth) and f'AFTER_{name}=0' in log}
   if row['captures'][name]:
    data=f.read_bytes(); row['dimensions']=struct.unpack_from('<ii',data,18)
   row['checks']={'script':'CONTROL_COMPLETE' in log,'shutdown':'SHUTDOWN_REQUESTED' in log,'captures':all(row['captures'].values()),'return':row['execution'].get('reason')=='DOS_RETURN' and row['execution'].get('exit_code')==0 and not row['execution'].get('host_killed',True),'avi':any(f.stat().st_size>0 for f in guest.rglob('*.avi'))}
   row['status']='VISUAL_REVIEW' if all(row['checks'].values()) else 'FAIL'
  except Exception: row['error']=traceback.format_exc()
  print(row,flush=True)

out=nbroot/'OUTPUT.ZIP'
with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED) as z:
 z.writestr('SNAP64/RESULT.JSON',json.dumps(result,indent=2))
 for f in root.rglob('*'):
  if f.is_file() and (f.suffix.lower() in ('.bmp','.avi','.log','.was','.conf') or f.name in ('RETURN.OK','NOWBAT1.EXE','SWWAIT.DAT')): z.write(f,'SNAP64/'+f.relative_to(root).as_posix())
with zipfile.ZipFile(out) as z: assert z.testzip() is None
print(out)
raise SystemExit(int(any(x['status']=='FAIL' for x in result['cases'])))
