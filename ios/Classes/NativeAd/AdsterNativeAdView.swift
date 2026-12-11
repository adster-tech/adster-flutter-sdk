import Flutter
import AdsFramework

class AdsterNativeAdView: NSObject, FlutterPlatformView {
    private let platformView: UIView

    init(frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?, adBridge: AdsterNativeAdBridge) {
        if let args = args as? [String: Any], let widgetId = args["widgetId"] as? String,
           let owner = adBridge.getNativeAd(widgetId: widgetId), let ad = owner.mediaView() {
            let view = AdsterNativeMediaView.make(
                nativeAd: ad, frame: frame,
                showNativeCallToAction: args["showNativeCallToAction"] as? Bool ?? false
            )
            owner.registeredView = view
            platformView = view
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
