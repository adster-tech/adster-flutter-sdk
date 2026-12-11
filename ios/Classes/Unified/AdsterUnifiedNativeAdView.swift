import Flutter
import AdsFramework

class AdsterUnifiedNativeAdView: NSObject, FlutterPlatformView {
    private let platformView: UIView

    init(frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?, messenger: FlutterBinaryMessenger, adBridge: AdsterUnifiedAdBridge) {
        if let args = args as? [String: Any], let widgetId = args["widgetId"] as? String,
           let owner = adBridge.getUnifiedAd(widgetId: widgetId), let ad = owner.nativeAd() {
            let flutterLayout = args["flutterLayout"] as? Bool == true
            let view = AdsterNativeMediaView.make(
                nativeAd: ad, frame: frame,
                flutterLayout: flutterLayout
            )
            if flutterLayout {
                platformView = AdsterNativeCardLayout(messenger: messenger, id: viewId, view: view)
            } else {
                platformView = view
            }
            owner.registeredView = view
        } else {
            let placeholder = UIView(frame: frame)
            placeholder.backgroundColor = .lightGray
            platformView = placeholder
        }
        super.init()
    }

    func view() -> UIView {
        platformView
    }
}
