import subprocess as sp,ctypes as ct,time,sys
lib=ct.CDLL('/usr/lib/libSystem.B.dylib')
timebase=(ct.c_uint32*2)()
lib.mach_timebase_info(ct.byref(timebase))
def usage(pid):
 buf=(ct.c_uint64*64)()
 if lib.proc_pid_rusage(pid,0,ct.byref(buf)):raise RuntimeError(pid)
 return buf[9]/1048576,(buf[2]+buf[3])*timebase[0]/timebase[1]/1e9
for mode in sys.argv[1:] or ['blood','webkit']:
 start=time.monotonic()
 with sp.Popen(['./BarcLab',mode,'bench'],stdout=sp.PIPE,text=True) as p:
  for line in p.stdout:
   if not line.startswith('READY'):continue
   _,n,*ids=line.split()
   pages=set(map(int,ids[0].split(','))) if ids else set()
   tree={p.pid}
   rows=[list(map(int,l.split())) for l in sp.check_output(['ps','-axo','pid=,ppid='],text=True).splitlines()]
   for i in range(6):tree.update(a for a,b in rows if b in tree)
   print(mode,n,len(tree|pages),round(sum(usage(i)[0] for i in tree|pages),1),round(sum(usage(i)[1] for i in tree|pages),2),round(time.monotonic()-start,2),flush=True)
   if n=="50":
    time.sleep(10)
    print(mode,"settled",len(tree|pages),round(sum(usage(i)[0] for i in tree|pages),1),round(sum(usage(i)[1] for i in tree|pages),2),round(time.monotonic()-start,2),flush=True)
  if p.wait(): print('failed',p.returncode)
