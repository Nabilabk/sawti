import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/story.dart';
import 'package:autism_app/features/stories/story_reader_screen.dart';

const _page = StoryPage(
  image: 'assets/pictograms/maison.webp',
  texteFr: 'Je suis à la maison.',
  texteAr: 'أنا في البيت.',
);

/// Affiche une page seule, sur un écran de [size], dans le sens [direction].
Future<void> _pumpPage(
  WidgetTester tester, {
  required Size size,
  String language = 'fr',
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: StoryPageView(page: _page, language: language),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('téléphone en portrait : image au-dessus de la phrase', (
    tester,
  ) async {
    await _pumpPage(tester, size: const Size(400, 800));

    expect(find.byKey(const ValueKey('story-page-side-by-side')), findsNothing);
    final image = tester.getRect(find.byType(Image));
    final text = tester.getRect(find.text('Je suis à la maison.'));
    expect(image.bottom, lessThanOrEqualTo(text.top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablette en paysage : image à gauche, texte à droite', (
    tester,
  ) async {
    await _pumpPage(tester, size: const Size(1280, 800));

    expect(
      find.byKey(const ValueKey('story-page-side-by-side')),
      findsOneWidget,
    );
    final image = tester.getRect(find.byType(Image));
    final text = tester.getRect(find.text('Je suis à la maison.'));
    expect(image.right, lessThan(text.left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablette en arabe : image à droite, phrase de droite à gauche', (
    tester,
  ) async {
    await _pumpPage(
      tester,
      size: const Size(1280, 800),
      language: 'ar',
      direction: TextDirection.rtl,
    );

    final image = tester.getRect(find.byType(Image));
    final text = tester.getRect(find.text('أنا في البيت.'));
    expect(image.left, greaterThan(text.right));
    final sentence = tester.widget<Text>(find.text('أنا في البيت.'));
    expect(sentence.textDirection, TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en arabe, les pages défilent de droite à gauche', (
    tester,
  ) async {
    final controller = PageController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: PageView(
          controller: controller,
          children: const [Text('1'), Text('2')],
        ),
      ),
    );

    // Glisser vers la droite (sens de lecture arabe) mène à la page 2.
    await tester.drag(find.byType(PageView), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(controller.page, 1);
  });

  test('le son de page qui tourne est bien dans les assets', () {
    final file = File('assets/sounds/page_turn.wav');
    expect(file.existsSync(), isTrue);
    // Un vrai fichier WAV, court et léger.
    final bytes = file.readAsBytesSync();
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
    expect(bytes.length, lessThan(100 * 1024));
  });
}
