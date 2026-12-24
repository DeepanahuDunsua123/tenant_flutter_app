import 'package:flutter_test/flutter_test.dart';
import 'package:tenant_flutter_application/services/dashboard_service.dart';

void main() {
  test('consumed units are calculated from current and previous readings', () {
    const electricity = DashboardElectricity(
      previousReading: 1250.5,
      currentReading: 9250.5,
      unitsConsumed: 0,
      rate: 8,
      amount: 64000,
      currentBillAmount: 8000,
    );

    expect(electricity.calculatedUnits, 8000);
    expect(electricity.displayedUnits, 8000);
  });

  test('displayed units prefer the API value when readings are equal', () {
    const electricity = DashboardElectricity(
      previousReading: 1250,
      currentReading: 1250,
      unitsConsumed: 37.5,
      rate: 8,
      amount: 300,
      currentBillAmount: 300,
    );

    expect(electricity.calculatedUnits, 0);
    expect(electricity.displayedUnits, 37.5);
  });

  test('consumed units cannot be negative', () {
    const electricity = DashboardElectricity(
      previousReading: 9250,
      currentReading: 1250,
      unitsConsumed: 0,
      rate: 8,
      amount: 0,
      currentBillAmount: 0,
    );

    expect(electricity.calculatedUnits, 0);
    expect(electricity.displayedUnits, 0);
  });

  test('meter image uses the absolute URL supplied by the API', () {
    expect(
      resolveDashboardMeterImageUrl({
        'meter_image': 'meter_latest.jpg',
        'meter_image_url':
            'https://thinksdigital.in/tenant/assets/images/meter/meter_latest.jpg',
      }),
      'https://thinksdigital.in/tenant/assets/images/meter/meter_latest.jpg',
    );
  });

  test('meter image filename resolves under the tenant app directory', () {
    expect(
      resolveDashboardMeterImageUrl({
        'meter_image': 'meter_latest.jpg',
      }, baseUrl: 'https://thinksdigital.in/tenant/api'),
      'https://thinksdigital.in/tenant/assets/images/meter/meter_latest.jpg',
    );
  });

  test('current reading validation rejects invalid values and regressions', () {
    expect(validateCurrentMeterReading('-1', 162), isNotNull);
    expect(validateCurrentMeterReading('not a number', 162), isNotNull);
    expect(validateCurrentMeterReading('161.99', 162), isNotNull);
    expect(validateCurrentMeterReading('162.01', 162), isNull);
  });
}
