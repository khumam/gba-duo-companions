E = dict(zip(range(0x00, 0x52), [" ","e","t","a","o","n","s","r","i","h","l",".","d",None,"u","m","g","y","c","w","f","p","!","b",":","k","'",",","v","T","I","S",
 "C","G","W","?","F","L","-","B","P","M","K","H","A","D","E","R","x","O","Y","N","z","j","q","1","V","U","2","X","J","*","\"","0",
 "3","Z","4","5","Q","6","8","7","%","9","+",";","/","0","&","(",")","="]))
def enc(s): 
    inv={v:k for k,v in E.items() if v is not None}
    return bytes(inv[c] for c in s)
def dec(b):
    out=[]
    for x in b:
        if x==0x0D: break
        out.append(E.get(x,'{%02x}'%x) or '{%02x}'%x)
    return ''.join(out)
