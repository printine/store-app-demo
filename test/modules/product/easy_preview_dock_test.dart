import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/modules/customization/easy_preview_dock.dart';

class Probe extends StatefulWidget {
  const Probe({super.key, required this.onCreate});
  final VoidCallback onCreate;
  @override
  State<Probe> createState() => _ProbeState();
}

class _ProbeState extends State<Probe> {
  @override
  void initState() {
    super.initState();
    widget.onCreate();
  }

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.blue);
}

void main() {
  test(
      'visibility depends on edits and configuration bounds, never scrolling direction',
      () {
    const viewport = Rect.fromLTWH(0, 56, 375, 700);
    bool show(Rect area, {bool edited = true}) => shouldDockEasyPreview(
        edited: edited,
        configuration: area,
        viewport: viewport,
        previewHeight: 200);
    expect(show(const Rect.fromLTWH(0, 400, 375, 500), edited: false), false);
    expect(show(const Rect.fromLTWH(0, 400, 375, 500)), true);
    expect(show(const Rect.fromLTWH(0, -400, 375, 200)), false);
    expect(show(const Rect.fromLTWH(0, 756, 375, 200)), false);
    expect(show(const Rect.fromLTWH(0, -100, 375, 300)), false,
        reason: 'The preview would cover the remaining configuration');
    expect(show(const Rect.fromLTWH(0, -100, 375, 500)), true);
  });

  final frame = find.byKey(const ValueKey('easy-preview-frame'));
  final reveal = find.byKey(const ValueKey('easy-preview-reveal'));

  Future<
          ({
            ScrollController scroll,
            ValueNotifier<bool> edited,
            ValueNotifier<bool> reduceMotion
          })>
      mount(WidgetTester tester, VoidCallback onCreate,
          {Widget Function(ValueNotifier<bool>)? configuration,
          double beforeHeight = 500}) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final scroll = ScrollController(), edited = ValueNotifier(false);
    final reduceMotion = ValueNotifier(false);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => ListenableBuilder(
          listenable: reduceMotion,
          builder: (_, __) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: reduceMotion.value),
              child: child!)),
      home: Scaffold(
          appBar: AppBar(title: const Text('Product')),
          bottomNavigationBar: const SizedBox(height: 64),
          body:
              ListView(controller: scroll, padding: EdgeInsets.zero, children: [
            ValueListenableBuilder<bool>(
                valueListenable: edited,
                builder: (_, changed, __) => LayoutBuilder(
                    builder: (_, constraints) => EasyPreviewDock(
                          edited: changed,
                          previewHeight: 400,
                          previewBuilder: (compact) => Column(children: [
                            Expanded(child: Probe(onCreate: onCreate)),
                            if (!compact) const SizedBox(height: 60),
                          ]),
                          beforeConfiguration: SizedBox(height: beforeHeight),
                          configuration: configuration?.call(edited) ??
                              const SizedBox(
                                  height: 800, child: Text('Configure')),
                          afterConfiguration: const SizedBox(height: 900),
                        ))),
          ])),
    ));
    await tester.pumpAndSettle();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      scroll.dispose();
      edited.dispose();
      reduceMotion.dispose();
    });
    return (scroll: scroll, edited: edited, reduceMotion: reduceMotion);
  }

  testWidgets('configuration visibility alone does not pin an untouched design',
      (tester) async {
    final setup = await mount(tester, () {});
    setup.scroll.jumpTo(600);
    await tester.pumpAndSettle();
    expect(tester.getSize(frame).height, 400);
    expect(tester.getTopLeft(frame).dy, lessThan(0));
    setup.scroll.jumpTo(1000);
    await tester.pumpAndSettle();
    expect(tester.getSize(frame).height, 400);
  });

  testWidgets(
      'edited preview pins only while configuration is visible in either direction',
      (tester) async {
    var creations = 0;
    final setup = await mount(tester, () => creations++);
    setup.edited.value = true;
    await tester.pumpAndSettle();
    expect(tester.getSize(frame).height, 400);
    setup.scroll.jumpTo(600);
    await tester.pumpAndSettle();
    final pinnedTop = tester.getTopLeft(frame).dy;
    expect(tester.getSize(frame).height, lessThan(300));
    expect(pinnedTop, closeTo(56, .1));
    final maxScroll = setup.scroll.position.maxScrollExtent;
    setup.scroll.jumpTo(1000);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(frame).dy, closeTo(pinnedTop, .1));
    setup.scroll.jumpTo(1650);
    await tester.pumpAndSettle();
    expect(tester.getSize(frame).height, 400);
    setup.scroll.jumpTo(1000);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(frame).dy, closeTo(pinnedTop, .1));
    setup.scroll.jumpTo(200);
    await tester.pumpAndSettle();
    expect(tester.getSize(frame).height, 400);
    expect(setup.scroll.position.maxScrollExtent, maxScroll);
    expect(creations, 1, reason: 'The renderer must never be replaced');
  });

  testWidgets(
      'returning to the gallery restores the large image and thumbnails even when configuration is visible',
      (tester) async {
    var creations = 0;
    final setup = await mount(tester, () => creations++, beforeHeight: 100);
    setup.scroll.jumpTo(600);
    setup.edited.value = true;
    await tester.pumpAndSettle();
    expect(tester.getSize(frame).height, lessThan(300));
    setup.scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(frame).dy, 56);
    expect(tester.getSize(frame).height, 400);
    expect(
        tester
            .getSize(find.descendant(of: frame, matching: find.byType(Probe)))
            .height,
        340,
        reason: 'The 60px thumbnail strip is restored');
    expect(creations, 1);
    setup.scroll.jumpTo(450);
    await tester.pumpAndSettle();
    expect(tester.getSize(frame).height, lessThan(300));
    setup.scroll.jumpTo(300);
    await tester.pumpAndSettle();
    expect(tester.getSize(frame).height, 400);
    expect(tester.getTopLeft(frame).dy, -244);
  });

  testWidgets(
      'show and hide reveal smoothly, including a reversal mid-animation',
      (tester) async {
    final setup = await mount(tester, () {});
    setup.scroll.jumpTo(600);
    await tester.pumpAndSettle();
    setup.edited.value = true;
    await tester.pump();
    await tester.pump();
    final fullHeight = tester.getSize(frame).height;
    await tester.pump(const Duration(milliseconds: 80));
    final partiallyShown = tester.getSize(reveal).height;
    expect(partiallyShown, greaterThan(0));
    expect(partiallyShown, lessThan(fullHeight));
    setup.scroll.jumpTo(1650);
    await tester.pump(const Duration(milliseconds: 40));
    setup.scroll.jumpTo(600);
    await tester.pumpAndSettle();
    expect(tester.getSize(reveal).height, tester.getSize(frame).height);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'first text edit keeps the focused field below the revealed preview',
      (tester) async {
    final input = TextEditingController();
    final setup = await mount(tester, () {},
        configuration: (edited) => SizedBox(
            height: 800,
            child: Align(
                alignment: Alignment.topCenter,
                child: TextField(
                  key: const ValueKey('configuration-input'),
                  controller: input,
                  onChanged: (_) => edited.value = true,
                ))));
    setup.scroll.jumpTo(850);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('configuration-input')), 'Changed');
    await tester.pumpAndSettle();
    expect(
        tester.getTopLeft(find.byKey(const ValueKey('configuration-input'))).dy,
        greaterThanOrEqualTo(tester.getBottomRight(frame).dy));
    expect(input.text, 'Changed');
    expect(tester.takeException(), isNull);
    // Widget teardown owns the active text input; dispose the controller after it.
    addTearDown(input.dispose);
  });

  testWidgets(
      'font or image modals hide the pinned preview and restore the same renderer',
      (tester) async {
    var creations = 0;
    final setup = await mount(tester, () => creations++);
    setup.scroll.jumpTo(600);
    setup.edited.value = true;
    await tester.pumpAndSettle();
    final dismissed = showModalBottomSheet<void>(
        context: tester.element(frame),
        builder: (context) => TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done')));
    await tester.pumpAndSettle();
    expect(tester.getSize(frame).height, 400);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await dismissed;
    expect(tester.getSize(frame).height, lessThan(300));
    expect(creations, 1);
  });

  testWidgets(
      'keyboard reduces preview size and reduced motion skips the transition',
      (tester) async {
    final setup = await mount(tester, () {});
    setup.scroll.jumpTo(600);
    setup.edited.value = true;
    await tester.pumpAndSettle();
    final normalHeight = tester.getSize(frame).height;
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    expect(setup.scroll.offset, 600,
        reason: 'A focus scope is not an input field');
    expect(tester.getSize(frame).height, lessThan(normalHeight));
    setup.reduceMotion.value = true;
    setup.scroll.jumpTo(1650);
    await tester.pumpAndSettle();
    setup.scroll.jumpTo(600);
    await tester.pump();
    await tester.pump();
    expect(tester.getSize(reveal).height, tester.getSize(frame).height);
  });
}
