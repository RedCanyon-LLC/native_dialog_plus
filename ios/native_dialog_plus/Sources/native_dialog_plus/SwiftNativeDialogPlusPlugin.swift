import Flutter
import UIKit

// Exposed to the Objective-C runtime as `NativeDialogPlusPlugin` (the pluginClass
// in pubspec.yaml) so GeneratedPluginRegistrant resolves it without an ObjC shim.
@objc(NativeDialogPlusPlugin)
public class SwiftNativeDialogPlusPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "native_dialog_plus", binaryMessenger: registrar.messenger())
    let instance = SwiftNativeDialogPlusPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "showDialog":
      if let error = tryBlock({ self.showDialog(call, result) }) {
        result(FlutterError(code: "DIALOG_ERROR", message: error.localizedDescription, details: nil))
        return
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private var textFieldHandler: TextFieldHandler?

  private var controller: UIViewController? {
    return UIApplication.shared.keyWindow?.rootViewController
  }

  private var okText: String {
    return NSLocalizedString("OK", comment: "OK")
  }

  private var cancelText: String {
    return NSLocalizedString("Cancel", comment: "Cancel")
  }

  private var unavailableError: FlutterError {
    return FlutterError(code: "UNAVAILABLE", message: "Native alert is unavailable", details: nil)
  }
  private var invalidStyleError: FlutterError {
    return FlutterError(
      code: "INVALID_STYLE", message: "Given index for style is invalid", details: nil)
  }

  private func indexToActionStyle(_ index: Int) -> UIAlertAction.Style? {
    switch index {
    case 0:
      return .default
    case 1:
      return .cancel
    case 2:
      return .destructive
    default:
      return nil
    }
  }

  private func indexToAlertStyle(_ index: Int) -> UIAlertController.Style? {
    switch index {
    case 0:
      return .actionSheet
    case 1:
      return .alert
    default:
      return nil
    }
  }

  private func showDialog(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as! NSDictionary
    let title = args.value(forKey: "title") as? String ?? nil
    let message = args.value(forKey: "message") as? String ?? nil
    let style = args.value(forKey: "style") as! Int

    var alertStyle = indexToAlertStyle(style)
    if alertStyle == nil {
      result(invalidStyleError)
      return
    }

    // Check if the device is an iPad and the style is .actionSheet
    // .actionSheet is not supported on iPadOS since 13.2
    if UIDevice.current.userInterfaceIdiom == .pad && alertStyle == .actionSheet {
      alertStyle = .alert
    }

    let alert = UIAlertController(title: title, message: message, preferredStyle: alertStyle!)

    var handler: TextFieldHandler?
    if alertStyle == .alert, let textFieldArgs = args.value(forKey: "textField") as? NSDictionary {
      let textHandler = TextFieldHandler(
        minLength: textFieldArgs.value(forKey: "minLength") as? Int ?? 1,
        maxLength: textFieldArgs.value(forKey: "maxLength") as? Int)
      alert.addTextField { field in
        field.text = textFieldArgs.value(forKey: "text") as? String
        field.placeholder = textFieldArgs.value(forKey: "placeholder") as? String
        field.autocapitalizationType = .words
        field.clearButtonMode = .whileEditing
        field.delegate = textHandler
        field.addTarget(
          textHandler, action: #selector(TextFieldHandler.textChanged(_:)),
          for: .editingChanged)
        textHandler.field = field
      }
      handler = textHandler
    }
    textFieldHandler = handler
    let hasTextField = handler != nil

    let actions = args.value(forKey: "actions") as! [NSDictionary]

    for (index, action) in actions.enumerated() {
      let title = action.value(forKey: "text") as! String
      let enabled = action.value(forKey: "enabled") as! Bool
      let requiresText = action.value(forKey: "requiresText") as? Bool ?? false

      var actionStyle = indexToActionStyle(action.value(forKey: "style") as! Int)
      if actionStyle == nil {
        result(invalidStyleError)
        return
      }

      let alertAction = UIAlertAction(
        title: title, style: actionStyle!,
        handler: { [weak self, weak alert] _ in
          if hasTextField {
            result(["index": index, "text": alert?.textFields?.first?.text ?? ""])
          } else {
            result(index)
          }
          self?.textFieldHandler = nil
        })
      alertAction.isEnabled = enabled
      if enabled && requiresText {
        handler?.textActions.append(alertAction)
      }
      alert.addAction(alertAction)

    }
    handler?.updateActions()

    guard let controller = controller else {
      result(unavailableError)
      return
    }
    controller.present(alert, animated: true) {
      handler?.field?.selectAll(nil)
    }
  }

}

/// Caps the alert's text field at `maxLength` and enables the actions that
/// need text once the trimmed text has `minLength` characters.
class TextFieldHandler: NSObject, UITextFieldDelegate {
  let minLength: Int
  let maxLength: Int?
  weak var field: UITextField?
  var textActions: [UIAlertAction] = []

  init(minLength: Int, maxLength: Int?) {
    self.minLength = minLength
    self.maxLength = maxLength
  }

  @objc func textChanged(_ field: UITextField) {
    updateActions()
  }

  func updateActions() {
    let trimmed = (field?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    for action in textActions {
      action.isEnabled = trimmed.count >= minLength
    }
  }

  func textField(
    _ textField: UITextField, shouldChangeCharactersIn range: NSRange,
    replacementString string: String
  ) -> Bool {
    guard let maxLength = maxLength,
      let current = textField.text,
      let textRange = Range(range, in: current)
    else { return true }
    return current.replacingCharacters(in: textRange, with: string).count <= maxLength
  }
}

/// Runs `block`, returning any thrown Swift error instead of propagating it.
/// Replaces the Objective-C `tryBlock` helper that a SwiftPM (single-language)
/// target can no longer host alongside Swift sources.
func tryBlock(_ block: () throws -> Void) -> Error? {
  do {
    try block()
    return nil
  } catch {
    return error
  }
}
