import 'package:bidcar/features/listings/domain/entities/damage_hotspot.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';
import 'package:bidcar/features/listings/domain/listing_filter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_listings.dart';

void main() {
  group('parse', () {
    test('splits the text into lowercase terms', () {
      expect(
        ListingSearch.parse('  Honda   Civic '),
        const ParsedQuery(terms: ['honda', 'civic']),
      );
    });

    test('turns "under N lakh" into a maximum price', () {
      expect(
        ListingSearch.parse('Under 30 lakh'),
        const ParsedQuery(maxPrice: 3000000),
      );
      expect(
        ListingSearch.parse('civic below 42.5 lac'),
        const ParsedQuery(terms: ['civic'], maxPrice: 4250000),
      );
    });

    test('understands crore and "up to"', () {
      expect(ListingSearch.parse('up to 1.2 crore').maxPrice, 12000000);
      expect(ListingSearch.parse('upto 2 cr').maxPrice, 20000000);
    });

    test('a bare number is a normal term, not a price', () {
      expect(ListingSearch.parse('2019').terms, ['2019']);
      expect(ListingSearch.parse('2019').maxPrice, isNull);
    });
  });

  group('matches', () {
    final civic = testListing(id: 'civic', city: 'Lahore');

    test(
      'every term must appear in make, model, year, city, gearbox or fuel',
      () {
        bool m(String q) =>
            ListingSearch.matches(civic, ListingFilter(query: q));
        expect(m('civic'), isTrue);
        expect(m('honda lahore'), isTrue);
        expect(m('2019 automatic'), isTrue);
        expect(m('civic karachi'), isFalse);
        expect(m('corolla'), isFalse);
        expect(m(''), isTrue);
      },
    );

    test('price limits use the top offer once there is one', () {
      final bidUp = testListing(askingPrice: 2800000, highestBid: 3200000);
      expect(
        ListingSearch.matches(
          bidUp,
          const ListingFilter(query: 'under 30 lakh'),
        ),
        isFalse,
      );
      expect(
        ListingSearch.matches(
          testListing(askingPrice: 2800000),
          const ListingFilter(query: 'under 30 lakh'),
        ),
        isTrue,
      );
    });

    test('the stricter of the typed and the chosen maximum wins', () {
      final car = testListing(askingPrice: 3500000);
      expect(
        ListingSearch.matches(
          car,
          const ListingFilter(query: 'under 40 lakh', maxPrice: 3000000),
        ),
        isFalse,
      );
    });

    test('make, city and year range filters', () {
      expect(
        ListingSearch.matches(civic, const ListingFilter(makes: {'Toyota'})),
        isFalse,
      );
      expect(
        ListingSearch.matches(civic, const ListingFilter(makes: {'Honda'})),
        isTrue,
      );
      expect(
        ListingSearch.matches(civic, const ListingFilter(city: 'Karachi')),
        isFalse,
      );
      expect(
        ListingSearch.matches(civic, const ListingFilter(minYear: 2020)),
        isFalse,
      );
      expect(
        ListingSearch.matches(civic, const ListingFilter(maxYear: 2019)),
        isTrue,
      );
    });

    test('saved-only keeps favourites', () {
      const filter = ListingFilter(savedOnly: true);
      expect(ListingSearch.matches(civic, filter), isFalse);
      expect(
        ListingSearch.matches(civic, filter, favouriteIds: {'civic'}),
        isTrue,
      );
    });

    test('sold cars never show', () {
      expect(
        ListingSearch.matches(
          testListing(status: ListingStatus.sold),
          const ListingFilter(),
        ),
        isFalse,
      );
    });
  });

  group('apply', () {
    final old = testListing(
      id: 'old',
      askingPrice: 5000000,
      mileageKm: 90000,
      publishedAt: DateTime(2026, 11, 1),
    );
    final cheap = testListing(
      id: 'cheap',
      askingPrice: 2000000,
      mileageKm: 30000,
      publishedAt: DateTime(2026, 12, 5),
    );
    final bid = testListing(
      id: 'bid',
      askingPrice: 2500000,
      highestBid: 6000000,
      mileageKm: 60000,
      publishedAt: DateTime(2026, 12, 10),
    );
    final all = [old, cheap, bid];

    List<String> ids(ListingSort sort) => ListingSearch.apply(
      all,
      ListingFilter(sort: sort),
    ).map((l) => l.id).toList();

    test('sorts newest first by default', () {
      expect(ids(ListingSort.newest), ['bid', 'cheap', 'old']);
    });

    test('sorts by current price, counting the top offer', () {
      expect(ids(ListingSort.priceLow), ['cheap', 'old', 'bid']);
      expect(ids(ListingSort.priceHigh), ['bid', 'old', 'cheap']);
    });

    test('sorts by mileage', () {
      expect(ids(ListingSort.mileageLow), ['cheap', 'bid', 'old']);
    });
  });

  group('ListingFilter', () {
    test('counts only filter-sheet choices as active', () {
      expect(const ListingFilter(query: 'civic').activeCount, 0);
      expect(
        const ListingFilter(
          makes: {'Honda'},
          minYear: 2018,
          savedOnly: true,
        ).activeCount,
        3,
      );
    });

    test('copyWith can clear a nullable field', () {
      const filter = ListingFilter(city: 'Lahore', maxPrice: 1);
      final cleared = filter.copyWith(city: () => null);
      expect(cleared.city, isNull);
      expect(cleared.maxPrice, 1);
    });

    test('cleared keeps text and sort', () {
      const filter = ListingFilter(
        query: 'civic',
        sort: ListingSort.priceLow,
        makes: {'Honda'},
        savedOnly: true,
      );
      expect(
        filter.cleared(),
        const ListingFilter(query: 'civic', sort: ListingSort.priceLow),
      );
    });
  });

  group('Listing', () {
    test('picks eight evenly spaced key angles from 36 frames', () {
      final shots = testListing().keyExteriorPhotos;
      expect(shots, hasLength(8));
      expect(shots.map((s) => s.url), [
        'ext_0.jpg',
        'ext_5.jpg',
        'ext_9.jpg',
        'ext_14.jpg',
        'ext_18.jpg',
        'ext_23.jpg',
        'ext_27.jpg',
        'ext_32.jpg',
      ]);
      expect(shots.first.label, 'Front three-quarter');
    });

    test('never repeats a frame when the spin is short', () {
      final shots = testListing(frames: 4).keyExteriorPhotos;
      expect(shots.map((s) => s.url).toSet(), hasLength(shots.length));
    });

    test('current price is the top offer if there is one', () {
      expect(testListing(askingPrice: 100).currentPrice, 100);
      expect(testListing(askingPrice: 100, highestBid: 150).currentPrice, 150);
    });

    test('damage close-ups are split by exterior and interior', () {
      final car = testListing(
        hotspots: const [
          DamageHotspot(
            id: 'dent',
            frame: 1,
            x: 0.5,
            y: 0.5,
            title: 'Dent',
            note: '',
            severity: DamageSeverity.moderate,
            closeUpUrl: 'dent.jpg',
          ),
          DamageHotspot(
            id: 'seat',
            view: SpinView.interior,
            frame: 2,
            x: 0.5,
            y: 0.5,
            title: 'Worn seat',
            note: '',
            severity: DamageSeverity.minor,
            closeUpUrl: 'seat.jpg',
          ),
          DamageHotspot(
            id: 'no-photo',
            frame: 3,
            x: 0.5,
            y: 0.5,
            title: 'Chip',
            note: '',
            severity: DamageSeverity.minor,
          ),
        ],
      );

      expect(car.damageCloseUps(PhotoSection.exterior).map((p) => p.label), [
        'Dent',
      ]);
      expect(car.damageCloseUps(PhotoSection.interior).map((p) => p.label), [
        'Worn seat',
      ]);
    });
  });
}
