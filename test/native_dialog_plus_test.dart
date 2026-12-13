import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_dialog_plus/native_dialog_plus.dart';

void main() {
  const channel = MethodChannel('native_dialog_plus');

  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<dynamic, dynamic> arguments;

  void respondWith(Object? response) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      arguments = call.arguments as Map<dynamic, dynamic>;
      return response;
    });
  }

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('calls onPressed of the tapped action', () async {
    respondWith(1);
    final pressed = <int>[];

    await NativeDialogPlus(
      actions: [
        NativeDialogPlusAction(text: 'A', onPressed: () => pressed.add(0)),
        NativeDialogPlusAction(text: 'B', onPressed: () => pressed.add(1)),
      ],
    ).show();

    expect(pressed, [1]);
    expect(arguments['textField'], isNull);
  });

  test('does nothing when dismissed', () async {
    respondWith(-1);
    var pressed = false;

    await NativeDialogPlus(
      actions: [
        NativeDialogPlusAction(text: 'A', onPressed: () => pressed = true),
      ],
    ).show();

    expect(pressed, isFalse);
  });

  test('sends the text field and passes the trimmed text', () async {
    respondWith({'index': 1, 'text': '  Biscuit '});
    String? submitted;

    await NativeDialogPlus(
      textField: const NativeDialogPlusTextField(
        text: 'Peanut',
        placeholder: 'Name',
        minLength: 3,
        maxLength: 11,
      ),
      actions: [
        NativeDialogPlusAction(text: 'Cancel', onPressed: () {}),
        NativeDialogPlusAction(
          text: 'Rename',
          onTextPressed: (text) => submitted = text,
        ),
      ],
    ).show();

    expect(submitted, 'Biscuit');
    expect(arguments['textField'], {
      'text': 'Peanut',
      'placeholder': 'Name',
      'minLength': 3,
      'maxLength': 11,
    });
    expect((arguments['actions'] as List)[1]['requiresText'], isTrue);
  });

  test('falls back to the initial text without native support', () async {
    respondWith(0);
    String? submitted;

    await NativeDialogPlus(
      textField: const NativeDialogPlusTextField(text: 'Peanut'),
      actions: [
        NativeDialogPlusAction(
          text: 'OK',
          onTextPressed: (text) => submitted = text,
        ),
      ],
    ).show();

    expect(submitted, 'Peanut');
  });
}
