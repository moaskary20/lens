import 'package:flutter_test/flutter_test.dart';
import 'package:lens/core/models/home_data.dart';

void main() {
  test('masked vendor names keep the first letter of the first and last name', () {
    expect(VendorCard.maskVendorName('Fahad Studio Light'), 'F•••• L••••');
    expect(VendorCard.maskVendorName('Nile Loft Studio'), 'N•••• S••••');
    expect(VendorCard.maskVendorName('Ahmed Khaled'), 'A•••• K••••');
    expect(VendorCard.maskVendorName('Madonna'), 'M••••');
    expect(VendorCard.vendorInitials('Fahad Studio Light'), 'FL');
    expect(VendorCard.vendorInitials('Nile Loft Studio'), 'NS');
  });
}
