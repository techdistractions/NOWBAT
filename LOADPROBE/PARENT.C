#include <windows.h>
#include <string.h>
#include <stddef.h>
/* Experimental Win16 layout: match NOWBAT offsets, retain zero reserved padding. */
#pragma pack(1)
typedef struct { WORD env; LPSTR tail; LPWORD show; DWORD reserved; } PARAMS;
#pragma pack()
typedef char check_size[(sizeof(PARAMS)==14)?1:-1];
typedef char check_tail[(offsetof(PARAMS,tail)==2)?1:-1];
typedef char check_show[(offsetof(PARAMS,show)==6)?1:-1];
typedef char check_reserved[(offsetof(PARAMS,reserved)==10)?1:-1];
static char tail[2]={0,13};
static WORD show[2]={2,0};
static PARAMS params;
static void mark(const char *s) {
 HFILE f=_lopen("C:\\WORK\\PARENT.LOG",OF_WRITE);
 if(f==HFILE_ERROR) f=_lcreat("C:\\WORK\\PARENT.LOG",0);
 if(f!=HFILE_ERROR) { _llseek(f,0,2); _lwrite(f,s,strlen(s)); _lclose(f); }
}
int PASCAL WinMain(HINSTANCE h,HINSTANCE prev,LPSTR cmd,int n) {
 UINT r; unsigned i,j; char buf[80];
 mark("PARENT_START\r\n");
 params.env=0; params.tail=tail; params.show=show; params.reserved=0;
 for(i=1;i<=2;i++) {
  mark(i==1?"LOAD1_ENTER\r\n":"LOAD2_ENTER\r\n");
  r=LoadModule("C:\\WORK\\WORKER.EXE",(LPVOID)&params);
  wsprintf(buf,"LOAD%u_RETURN %u\r\n",i,r); mark(buf);
  if(r<32) {mark("LOAD_ERROR\r\n");return 1;}
  for(j=0;j<2000 && GetModuleHandle("WORKER");j++) Yield();
  if(GetModuleHandle("WORKER")) {mark("UNLOAD_TIMEOUT\r\n");return 2;}
  mark(i==1?"UNLOAD1\r\n":"UNLOAD2\r\n");
 }
 mark("PARENT_PASS\r\n"); return 0;
}
