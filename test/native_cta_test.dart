import 'dart:convert';

import 'package:adster_flutter_sdk/adster_flutter_sdk.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final unified in [false, true]) {
    testWidgets(
      'maps the Flutter CTA for a ${unified ? 'unified' : 'native'} ad',
      (tester) async {
        final messenger = tester.binding.defaultBinaryMessenger;
        final adChannel = MethodChannel(
          unified
              ? 'adster.channel:adster_unified'
              : 'adster.channel:adster_native_ad',
        );
        final layouts = <List<dynamic>>[];
        messenger.setMockMethodCallHandler(
          adChannel,
          (call) async => jsonEncode({
            'adType': 'native',
            'callToAction': 'Click here',
            'overrideClickHandling': false,
          }),
        );
        messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
          call,
        ) async {
          if (call.method == 'create') {
            expect(
              call.arguments['viewType'],
              unified ? 'adster_unified_native' : 'adster_native',
            );
            final channel = MethodChannel(
              "adster.channel:native_layout/${call.arguments['id']}",
            );
            messenger.setMockMethodCallHandler(channel, (call) async {
              layouts.add(call.arguments as List<dynamic>);
              return null;
            });
          }
          return null;
        });

        final expanded = ValueNotifier(true);
        addTearDown(expanded.dispose);
        Widget buildAd(
          AdsterMediationNativeAd ad,
          Widget media,
          AdsterClickHandler click,
        ) {
          return ValueListenableBuilder<bool>(
            valueListenable: expanded,
            builder: (context, visible, _) => SizedBox(
              width: 300,
              height: 240,
              child: Stack(
                children: [
                  Positioned(
                    left: 10,
                    top: 20,
                    width: 100,
                    height: 110,
                    child: media,
                  ),
                  Positioned(
                    left: 45,
                    top: 165,
                    width: 145,
                    height: 39,
                    child: Offstage(
                      offstage: !visible,
                      child: AdsterNativeCallToAction(
                        child: GestureDetector(
                          onTap: () =>
                              click(AdsterNativeAdClickComponent.callToAction),
                          child: Text(ad.callToAction!),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: unified
                  ? AdsterUnifiedAd(
                      adPlacementName: 'test',
                      // Exercise the published 1.3.0 opt-in alongside a custom CTA.
                      // ignore: deprecated_member_use
                      showIOSNativeCallToAction: true,
                      bannerAdSize: AdsterAdSize.small,
                      onNativeAdLoaded: buildAd,
                      onBannerAdLoaded: (ad) => ad,
                      onFailure: (e) => Text(e.toString()),
                    )
                  : AdsterNativeAd(
                      adPlacementName: 'test',
                      onAdLoaded: buildAd,
                      onFailure: (e) => Text(e.toString()),
                    ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(layouts.last, [10, 20, 100, 110, 45, 165, 145, 39]);
        expanded.value = false;
        await tester.pumpAndSettle();
        expect(
          layouts.last,
          unified
              ? [10, 20, 100, 66, 10, 86, 100, 44]
              : [10, 20, 100, 110, 0, 0, 0, 0],
        );
        expanded.value = true;
        await tester.pumpAndSettle();
        expect(layouts.last, [10, 20, 100, 110, 45, 165, 145, 39]);
        expect(find.text('Click here'), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  testWidgets('the original button receives taps outside a managed iOS card', (
    tester,
  ) async {
    var clicks = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: AdsterNativeCallToAction(
          child: GestureDetector(
            onTap: () => clicks++,
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    expect(clicks, 1);
  });
}
