import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
// Le découpage arabe du paquet pdf (formes de présentation).
// ignore: implementation_imports
import 'package:pdf/src/pdf/font/arabic.dart' as arabic;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/emergency_card.dart';
import 'package:autism_app/features/emergency/emergency_labels.dart';
import 'package:autism_app/features/emergency/emergency_pdf.dart';
import 'package:autism_app/features/emergency/my_card_screen.dart';

/// La fiche d'urgence : données, carte bilingue et PDF.
void main() {
  const child = Child(id: 'c1', firstName: 'Lina', age: 7, language: 'fr');
  const full = EmergencyCard(
    speech: 'few_words',
    languages: ['fr', 'darija'],
    otherLanguage: 'Espagnol',
    tools: ['pictograms', 'tablet'],
    communication: 'Montre du doigt',
    help: ['calm_voice', 'no_touch', 'runs_away', 'pain'],
    sensitive: ['noise', 'crowd'],
    triggers: 'Qu\'on lui prenne son doudou',
    calms: 'Son doudou lapin',
    allergies: 'Arachides',
    medications: 'Ventoline',
    medical: 'Asthme',
    contacts: [
      EmergencyContact(
        name: 'Sara',
        relation: 'Maman',
        phone: '06 12 34 56 78',
      ),
      EmergencyContact(
        name: 'Omar',
        relation: 'Papa',
        phone: '+212 6 98 76 54 32',
      ),
    ],
  );

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
  });

  test('Aller-retour Firestore, clés inconnues ignorées', () {
    final back = EmergencyCard.fromMap(full.toMap());
    expect(back.speech, 'few_words');
    expect(back.languages, ['fr', 'darija']);
    expect(back.help, ['calm_voice', 'no_touch', 'runs_away', 'pain']);
    expect(back.filledContacts.length, 2);
    expect(back.contacts.first.dialable, '0612345678');
    expect(back.isEmpty, isFalse);
    expect(back.hasHealth, isTrue);

    final odd = EmergencyCard.fromMap({
      'aide': ['calm_voice', 'inconnu'],
      'parole': 'chante',
      'langues': 'français, darija', // ancienne version : texte libre
    });
    expect(odd.help, ['calm_voice']);
    expect(odd.speech, '');
    expect(odd.otherLanguage, 'français, darija');
    expect(const EmergencyCard().isEmpty, isTrue);
  });

  test('Au plus 3 contacts', () {
    final many = EmergencyCard(
      contacts: [
        for (var i = 0; i < 5; i++) EmergencyContact(name: 'C$i', phone: '0$i'),
      ],
    );
    expect((many.toMap()['contacts'] as List).length, 3);
  });

  test('Toutes les phrases ont leur texte en français et en arabe', () async {
    final labels = await BilingualLabels.load();
    final keys = [
      for (final k in EmergencyCard.speechOptions) 'speech_$k',
      for (final k in EmergencyCard.languageOptions) 'lang_$k',
      for (final k in EmergencyCard.toolOptions) 'tool_$k',
      for (final k in EmergencyCard.helpOptions) 'help_$k',
      for (final k in EmergencyCard.sensitiveOptions) 'sense_$k',
    ];
    for (final key in keys) {
      expect(labels.fr(key), isNot(key), reason: 'fr $key');
      expect(labels.ar(key), isNot(key), reason: 'ar $key');
    }
  });

  for (final scale in [1.0, 1.5]) {
    testWidgets('La carte s\'affiche sur un petit téléphone ($scale)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final labels = (await tester.runAsync(BilingualLabels.load))!;
      // La carte n'utilise pas la langue de l'app : ses textes viennent
      // des deux fichiers (fr et ar).
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: EmergencyCardView(child: child, card: full, labels: labels),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Lina'), findsOneWidget);
      // Parcourt toute la liste : aucun débordement.
      await tester.scrollUntilVisible(find.text('Arachides'), 300);
      await tester.scrollUntilVisible(find.text('Son doudou lapin'), 300);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Le PDF se crée (carte pleine et carte vide)', (tester) async {
    final labels = (await tester.runAsync(BilingualLabels.load))!;
    for (final card in [full, const EmergencyCard()]) {
      final bytes = await tester.runAsync(
        () => buildEmergencyPdf(child: child, card: card, labels: labels),
      );
      expect(bytes, isNotNull);
      expect(bytes!.length, greaterThan(1000));
    }
  });

  test('Toutes les lettres arabes du PDF existent dans sa police', () {
    final cmaps = [
      for (final weight in ['Regular', 'Bold'])
        TtfParser(
          File('assets/fonts/SawtiPdfArabic-$weight.ttf')
              .readAsBytesSync()
              .buffer
              .asByteData(),
        ).charToGlyphIndexMap,
    ];
    final ar = File('assets/translations/ar/emergency.json').readAsStringSync();
    // Chaque texte arabe, tel que le paquet pdf l'écrit.
    final texts = RegExp(r'"([^"]*[\u0600-\u06FF][^"]*)"').allMatches(ar);
    expect(texts, isNotEmpty);
    for (final match in texts) {
      final shaped = arabic.convert(match.group(1)!);
      for (final cmap in cmaps) {
        final missing = [
          for (final rune in shaped.runes)
            if (rune > 0x7F && !cmap.containsKey(rune)) rune.toRadixString(16),
        ];
        expect(missing, isEmpty, reason: match.group(1));
      }
    }
  });
}
