from pathlib import Path
from http.server import SimpleHTTPRequestHandler,ThreadingHTTPServer
import threading,os,time,re,urllib.parse,sys,json
from playwright.sync_api import sync_playwright
r=Path('/workspace/scratch/95ef00e2bb28/lifeos-ds-r4-workspace');b=r/'build/web';prefix='/Counter/design-ideas/component-library/candidate-r4/'
class Handler(SimpleHTTPRequestHandler):
 def translate_path(self,path):
  path=urllib.parse.unquote(urllib.parse.urlsplit(path).path)
  return str(b/path[len(prefix):]) if path.startswith(prefix) else str(b/'404')
 def log_message(self,*a):pass
s=ThreadingHTTPServer(('127.0.0.1',0),Handler);threading.Thread(target=s.serve_forever,daemon=True).start();local=f'http://127.0.0.1:{s.server_port}'+prefix
u=sys.argv[1] if len(sys.argv)>1 else local;base=u.split('?')[0];live=u!=local
proxy=None
if live:
 pr=urllib.parse.urlsplit(os.environ['https_proxy']);proxy={'server':pr.scheme+'://'+pr.netloc}
with sync_playwright() as pw:
 br=pw.chromium.launch(executable_path='/tmp/chromium',args=['--no-sandbox','--disable-dev-shm-usage'],**({'proxy':proxy,'env':{**os.environ,'HOME':'/tmp/lifeos-settings-ds-v1/probe-home'}} if proxy else {}))
 for w,h in [(390,844),(1440,900)]:
  c=br.new_context(viewport={'width':w,'height':h},has_touch=w<500,is_mobile=w<500);p=c.new_page();req=[];errors=[];p.on('request',lambda q:req.append(q.url));p.on('response',lambda r:errors.append(str(r.status)+' '+r.url) if r.status>=400 else None);p.on('pageerror',lambda e:errors.append(str(e)));p.add_init_script("window.__storage=[];window.__idb=[];for(const k of ['getItem','setItem','removeItem','clear']){let old=Storage.prototype[k];Storage.prototype[k]=function(...args){window.__storage.push([k,String(args[0]??'')]);return old.apply(this,args)}}for(const k of ['open','deleteDatabase']){let old=IDBFactory.prototype[k];IDBFactory.prototype[k]=function(...args){window.__idb.push([k,String(args[0]??'')]);return old.apply(this,args)}}");c.route('**/*',lambda route:route.continue_() if route.request.url.startswith(base) else route.abort())
  def sem():p.evaluate("document.querySelector('flt-semantics-placeholder')?.click()");p.wait_for_timeout(250)
  def snap():sem();return p.locator('body').aria_snapshot()
  def shot(name):p.screenshot(path=r/'review-evidence'/f'{"live" if live else "local"}-r4-{w}-{name}.png',animations='disabled')
  p.goto(u,wait_until='domcontentloaded',timeout=45000);p.wait_for_selector('flt-glass-pane',state='attached',timeout=60000);p.wait_for_timeout(1300);sem();shot('home');ss=snap();print('HOME',w,ss[:3000],flush=True);assert 'Шрифты' in ss and 'Типографика' in ss
  def click(name,role='button'):
   q=p.get_by_role(role,name=name,exact=True).first
   if q.count()==0:q=p.get_by_role(role,name=re.compile('^'+re.escape(name)+r'(?: |$)')).first
   box=q.bounding_box()
   if box and box['y']+box['height']/2>h:
    p.mouse.move(w-12 if w<500 else 140, h-90);p.mouse.wheel(0,620);p.wait_for_timeout(350);sem()
   (q.tap(force=True) if w<500 else q.click(force=True));p.wait_for_timeout(450);sem()
  def back():p.mouse.click(36,36);p.wait_for_timeout(450);sem()
  def home():
   p.goto(u,wait_until='domcontentloaded',timeout=45000);p.wait_for_selector('flt-glass-pane',state='attached',timeout=60000);p.wait_for_timeout(1200);sem()
  def search(name):
   home();q=p.get_by_role('textbox',name='Поиск компонента').first;q.click(force=True);p.keyboard.insert_text(name);p.wait_for_timeout(600);sem()
  click('Шрифты');ss=snap();print('FONTS',w,ss[:2000],flush=True);shot('fonts');assert all(x in ss for x in ['Regular','Semibold','Bold']) and 'Открыть Onest' not in ss and 'Roboto' not in ss and 'Arial' not in ss
  for weight in ['Regular','Semibold','Bold']:
   click('Открыть '+weight);ss=snap();print('FONT DETAIL',weight,w,ss[:1400],flush=True);shot('font-'+weight);assert 'Компоненты' in ss and 'Текст' in ss
   back()
  home();click('Типографика');ss=snap();print('TYPE',w,ss[:1700],flush=True);shot('typography');assert 'Заголовок 1' in ss and 'Основной текст' in ss
  click('Открыть Заголовок 1');ss=snap();print('ROLE',w,ss[:1800],flush=True);shot('role-detail');assert 'Начертание' in ss
  search('AppButton');click('Параметры: Кнопка');ss=snap();print('BUTTON',w,ss[:2400],flush=True);shot('button');assert 'Интерактивный стенд' not in ss and 'Нажатий' not in ss and 'Интерактивные свойства' not in ss and 'Подробнее' in ss
  click('Подробнее');ss=snap();print('DISCLOSURE',w,ss[-2500:],flush=True);shot('details-open');assert 'Варианты' in ss or 'Пример' in ss
  p.mouse.move(w-24 if w<500 else w-100,h-120);p.mouse.wheel(0,760);p.wait_for_timeout(500);sem();ss=snap();print('RELATIONSHIP SCROLL',w,ss[-2000:],flush=True);shot('relationships');assert 'Редактор · редактируемое название' in ss or 'Быстрый ввод' in ss or 'Используется в' in ss
  search('AppTextField');click('Параметры: Поле ввода');ss=snap();print('INPUT',w,ss[:2400],flush=True);shot('input');assert 'Подробнее' in ss and 'Интерактивные свойства' not in ss and 'Состояние' in ss
  search('AppIconOnSurface');click('Параметры: Значок');ss=snap();print('BADGE',w,ss[:2200],flush=True);shot('badge');assert 'Цвет' in ss and 'Иконка' in ss
  home();click('Иконки');ss=snap();print('ICONS',w,ss[:2200],flush=True);shot('icons');assert 'Все Fluent' in ss and '20 dp' in ss and '24 dp' in ss and '32 dp' in ss and '16 dp' not in ss
  outside=list(set(x for x in req if not x.startswith(base)));storage=p.evaluate('window.__storage');idb=p.evaluate('window.__idb');print('SAFETY',w,len(req),outside,storage,idb,errors,flush=True);assert not outside and not storage and not idb and not errors
  c.close()
 br.close()
s.shutdown()
