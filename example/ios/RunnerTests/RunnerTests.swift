import UIKit
import XCTest
import AdsFramework
import SafariServices
import GoogleMobileAds
@testable import adster_flutter_sdk

final class RunnerTests: XCTestCase {
  func testNativeMediaFillsSlotAcrossPipResizes() {
    let ad = StubNativeAd()
    let view = AdsterNativeMediaView.make(nativeAd: ad, frame: .zero)
    XCTAssertTrue(ad.registeredView === view)
    XCTAssertNotNil(ad.registeredAssets["mediaView"] ?? nil)
    for size in [CGSize(width: 120, height: 213),
                 CGSize(width: 360, height: 640),
                 CGSize(width: 120, height: 213)] {
      view.frame = CGRect(origin: .zero, size: size)
      view.setNeedsLayout()
      view.layoutIfNeeded()
      ad.mediaView?.superview?.layoutIfNeeded()
      XCTAssertEqual(ad.mediaView?.bounds.size, size)
      XCTAssertEqual(ad.mediaView?.superview?.bounds.size, size)
    }
    XCTAssertNil(view.headlineView)
    XCTAssertNil(view.bodyView)
    XCTAssertNil(view.ctaView)
    XCTAssertTrue(view.mediaView.subviews.contains { ($0 as? UILabel)?.text == "Ad" })
    XCTAssertTrue(ad.overlay.superview === view)
  }

  func testMediaCanMoveToRecreatedPlatformView() {
    let ad = StubNativeAd()
    let oldView = AdsterNativeMediaView.make(nativeAd: ad, frame: .zero)
    let newView = AdsterNativeMediaView.make(
      nativeAd: ad, frame: CGRect(x: 0, y: 0, width: 360, height: 640))
    newView.layoutIfNeeded()
    ad.mediaView?.superview?.layoutIfNeeded()
    XCTAssertFalse(ad.mediaView!.isDescendant(of: oldView))
    XCTAssertTrue(ad.mediaView!.isDescendant(of: newView))
    XCTAssertEqual(ad.mediaView?.bounds.size, newView.bounds.size)
  }

  func testURLLessClickActivatesMatchingAssetThenFallsBackToMedia() {
    let ad = StubNativeAd()
    let media = UIControl()
    ad.mediaView = media
    var mediaClicks = 0
    media.addAction(UIAction { _ in mediaClicks += 1 }, for: .touchUpInside)
    let view = AdsterNativeMediaView.make(nativeAd: ad, frame: .zero)
    let window = UIWindow()
    window.addSubview(view)
    let cta = UIControl()
    var ctaClicks = 0
    cta.addAction(UIAction { _ in ctaClicks += 1 }, for: .primaryActionTriggered)
    view.addSubview(cta)
    view.ctaView = cta

    func click(_ name: String) -> String {
      AdsterNativeClick.handle(component: name, ad: ad, view: view, host: nil)
    }
    XCTAssertEqual(click("callToAction"), "")
    XCTAssertEqual(ctaClicks, 1)
    XCTAssertEqual(mediaClicks, 0)
    for component in ["body", "headline", "logo", "ratingBar"] {
      XCTAssertEqual(click(component), "")
    }
    XCTAssertEqual(mediaClicks, 4)
    XCTAssertFalse(click("unknown").isEmpty)
    ad.landingUrl = "relative/path"
    XCTAssertEqual(click("body"), "")
    view.removeFromSuperview()
    XCTAssertFalse(click("headline").isEmpty)
    XCTAssertEqual(mediaClicks, 5)
    XCTAssertEqual(ad.recordedClicks, 0)
  }

  func testTouchOnlyNetworkKeepsMediaInsideRegisteredGoogleView() {
    let ad = StubNativeAd()
    let media = GoogleMobileAds.MediaView()
    ad.mediaView = media
    let googleView = GoogleMobileAds.NativeAdView()
    googleView.mediaView = media
    ad.overlay = googleView
    let view = AdsterNativeMediaView.make(nativeAd: ad, frame: .zero)
    XCTAssertTrue(media.isDescendant(of: googleView))
    XCTAssertTrue(googleView.isDescendant(of: view))
    XCTAssertTrue(view.mediaView.subviews.contains { ($0 as? UILabel)?.text == "Ad" })
  }

  func testManagedCTAIsRegisteredAndHasItsOwnTapArea() throws {
    let ad = StubNativeAd()
    ad.sdk = .gam
    ad.overrideClickHandling = false
    let googleView = AdapterNativeAdView()
    googleView.mediaView = ad.mediaView
    ad.overlay = googleView
    let view = AdsterNativeMediaView.make(nativeAd: ad, frame: .zero, showNativeCallToAction: true)
    let cta = try XCTUnwrap(view.ctaView as? UILabel)
    XCTAssertTrue((ad.registeredAssets["cta"] ?? nil) === cta)
    XCTAssertTrue(cta.isDescendant(of: googleView))
    XCTAssertEqual(cta.text, ad.callToAction)
    XCTAssertFalse(cta.isUserInteractionEnabled)
    for size in [CGSize(width: 120, height: 160), CGSize(width: 360, height: 400)] {
      view.frame = CGRect(origin: .zero, size: size)
      // The real adapter stretches its Google host to match the platform view.
      googleView.frame = view.bounds
      view.layoutIfNeeded()
      let ctaBounds = cta.convert(cta.bounds, to: view)
      let mediaBounds = view.mediaView.convert(view.mediaView.bounds, to: view)
      XCTAssertGreaterThan(ctaBounds.height, 0)
      XCTAssertEqual(ctaBounds.maxY, view.bounds.maxY)
      XCTAssertEqual(mediaBounds.maxY, ctaBounds.minY)
    }
    let replacement = AdsterNativeMediaView.make(nativeAd: ad, frame: view.bounds)
    XCTAssertNil(replacement.ctaView)
    XCTAssertFalse(cta.isDescendant(of: googleView))
    XCTAssertTrue(ad.mediaView!.isDescendant(of: replacement))
  }

  func testEmbeddedAdapterRegistrationUsesItsExactMediaOutlet() {
    // Simulate the public outlets of the GADNativeAdView loaded by AdsFramework.
    // The host pod's Swift class identity can differ for the same Objective-C API.
    let adapterView = AdapterNativeAdView()
    let ad = StubNativeAd()
    ad.overlay = adapterView
    adapterView.mediaView = ad.mediaView
    let view = AdsterNativeMediaView.make(nativeAd: ad, frame: .zero)
    XCTAssertTrue(view.mediaView.isDescendant(of: adapterView))
    XCTAssertTrue(view.mediaView.subviews.contains { ($0 as? UILabel)?.text == "Ad" })
    XCTAssertNil(AdsterNativeMediaView.googleAdView(in: view, mediaView: UIView()))
  }

  @MainActor
  func testInAppURLPresentsAboveModalInAdWindowAndRecordsOneClick() throws {
    let ad = StubNativeAd()
    ad.landingUrl = "https://example.com"
    ad.openUrlInApp = true
    let view = AdsterNativeMediaView.make(nativeAd: ad, frame: .zero)
    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    let window = UIWindow(windowScene: scene)
    let root = UIViewController()
    window.rootViewController = root
    window.isHidden = false
    defer { window.isHidden = true }
    root.view.addSubview(view)
    let modal = UIViewController()
    modal.modalPresentationStyle = .overFullScreen
    let shown = expectation(description: "existing modal presented")
    root.present(modal, animated: false) { shown.fulfill() }
    wait(for: [shown], timeout: 2)

    XCTAssertEqual(AdsterNativeClick.handle(component: "headline", ad: ad, view: view, host: nil), "")
    XCTAssertTrue(modal.presentedViewController is SFSafariViewController)
    XCTAssertEqual(ad.recordedClicks, 1)
  }
}

private final class AdapterNativeAdView: UIView {
  @objc var nativeAd: NSObject?
  @objc weak var mediaView: UIView?
}

private final class StubNativeAd: AdsFramework.MediationNativeAd {
  let adType: AdSterAdType = .native
  var sdk: SDK = .adster
  let ttl: Int64 = 60
  let eCPM: Double? = nil
  var eventCallbacks: MediationAdEventCallbacks?
  var eventDelegate: AdsFramework.MediationNativeAdEventDelegate?
  let headline: String? = "PVR"
  let body: String? = "PVR"
  let callToAction: String? = "PVR"
  let icon: String? = nil
  var landingUrl: String? = nil
  var openUrlInApp = false
  let starRating: Double? = nil
  let store: String? = nil
  let price: String? = nil
  let advertiser: String? = nil
  var mediaView: UIView? = UIView()
  let aspectRatio: CGFloat? = 360.0 / 640.0
  var overrideImpressionHandling = true
  var overrideClickHandling = true
  weak var registeredView: UIView?
  var registeredAssets: [String: UIView?] = [:]
  var overlay = UIView()
  var recordedClicks = 0

  func registerAdView(_ adView: UIView, clickableAssetViews: [String: UIView?]) {
    registeredView = adView
    registeredAssets = clickableAssetViews
    // Simulate a mediation adapter installing its own overlay at registration.
    adView.addSubview(overlay)
  }
  func recordNativeClick() { recordedClicks += 1 }
  func recordNativeImpression() {}
  func destroy() {}
}
