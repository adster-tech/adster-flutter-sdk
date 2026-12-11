import Flutter
import UIKit
import AdsFramework
import GoogleMobileAds

/// Content stays within the slot sized by Flutter, including during PIP resizes.
enum AdsterNativeMediaView {
    static func make(nativeAd: AdsFramework.MediationNativeAd, frame: CGRect,
                     flutterLayout: Bool = false) -> MediationNativeAdView {
        let adView = MediationNativeAdView()
        adView.frame = frame
        adView.clipsToBounds = true

        let content = NativeSlotContent()
        pin(content, to: adView)
        let mediaContainer = UIView()
        mediaContainer.clipsToBounds = true
        adView.mediaView = mediaContainer
        if flutterLayout {
            let cta = UIView()
            cta.isUserInteractionEnabled = false
            cta.isAccessibilityElement = true
            cta.accessibilityLabel = nativeAd.callToAction
            cta.accessibilityTraits = .button
            cta.isHidden = true
            content.addSubview(cta)
            adView.ctaView = cta
            content.addSubview(mediaContainer)
        } else {
            pin(mediaContainer, to: content)
        }

        // The adapter registers the actual CTA outlet when it binds the Google ad.
        adView.setNativeAd(nativeAd: nativeAd)
        let mediaView = nativeAd.mediaView
        if let googleView = googleAdView(in: adView, mediaView: mediaView) {
            // An adapter may move its Google view from an earlier Flutter slot.
            googleView.subviews.compactMap { $0 as? NativeSlotContent }.forEach { $0.removeFromSuperview() }
            pin(content, to: googleView)
            googleView.sendSubviewToBack(content)
        }
        if let mediaView {
            mediaView.removeFromSuperview()
            pin(mediaView, to: mediaContainer)
        }

        let badge = UILabel()
        badge.text = "Ad"
        badge.font = .systemFont(ofSize: 11, weight: .semibold)
        badge.textColor = .white
        badge.backgroundColor = UIColor.black.withAlphaComponent(0.7)
        badge.textAlignment = .center
        badge.translatesAutoresizingMaskIntoConstraints = false
        mediaContainer.addSubview(badge)
        NSLayoutConstraint.activate([
            badge.leadingAnchor.constraint(equalTo: mediaContainer.leadingAnchor, constant: 4),
            badge.topAnchor.constraint(equalTo: mediaContainer.topAnchor, constant: 4),
            badge.widthAnchor.constraint(equalToConstant: 28),
            badge.heightAnchor.constraint(equalToConstant: 18)
        ])
        return adView
    }

    static func googleAdView(in adView: MediationNativeAdView, mediaView: UIView?) -> UIView? {
        guard let mediaView else { return nil }
        // Adster 1.8.2 embeds Google Mobile Ads. A Swift cast can miss the
        // adapter's copy of GADNativeAdView when the host also links the pod.
        // Identify the registered view by its public outlet and the exact media instance.
        return adView.subviews.first { view in
            view.responds(to: #selector(getter: GoogleMobileAds.NativeAdView.nativeAd)) &&
            view.responds(to: #selector(getter: GoogleMobileAds.NativeAdView.mediaView)) &&
            view.value(forKey: #keyPath(NativeAdView.mediaView)) as? UIView === mediaView
        }
    }

    private static func pin(_ child: UIView, to parent: UIView) {
        child.translatesAutoresizingMaskIntoConstraints = false
        parent.addSubview(child)
        NSLayoutConstraint.activate([
            child.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            child.topAnchor.constraint(equalTo: parent.topAnchor),
            child.bottomAnchor.constraint(equalTo: parent.bottomAnchor)
        ])
    }
}

private final class NativeSlotContent: UIView {}

/// The channel belongs to one platform-view instance, including across remounts.
final class AdsterNativeCardLayout: UIView {
    private let channel: FlutterMethodChannel

    init(messenger: FlutterBinaryMessenger, id: Int64, view: MediationNativeAdView) {
        channel = FlutterMethodChannel(name: "adster.channel:native_layout/\(id)", binaryMessenger: messenger)
        super.init(frame: view.frame)
        clipsToBounds = true
        view.isHidden = true
        addSubview(view)
        channel.setMethodCallHandler { [weak view] call, result in
            guard call.method == "layout" else { result(FlutterMethodNotImplemented); return }
            if let view, let values = call.arguments as? [NSNumber] {
                Self.apply(values.map { CGFloat($0.doubleValue) }, to: view)
            }
            result(nil)
        }
    }

    static func apply(_ values: [CGFloat], to view: MediationNativeAdView) {
        guard values.count == 8, values.allSatisfy({ $0.isFinite }) else { return }
        let media = CGRect(x: values[0], y: values[1], width: values[2], height: values[3])
        let cta = CGRect(x: values[4], y: values[5], width: values[6], height: values[7])
        // Flutter can give the builder the entire screen for a floating PIP.
        // Register only the rectangle occupied by this ad's visible assets.
        let bounds = media.isEmpty ? cta : (cta.isEmpty ? media : media.union(cta))
        view.frame = bounds
        view.isHidden = bounds.isEmpty
        view.mediaView.frame = media.offsetBy(dx: -bounds.minX, dy: -bounds.minY)
        view.mediaView.isHidden = media.isEmpty
        view.ctaView.frame = cta.offsetBy(dx: -bounds.minX, dy: -bounds.minY)
        view.ctaView.isHidden = cta.isEmpty
    }

    required init?(coder: NSCoder) { return nil }

    deinit { channel.setMethodCallHandler(nil) }
}
