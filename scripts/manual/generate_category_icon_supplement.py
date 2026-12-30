#!/usr/bin/env python3
"""Regenerate the deliberately small, licensed category icon supplement.
No generation/network is needed during a normal build. Stable keys and paths
are explicit; regular and filled SVGs come from the same upstream concept.
"""
import base64
import hashlib
import html
import io
import re
import tarfile
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor

ROOT = Path(__file__).resolve().parents[2]
FL = "https://raw.githubusercontent.com/microsoft/fluentui-system-icons/acc9fdaa5aa29883ff9acf9b5c944c18d2eb7331/"
PH = "https://raw.githubusercontent.com/phosphor-icons/core/2b75f3ad12b420c9504ef05df8d2564a28f8500e/"
HE = "https://raw.githubusercontent.com/resolvetosavelives/healthicons/df98bb14d121d5584aa8ea325785fe5fd3f213d9/"
MA = "https://raw.githubusercontent.com/google/material-design-icons/10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7/"
HU = "https://registry.npmjs.org/@hugeicons/core-free-icons/-/core-free-icons-4.5.2.tgz"
HU_INTEGRITY = "0c7HkO43UsyVca3NNXELOdH0NA0RMe8Wflvp/RZYImwXOHbtk3+CQK0jkOAsjnicxI91fzaYDf1I7CxJxrKfLg=="

def fetch(url):
    return urllib.request.urlopen(url, timeout=30).read()

def raw(root, path):
    return root + urllib.parse.quote(path)

def fluent(name, folder):
    return [raw(FL, f"assets/{folder}/SVG/ic_fluent_{name}_20_{style}.svg")
            for style in ("regular", "filled")]

def phosphor(name):
    return [raw(PH, f"assets/{style}/{name}{suffix}.svg")
            for style, suffix in (("regular", ""), ("fill", "-fill"))]

def material(name):
    return [raw(MA, f"symbols/web/{name}/materialsymbolsoutlined/{name}{suffix}_24px.svg")
            for suffix in ("", "_fill1")]

def health(name, group):
    return [raw(HE, f"public/icons/svg/{style}/{group}/{name}.svg")
            for style in ("outline", "filled")]

# key, Russian, English, everyday group, explicit search aliases, source paths
ITEMS = [
    ("fluent__toilet", "Туалет", "Toilet", "Дом",
     "унитаз | WC | санузел | уборная | туалетный | restroom | bathroom", fluent("toilet", "Toilet")),
    ("fluent__refrigerator", "Холодильник", "Refrigerator", "Дом",
     "холодильная камера | fridge | freezer | кухня", fluent("refrigerator", "Refrigerator")),
    ("fluent__microwave", "Микроволновка", "Microwave", "Дом",
     "микроволновая печь | разогрев еды | microwave oven | кухня", fluent("microwave", "Microwave")),
    ("fluent__person_running", "Бег", "Running", "Спорт",
     "бегать | пробежка | бегун | jogging | run | running person | спорт | тренировка", fluent("person_running", "Person Running")),
    ("phosphor__toilet_paper", "Туалетная бумага", "Toilet paper", "Дом",
     "туалет | рулон бумаги | туалетный рулон | tissue roll", phosphor("toilet-paper")),
    ("phosphor__bathtub", "Ванна", "Bathtub", "Дом",
     "купание | принять ванну | ванная | bath | bathroom", phosphor("bathtub")),
    ("phosphor__hand_soap", "Мыло", "Hand soap", "Дом",
     "жидкое мыло | мытьё рук | гигиена | soap | hand wash", phosphor("hand-soap")),
    ("phosphor__cooking_pot", "Готовка", "Cooking", "Еда",
     "кастрюля | приготовление еды | готовить | приготовление пищи | кухня | cooking pot | cook | kitchen", phosphor("cooking-pot")),
    ("phosphor__towel", "Полотенце", "Towel", "Дом",
     "полотенца | баня | ванная | bath towel", phosphor("towel")),
    ("phosphor__hair_dryer", "Фен", "Hair dryer", "Личное",
     "сушка волос | укладка волос | hairdryer | blow dryer", phosphor("hair-dryer")),
    ("health__dental_hygiene", "Зубная щётка", "Toothbrush and toothpaste", "Здоровье",
     "зубная щётка | зубная паста | чистка зубов | чистить зубы | щётка для зубов | зубы | toothbrush | toothpaste | dental hygiene", health("dental-hygiene", "devices")),
    ("health__wash_hands", "Мытьё рук", "Wash hands", "Здоровье",
     "мыть руки | гигиена рук | чистые руки | handwashing | hand wash", health("wash-hands", "people")),
    ("health__exercise_yoga", "Йога", "Yoga", "Спорт",
     "занятие йогой | медитация | растяжка | exercise yoga | yoga practice", health("exercise-yoga", "people")),
    ("material__faucet", "Кран", "Faucet", "Дом",
     "водопроводный кран | вода | tap | water tap | plumbing", material("faucet")),
    ("material__vacuum", "Пылесос", "Vacuum cleaner", "Дом",
     "пылесосить | уборка пылесосом | vacuum | vacuuming", material("vacuum")),
    ("material__mop", "Швабра", "Mop", "Дом",
     "мытьё пола | мойка пола | мыть полы | влажная уборка | mopping", material("mop")),
    ("material__iron", "Утюг", "Iron", "Дом",
     "глажка | гладить бельё | глажка одежды | ironing", material("iron")),
    ("material__kettle", "Чайник", "Kettle", "Еда",
     "кипятить воду | электрочайник | чай | electric kettle | boil water", material("kettle")),
    ("material__blender", "Блендер", "Blender", "Еда",
     "измельчение | смузи | кухонный комбайн | smoothie", material("blender")),
    ("material__skillet", "Сковорода", "Skillet", "Еда",
     "жарить | жарка | сковородка | frying pan | cooking pan", material("skillet")),
    ("material__coffee_maker", "Кофеварка", "Coffee maker", "Еда",
     "кофемашина | варить кофе | coffee machine | brew coffee", material("coffee_maker")),
    ("hugeicons__sink_01", "Раковина", "Sink", "Дом",
     "умывальник | мойка | раковина в ванной | basin | washbasin | wash basin", [HU + "#package/dist/esm/Sink01Icon.js"]),
]

def compact_svg(data):
    text = data.decode("utf-8").strip()
    text = re.sub(r"<!--.*?-->", "", text, flags=re.S)
    text = re.sub(r">\s+<", "><", text)
    # Reject remote resources and executable content; only local shape SVG.
    doc = ET.fromstring(text)
    assert doc.tag.endswith("svg") and "viewBox" in doc.attrib
    for node in doc.iter():
        assert node.tag.split("}")[-1] in {"svg", "path", "g", "circle", "rect", "line", "ellipse", "polyline", "polygon", "defs", "clipPath"}, node.tag
        assert not any(key.lower().startswith("on") or "href" in key.lower() or "url(" in val.lower()
                       for key, val in node.attrib.items()), node.attrib
    return text

def huge_svg(data):
    # The official free package distributes a declarative array of SVG path
    # attributes, not SVG files. Convert attributes only; never execute JS.
    text = data.decode()
    paths = []
    for shape, attrs in re.findall(r'\["(\w+)",\s*\{([^}]+)\}\]', text):
        assert shape == "path"
        attributes = dict(re.findall(r'(\w+): "([^"]+)"', attrs))
        assert set(attributes) <= {"d","stroke","strokeWidth","strokeLinecap","strokeLinejoin","key","fill"}
        assert "d" in attributes
        attr = []
        for k, v in attributes.items():
            if k == "key": continue
            k = re.sub(r"([A-Z])", lambda m: "-" + m.group(1).lower(), k)
            attr.append(f'{k}="{html.escape(v, quote=True)}"')
        paths.append("<path " + " ".join(attr) + "/>")
    assert len(paths) == 5
    return compact_svg(('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none">' + "".join(paths) + "</svg>").encode())

def dart(s):
    # Strings contain source artwork only, and use raw single quotes.
    assert "'" not in s and "\n" not in s, repr(s[:80])
    return "'" + s + "'"

def main():
    urls = {u for item in ITEMS for u in item[-1] if not u.startswith(HU)}
    licenses = {"Microsoft Fluent UI System Icons": FL+"LICENSE",
                "Phosphor Icons": PH+"LICENSE", "Health Icons": HE+"LICENSE",
                "Google Material Symbols": MA+"LICENSE"}
    urls.update(licenses.values())
    with ThreadPoolExecutor(max_workers=10) as pool:
        data = dict(zip(urls, pool.map(fetch, urls)))
    archive = fetch(HU)
    assert base64.b64encode(hashlib.sha512(archive).digest()).decode() == HU_INTEGRITY
    with tarfile.open(fileobj=io.BytesIO(archive), mode="r:gz") as tg:
        sink = huge_svg(tg.extractfile("package/dist/esm/Sink01Icon.js").read())
        huge_license = tg.extractfile("package/LICENSE.md").read().decode()
    source = """// GENERATED by scripts/manual/generate_category_icon_supplement.py.
// Pinned upstream artwork; no network or new runtime dependency.
// License notices: assets/licenses/category-icons.txt.
class CategorySupplementalIcon {
  const CategorySupplementalIcon(this.ru, this.en, this.group, this.aliases,
      this.outlineSvg, this.filledSvg, this.outlineSource, this.filledSource);
  final String ru, en, group, aliases, outlineSvg, outlineSource;
  final String? filledSvg, filledSource;
  bool get supportsFill => filledSvg != null;
  String svgFor(bool filled) => filled ? (filledSvg ?? outlineSvg) : outlineSvg;
}

const Map<String, CategorySupplementalIcon> kCategorySupplementalIcons = {
"""
    for key, ru, en, group, aliases, sources in ITEMS:
        variants = [sink if u.startswith(HU) else compact_svg(data[u]) for u in sources]
        assert len(set(variants)) == len(variants), key
        source += f"  '{key}': CategorySupplementalIcon(\n"
        source += "    " + ", ".join(map(dart, [ru, en, group, aliases])) + ",\n"
        source += "    " + dart(variants[0]) + ",\n"
        source += "    " + (dart(variants[1]) if len(variants)>1 else "null") + ",\n"
        source += "    " + dart(sources[0]) + ",\n"
        source += "    " + (dart(sources[1]) if len(sources)>1 else "null") + ",\n  ),\n"
    source += "};\n"
    (ROOT/"lib/core/category_icon_svg_catalog.dart").write_text(source)
    notices = "LIFE OS category icon supplement — pinned original artwork and licenses\n"
    for title, u in licenses.items():
        notices += "\n" + "="*70 + "\n" + title + "\n" + u + "\n\n" + data[u].decode().strip() + "\n"
    notices += "\n" + "="*70 + "\nHugeicons Free (Stroke Rounded)\n" + HU + "\n\n" + huge_license.strip() + "\n"
    notices += "\nArtwork sources:\n"
    for key, *_, sources in ITEMS:
        for u in sources:
            asset = sink.encode() if u.startswith(HU) else data[u]
            notices += f"{key}: {u}\nSHA256 {'converted SVG' if u.startswith(HU) else 'upstream source'}: {hashlib.sha256(asset).hexdigest()}\n"
    p = ROOT/"assets/licenses/category-icons.txt"
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(notices)
    print(f"{len(ITEMS)} supplementary concepts, {sum(len(x[-1]) for x in ITEMS)} source variants")

if __name__ == "__main__":
    main()
