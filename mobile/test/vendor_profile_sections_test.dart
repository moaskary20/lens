import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/features/home/vendor_profile_page.dart';

void main() {
  testWidgets('model profile separates About from Experience', (tester) async {
    final useNetwork = LensConfig.useNetwork;
    LensConfig.useNetwork = false;
    addTearDown(() => LensConfig.useNetwork = useNetwork);
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const vendor = VendorCard(
      id: 1,
      displayName: 'Model Vendor',
      vendorTypeName: 'Model',
      vendorType: 'model',
      city: 'Cairo',
      location: 'Cairo, Egypt',
      ratingAvg: 0,
      ratingCount: 0,
      badges: [],
      coverUrl: null,
      profilePhotoUrl: null,
      initials: 'MV',
      tags: [],
      startingFrom: null,
      verified: false,
      latitude: null,
      longitude: null,
    );
    const home = HomeData(
      features: {},
      name: 'Lens',
      logoUrl: null,
      vendorTypes: [],
      popular: [],
      aiPrompt: '',
      aiHelper: '',
      searchPlaceholder: '',
      tagline: '',
      unreadNotifications: 0,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: VendorProfilePage(vendor: vendor, home: home),
      ),
    );

    expect(find.text('Experience'), findsOneWidget);
    expect(find.text('Equipment'), findsNothing);

    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();
    expect(find.textContaining('is a model based in Cairo'), findsOneWidget);
    expect(find.text('No experience listed yet.'), findsNothing);

    await tester.tap(find.text('Experience'));
    await tester.pumpAndSettle();
    expect(find.text('No experience listed yet.'), findsOneWidget);
  });

  testWidgets('ugc profile uses Experience tab and keeps About separate', (tester) async {
    final useNetwork = LensConfig.useNetwork;
    LensConfig.useNetwork = false;
    addTearDown(() => LensConfig.useNetwork = useNetwork);
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const vendor = VendorCard(
      id: 2,
      displayName: 'UGC Vendor',
      vendorTypeName: 'UGC Creator',
      vendorType: 'ugc',
      city: 'Cairo',
      location: 'Cairo, Egypt',
      ratingAvg: 0,
      ratingCount: 0,
      badges: [],
      coverUrl: null,
      profilePhotoUrl: null,
      initials: 'UG',
      tags: [],
      startingFrom: null,
      verified: false,
      latitude: null,
      longitude: null,
    );
    const home = HomeData(
      features: {},
      name: 'Lens',
      logoUrl: null,
      vendorTypes: [],
      popular: [],
      aiPrompt: '',
      aiHelper: '',
      searchPlaceholder: '',
      tagline: '',
      unreadNotifications: 0,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: VendorProfilePage(vendor: vendor, home: home),
      ),
    );

    expect(find.text('Experience'), findsOneWidget);
    expect(find.text('Equipment'), findsNothing);
    expect(find.text('About'), findsOneWidget);
  });
}
