#include <windows.h>
#include <string.h>
static void mark(const char *s) {
 HFILE f=_lopen("C:\\WORK\\WORKER.LOG",OF_WRITE);
 if(f==HFILE_ERROR) f=_lcreat("C:\\WORK\\WORKER.LOG",0);
 if(f!=HFILE_ERROR) { _llseek(f,0,2); _lwrite(f,s,strlen(s)); _lclose(f); }
}
int PASCAL WinMain(HINSTANCE h,HINSTANCE prev,LPSTR cmd,int n) {
 mark("WORKER_START\r\n"); mark("WORKER_EXIT\r\n"); return 0;
}
