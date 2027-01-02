from pathlib import Path
import json,re,collections,hashlib
root=Path('/workspace/scratch/95ef00e2bb28/lifeos-ds-r4-workspace')
out=Path(__file__).parent
idx=json.loads((root/'build/web/assets/component_library_index.json').read_text())
main=(root/'lib/component_library_main.dart').read_text()
start=main.index(' Widget demo(BuildContext ctx)')
demo=main[start:main.index(' @override Widget build(BuildContext ctx)', start)]
casepat=re.compile(r"case '([^']+)':")
matches=list(casepat.finditer(demo))
cases={}
for i,m in enumerate(matches):
 end=matches[i+1].start() if i+1<len(matches) else demo.index("default:return",m.end())
 chunk=demo[m.end():end].strip()
 if not chunk: # intentional fallthrough alias
  j=i+1
  while j<len(matches):
   e=matches[j+1].start() if j+1<len(matches) else demo.index("default:return",matches[j].end())
   chunk=demo[matches[j].end():e].strip()
   if chunk:break
   j+=1
 cases[m.group(1)]=dict(code=chunk,line=main[:start+m.start()].count('\n')+1)
# Dart lexical top-level scanner, preserving nested strings/comment boundaries:
def skip(s,i):
 if s.startswith('//',i): return s.find('\n',i) if '\n' in s[i:] else len(s)
 if s.startswith('/*',i):
  d=1;j=i+2
  while j<len(s) and d:
   if s.startswith('/*',j):d+=1;j+=2
   elif s.startswith('*/',j):d-=1;j+=2
   else:j+=1
  return j
 if s[i] not in "'\"":return None
 q=s[i]*3 if s.startswith(s[i]*3,i) else s[i]
 j=i+len(q)
 while j<len(s):
  if s[j]=='\\':j+=2;continue
  # Dart string interpolation can contain another string and arbitrary syntax.
  if s.startswith('${',j):
   try:j=balanced(s,j+1,'{','}')+1;continue
   except: pass
  if s.startswith(q,j):return j+len(q)
  j+=1
 return len(s)
def balanced(s,i,opening='(',closing=')'):
 d=1;j=i+1
 while j<len(s):
  k=skip(s,j)
  if k is not None:j=k;continue
  if s[j]==opening:d+=1
  elif s[j]==closing:
   d-=1
   if d==0:return j
  j+=1
 raise ValueError(f'Unbalanced {opening} at {i}')
def clean(s):
 s=re.sub(r'/\*.*?\*/',' ',s,flags=re.S)
 s=re.sub(r'//[^\n]*',' ',s)
 return s.strip()
def params(sig):
 # collect constructor field names directly, plain named args from public function/factory
 if re.search(r'\b(?:this|super)\.',sig):
  return list(dict.fromkeys(re.findall(r'\b(?:this|super)\.(\w+)',clean(sig))))
 # function declarations: named params in top-level braces; context omitted from UI API
 a=sig.find('{')
 if a<0:return []
 b=balanced(sig,a,'{','}')
 q=sig[a+1:b]
 # split at comma outside generics/parentheses/brackets/braces
 ss=split(q)
 names=[]
 for piece in ss:
  piece=clean(piece)
  piece=piece.split('=')[0].strip()
  m=re.search(r'(\w+)\s*$',piece)
  if m:names.append(m.group(1))
 return names
def split(s):
 out=[];stack=[];begin=0;i=0; pairs={')':'(',']':'[','}':'{','>':'<'}
 while i<len(s):
  j=skip(s,i)
  if j is not None:i=j;continue
  c=s[i]
  if c in '([{':stack.append(c)
  # Dart generics only needed to keep declaration commas; '<' can also mean compare
  elif c=='<' and (i+1<len(s) and s[i+1].isalpha()) and re.search(r'[\w?]\s*$',s[:i]):stack.append(c)
  elif c in ')]}>' and stack and stack[-1]==pairs[c]:stack.pop()
  elif c==',' and not stack:out.append(s[begin:i].strip());begin=i+1
  i+=1
 out.append(s[begin:].strip());return out
def actual_signature(e):
 name=e['name'];path=root/e['file']
 if not path.exists():return None
 src=path.read_text()
 if name.startswith('show'):
  # exact function declaration precedes actual first invocation
  pat=re.compile(r'\bFuture[^\n;{]+?\b'+re.escape(name)+r'\s*\(')
 elif name.startswith('AppHeader') and name in ('AppHeaderPage','AppHeaderSection','AppHeaderEditor','AppHeaderSheet'):
  method={'AppHeaderPage':'page','AppHeaderSection':'section','AppHeaderEditor':'editor','AppHeaderSheet':'sheet'}[name]
  pat=re.compile(r'\bfactory\s+AppHeader\.'+method+r'\s*\(')
 else:
  pat=re.compile(r'\b(?:const\s+)?'+re.escape(name)+r'\s*\(')
 # prefer constructor occurrence inside declaration by searching after class line
 classDecl=re.search(r'\bclass\s+'+re.escape(name)+r'\b',src)
 m=pat.search(src,classDecl.end() if classDecl and not name.startswith('show') and name not in ('AppHeaderPage','AppHeaderSection','AppHeaderEditor','AppHeaderSheet') else 0)
 if not m:return None
 a=m.end()-1
 try: b=balanced(src,a)
 except:return None
 sig=src[m.start():b+1]
 return dict(signature=clean(sig),params=params(sig),line=src[:m.start()].count('\n')+1)
def case_args(e):
 n=e['name'];c=cases.get(n)
 if not c:return {}
 target={'AppHeaderSection':'AppHeader.section','AppHeaderPage':'AppHeader.page','AppHeaderEditor':'AppHeader.editor','AppHeaderSheet':'AppHeader.sheet'}.get(n,n)
 s=c['code']
 m=re.search(r'\b'+re.escape(target)+r'\s*\(',s)
 if not m:return {'notDirect':True}
 try:b=balanced(s,m.end()-1)
 except:return {'parseError':True}
 args={}
 for a in split(s[m.end():b]):
  mm=re.match(r'(\w+)\s*:\s*(.*)',a,re.S)
  if mm:args[mm.group(1)]=re.sub(r'\s+',' ',mm.group(2)).strip()
 return args
current={'live-app','conditional-app','local-role-used'}
groups=collections.defaultdict(list)
for e in idx:
 if e['visualReference'] and e.get('baselineUsage',{}).get('classification') in current:
  groups[e['designFamily']].append(e)
pref={'icon':'CategorySvgIcon','icon-button':'AppIconButton','button':'AppButton','input':'AppTextField','checkbox':'PlanCardCheckbox','tab':'AppTextModeTab','badge':'CategoryChip','plan-card':'PlanCard','navigation-item':'AppSettingsNavigationRow','switch-row':'AppSettingsControlRow','header':'AppHeaderPage','neutral-card':'AppSettingsGridCard','section-card':'AppSettingsNavigationGroup'}
result={}
for key,es in groups.items():
 live=[e for e in es if e['live'] and e['name'] in cases]
 representative=next((e for e in live if e['name']==pref.get(key)),live[0] if live else es[0])
 rows=[]
 for e in es:
  bu=e['baselineUsage'];p=bu.get('proof') or {}
  row={'name':e['name'],'source':e['file'],'declLine':e['line'],'usage':bu.get('classification'),'routes':bu.get('routes',[]),'proof':p,'actualCase':cases.get(e['name']),'metadataLive':e['live'],'constructor':actual_signature(e),'caseArgs':case_args(e)}
  if row['constructor']:
   public=set(row['constructor']['params'])-{'key','context'}
   passed=set(row['caseArgs'])
   row['unpassedParams']=sorted(public-passed)
  rows.append(row)
 result[key]={'title':es[0]['familyTitle'],'level':es[0]['designLevel'],'representative':representative['name'],'rows':rows}
(out/'family-matrix.json').write_text(json.dumps(result,ensure_ascii=False,indent=2))
summary=dict(datasetSHA256=hashlib.sha256((root/'build/web/assets/component_library_index.json').read_bytes()).hexdigest(),sourceSHA256=hashlib.sha256((root/'lib/component_library_main.dart').read_bytes()).hexdigest(),families=len(result),classes=sum(len(x['rows']) for x in result.values()),liveCases=sum(r['actualCase'] is not None for x in result.values() for r in x['rows']),completeCaseFamilies=sum(all(r['actualCase'] is not None for r in x['rows']) for x in result.values()),noCaseFamilies=[k for k,x in result.items() if not any(r['actualCase'] is not None for r in x['rows'])])
print(json.dumps(summary,ensure_ascii=False,indent=2))
for k,x in result.items():
 for r in x['rows']:
  if r['actualCase'] and (not r['constructor'] or 'notDirect' in r['caseArgs'] or 'parseError' in r['caseArgs']): print('validate',k,r['name'],r['constructor'],r['caseArgs'])
