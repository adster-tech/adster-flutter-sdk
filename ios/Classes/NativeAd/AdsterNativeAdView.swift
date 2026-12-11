import Flutter
import AdsFramework

class AdsterNativeAdView: NSObject, FlutterPlatformView {
    private let platformView: UIView

    init(frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?, messenger: FlutterBinaryMessenger, adBridge: AdsterNativeAdBridge) {
        if let args = args as? [String: Any], let widgetId = args["widgetId"] as? String,
           let owner = adBridge.getNativeAd(widgetId: widgetId), let ad = owner.mediaView() {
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
