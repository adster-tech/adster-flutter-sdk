import 'dart:convert';
import 'dart:developer';

import 'package:adster_flutter_sdk/core/asdter_typedefs.dart';
import 'package:adster_flutter_sdk/core/adster_constants.dart';
import 'package:adster_flutter_sdk/native/adster_mediation_native_ad_model.dart';
import 'package:adster_flutter_sdk/native/adster_native_ad_callback.dart';
import 'package:adster_flutter_sdk/native/adster_native_call_to_action.dart';
import 'package:adster_flutter_sdk/native/adster_native_callback_channel.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AdsterNativeAd extends StatefulWidget {
  final String adPlacementName;
  final AdsterNativeAdBuilder onAdLoaded;
  final AdsterAdErrorBuilder onFailure;
  final Widget? loadingWidget;
  final AdsterNativeAdCallback? clickCallback;

  /// Shows the network-provided CTA inside the iOS media slot for Google-managed native ads.
  @Deprecated('Wrap your Flutter CTA with AdsterNativeCallToAction instead.')
  final bool showIOSNativeCallToAction;

  /// Predefined custom targeting values passed with the ad request (GAM only).
  /// Each value must be a `String` or a `List<String>`.
  final Map<String, dynamic>? customTargetArgs;

  /// Publisher provided identifier (PPID) passed with the ad request (GAM only).
  final String? publisherProvidedId;

  const AdsterNativeAd({
    super.key,
    required this.adPlacementName,
    required this.onAdLoaded,
    required this.onFailure,
    this.loadingWidget,
    this.clickCallback,
    this.customTargetArgs,
    this.publisherProvidedId,
    this.showIOSNativeCallToAction = false,
  });

  @override
  State<StatefulWidget> createState() {
    return _AdsterNativeAdState();
  }
}

class _AdsterNativeAdState extends State<AdsterNativeAd> {
  late Future _loadAdFuture;
  final MethodChannel _channel = MethodChannel(
    'adster.channel:adster_native_ad',
  );
  late String widgetId;

  _AdsterNativeAdState();

  @override
  void initState() {
    super.initState();
    widgetId = UniqueKey().toString();
    _loadAdFuture = _loadAd();
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      AdsterNativeCallbackChannel.instance.registerWidget(
        widgetId,
        AdsterNativeAdCallback(
          onAdClicked: () {
            widget.clickCallback?.onAdClicked?.call();
          },
          onAdImpression: () {
            widget.clickCallback?.onAdImpression?.call();
          },
          onAdRevenuePaid: (
            double? revenue,
            String? adUnitId,
            String? network,
            String? currency,
            AdsterPrecisionType? precisionType,
          ) {
            widget.clickCallback?.onAdRevenuePaid?.call(
              revenue,
              adUnitId,
              network,
              currency,
              precisionType,
            );
          },
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _loadAdFuture,
      builder: (context, snapshot) {
        switch (snapshot.connectionState) {
          case ConnectionState.none:
          case ConnectionState.waiting:
            {
              return widget.loadingWidget ?? Container();
            }
          case ConnectionState.active:
          case ConnectionState.done:
            {
              if (snapshot.hasData) {
                Map<String, dynamic> data =
                    snapshot.data is String
                        ? jsonDecode(snapshot.data)
                        : snapshot.data;
                Widget buildAd(Widget media) => widget.onAdLoaded(
                  AdsterMediationNativeAd(
                    body: data['body'],
                    callToAction: data['callToAction'],
                    headLine: data['headLine'],
                    imageUrl: data['imageUrl'],
                    logo: data['logo'],
                    overrideClickHandling: data['overrideClickHandling'],
                    overrideImpressionHandling:
                        data['overrideImpressionHandling'],
                  ),
                  media,
                  (clickComponentType) {
                    _channel
                        .invokeMethod("nativeMediaClick", {
                          "componentName": clickComponentType.name.toString(),
                          "widgetId": widgetId,
                        })
                        .then((value) {
                          log(value);
                        });
                  },
                );
                if (defaultTargetPlatform == TargetPlatform.iOS &&
                    data['overrideClickHandling'] == false) {
                  return AdsterIOSNativeCard(
                    viewType: 'adster_native',
                    widgetId: widgetId,
                    builder: buildAd,
                    legacyCallToAction: widget.showIOSNativeCallToAction
                        ? data['callToAction'] as String?
                        : null,
                  );
                }
                return buildAd(_getPlatformWidget());
              } else if (snapshot.hasError) {
                if (snapshot.error is PlatformException) {
                  return widget.onFailure(
                    AdsterAdsException(
                      code: (snapshot.error as PlatformException).code,
                      message: (snapshot.error as PlatformException).message,
                    ),
                  );
                }
                return widget.onFailure(
                  AdsterAdsException(
                    code: 'UNKNOWN',
                    message: snapshot.error.toString(),
                  ),
                );
              } else {
                return Container();
              }
            }
        }
      },
    );
  }

  Future<dynamic> _loadAd() async {
    dynamic data = await _channel.invokeMethod('loadNativeAd', {
      'adPlacementName': widget.adPlacementName,
      'widgetId': widgetId,
      'customTargetArgs': widget.customTargetArgs,
      'publisherProvidedId': widget.publisherProvidedId,
    });
    log(data);
    return data;
  }

  Widget _getPlatformWidget() {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return AndroidView(
          viewType: 'adster_native',
          creationParams: {"widgetId": widgetId},
          creationParamsCodec: StandardMessageCodec(),
          onPlatformViewCreated: (id) {
            log("onPlatformViewCreated: adster_native");
          },
        );
      case TargetPlatform.iOS:
        return UiKitView(
          viewType: 'adster_native',
          creationParams: {"widgetId": widgetId},
          creationParamsCodec: StandardMessageCodec(),
          onPlatformViewCreated: (id) {
            log("onPlatformViewCreated: adster_native");
          },
        );
      default:
        return Text(
          '$defaultTargetPlatform is not yet supported by the web_view plugin',
        );
    }
  }

  @override
  void dispose() {
    super.dispose();
    AdsterNativeCallbackChannel.instance.removeWidget(widgetId);
  }
}
