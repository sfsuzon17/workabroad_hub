/// Every province-level region of South Korea with its cities, counties and
/// districts (시·군·구), in English and Korean. Used by the "City or district"
/// picker in job search.
///
/// Up to date for December 2026:
/// - Incheon: since 1 July 2026, Jemulpo-gu and Yeongjong-gu replace Jung-gu
///   and Dong-gu, and Geomdan-gu was split from Seo-gu.
/// - Daegu: Gunwi-gun moved from Gyeongbuk to Daegu in July 2023.
/// - Gwangju and Jeollanam-do became one special city on 1 July 2026. They are
///   kept as two groups here because people and job posts still use both
///   names.
library;

class KoreaPlace {
  const KoreaPlace(this.en, this.ko);

  /// English name, e.g. "Haeundae-gu".
  final String en;

  /// Korean name, e.g. "해운대구".
  final String ko;
}

class KoreaRegion {
  const KoreaRegion(this.en, this.ko, this.places, {this.aliases = const []});

  /// Short English name used in job posts, e.g. "Busan", "Gyeonggi".
  final String en;

  /// Short Korean name, e.g. "부산", "경기".
  final String ko;

  final List<KoreaPlace> places;

  /// Other spellings that mean this region, e.g. "Gyeonggi-do", "경기도".
  final List<String> aliases;

  List<String> get allNames => [en, ko, ...aliases];
}

/// A choice in the picker: a whole region, or one place inside it.
class KoreaPlaceChoice {
  const KoreaPlaceChoice(this.region, [this.place]);

  final KoreaRegion region;
  final KoreaPlace? place;

  /// The text sent to job search, always English, e.g. "Haeundae-gu, Busan"
  /// or "Busan".
  String get value => place == null ? region.en : '${place!.en}, ${region.en}';

  /// What the person sees, e.g. "해운대구, 부산" in Korean.
  String label({required bool korean}) {
    if (korean) return place == null ? region.ko : '${place!.ko}, ${region.ko}';
    return value;
  }
}

class KoreaPlaces {
  KoreaPlaces._();

  static const List<KoreaRegion> regions = [
    KoreaRegion('Seoul', '서울', aliases: ['서울특별시', 'Seoul City'], [
      KoreaPlace('Gangnam-gu', '강남구'),
      KoreaPlace('Gangdong-gu', '강동구'),
      KoreaPlace('Gangbuk-gu', '강북구'),
      KoreaPlace('Gangseo-gu', '강서구'),
      KoreaPlace('Gwanak-gu', '관악구'),
      KoreaPlace('Gwangjin-gu', '광진구'),
      KoreaPlace('Guro-gu', '구로구'),
      KoreaPlace('Geumcheon-gu', '금천구'),
      KoreaPlace('Nowon-gu', '노원구'),
      KoreaPlace('Dobong-gu', '도봉구'),
      KoreaPlace('Dongdaemun-gu', '동대문구'),
      KoreaPlace('Dongjak-gu', '동작구'),
      KoreaPlace('Mapo-gu', '마포구'),
      KoreaPlace('Seodaemun-gu', '서대문구'),
      KoreaPlace('Seocho-gu', '서초구'),
      KoreaPlace('Seongdong-gu', '성동구'),
      KoreaPlace('Seongbuk-gu', '성북구'),
      KoreaPlace('Songpa-gu', '송파구'),
      KoreaPlace('Yangcheon-gu', '양천구'),
      KoreaPlace('Yeongdeungpo-gu', '영등포구'),
      KoreaPlace('Yongsan-gu', '용산구'),
      KoreaPlace('Eunpyeong-gu', '은평구'),
      KoreaPlace('Jongno-gu', '종로구'),
      KoreaPlace('Jung-gu', '중구'),
      KoreaPlace('Jungnang-gu', '중랑구'),
    ]),
    KoreaRegion('Busan', '부산', aliases: ['부산광역시'], [
      KoreaPlace('Gangseo-gu', '강서구'),
      KoreaPlace('Geumjeong-gu', '금정구'),
      KoreaPlace('Gijang-gun', '기장군'),
      KoreaPlace('Nam-gu', '남구'),
      KoreaPlace('Dong-gu', '동구'),
      KoreaPlace('Dongnae-gu', '동래구'),
      KoreaPlace('Busanjin-gu', '부산진구'),
      KoreaPlace('Buk-gu', '북구'),
      KoreaPlace('Sasang-gu', '사상구'),
      KoreaPlace('Saha-gu', '사하구'),
      KoreaPlace('Seo-gu', '서구'),
      KoreaPlace('Suyeong-gu', '수영구'),
      KoreaPlace('Yeonje-gu', '연제구'),
      KoreaPlace('Yeongdo-gu', '영도구'),
      KoreaPlace('Jung-gu', '중구'),
      KoreaPlace('Haeundae-gu', '해운대구'),
    ]),
    KoreaRegion('Daegu', '대구', aliases: ['대구광역시'], [
      KoreaPlace('Gunwi-gun', '군위군'),
      KoreaPlace('Nam-gu', '남구'),
      KoreaPlace('Dalseo-gu', '달서구'),
      KoreaPlace('Dalseong-gun', '달성군'),
      KoreaPlace('Dong-gu', '동구'),
      KoreaPlace('Buk-gu', '북구'),
      KoreaPlace('Seo-gu', '서구'),
      KoreaPlace('Suseong-gu', '수성구'),
      KoreaPlace('Jung-gu', '중구'),
    ]),
    KoreaRegion('Incheon', '인천', aliases: ['인천광역시'], [
      KoreaPlace('Ganghwa-gun', '강화군'),
      KoreaPlace('Geomdan-gu', '검단구'),
      KoreaPlace('Gyeyang-gu', '계양구'),
      KoreaPlace('Namdong-gu', '남동구'),
      KoreaPlace('Michuhol-gu', '미추홀구'),
      KoreaPlace('Bupyeong-gu', '부평구'),
      KoreaPlace('Seo-gu', '서구'),
      KoreaPlace('Yeonsu-gu', '연수구'),
      KoreaPlace('Yeongjong-gu', '영종구'),
      KoreaPlace('Ongjin-gun', '옹진군'),
      KoreaPlace('Jemulpo-gu', '제물포구'),
    ]),
    KoreaRegion('Gwangju', '광주', aliases: ['광주광역시', 'Gwangju City'], [
      KoreaPlace('Gwangsan-gu', '광산구'),
      KoreaPlace('Nam-gu', '남구'),
      KoreaPlace('Dong-gu', '동구'),
      KoreaPlace('Buk-gu', '북구'),
      KoreaPlace('Seo-gu', '서구'),
    ]),
    KoreaRegion('Daejeon', '대전', aliases: ['대전광역시'], [
      KoreaPlace('Daedeok-gu', '대덕구'),
      KoreaPlace('Dong-gu', '동구'),
      KoreaPlace('Seo-gu', '서구'),
      KoreaPlace('Yuseong-gu', '유성구'),
      KoreaPlace('Jung-gu', '중구'),
    ]),
    KoreaRegion('Ulsan', '울산', aliases: ['울산광역시'], [
      KoreaPlace('Nam-gu', '남구'),
      KoreaPlace('Dong-gu', '동구'),
      KoreaPlace('Buk-gu', '북구'),
      KoreaPlace('Ulju-gun', '울주군'),
      KoreaPlace('Jung-gu', '중구'),
    ]),
    KoreaRegion('Sejong', '세종', aliases: ['세종특별자치시', 'Sejong City'], []),
    KoreaRegion('Gyeonggi', '경기', aliases: ['Gyeonggi-do', '경기도'], [
      KoreaPlace('Gapyeong-gun', '가평군'),
      KoreaPlace('Goyang-si', '고양시'),
      KoreaPlace('Gwacheon-si', '과천시'),
      KoreaPlace('Gwangmyeong-si', '광명시'),
      KoreaPlace('Gwangju-si', '광주시'),
      KoreaPlace('Guri-si', '구리시'),
      KoreaPlace('Gunpo-si', '군포시'),
      KoreaPlace('Gimpo-si', '김포시'),
      KoreaPlace('Namyangju-si', '남양주시'),
      KoreaPlace('Dongducheon-si', '동두천시'),
      KoreaPlace('Bucheon-si', '부천시'),
      KoreaPlace('Seongnam-si', '성남시'),
      KoreaPlace('Suwon-si', '수원시'),
      KoreaPlace('Siheung-si', '시흥시'),
      KoreaPlace('Ansan-si', '안산시'),
      KoreaPlace('Anseong-si', '안성시'),
      KoreaPlace('Anyang-si', '안양시'),
      KoreaPlace('Yangju-si', '양주시'),
      KoreaPlace('Yangpyeong-gun', '양평군'),
      KoreaPlace('Yeoju-si', '여주시'),
      KoreaPlace('Yeoncheon-gun', '연천군'),
      KoreaPlace('Osan-si', '오산시'),
      KoreaPlace('Yongin-si', '용인시'),
      KoreaPlace('Uiwang-si', '의왕시'),
      KoreaPlace('Uijeongbu-si', '의정부시'),
      KoreaPlace('Icheon-si', '이천시'),
      KoreaPlace('Paju-si', '파주시'),
      KoreaPlace('Pyeongtaek-si', '평택시'),
      KoreaPlace('Pocheon-si', '포천시'),
      KoreaPlace('Hanam-si', '하남시'),
      KoreaPlace('Hwaseong-si', '화성시'),
    ]),
    KoreaRegion('Gangwon', '강원', aliases: ['Gangwon-do', '강원도', '강원특별자치도'], [
      KoreaPlace('Gangneung-si', '강릉시'),
      KoreaPlace('Goseong-gun', '고성군'),
      KoreaPlace('Donghae-si', '동해시'),
      KoreaPlace('Samcheok-si', '삼척시'),
      KoreaPlace('Sokcho-si', '속초시'),
      KoreaPlace('Yanggu-gun', '양구군'),
      KoreaPlace('Yangyang-gun', '양양군'),
      KoreaPlace('Yeongwol-gun', '영월군'),
      KoreaPlace('Wonju-si', '원주시'),
      KoreaPlace('Inje-gun', '인제군'),
      KoreaPlace('Jeongseon-gun', '정선군'),
      KoreaPlace('Cheorwon-gun', '철원군'),
      KoreaPlace('Chuncheon-si', '춘천시'),
      KoreaPlace('Taebaek-si', '태백시'),
      KoreaPlace('Pyeongchang-gun', '평창군'),
      KoreaPlace('Hongcheon-gun', '홍천군'),
      KoreaPlace('Hwacheon-gun', '화천군'),
      KoreaPlace('Hoengseong-gun', '횡성군'),
    ]),
    KoreaRegion('Chungbuk', '충북', aliases: ['Chungcheongbuk-do', '충청북도'], [
      KoreaPlace('Goesan-gun', '괴산군'),
      KoreaPlace('Danyang-gun', '단양군'),
      KoreaPlace('Boeun-gun', '보은군'),
      KoreaPlace('Yeongdong-gun', '영동군'),
      KoreaPlace('Okcheon-gun', '옥천군'),
      KoreaPlace('Eumseong-gun', '음성군'),
      KoreaPlace('Jecheon-si', '제천시'),
      KoreaPlace('Jeungpyeong-gun', '증평군'),
      KoreaPlace('Jincheon-gun', '진천군'),
      KoreaPlace('Cheongju-si', '청주시'),
      KoreaPlace('Chungju-si', '충주시'),
    ]),
    KoreaRegion('Chungnam', '충남', aliases: ['Chungcheongnam-do', '충청남도'], [
      KoreaPlace('Gyeryong-si', '계룡시'),
      KoreaPlace('Gongju-si', '공주시'),
      KoreaPlace('Geumsan-gun', '금산군'),
      KoreaPlace('Nonsan-si', '논산시'),
      KoreaPlace('Dangjin-si', '당진시'),
      KoreaPlace('Boryeong-si', '보령시'),
      KoreaPlace('Buyeo-gun', '부여군'),
      KoreaPlace('Seosan-si', '서산시'),
      KoreaPlace('Seocheon-gun', '서천군'),
      KoreaPlace('Asan-si', '아산시'),
      KoreaPlace('Yesan-gun', '예산군'),
      KoreaPlace('Cheonan-si', '천안시'),
      KoreaPlace('Cheongyang-gun', '청양군'),
      KoreaPlace('Taean-gun', '태안군'),
      KoreaPlace('Hongseong-gun', '홍성군'),
    ]),
    KoreaRegion('Jeonbuk', '전북', aliases: ['Jeollabuk-do', '전라북도', '전북특별자치도'], [
      KoreaPlace('Gochang-gun', '고창군'),
      KoreaPlace('Gunsan-si', '군산시'),
      KoreaPlace('Gimje-si', '김제시'),
      KoreaPlace('Namwon-si', '남원시'),
      KoreaPlace('Muju-gun', '무주군'),
      KoreaPlace('Buan-gun', '부안군'),
      KoreaPlace('Sunchang-gun', '순창군'),
      KoreaPlace('Wanju-gun', '완주군'),
      KoreaPlace('Iksan-si', '익산시'),
      KoreaPlace('Imsil-gun', '임실군'),
      KoreaPlace('Jangsu-gun', '장수군'),
      KoreaPlace('Jeonju-si', '전주시'),
      KoreaPlace('Jeongeup-si', '정읍시'),
      KoreaPlace('Jinan-gun', '진안군'),
    ]),
    KoreaRegion('Jeonnam', '전남', aliases: ['Jeollanam-do', '전라남도'], [
      KoreaPlace('Gangjin-gun', '강진군'),
      KoreaPlace('Goheung-gun', '고흥군'),
      KoreaPlace('Gokseong-gun', '곡성군'),
      KoreaPlace('Gwangyang-si', '광양시'),
      KoreaPlace('Gurye-gun', '구례군'),
      KoreaPlace('Naju-si', '나주시'),
      KoreaPlace('Damyang-gun', '담양군'),
      KoreaPlace('Mokpo-si', '목포시'),
      KoreaPlace('Muan-gun', '무안군'),
      KoreaPlace('Boseong-gun', '보성군'),
      KoreaPlace('Suncheon-si', '순천시'),
      KoreaPlace('Sinan-gun', '신안군'),
      KoreaPlace('Yeosu-si', '여수시'),
      KoreaPlace('Yeonggwang-gun', '영광군'),
      KoreaPlace('Yeongam-gun', '영암군'),
      KoreaPlace('Wando-gun', '완도군'),
      KoreaPlace('Jangseong-gun', '장성군'),
      KoreaPlace('Jangheung-gun', '장흥군'),
      KoreaPlace('Jindo-gun', '진도군'),
      KoreaPlace('Hampyeong-gun', '함평군'),
      KoreaPlace('Haenam-gun', '해남군'),
      KoreaPlace('Hwasun-gun', '화순군'),
    ]),
    KoreaRegion('Gyeongbuk', '경북', aliases: ['Gyeongsangbuk-do', '경상북도'], [
      KoreaPlace('Gyeongsan-si', '경산시'),
      KoreaPlace('Gyeongju-si', '경주시'),
      KoreaPlace('Goryeong-gun', '고령군'),
      KoreaPlace('Gumi-si', '구미시'),
      KoreaPlace('Gimcheon-si', '김천시'),
      KoreaPlace('Mungyeong-si', '문경시'),
      KoreaPlace('Bonghwa-gun', '봉화군'),
      KoreaPlace('Sangju-si', '상주시'),
      KoreaPlace('Seongju-gun', '성주군'),
      KoreaPlace('Andong-si', '안동시'),
      KoreaPlace('Yeongdeok-gun', '영덕군'),
      KoreaPlace('Yeongyang-gun', '영양군'),
      KoreaPlace('Yeongju-si', '영주시'),
      KoreaPlace('Yeongcheon-si', '영천시'),
      KoreaPlace('Yecheon-gun', '예천군'),
      KoreaPlace('Ulleung-gun', '울릉군'),
      KoreaPlace('Uljin-gun', '울진군'),
      KoreaPlace('Uiseong-gun', '의성군'),
      KoreaPlace('Cheongdo-gun', '청도군'),
      KoreaPlace('Cheongsong-gun', '청송군'),
      KoreaPlace('Chilgok-gun', '칠곡군'),
      KoreaPlace('Pohang-si', '포항시'),
    ]),
    KoreaRegion('Gyeongnam', '경남', aliases: ['Gyeongsangnam-do', '경상남도'], [
      KoreaPlace('Geoje-si', '거제시'),
      KoreaPlace('Geochang-gun', '거창군'),
      KoreaPlace('Goseong-gun', '고성군'),
      KoreaPlace('Gimhae-si', '김해시'),
      KoreaPlace('Namhae-gun', '남해군'),
      KoreaPlace('Miryang-si', '밀양시'),
      KoreaPlace('Sacheon-si', '사천시'),
      KoreaPlace('Sancheong-gun', '산청군'),
      KoreaPlace('Yangsan-si', '양산시'),
      KoreaPlace('Uiryeong-gun', '의령군'),
      KoreaPlace('Jinju-si', '진주시'),
      KoreaPlace('Changnyeong-gun', '창녕군'),
      KoreaPlace('Changwon-si', '창원시'),
      KoreaPlace('Tongyeong-si', '통영시'),
      KoreaPlace('Hadong-gun', '하동군'),
      KoreaPlace('Haman-gun', '함안군'),
      KoreaPlace('Hamyang-gun', '함양군'),
      KoreaPlace('Hapcheon-gun', '합천군'),
    ]),
    KoreaRegion('Jeju', '제주', aliases: ['Jeju-do', '제주도', '제주특별자치도'], [
      KoreaPlace('Seogwipo-si', '서귀포시'),
      KoreaPlace('Jeju-si', '제주시'),
    ]),
  ];

  /// Finds the choice that [value] stands for: "Busan", "부산",
  /// "Haeundae-gu, Busan" or "해운대구, 부산". Returns null for free text.
  static KoreaPlaceChoice? parse(String value) {
    final v = value.trim().toLowerCase();
    if (v.isEmpty) return null;
    for (final r in regions) {
      if (r.allNames.any((n) => n.toLowerCase() == v)) return KoreaPlaceChoice(r);
      for (final p in r.places) {
        if ('${p.en}, ${r.en}'.toLowerCase() == v || '${p.ko}, ${r.ko}' == v) return KoreaPlaceChoice(r, p);
      }
    }
    return null;
  }

  /// "Haeundae-gu" → "haeundae". Names without a suffix stay as they are.
  static String _stem(String en) => en.toLowerCase().replaceFirst(RegExp(r'-(gu|si|gun)$'), '');

  /// Stems used by more than one region (Jung-gu, Goseong-gun …). A job only
  /// matches these when its location also names the right region.
  static final Set<String> _sharedStems = () {
    final seen = <String, int>{};
    for (final r in regions) {
      for (final p in r.places) {
        seen.update(_stem(p.en), (n) => n + 1, ifAbsent: () => 1);
      }
    }
    // Region names that are also place names (Gwangju, Jeju) count as shared.
    for (final r in regions) {
      final s = r.en.toLowerCase();
      if (seen.containsKey(s)) seen[s] = seen[s]! + 1;
    }
    return {for (final e in seen.entries) if (e.value > 1) e.key};
  }();

  static bool _mentions(String lowerText, String name) {
    final n = name.toLowerCase();
    if (RegExp(r'[가-힣]').hasMatch(n)) return lowerText.contains(n);
    return RegExp('(^|[^a-z])${RegExp.escape(n)}(\$|[^a-z])').hasMatch(lowerText);
  }

  static bool _mentionsRegion(String lowerText, KoreaRegion r) => r.allNames.any((n) => _mentions(lowerText, n));

  static bool _mentionsPlace(String lowerText, KoreaPlace p) {
    final stem = _stem(p.en);
    final en = RegExp('(^|[^a-z])${RegExp.escape(stem)}(-?(gu|si|gun))?(\$|[^a-z])').hasMatch(lowerText);
    final koStem = p.ko.substring(0, p.ko.length - 1);
    final ko = lowerText.contains(p.ko) || (koStem.length >= 2 && lowerText.contains(koStem));
    return en || ko;
  }

  /// True when a job at [jobLocation] belongs to [choice].
  static bool matches(String jobLocation, KoreaPlaceChoice choice) {
    final text = jobLocation.toLowerCase();
    final place = choice.place;
    if (place == null) {
      if (!_mentionsRegion(text, choice.region)) return false;
      // "Gwangju" is also Gwangju-si in Gyeonggi: skip jobs that name the
      // other region.
      final stem = choice.region.en.toLowerCase();
      if (!_sharedStems.contains(stem)) return true;
      return !regions.any((r) => r != choice.region && r.places.any((p) => _stem(p.en) == stem) && _mentionsRegion(text, r));
    }
    if (!_mentionsPlace(text, place)) return false;
    if (_sharedStems.contains(_stem(place.en))) return _mentionsRegion(text, choice.region);
    return true;
  }
}
