import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late String code;
  late List<String> completed;
  late int invalidPastes;

  Future<void> pumpField(WidgetTester tester) async {
    code = '';
    completed = [];
    invalidPastes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmeOtpField(
            onChanged: (value) => code = value,
            onCompleted: completed.add,
            onInvalidPaste: () => invalidPastes++,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Finder box(int index) => find.byType(TextField).at(index);

  int focusedBox(WidgetTester tester) => tester
      .widgetList<TextField>(find.byType(TextField))
      .toList()
      .indexWhere((field) => field.focusNode!.hasFocus);

  List<String> digits(WidgetTester tester) => tester
      .widgetList<TextField>(find.byType(TextField))
      .map((field) => field.controller!.text)
      .toList();

  /// Types into whichever box has the focus, as a keyboard does.
  Future<void> type(WidgetTester tester, String text) async {
    for (final char in text.split('')) {
      final field = tester.widget<TextField>(box(focusedBox(tester)));
      final value = field.controller!.value;
      final at = value.selection.isValid
          ? value.selection
          : TextSelection.collapsed(offset: value.text.length);
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: at.textBefore(value.text) + char + at.textAfter(value.text),
          selection: TextSelection.collapsed(offset: at.start + 1),
        ),
      );
      await tester.pump();
    }
  }

  Future<void> paste(WidgetTester tester, int index, String text) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async =>
          call.method == 'Clipboard.getData' ? {'text': text} : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final editable = tester.state<EditableTextState>(
      find.descendant(of: box(index), matching: find.byType(EditableText)),
    );
    await editable.pasteText(SelectionChangedCause.keyboard);
    await tester.pump();
  }

  testWidgets('typing moves the focus box by box and completes once', (
    tester,
  ) async {
    await pumpField(tester);
    expect(focusedBox(tester), 0);
    await type(tester, '12');
    expect(focusedBox(tester), 2);
    expect(code, '12');
    await type(tester, '3456');
    expect(completed, ['123456']);
    expect(focusedBox(tester), -1);
  });

  testWidgets('ignores characters that are not digits', (tester) async {
    await pumpField(tester);
    await type(tester, 'a');
    expect(focusedBox(tester), 0);
    expect(code, '');
  });

  testWidgets('typing over a filled box replaces it and moves on', (
    tester,
  ) async {
    await pumpField(tester);
    await type(tester, '12');
    for (final digit in ['7', '7']) {
      await tester.tap(box(0));
      await tester.pump();
      await type(tester, digit);
      expect(digits(tester).first, '7');
      expect(focusedBox(tester), 1);
    }
  });

  testWidgets('backspace deletes and steps back', (tester) async {
    await pumpField(tester);
    await type(tester, '123');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(code, '12');
    expect(focusedBox(tester), 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(code, '1');
    expect(focusedBox(tester), 1);
  });

  testWidgets('a soft keyboard delete steps back', (tester) async {
    await pumpField(tester);
    await type(tester, '12');
    await tester.tap(box(1));
    await tester.pump();
    tester.testTextInput.updateEditingValue(TextEditingValue.empty);
    await tester.pump();
    expect(code, '1');
    expect(focusedBox(tester), 0);
  });

  testWidgets('arrow keys move between boxes', (tester) async {
    await pumpField(tester);
    await type(tester, '12');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(focusedBox(tester), 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(focusedBox(tester), 2);
  });

  for (final text in ['123456', '123 456', '123-456\n', 'Code: 123456']) {
    testWidgets('pastes "${text.trim()}"', (tester) async {
      await pumpField(tester);
      await paste(tester, 0, text);
      expect(digits(tester), ['1', '2', '3', '4', '5', '6']);
      expect(completed, ['123456']);
    });
  }

  testWidgets('a paste into a filled middle box replaces the whole code', (
    tester,
  ) async {
    await pumpField(tester);
    await type(tester, '98');
    await tester.tap(box(1));
    await tester.pump();
    await paste(tester, 1, '123456');
    expect(completed, ['123456']);
  });

  testWidgets('an invalid paste changes nothing and is reported', (
    tester,
  ) async {
    await pumpField(tester);
    await type(tester, '9');
    await paste(tester, 1, '12345');
    expect(digits(tester), ['9', '', '', '', '', '']);
    expect(invalidPastes, 1);
    expect(completed, isEmpty);
  });

  testWidgets('fits a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(280, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpField(tester);
    expect(tester.takeException(), isNull);
  });
}
