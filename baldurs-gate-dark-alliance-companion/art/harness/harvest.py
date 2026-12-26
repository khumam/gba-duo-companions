# Dumps VRAM / OAM for every item row of the game's bag lists (input of gen_art.py).
# Run from a folder holding bg.gba (the ROM) and copies of the *.steps files next to this script.
import subprocess,sys,os
import pathlib
G=str(pathlib.Path(__file__).resolve().parents[3]/'skills/tools/harness/play.py')
counts={1:15,2:10,3:10,4:10,5:9,6:3,7:8,8:8,9:2,10:6}
def run(tag,cats,tabkeys):
    items=[(c,s) for c in cats for s in range(1,counts[c]+1)]
    slots=items+[items[-1]]
    w=[]
    for i in range(64):
        a=0x030007B0+4*i
        if i>=64-len(slots):
            c,s=slots[i-(64-len(slots))]; v=(((c*100+s)<<5)|(1<<16))
        else: v=0
        w.append('wr:%08X=%08X:4'%(a,v))
    steps=['@key.steps',*w,'wr:030007B0=0:4','st','w100',*tabkeys,'vram:k000']
    for k in range(1,len(slots)): steps+=['d','w12','vram:k%03d'%k]
    subprocess.run(['python3','-I',G,'--harness','/tmp/h/gba-harness','--rom','bg.gba','--out',tag,*steps],stdout=subprocess.DEVNULL,check=True)
    print(tag,len(items))
run('ic_w',[1],[])
run('ic_a',[2,3,4,5,6],['r','w40'])
run('ic_p',[10],['r','w90','r','w90'])
# rings and amulets sit on the potions tab (put a potion in the bag too, or the second 'r' does not land)
run('ic_j',[7,8],['r','w90','r','w90'])
# arrows are on the weapons tab
run('ic_r',[9],[])
