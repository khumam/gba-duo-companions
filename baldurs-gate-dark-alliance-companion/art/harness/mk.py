import json,re,sys
a=json.load(open('stats_cha8.json')); b=json.load(open('stats.json')); n=lambda s:int(s.replace(',','').replace('?','1'))
bad=[(w,a[w][1][0],b[w][1][0]) for w in b if n(b[w][1][0])//3!=n(a[w][1][0]) or a[w][0]!=b[w][0] or a[w][1][1]!=b[w][1][1]]
print('mismatch',len(bad),bad[:8],'max raw',max(n(v[1][0]) for v in b.values()))
assert not bad
P=sys.argv[1]+'/main.lua'; m=open(P).read()
i=m.index('-- item word -> damage or armor'); j=m.index('\n}\n',i)+3
rows=['[%s]={"%s",%d,"%s"},'%(w,v[0][0] if v[0] else '',n(v[1][0]),v[1][1]) for w,v in sorted(b.items(),key=lambda x:int(x[0]))]
t=("-- item word -> damage or armor, raw value (3 x price), weight: the game's own list read at Charisma 53,\n"
   "-- where it shows the raw value (art/harness/stats.py)\nlocal STATS = {\n"+'\n'.join(' '.join(rows[k:k+4]) for k in range(0,len(rows),4))+'\n}\n')
m=m[:i]+t+m[j:]
s0=m.index("-- the game's list adds 5%"); s1=m.index('local function worth')
m=m[:s0]+'''-- the game's own sum: raw value x (100 + 5 per point of Charisma over 13) / 300
local function priceOf(it, h) return it.stats[2] * (100 + 5 * math.max(0, h.cha - 13)) // 300 end
'''+m[s1:]
open(P,'w').write(m)
N=sys.argv[1]+'/NOTES.md'; s=open(N).read()
i=s.index('- Shown price ='); j=s.index('- Feat points to spend')
s=s[:i]+'''- Shown price = raw x (100 + 5 x max(0, CHA - 13)) // 300 (code at 0x6854F0). STATS holds the raw value, read at
  CHA 53 where the list shows it unchanged; raw // 3 equals the price read at CHA 8 for all 497.
'''+s[j:]
open(N,'w').write(s)
