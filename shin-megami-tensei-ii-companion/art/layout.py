import json
from pathlib import Path
def node(kind,cls,*kids,**props):
    obj=dict(type=kind,**props)
    if cls: obj['class']=cls
    if kids: obj['children']=list(kids)
    return obj
def col(cls,*kids,**p): return node('column',cls,*kids,**p)
def row(cls,*kids,**p): return node('row',cls,*kids,**p)
def txt(s,cls='',**p): return node('text',cls,text=s,**p)
def img(key,cls): return node('image',cls,src='$'+key)
def arrow(label,k,more=None):
    return row('arrow',txt(label),onClick={'set':{**(more or {}),k[0]:'{'+k[1]+'}'}})
def stage(page):
    taps=[]
    if page=='battle':
        for i,cmd in enumerate(('fight','talk','escape','auto')):
            taps.append(col('command '+cmd,visibleIf='$commands',onClick={'call':'battleCommand','args':[i]}))
    if page in ('change','comp','battle'):
        for i in range(1,7):
            k='slot%d'%i
            prop=dict(visibleIf='$'+k+'.active',onClick={'navigate':'status','set':{'selected':'{'+k+'.id}'}})
            if page=='change':
                prop=dict(onClick={'set':{'sig':'{signature}','first':'{first%d}'%i,'second':'{second%d}'%i}},classIf={'marked':'$mark%d'%i})
            taps.append(col('tap c%d r%d'%((i-1)%3,(i-1)//3),**prop))
    return col('frame',img('skin','back'),node('list','layers',items='$layers',template=col('layer',img('key','sprite'),bindStyle={'left':'{x}','top':'{y}','width':'{w}','height':'{h}'})),*taps)
def controls(page):
    k,prev,nxt,caption='selected','prev','next','LV{member.lv}  '+page.upper()
    if page=='battle': k,prev,nxt,caption='enemy','earlier','later','{position}  HP {enemyHP}/{enemyMax}  MP {enemyMP}'
    if page in ['item','magic']: k,prev,nxt,caption=page+'Page','before','after',page.upper()+'  {counter}'
    if page=='comp': return row('actions',row('center',txt('ROSTER  {memory}  >'),onClick={'navigate':'roster'}))
    if page=='change': return row('actions',row('center',txt('{prompt}'),onClick={'set':{'first':0,'second':0}}))
    center=[row('center',txt(caption))]
    if page in ('item','magic'):
        t=page.title()+('s' if page=='item' else '')
        center=[row('center',txt('{filter} {counter}','small'),onClick={'set':{'all'+t:'{toggle'+t+'}',k:0}})]
        if page=='magic': center.insert(0,row('caster',img('member.name','compact'),txt('>'),onClick={'set':{'caster':'{next}',k:0}}))
    if page=='battle':
        return row('actions',arrow('< L',(k,prev)),row('center',txt(caption,'small'),visibleIf='$inBattle'),row('center',txt('NO ENCOUNTER'),visibleIf='$quiet'),arrow('R >',(k,nxt)))
    return row('actions',arrow('< L',(k,prev)),*center,arrow('R >',(k,nxt)))
pages={k:col('page',stage(k),controls(k)) for k in ['status','comp','magic','item','equip','change','battle']}
pages['roster']=col('page',node('list','roster',items='$roster',template=row('entry',img('name','compact'),txt('LV{lv}'),txt('{hp}','orange'),onClick={'set':{'selected':'{id}'},'navigate':'status'})),row('actions',row('center',txt('< COMP   {memory}'),onClick={'navigate':'comp'})))
nav=row('nav',*[row('tab',txt(k.upper()),onClick={'navigate':k},classIf={'selected':'$on'+k}) for k in ('comp','magic','item','equip','status','change','battle')])
root=col('root',col('wait',txt('SHIN MEGAMI TENSEI II','orange'),txt('NEW GAME / LOAD'),row('open',txt('OPEN','orange'),onClick={'set':{'openEarly':'1'}}),visibleIf='$waiting'),
    col('ready',node('pages','stage',pages=[dict(name=k,child=v) for k,v in pages.items()]),nav,visibleIf='$ready'))
(Path(__file__).resolve().parents[1]/'layout.json').write_text(json.dumps(root,indent=1)+'\n')
