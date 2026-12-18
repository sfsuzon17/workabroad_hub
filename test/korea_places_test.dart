import 'package:flutter_test/flutter_test.dart';
import 'package:workabroad_hub/core/korea_places.dart';

bool m(String jobLocation, String picked) => KoreaPlaces.matches(jobLocation, KoreaPlaces.parse(picked)!);

void main() {
  test('every region and place can be parsed back from its value', () {
    for (final r in KoreaPlaces.regions) {
      expect(KoreaPlaces.parse(r.en)?.value, r.en);
      expect(KoreaPlaces.parse(r.ko)?.value, r.en);
      for (final p in r.places) {
        final v = KoreaPlaceChoice(r, p).value;
        expect(KoreaPlaces.parse(v)?.value, v);
      }
    }
  });

  test('covers all 17 regions and about 229 cities, counties and districts', () {
    expect(KoreaPlaces.regions, hasLength(17));
    final n = KoreaPlaces.regions.fold<int>(0, (a, r) => a + r.places.length);
    expect(n, inInclusiveRange(225, 232));
  });

  test('district matches common spellings', () {
    expect(m('Haeundae-gu, Busan', 'Haeundae-gu, Busan'), isTrue);
    expect(m('Haeundae, Busan', 'Haeundae-gu, Busan'), isTrue);
    expect(m('부산 해운대구 우동', 'Haeundae-gu, Busan'), isTrue);
    expect(m('Suyeong-gu, Busan', 'Haeundae-gu, Busan'), isFalse);
    expect(m('Suwon, Gyeonggi-do', 'Suwon-si, Gyeonggi'), isTrue);
  });

  test('shared district names need the right city', () {
    expect(m('Jung-gu, Seoul', 'Jung-gu, Seoul'), isTrue);
    expect(m('Jung-gu, Busan', 'Jung-gu, Seoul'), isFalse);
    expect(m('Jungnang-gu, Seoul', 'Jung-gu, Seoul'), isFalse);
  });

  test('whole region', () {
    expect(m('Haeundae-gu, Busan', 'Busan'), isTrue);
    expect(m('서울 강남구', 'Seoul'), isTrue);
    expect(m('Gwangsan-gu, Gwangju', 'Gwangju'), isTrue);
    expect(m('Gwangju-si, Gyeonggi-do', 'Gwangju'), isFalse);
    expect(m('Seoul', 'Busan'), isFalse);
  });
}
