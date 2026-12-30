#!/usr/bin/env python3
"""Reject app-owned Material/secondary glyphs and new unreviewed SDK defaults.

This is a lexical source guard, not a Flutter render-tree/plugin inspector.
Actual framework/private icon defaults are audited explicitly and measured in
widget tests; do not claim hidden SDK/platform artwork is proven by this gate.
"""
from pathlib import Path
import re,sys
ROOT=Path(__file__).resolve().parents[2]
# Strip comments and Dart string literals from a copy while retaining geometry.
# Literal 'MaterialIcons' in any app code is prohibited separately.
TOKEN = re.compile(r"""//[^\n]*|/\*[\s\S]*?\*/|(?:[rR])?(?:'''[\s\S]*?'''|\"\"\"[\s\S]*?\"\"\"|'(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*")""")
def clean(src):
 return TOKEN.sub(lambda m: re.sub(r'[^\n]',' ',m.group(0)),src)
def arguments(src, start):
 depth=0
 for i in range(start,len(src)):
  if src[i]=='(':depth+=1
  elif src[i]==')':
   depth-=1
   if depth==0:return src[start+1:i]
 return ''
def calls(code, name):
 # constructor generic args are simple at these actual call sites.
 for m in re.finditer(r'\b'+name+r'(?:\s*<[^>]+>)?\s*\(',code):
  start=code.find('(',m.start(),m.end())
  yield m.start(), arguments(code,start)
def has_property(args,name):
 # Current source has no nested property with the same name on these
 # wrappers except explicit Icon/child; strict parser checks top level only.
 depth=0
 for m in re.finditer(r'[()\[\]{}]|\b'+name+r'\s*:',args):
  token=m.group(0)
  if token in ('(','[','{'):depth+=1
  elif token in (')',']','}'):depth-=1
  elif depth==0:return True
 return False
def main():
 issues=[]
 counts={'dropdown':0,'dropdown-menu':0,'popup':0,'calendar-sdk':0,'removable-chip-sdk':0,'reorder':0,'expansion':0}
 pending_calendar={'lib/core/widgets/omni_date_time_picker_dialog.dart':1,'lib/core/widgets/global_app_header.dart':1}
 # Temporary exact existing dependency-bound exceptions: this branch is the
 # Fluent source candidate; min-size / removable-chip migration is tested in
 # its independent candidate. Combining that candidate removes these two.
 pending_chips={'lib/features/settings/categories/category_tag_input_field.dart':1,
                'lib/features/settings/people/people_person_editor.dart':1}
 for p in (ROOT/'lib').rglob('*.dart'):
  rel=p.relative_to(ROOT).as_posix()
  raw=p.read_text()
  src=clean(raw)
  def fail(msg,at=0):
   issues.append(f'{rel}:{src.count(chr(10),0,at)+1}: {msg}')
  for m in re.finditer(r'\b(?:Icons|CupertinoIcons|FontAwesomeIcons|MaterialSymbols)\s*\.',src):
   fail('secondary glyph catalog; use canonical Fluent artwork',m.start())
  if re.search(r"""['"]MaterialIcons['"]""",raw):
   fail('Material font decode is prohibited; historical IDs must stay numeric-only')
  if rel!='lib/core/app_ui_icons.dart':
   for at,_ in calls(src,'IconData'):
    fail('raw IconData outside canonical Fluent owner',at)
  for at,args in calls(src,'DropdownButtonFormField'):
   counts['dropdown']+=1
   if not has_property(args,'icon'):fail('missing explicit Fluent dropdown glyph',at)
  for at,args in calls(src,'DropdownMenu'):
   counts['dropdown-menu']+=1
   if not all(has_property(args,n) for n in ('trailingIcon','selectedTrailingIcon')):
    fail('missing explicit Fluent open/closed dropdown glyph',at)
  for at,args in calls(src,'PopupMenuButton'):
   counts['popup']+=1
   if not any(has_property(args,n) for n in ('icon','child')):
    fail('SDK default overflow glyph; must use explicit Fluent',at)
  for m in re.finditer(r'\bReorderableListView\.(?:builder)\s*\(',src):
   counts['reorder']+=1
   args=arguments(src,src.find('(',m.start(),m.end()))
   if not re.search(r'\bbuildDefaultDragHandles\s*:\s*false\b',args):
    fail('SDK default Material drag handle',m.start())
  for at,args in calls(src,'ExpansionTile'):
   counts['expansion']+=1
   if rel!='lib/core/widgets/app_expansion_tile.dart' or not has_property(args,'trailing'):
    fail('ExpansionTile must use canonical Fluent AppExpansionTile wrapper',at)
  existing=list(calls(src,'CalendarDatePicker'))
  counts['calendar-sdk']+=len(existing)
  if len(existing)>pending_calendar.get(rel,0):
   fail('new dependency-bound Material calendar glyphs; explicit review required')
  existing=list(calls(src,'InputChip'))
  counts['removable-chip-sdk']+=len(existing)
  if len(existing)>pending_chips.get(rel,0):
   fail('new removable chip using dependency-bound Material defaults')
 theme=(ROOT/'lib/core/theme.dart').read_text()
 if 'selectedIcon: const Icon(AppUiIcons.checkmark)' not in theme:issues.append('Theme must provide Fluent selected SegmentedButton glyph')
 if 'actionIconTheme: ActionIconThemeData(' not in theme:issues.append('Theme must provide Fluent back/close/drawer glyph builders')
 print('fluent_icon_law:', 'FAIL' if issues else 'PASS', counts)
 for issue in issues:print(' - '+issue)
 return bool(issues)
if __name__=='__main__':sys.exit(main())
