import UIKit
import AdsFramework
import GoogleMobileAds

/// Content stays within the slot sized by Flutter, including during PIP resizes.
enum AdsterNativeMediaView {
    static func make(nativeAd: AdsFramework.MediationNativeAd, frame: CGRect,
                     showNativeCallToAction: Bool = false) -> MediationNativeAdView {
        let adView = MediationNativeAdView()
        adView.frame = frame
        adView.clipsToBounds = true

        let content = NativeSlotContent()
        pin(content, to: adView)
        let mediaContainer = UIView()
        mediaContainer.clipsToBounds = true
        adView.mediaView = mediaContainer
        var mediaBottom = content.bottomAnchor
        if showNativeCallToAction, !nativeAd.overrideClickHandling,
           nativeAd.sdk == .gam || nativeAd.sdk == .admob,
           let title = nativeAd.callToAction, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let cta = UILabel()
            cta.text = title
            cta.textAlignment = .center
            cta.font = .preferredFont(forTextStyle: .headline)
            cta.adjustsFontForContentSizeCategory = true
            cta.backgroundColor = .systemBlue
            cta.textColor = .white
            cta.isAccessibilityElement = true
            cta.accessibilityTraits = .button
            // Google handles the touch in its registered parent.
            cta.isUserInteractionEnabled = false
            cta.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(cta)
            let preferredHeight = cta.heightAnchor.constraint(equalToConstant: 44)
            preferredHeight.priority = .defaultHigh
            NSLayoutConstraint.activate([
                cta.leadingAnchor.constraint(equalTo: content.leadingAnchor),
                cta.trailingAnchor.constraint(equalTo: content.trailingAnchor),
                cta.bottomAnchor.constraint(equalTo: content.bottomAnchor),
                cta.heightAnchor.constraint(lessThanOrEqualTo: content.heightAnchor, multiplier: 0.4),
                preferredHeight
            ])
            adView.ctaView = cta
            mediaBottom = cta.topAnchor
        }
        pin(mediaContainer, to: content, bottom: mediaBottom)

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
        let attributionHost = mediaContainer
        attributionHost.addSubview(badge)
        NSLayoutConstraint.activate([
            badge.leadingAnchor.constraint(equalTo: attributionHost.leadingAnchor, constant: 4),
            badge.topAnchor.constraint(equalTo: attributionHost.topAnchor, constant: 4),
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

    private static func pin(_ child: UIView, to parent: UIView, bottom: NSLayoutYAxisAnchor? = nil) {
        child.translatesAutoresizingMaskIntoConstraints = false
        parent.addSubview(child)
        NSLayoutConstraint.activate([
            child.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            child.topAnchor.constraint(equalTo: parent.topAnchor),
            child.bottomAnchor.constraint(equalTo: bottom ?? parent.bottomAnchor)
        ])
    }
}

private final class NativeSlotContent: UIView {}
