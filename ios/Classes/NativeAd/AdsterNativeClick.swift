import AdsFramework
import GoogleMobileAds
import SafariServices

enum AdsterNativeClick {
    // Flutter invokes both native click channels on the main thread.
    static func handle(component: String, ad: AdsFramework.MediationNativeAd?, view: MediationNativeAdView?,
                       host: UIViewController?) -> String {
        guard let ad else { return "Native ad is no longer loaded" }
        let googleView = view.flatMap { AdsterNativeMediaView.googleAdView(in: $0, mediaView: ad.mediaView) }
        func googleAsset(_ key: String) -> UIView? {
            guard let googleView, googleView.responds(to: NSSelectorFromString(key)) else { return nil }
            return googleView.value(forKey: key) as? UIView
        }

        let asset: UIView?
        switch component {
        case "headline": asset = view?.headlineView ?? googleAsset(#keyPath(NativeAdView.headlineView))
        case "body": asset = view?.bodyView ?? googleAsset(#keyPath(NativeAdView.bodyView))
        case "callToAction": asset = view?.ctaView ?? googleAsset(#keyPath(NativeAdView.callToActionView))
        case "logo": asset = googleAsset(#keyPath(NativeAdView.iconView))
        case "ratingBar": asset = googleAsset(#keyPath(NativeAdView.starRatingView))
        default: return "Unknown native ad component \(component)"
        }

        if let url = destinationURL(ad.landingUrl) {
            ad.recordNativeClick()
            let window = view?.window ?? host?.viewIfLoaded?.window
                ?? host.flatMap { visibleController(from: $0).viewIfLoaded?.window }
            if ad.openUrlInApp, isWebURL(url), let window,
               let root = window.rootViewController, !window.isHidden {
                let presenter = visibleController(from: root)
                if presenter.viewIfLoaded?.window === window,
                   !presenter.isBeingDismissed, presenter.transitionCoordinator == nil {
                    presenter.present(SFSafariViewController(url: url), animated: true)
                    return ""
                }
            }
            UIApplication.shared.open(url) { opened in
                if !opened { NSLog("Adster could not open the native ad destination") }
            }
            return ""
        }

        // Network-owned ads may expose an asset or media action without a URL.
        // Only activate registered views. A player or AdChoices button below one
        // of these views has its own action and must never receive this click.
        guard let view, view.window != nil else { return "Native ad view is not mounted" }
        var attempted = Set<ObjectIdentifier>()
        for case let target? in [asset, ad.mediaView, view.mediaView, googleView, view] {
            guard target.isDescendant(of: view), attempted.insert(ObjectIdentifier(target)).inserted else { continue }
            if activate(target) { return "" }
        }
        return "This ad requires a direct tap on its native view"
    }

    private static func destinationURL(_ value: String?) -> URL? {
        guard let value, let url = URL(string: value), url.scheme != nil else { return nil }
        if isWebURL(url), (url.host ?? "").isEmpty { return nil }
        return url
    }

    private static func isWebURL(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        return scheme == "http" || scheme == "https"
    }

    private static func activate(_ view: UIView) -> Bool {
        if let control = view as? UIControl {
            guard control.isEnabled else { return false }
            for event: UIControl.Event in [.primaryActionTriggered, .touchUpInside]
            where control.allControlEvents.contains(event) {
                control.sendActions(for: event)
                return true
            }
        }
        return view.accessibilityActivate()
    }

    static func hostingController(_ flutterController: UIViewController?) -> UIViewController? {
        if let flutterController { return flutterController }
        let activeWindows = UIApplication.shared.connectedScenes.compactMap { scene -> UIWindow? in
            guard scene.activationState == .foregroundActive else { return nil }
            return (scene as? UIWindowScene)?.keyWindow
        }
        guard activeWindows.count == 1 else { return nil }
        return activeWindows.first?.rootViewController
    }

    static func visibleController(from controller: UIViewController) -> UIViewController {
        if let presented = controller.presentedViewController {
            return visibleController(from: presented)
        }
        if let navigation = controller as? UINavigationController, let visible = navigation.visibleViewController {
            return visibleController(from: visible)
        }
        if let tabs = controller as? UITabBarController, let selected = tabs.selectedViewController {
            return visibleController(from: selected)
        }
        return controller
    }
}
