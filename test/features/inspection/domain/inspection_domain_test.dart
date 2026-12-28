import 'package:bidcar/features/inspection/domain/car_validators.dart';
import 'package:bidcar/features/inspection/domain/entities/inspection_capture.dart';
import 'package:bidcar/features/inspection/domain/entities/inspection_request.dart';
import 'package:bidcar/features/listings/domain/entities/damage_hotspot.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/inspection_fakes.dart';

void main() {
  group('InspectionCapture', () {
    test('keyOf is the file name without folder or extension', () {
      expect(
        InspectionCapture.keyOf('/data/drafts/r1/ext_123_0.jpg'),
        'ext_123_0',
      );
      expect(
        InspectionCapture.keyOf(r'C:\drafts\shot_boot_9_1.jpg'),
        'shot_boot_9_1',
      );
      expect(InspectionCapture.keyOf('noext'), 'noext');
    });

    test('a listing needs the full exterior spin', () {
      final capture = InspectionCapture(
        requestId: 'r',
        exterior: fakePhotos('ext', 35),
      );
      expect(capture.exteriorComplete, isFalse);
      expect(capture.readyToPublish, isFalse);
      expect(readyCapture().readyToPublish, isTrue);
    });

    test('the interior spin is all or nothing', () {
      final half = readyCapture().copyWith(interior: fakePhotos('int', 5));
      expect(half.readyToPublish, isFalse);
      expect(readyCapture(withInterior: true).readyToPublish, isTrue);
    });

    test('photos come spins first, then shots in order, then close-ups', () {
      const capture = InspectionCapture(
        requestId: 'r',
        exterior: ['d/ext_a.jpg'],
        interior: ['d/int_a.jpg'],
        // Inserted out of order on purpose.
        shots: {
          InteriorShot.boot: 'd/shot_boot.jpg',
          InteriorShot.dashboard: 'd/shot_dash.jpg',
        },
        damage: [
          DamageNote(
            id: '1',
            view: SpinView.exterior,
            frame: 0,
            x: .5,
            y: .5,
            title: 'Dent',
            note: '',
            severity: DamageSeverity.minor,
            closeUpPath: 'd/damage_1.jpg',
          ),
          DamageNote(
            id: '2',
            view: SpinView.exterior,
            frame: 0,
            x: .5,
            y: .5,
            title: 'Scratch',
            note: '',
            severity: DamageSeverity.minor,
          ),
        ],
      );

      expect(capture.photos.map((p) => p.key), [
        'ext_a',
        'int_a',
        'shot_dash',
        'shot_boot',
        'damage_1',
      ]);
    });

    test('urlOf finds an uploaded photo by its file name', () {
      final capture = readyCapture().copyWith(
        uploaded: {'ext_0': 'https://cdn/ext_0.jpg'},
      );
      expect(capture.urlOf('draft/ext_0.jpg'), 'https://cdn/ext_0.jpg');
      expect(capture.urlOf('draft/ext_1.jpg'), isNull);
    });
  });

  group('InspectionStatus', () {
    test('unknown values read as pending', () {
      expect(InspectionStatus.fromName('archived'), InspectionStatus.pending);
      expect(
        InspectionStatus.fromName('inProgress'),
        InspectionStatus.inProgress,
      );
    });
  });

  group('CarValidators', () {
    final now = DateTime(2026, 12, 28);

    test('year must be between 1980 and next year', () {
      expect(CarValidators.year('2019', now: now), isNull);
      expect(CarValidators.year('2027', now: now), isNull);
      expect(CarValidators.year('2028', now: now), isNotNull);
      expect(CarValidators.year('1975', now: now), isNotNull);
      expect(CarValidators.year('', now: now), 'Enter the year');
    });

    test('parseNumber accepts commas and spaces', () {
      expect(CarValidators.parseNumber('52,00,000'), 5200000);
      expect(CarValidators.parseNumber('62 000'), 62000);
      expect(CarValidators.parseNumber('abc'), isNull);
      expect(CarValidators.parseNumber(''), isNull);
    });

    test('price must be the full amount in rupees', () {
      expect(CarValidators.price('52 lakh'), isNotNull);
      expect(CarValidators.price('5200'), 'Enter the full price in rupees');
      expect(CarValidators.price('5,200,000'), isNull);
    });

    test('mileage must be a sensible number', () {
      expect(CarValidators.mileage('62,000'), isNull);
      expect(CarValidators.mileage('5000000'), isNotNull);
      expect(CarValidators.mileage(''), isNotNull);
    });

    test('phone accepts Pakistani mobile numbers', () {
      expect(CarValidators.phone('0300 1234567'), isNull);
      expect(CarValidators.phone('+92-300-1234567'), isNull);
      expect(CarValidators.phone('021 3456789'), isNotNull);
      expect(CarValidators.phone('0300123'), isNotNull);
      expect(CarValidators.phone(''), 'Enter a phone number');
    });

    test('required names what is missing', () {
      expect(CarValidators.required('  ', 'make'), 'Enter the make');
      expect(CarValidators.required('Honda', 'make'), isNull);
    });
  });
}
