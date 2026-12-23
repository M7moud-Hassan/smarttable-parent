import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      FlutterMethodChannel(
        name: "smartble_parent/app_icon",
        binaryMessenger: controller.binaryMessenger
      ).setMethodCallHandler { call, result in
        switch call.method {
        case "isSupported":
          result(UIApplication.shared.supportsAlternateIcons)
        case "getIcon":
          result(Self.iconKey(for: UIApplication.shared.alternateIconName))
        case "setIcon":
          let key = (call.arguments as? [String: Any])?["key"] as? String ?? "default"
          Self.setIcon(key: key, result: result)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// مفتاح المناسبة في دارت -> اسم الـ appiconset في Assets.xcassets.
  ///
  /// الأسماء مُعلَنة في ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES داخل
  /// إعدادات هدف Runner الثلاثة؛ ومن لم يُعلَن هناك لا يوجد وقت التشغيل مهما
  /// كانت صورته في المشروع، فيفشل التبديل إليه بخطأ غامض.
  private static let alternateIcons: [String: String] = [
    "hijri_new_year": "AppIconHijriNewYear",
    "ramadan": "AppIconRamadan",
    "eid": "AppIconEid",
    "school_start": "AppIconSchoolStart",
    "national_day": "AppIconNationalDay",
  ]

  private static func iconKey(for iconName: String?) -> String {
    guard let name = iconName else { return "default" }
    return alternateIcons.first { $0.value == name }?.key ?? "default"
  }

  private static func setIcon(key: String, result: @escaping FlutterResult) {
    guard UIApplication.shared.supportsAlternateIcons else {
      result(false)
      return
    }
    let wanted: String? = (key == "default") ? nil : alternateIcons[key]
    if key != "default" && wanted == nil {
      result(FlutterError(
        code: "unknown_icon", message: "مفتاح أيقونة غير معروف: \(key)", details: nil))
      return
    }
    // الفحص قبل الاستدعاء ليس تحسينًا: كل استدعاء ناجح يُظهر تنبيه النظام
    // «لقد غيّرت أيقونة ...» -- ويُظهره حتى حين تكون الأيقونة المطلوبة هي
    // الحالية نفسها. فبلا هذا السطر يرى المستخدم التنبيه كل مرة يفتح فيها
    // التطبيق طوال رمضان.
    if UIApplication.shared.alternateIconName == wanted {
      result(false)
      return
    }
    // الاستدعاء يلزمه الخيط الرئيس والتطبيق في المقدّمة؛ من الخلفية يفشل
    // دائمًا، ولهذا يؤجّله AppIconService في دارت إلى ما بعد أول إطار.
    DispatchQueue.main.async {
      UIApplication.shared.setAlternateIconName(wanted) { error in
        if let error = error {
          NSLog("[أيقونة] تعذّر التبديل: %@", error.localizedDescription)
          result(FlutterError(
            code: "icon_failed", message: error.localizedDescription, details: nil))
        } else {
          result(true)
        }
      }
    }
  }
}
