import json,csv,collections,pathlib
root=pathlib.Path(__file__).parent
registry=json.load(open(root.parent/'registry-audit/registry-composition.json'))['entries']
# Preserve proven baseline runtime route evidence when it exists; this is NOT a fresh R4 runtime graph.
raw_relation=collections.defaultdict(list); byclass=collections.defaultdict(list)
for e in registry:
 byclass[(e['file'],e['name'])].append(e)
 for r in e['sdkPrimitiveCandidates']:raw_relation[(r['path'],r['line'],r['primitive'])].append(e)
pathlabels={'timeline':'Записи','planning':'Планы','calendar':'Календарь','notes':'Заметки','lists':'Списки','profile':'Профиль / настройки','settings':'Настройки','paths':'Пути','stats':'Статистика','auth':'Вход / авторизация','viktor':'Виктор','voice':'Голос','wear':'Wear','dev':'Админ / каталог'}
base=json.load(open(root/'baseline-ownership.json'));r4=json.load(open(root/'r4-ownership.json'))
baseast=json.load(open(root/'baseline-controls.json'))['rows'];raw_matches=sum(bool(raw_relation.get((r['file'],r['line'],r['name']))) for r in baseast)
print('registry exact AST matched',raw_matches,'registry sites',sum(len(e['sdkPrimitiveCandidates']) for e in registry))
def key(r):return (r['file'],r['owner'],r['name'],r['form'],r['namedConstructor'],r['excerpt'])
base_sign=collections.defaultdict(list)
for r in base['rows']: base_sign[key(r)].append(r)

def decorate(r,version):
 f=r['file'];klass=r['owner'].split('.')[0];name=r['name']
 exact=raw_relation.get((f,r['line'],name),[]) if version=='baseline' else [e for b in base_sign[key(r)] for e in raw_relation.get((b['file'],b['line'],b['name']),[])]
 owners=exact or byclass.get((f,klass),[])
 routes=sorted({x for e in owners for x in e['routes']})
 if routes:
  mode='resolved registry baseline route + exact AST call' if exact else 'resolved registry baseline owner class; not per-occurrence reachability'
  if version=='r4':mode+='; R4 source match, not re-resolved runtime'
  return {**r,'screens':routes,'screenEvidence':mode,'registryOwners':sorted({e['name'] for e in owners})}
 parts=f.split('/');domain=parts[2] if len(parts)>2 and parts[1]=='features' else ''
 screen=pathlabels.get(domain)
 if domain=='shared':screen='Общие редакторы / записи и планы (context path)'
 if parts[1]=='app':screen='Оболочка приложения'
 if parts[1]=='shared':screen='Общее представление (shared path)'
 if parts[1]=='core':screen='Общие компоненты (core path)'
 if f=='lib/main.dart':screen='Запуск / вход'
 return {**r,'screens':[screen] if screen else [],'screenEvidence':'owning source path only; no route proof','registryOwners':sorted({e['name'] for e in owners})}
for version,data in [('baseline',base),('r4',r4)]:
 data['rows']=[decorate(r,version) for r in data['rows']];data['screenEvidenceCounts']=dict(collections.Counter(r['screenEvidence'] for r in data['rows']));(root/f'{version}-ownership.json').write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n');
 with open(root/f'{version}-ownership.csv','w') as f:
  cols=['file','line','column','owner','layer','name','form','namedConstructor','semanticFamily','coverage','policy','roleOwner','ownerEvidence','screens','screenEvidence','registryOwners','bindingEvidence','visualArgs','excerpt'];w=csv.DictWriter(f,cols,extrasaction='ignore');w.writeheader();w.writerows(data['rows'])
 print(version,data['screenEvidenceCounts'])
