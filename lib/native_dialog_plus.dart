import 'dart:async';
import 'package:flutter/services.dart';

/// DTO for a UIAlertAction
class NativeDialogPlusAction {
  /// Text of the action which is displayed
  final String text;

  /// Style of the action
  final NativeDialogPlusActionStyle style;

  /// Callback when the user clicks the action
  /// If this and [onTextPressed] are null, then the action is disabled
  final VoidCallback? onPressed;

  /// Callback with the trimmed text of the dialog's [NativeDialogPlusTextField]
  /// when the user clicks the action.
  /// The action is only enabled while the text satisfies
  /// [NativeDialogPlusTextField.minLength].
  final ValueChanged<String>? onTextPressed;

  NativeDialogPlusAction({
    required this.text,
    this.style = NativeDialogPlusActionStyle.defaultStyle,
    this.onPressed,
    this.onTextPressed,
  });

  /// Get if the action is enabled or not
  bool get enabled => onPressed != null || onTextPressed != null;

  Map<dynamic, dynamic> toJson() {
    return {
      "text": text,
      "style": style.index,
      "enabled": enabled,
      "requiresText": onTextPressed != null,
      "destructive": style == NativeDialogPlusActionStyle.destructive
    };
  }
}

/// A text field shown in an alert, supported on iOS and Android.
class NativeDialogPlusTextField {
  /// Text the field starts with, selected so typing replaces it.
  final String text;

  /// Placeholder shown while the field is empty.
  final String? placeholder;

  /// Minimum trimmed length before actions with
  /// [NativeDialogPlusAction.onTextPressed] are enabled.
  final int minLength;

  /// Maximum number of characters the field accepts.
  final int? maxLength;

  const NativeDialogPlusTextField({
    this.text = '',
    this.placeholder,
    this.minLength = 1,
    this.maxLength,
  });

  Map<dynamic, dynamic> toJson() {
    return {
      "text": text,
      "placeholder": placeholder,
      "minLength": minLength,
      "maxLength": maxLength,
    };
  }
}

/// Enum mapping for the [UIAlertController.Style](https://developer.apple.com/documentation/uikit/uialertcontroller/style)
enum NativeDialogPlusStyle {
  /// An action sheet displayed by the view controller that presented it.
  /// Is the native equivalent to [CupertinoActionSheet](https://api.flutter.dev/flutter/cupertino/CupertinoActionSheet-class.html)
  actionSheet,

  /// An alert displayed modally for the app.
  /// Is the native equivalent to [CupertinoAlertDialog](https://api.flutter.dev/flutter/cupertino/CupertinoAlertDialog-class.html)
  alert
}

/// Enum mapping for the [UIAlertAction.Style](https://developer.apple.com/documentation/uikit/uialertaction/style)
enum NativeDialogPlusActionStyle {
  /// Apply the default style to the action’s action.
  defaultStyle,

  /// Apply a style that indicates the action cancels the operation and leaves things unchanged.
  cancel,

  /// Apply a style that indicates the action might change or delete data.
  destructive,
}

class NativeDialogPlus {
  static const MethodChannel _channel = MethodChannel('native_dialog_plus');

  /// Title of the dialog
  final String? title;

  /// Main content of the dialog
  final String? message;

  /// Style of the dialog, which determines if it is the native equivalent to a [CupertinoAlertDialog](https://api.flutter.dev/flutter/cupertino/CupertinoAlertDialog-class.html) or [CupertinoActionSheet](https://api.flutter.dev/flutter/cupertino/CupertinoActionSheet-class.html)
  final NativeDialogPlusStyle style;

  /// List of actions that the dialog has.
  /// Please note that if there is no action, the user cannot close the dialog unless he closes the whole app.
  /// The same also applies when all actions are disabled (`onPressed` is null)
  /// **IMPORTANT**
  /// Android is limited to the maximum of 3 actions one of each NativeDialogPlusActionStyle style
  /// therefore its limited to one defaultStyle, cancel and destructive each, the order of the actions in the list does not change the position in the dialog.
  final List<NativeDialogPlusAction> actions;

  /// Whether the dialog can be dismissed by tapping outside of it (Android only).
  /// Defaults to `true`.
  final bool cancelable;

  /// Text field shown in the dialog. Only supported with
  /// [NativeDialogPlusStyle.alert] on iOS and Android.
  final NativeDialogPlusTextField? textField;

  NativeDialogPlus({
    this.title,
    this.message,
    this.style = NativeDialogPlusStyle.alert,
    required this.actions,
    this.cancelable = true,
    this.textField,
  });

  /// Shows the native iOS Dialog and calls the specific `onPressed` handler
  ///
  /// [WrongPlatformException] if `.show()` was not called on a iOS Platform
  Future<void> show() async {
    final result = await _channel.invokeMethod<Object?>("showDialog", {
      "title": title,
      "message": message,
      "style": style.index,
      "actions": [for (var action in actions) action.toJson()],
      "cancelable": cancelable,
      "textField": textField?.toJson(),
    });
    final (index, text) = switch (result) {
      {'index': int index, 'text': String text} => (index, text),
      int index => (index, textField?.text ?? ''),
      _ => (-1, ''),
    };
    if (index < 0 || index >= actions.length) return;
    final action = actions[index];
    if (action.onTextPressed case final onTextPressed?) {
      onTextPressed(text.trim());
    } else {
      action.onPressed?.call();
    }
  }
}
