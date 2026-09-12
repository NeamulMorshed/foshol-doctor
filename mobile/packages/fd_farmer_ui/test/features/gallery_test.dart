import 'package:fd_application/testing.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_farmer_ui/features/gallery/presentation/gallery_marks.dart';
import 'package:fd_farmer_ui/features/gallery/presentation/gallery_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

Future<void> openGallery(WidgetTester tester, {FakeVoice? voice}) async {
  await pumpApp(tester, copy: galleryCopy(), voice: voice);
  await tester.tap(find.byKey(const Key('tab-gallery')));
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Finder photo(String name) => find.byKey(ValueKey(photoUri(name)));

bool enabled(WidgetTester tester, String key) =>
    tester
        .widget<ButtonStyleButton>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        )
        .onPressed !=
    null;

// Marks blb.1, blb.2 and brown_spot.2: two marks for leaf blight, one for brown spot.
Future<void> markThreeForBlb(WidgetTester tester) async {
  await tapKey(tester, 'gallery-mark');
  for (var i = 0; i < 3; i++) {
    await tapKey(tester, 'gallery-next');
  }
  await tapKey(tester, 'gallery-mark');
  await tapKey(tester, 'gallery-next');
  await tapKey(tester, 'gallery-mark');
}

void main() {
  testWidgets('the second tab is the Gallery, and it says how it works', (
    tester,
  ) async {
    final voice = FakeVoice();
    await openGallery(tester, voice: voice);

    expect(location(tester), Routes.gallery);
    expect(voice.said, contains(UiKeys.galleryIntro));
    expect(photo('blb.1'), findsOneWidget);
  });

  testWidgets('Next and Previous show one photo at a time', (tester) async {
    await openGallery(tester);

    expect(enabled(tester, 'gallery-previous'), isFalse);
    await tapKey(tester, 'gallery-next');
    expect(photo('brown_spot.1'), findsOneWidget);
    expect(photo('blb.1'), findsNothing);

    for (var i = 0; i < 3; i++) {
      await tapKey(tester, 'gallery-next');
    }
    expect(photo('brown_spot.2'), findsOneWidget);
    expect(enabled(tester, 'gallery-next'), isFalse);

    await tapKey(tester, 'gallery-previous');
    expect(photo('blb.2'), findsOneWidget);
  });

  testWidgets('View Disease opens after the third mark, and says so', (
    tester,
  ) async {
    final voice = FakeVoice();
    await openGallery(tester, voice: voice);

    expect(enabled(tester, 'view-disease'), isFalse);
    await markThreeForBlb(tester);

    expect(enabled(tester, 'view-disease'), isTrue);
    expect(voice.said.last, UiKeys.galleryReady);
    await tapKey(tester, 'view-disease');
    expect(location(tester), Routes.disease('bacterial_leaf_blight'));
  });

  testWidgets('a second tap takes a mark back', (tester) async {
    await openGallery(tester);

    await tapKey(tester, 'gallery-mark');
    expect(find.byKey(const Key('gallery-marked-badge')), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byKey(const Key('mark-slot-0'))).icon,
      Icons.check_circle,
    );

    await tapKey(tester, 'gallery-mark');
    expect(find.byKey(const Key('gallery-marked-badge')), findsNothing);
    expect(
      tester.widget<Icon>(find.byKey(const Key('mark-slot-0'))).icon,
      Icons.radio_button_unchecked,
    );
  });

  testWidgets('three photos of three diseases ask which one', (tester) async {
    await openGallery(tester);

    await tapKey(tester, 'gallery-mark');
    await tapKey(tester, 'gallery-next');
    await tapKey(tester, 'gallery-mark');
    await tapKey(tester, 'gallery-next');
    await tapKey(tester, 'gallery-mark');
    await tapKey(tester, 'view-disease');

    expect(location(tester), Routes.which);
    for (final id in ['bacterial_leaf_blight', 'brown_spot', 'tungro']) {
      expect(find.byKey(Key('which-$id')), findsOneWidget, reason: id);
    }
  });

  testWidgets(
    'marks stay while the farmer reads the disease; start over clears them',
    (tester) async {
      await openGallery(tester);
      await markThreeForBlb(tester);
      await tapKey(tester, 'view-disease');

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(enabled(tester, 'view-disease'), isTrue);

      await tapKey(tester, 'gallery-start-over');
      expect(enabled(tester, 'view-disease'), isFalse);
      expect(photo('blb.1'), findsOneWidget);
    },
  );

  testWidgets('with no photos in the pack, the Gallery says so', (
    tester,
  ) async {
    final voice = FakeVoice();
    await pumpApp(tester, voice: voice);
    await tapKey(tester, 'tab-gallery');

    expect(voice.said, contains(UiKeys.galleryEmpty));
    expect(find.text(bn(UiKeys.galleryEmpty)), findsOneWidget);
  });

  testWidgets(
    'a mark on a photo no longer in the gallery counts toward neither the '
    'circles nor View Disease',
    (tester) async {
      final voice = FakeVoice();
      await openGallery(tester, voice: voice);

      ProviderScope.containerOf(
        tester.element(find.byType(GalleryScreen)),
      ).read(galleryMarksProvider.notifier).toggle('photo.not_in_pack');
      await tester.pumpAndSettle();

      expect(
        tester.widget<Icon>(find.byKey(const Key('mark-slot-0'))).icon,
        Icons.radio_button_unchecked,
      );
      expect(enabled(tester, 'view-disease'), isFalse);
      expect(find.byKey(const Key('gallery-start-over')), findsNothing);

      await markThreeForBlb(tester);

      for (final slot in ['mark-slot-0', 'mark-slot-1', 'mark-slot-2']) {
        expect(
          tester.widget<Icon>(find.byKey(Key(slot))).icon,
          Icons.check_circle,
          reason: slot,
        );
      }
      expect(enabled(tester, 'view-disease'), isTrue);
      expect(voice.said.last, UiKeys.galleryReady);
    },
  );

  testWidgets('the Gallery opens no case', (tester) async {
    final store = InMemoryCaseEventStore();
    await pumpApp(tester, copy: galleryCopy(), store: store);
    await tapKey(tester, 'tab-gallery');
    await markThreeForBlb(tester);
    await tapKey(tester, 'view-disease');

    expect(await store.waiting(), 0);
  });
}
