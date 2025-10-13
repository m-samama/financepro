import UIKit
import Flutter
import StoreKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let iapChannelName = "com.financetracker.prosperpro/iap"
  
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    
    // Set up method channel for IAP operations
    let controller: FlutterViewController = window?.rootViewController as! FlutterViewController
    let methodChannel = FlutterMethodChannel(name: iapChannelName, binaryMessenger: controller.binaryMessenger)
    
    methodChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "presentCodeRedemptionSheet" else {
        result(FlutterMethodNotImplemented)
        return
      }
      
      // Ensure we're on the main thread for StoreKit operations
      DispatchQueue.main.async {
        if #available(iOS 14.0, *) {
          NSLog("📱 [AppDelegate] Presenting Apple code redemption sheet")
          SKPaymentQueue.default().presentCodeRedemptionSheet()
          result(nil)
        } else {
          NSLog("⚠️ [AppDelegate] Code redemption sheet requires iOS 14+")
          result(FlutterError(
            code: "UNAVAILABLE",
            message: "Offer code redemption requires iOS 14 or later",
            details: nil
          ))
        }
      }
    }
    
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
