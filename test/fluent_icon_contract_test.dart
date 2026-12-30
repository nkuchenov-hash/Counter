import 'dart:ui' as ui;
import 'package:counter/core/app_ui_icons.dart';
import 'package:counter/core/category_icon_system.dart';
import 'package:counter/core/category_icon_legacy_replacements.dart';
import 'package:counter/core/category_icon_svg_catalog.dart';
import 'package:counter/core/legacy_category_icon_ids.dart';
import 'package:counter/core/theme.dart';
import 'package:counter/core/widgets/app_expansion_tile.dart';
import 'package:counter/core/widgets/app_menu_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

bool _isFluent(IconData? d) => d?.fontPackage == 'fluentui_system_icons' &&
    (d?.fontFamily == 'FluentSystemIcons-Regular' ||
        d?.fontFamily == 'FluentSystemIcons-Filled');

void main() {
  test('all canonical menu roles use official Fluent glyphs', () {
    for (final role in AppMenuIconRole.values) {
      expect(_isFluent(AppMenuIcons.icon(role)),isTrue,reason:role.name);
    }
    expect(AppMenuIcons.icon(AppMenuIconRole.back),AppUiIcons.arrowLeftDirectional);
    expect(AppMenuIcons.icon(AppMenuIconRole.close),AppUiIcons.dismiss);
  });

  test('numeric legacy identities remain stable and render Fluent', () {
    expect(LegacyCategoryIconIds.folderRounded, 0xf77e);
    for(final value in [LegacyCategoryIconIds.folderRounded,
      LegacyCategoryIconIds.workRounded, LegacyCategoryIconIds.favoriteRounded,
      LegacyCategoryIconIds.directionsWalkRounded, -1, null]) {
      expect(_isFluent(fluentLegacyCategoryIcon(value)),isTrue);
    }
    for(final key in ['door','wardrobe','yoga','chair','fridge','microwave','bath','flowers']) {
      expect(CategoryIconStore.isValidKey(key),isTrue);
      expect(CategoryIconStore.canonicalKey(key),key);
      expect(CategoryIconStore.supportsFill(key),isTrue);
      expect(isSelectableCategoryIconKey(key),isFalse);
      expect(categoryPickerRepresentative(key),isNull,reason:'Do not mutate legacy Favorites');
    }
    expect(kCategorySupplementalIcons['health__exercise_yoga']!.supportsFill,isTrue);
    expect(kLegacyCategoryReplacementArtwork.keys.toSet(),{'chair','flowers'});
  });

  testWidgets('exact legacy SVG subjects render one actual glyph with separate variants',(tester)async{
    const cases=['yoga','chair','fridge','microwave','bath','flowers'];
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Column(children:[
      for(final key in cases)
        Row(children:[
          for(final filled in [false,true])
            CategorySvgIcon(key:ValueKey('$key-$filled'),
              selection:CategoryIconSelection(key,filled:filled),size:24),
        ]),
    ]))));
    await tester.pump();
    for(final key in cases){
      for(final filled in [false,true]){
        final owner=find.byKey(ValueKey('$key-$filled'));
        expect(tester.getSize(owner),const Size.square(24));
        expect(find.descendant(of:owner,matching:find.byType(SvgPicture)),findsOneWidget);
        expect(find.descendant(of:owner,matching:find.byType(Icon)),findsNothing);
      }
    }
  });

  test('actual Flutter SVG masks preserve optical box and painted area at 20/24/32dp', () async {
    // Measured independently from pinned source normalization (Inkscape 20x).
    // This raster regression catches blank/unsupported XML paths too.
    const expected24 = <String,List<double>>{
      'chair': [93.4284, 240.7669],
      'flowers': [96.0425, 128.8625],
    };
    const supersample=8;
    for(final entry in expected24.entries) {
      final icon=kLegacyCategoryReplacementArtwork[entry.key]!;
      for(var variant=0;variant<2;variant++){
        final picture=await vg.loadPicture(SvgStringLoader(icon.svgFor(variant==1)),null);
        try {
          expect(picture.size,const Size(24,24));
          for(final size in [20,24,32]){
            final px=size*supersample;
            final recorder=ui.PictureRecorder();
            final canvas=ui.Canvas(recorder)..scale(px/24);
            canvas.drawPicture(picture.picture);
            final raster=recorder.endRecording();
            final image=await raster.toImage(px,px);
            final data=(await image.toByteData(format:ui.ImageByteFormat.rawRgba))!;
            var alpha=0,minX=px,minY=px,maxX=-1,maxY=-1;
            for(var y=0;y<px;y++){
              for(var x=0;x<px;x++){
              final a=data.getUint8((y*px+x)*4+3);alpha+=a;
              if(a<128)continue;
              if(x<minX)minX=x;if(x>maxX)maxX=x;
              if(y<minY)minY=y;if(y>maxY)maxY=y;
              }
            }
            final w=(maxX-minX+1)/supersample,h=(maxY-minY+1)/supersample;
            final expected=entry.value[variant]*(size/24)*(size/24);
            final ink=alpha/(255*supersample*supersample);
            expect(w>h?w:h,closeTo(size*.85,.4),reason:'${entry.key} variant=$variant size=$size');
            expect(ink,closeTo(expected,expected*.07),reason:'actual nonempty ink ${entry.key} variant=$variant size=$size');
            image.dispose();raster.dispose();
          }
        }finally{picture.picture.dispose();}
      }
    }
  });

  testWidgets('framework-default stateful disclosure and segment icons use Fluent',(tester)async{
    int callbackCount=0; bool expanded=false; bool selected=false;
    await tester.pumpWidget(MaterialApp(theme:appLightTheme,home:Scaffold(body:StatefulBuilder(
      builder:(context,setState)=>Column(children:[
        AppExpansionTile(title:const Text('Advanced'),onExpansionChanged:(open){
          callbackCount++;expanded=open;
        },children: const [Text('Inner')]),
        SegmentedButton<bool>(segments:const [
          ButtonSegment(value:false,label:Text('A')),
          ButtonSegment(value:true,label:Text('B')),
        ],selected:{selected},onSelectionChanged:(v)=>setState(()=>selected=v.first)),
      ]),
    ))));
    expect(find.byIcon(AppUiIcons.chevronDown),findsOneWidget);
    expect(find.byIcon(AppUiIcons.checkmark),findsOneWidget);
    await tester.tap(find.text('Advanced'));await tester.pumpAndSettle();
    expect(expanded,isTrue);expect(callbackCount,1);expect(find.text('Inner'),findsOneWidget);
    await tester.tap(find.text('Advanced'));await tester.pumpAndSettle();
    expect(expanded,isFalse);expect(callbackCount,2);expect(tester.takeException(),isNull);
    await tester.tap(find.text('B'));await tester.pumpAndSettle();
    expect(selected,isTrue);expect(find.byIcon(AppUiIcons.checkmark),findsOneWidget);
  });
}
