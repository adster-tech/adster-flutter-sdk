import Flutter
import UIKit
import AdsFramework

class AdsterUnifiedAd : NSObject{
    
    private var widgetId: String
    private var placementId: String
    private var publisherProvidedId: String?
    var isAdLoaded: Bool = false
    private var customTargetingParams: [String: [String]]?
    private var adClickChannel: FlutterMethodChannel
    private var adLoadChannel: FlutterMethodChannel
    private var nativeAdView: AdsFramework.MediationNativeAd?
    private var bannerAdView: MediationBannerAd?
    private var customNativeAdView: AdsFramework.MediationNativeCustomFormatAd?
    weak var registeredView: MediationNativeAdView?
    private weak var host: UIViewController?
    var onNativeAdLoadComplete: ((String,AdsFramework.MediationNativeAd) -> Void)?
    var onBannerAdLoadComplete: ((String, MediationBannerAd) -> Void)?
    var onCustomNativeAdLoadComplete: ((String, AdsFramework.MediationNativeCustomFormatAd) -> Void)?
    var onAdLoadFailed: ((String) -> Void)?
    
    init(widgetId: String,placementId: String, adClickChannel: FlutterMethodChannel, adLoadChannel: FlutterMethodChannel,publisherProvidedId: String?,customTargetingParams: [String: [String]]?) {
        self.widgetId = widgetId
        self.adClickChannel = adClickChannel
        self.adLoadChannel = adLoadChannel
        self.placementId = placementId
        self.publisherProvidedId = publisherProvidedId
        self.customTargetingParams = customTargetingParams
        super.init()
    }
    
    func loadAd(from flutterController: UIViewController?) {
        guard let controller = AdsterNativeClick.hostingController(flutterController) else {
            onAdLoadFailed?("Flutter view controller is unavailable")
            return
        }
        host = controller
        let loader = AdSterAdLoader()
        loader.delegate = self
        
        loader.loadAd(adRequestConfiguration: AdRequestConfiguration(
            placement: placementId,
            viewController: AdsterNativeClick.visibleController(from: controller),
            publisherProvidedId: publisherProvidedId,
            customTargetingValues: customTargetingParams ?? [:]
        ))
    }
    
    func nativeAd() -> AdsFramework.MediationNativeAd? {
        return self.nativeAdView
    }
    
    func bannerAd() -> MediationBannerAd?{
        return self.bannerAdView
    }

    func customNativeAd() -> AdsFramework.MediationNativeCustomFormatAd? {
        customNativeAdView
    }
    
    func click(component: String) -> String {
        AdsterNativeClick.handle(component: component, ad: nativeAdView, view: registeredView, host: host)
    }
}

extension AdsterUnifiedAd: MediationAdDelegate {
    func onCarouselBannerAdLoaded(carouselBannerAd: any AdsFramework.MediationCarouselBannerAd) {
    }

    func onNativeRewardAdLoaded(nativeRewardAd: any AdsFramework.MediationNativeRewardAd) {
    }

    func onCarouselNativeAdLoaded(carouselNativeAd: any AdsFramework.MediationCarouselNativeAd) {
    }

    func onAppOpenAdLoaded(appOpenAd: any AdsFramework.MediationAppOpenAd) {
    }

    func onAdRevenuePaid(revenue: Double, adUnitId: String, network: String, currency: String, precisionType: AdsFramework.PrecisionType) {
        adClickChannel.invokeMethod(
            "onAdRevenuePaid",
            arguments: adsterRevenueArguments(
                widgetId: widgetId,
                revenue: revenue,
                adUnitId: adUnitId,
                network: network,
                currency: currency,
                precisionType: precisionType
            )
        )
    }

    func onInterstitialAdLoaded(interstitialAd: any AdsFramework.MediationInterstitialAd) {

    }

    func onRewardedAdLoaded(rewardedAd: any AdsFramework.MediationRewardedAd) {

    }

    func onRewardedInterstitialAdLoaded(rewardedInterstitialAd: any AdsFramework.MediationRewardedInterstitialAd) {

    }

    func onNativeAdLoaded(nativeAd: any AdsFramework.MediationNativeAd) {
        registeredView = nil
        self.nativeAdView = nativeAd
        self.nativeAdView?.eventCallbacks = adsterEventCallbacks(
            widgetId: widgetId,
            channel: adClickChannel,
            clickMethod: "onAdClicked",
            impressionMethod: "onAdImpression"
        )
        self.onNativeAdLoadComplete?(widgetId,nativeAd)
    }

    func onCustomNativeAdLoaded(customNativeAd: any AdsFramework.MediationNativeCustomFormatAd) {
        self.customNativeAdView = customNativeAd
        self.customNativeAdView?.eventCallbacks = adsterRevenueOnlyCallbacks(
            widgetId: widgetId,
            channel: adClickChannel
        )
        self.onCustomNativeAdLoadComplete?(widgetId, customNativeAd)
    }

    func onAdFailedToLoad(error: AdError) {
        print("Banner Ad request failed with reason \(String(describing: error.description))")
        self.onAdLoadFailed?(error.description ?? "UNKNOWN")
    }

    func onBannerAdLoaded(bannerAd: MediationBannerAd) {
        self.bannerAdView = bannerAd
        self.bannerAdView?.eventCallbacks = adsterRevenueOnlyCallbacks(
            widgetId: widgetId,
            channel: adClickChannel
        )
        self.onBannerAdLoadComplete?(widgetId,bannerAd)
    }
}
