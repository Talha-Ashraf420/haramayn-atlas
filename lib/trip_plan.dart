import 'dart:convert';

import 'city_guide.dart' show CityPlace;

typedef Practice = ({
  String id,
  String title,
  String detail,
  String source,
  String url,
  String group,
});
const practices = <Practice>[
  (
    id: 'tawaf',
    title: 'Make a voluntary Tawaf',
    detail: 'On a later day in Makkah, you may set aside time for seven circuits around the Kaaba if you are able. Follow current access arrangements and choose a time that suits your health and the crowd.',
    source: 'Jamiʿ at-Tirmidhi 959',
    url: 'https://sunnah.com/tirmidhi:959',
    group: 'Makkah',
  ),
  (
    id: 'night',
    title: 'Make dua before Fajr',
    detail: 'If you wake in the last third of the night, use a quiet moment to ask Allah for forgiveness and make personal dua. Leave enough time to prepare for Fajr.',
    source: 'Sahih al-Bukhari 1145',
    url: 'https://sunnah.com/bukhari:1145',
    group: 'Dua',
  ),
  (
    id: 'quran',
    title: 'Read a passage of Qur’an',
    detail: 'Choose a passage you can read comfortably. Read its meaning and pause over one verse you would like to remember.',
    source: 'Qur’an 73:20',
    url: 'https://quran.com/73/20',
    group: 'Recitation',
  ),
  (
    id: 'dua',
    title: 'Make personal dua',
    detail: 'Set aside a quiet moment to ask Allah for what you need. You can keep a list of people you want to remember in your own words.',
    source: 'Qur’an 2:186',
    url: 'https://quran.com/2/186',
    group: 'Dua',
  ),
  (
    id: 'dhikr',
    title: 'Remember Allah',
    detail: 'Make room for dhikr in the morning or evening. You might say SubhanAllah, Alhamdulillah and Allahu akbar as you sit or walk.',
    source: 'Qur’an 33:41–42',
    url: 'https://quran.com/33/41-42',
    group: 'Dhikr',
  ),
  (
    id: 'salawat',
    title: 'Send blessings upon the Prophet ﷺ',
    detail: 'Take a quiet moment to send salawat and salam upon the Prophet ﷺ. You can do this in either city or at home.',
    source: 'Qur’an 33:56',
    url: 'https://quran.com/33/56',
    group: 'Dhikr',
  ),
  (
    id: 'forgive',
    title: 'Ask forgiveness for yourself and others',
    detail: 'Remember the believers who came before you. Ask Allah to forgive you and them, and to clear resentment from your heart.',
    source: 'Qur’an 59:10',
    url: 'https://quran.com/59/10',
    group: 'Dua',
  ),
  (
    id: 'charity',
    title: 'Give sadaqah',
    detail: 'Choose an amount within your means and a recipient or charity you trust. You can give privately at any point on your trip.',
    source: 'Qur’an 2:261',
    url: 'https://quran.com/2/261',
    group: 'Service',
  ),
  (
    id: 'help',
    title: 'Help a fellow pilgrim',
    detail: 'Offer a seat, help a companion carry a bag, or speak a kind word. Ask first if someone would like help.',
    source: 'Sahih al-Bukhari 2989',
    url: 'https://sunnah.com/bukhari:2989',
    group: 'Service',
  ),
  (
    id: 'duha',
    title: 'Pray two rak‘ahs of Duha',
    detail: 'If you wish, set aside time for this voluntary prayer in the forenoon, after the sun has risen well above the horizon and before midday.',
    source: 'Sahih al-Bukhari 1178',
    url: 'https://sunnah.com/bukhari:1178',
    group: 'Prayer',
  ),
  (
    id: 'quba',
    title: 'Visit Quba Mosque',
    detail: 'If your Madinah schedule allows, visit Quba Mosque and pray two rak‘ahs there. Allow time for the return journey.',
    source: 'Sahih al-Bukhari 1193–1194',
    url: 'https://sunnah.com/bukhari:1194',
    group: 'Madinah',
  ),
  (
    id: 'regular-sunnah',
    title: 'Make time for regular Sunnah prayers',
    detail: 'The narration describes twelve rak‘ahs across the day and night. Ask your imam how to observe your usual practice while travelling.',
    source: 'Sahih Muslim 728a',
    url: 'https://sunnah.com/muslim:728a',
    group: 'Prayer',
  ),
  (
    id: 'mosque-greeting',
    title: 'Greet the mosque with prayer',
    detail: 'When entering a mosque, the narration describes praying two rak‘ahs before sitting. For arrival in ihram at the Sacred Mosque, follow the Umrah rites guide.',
    source: 'Sahih al-Bukhari 444',
    url: 'https://sunnah.com/bukhari:444',
    group: 'Prayer',
  ),
  (
    id: 'greeting',
    title: 'Welcome someone warmly',
    detail: 'Greet a fellow pilgrim with a cheerful face. Even a small kindness can matter to someone far from home.',
    source: 'Sahih Muslim 2626',
    url: 'https://sunnah.com/muslim:2626',
    group: 'Service',
  ),
  (
    id: 'food',
    title: 'Share a meal and offer salam',
    detail: 'Invite a companion to eat or offer food to someone who needs it. Greet people whether you already know them or are meeting them for the first time.',
    source: 'Sahih al-Bukhari 12',
    url: 'https://sunnah.com/bukhari:12',
    group: 'Service',
  ),
];

class TripItem {
  final String title, note, slot, practice;
  final String guide;
  final bool done;
  final CityPlace? stop;
  final Map<String, bool> purchases;
  const TripItem(
    this.title,
    this.note,
    this.slot, {
    this.practice = '',
    this.guide = '',
    this.done = false,
    this.stop,
    this.purchases = const {},
  });
  factory TripItem.amaal(Practice p, String slot) =>
      TripItem(p.title, p.detail, slot, practice: p.id);
  TripItem changed({
    String? title,
    String? note,
    String? slot,
    bool? done,
    Map<String, bool>? purchases,
  }) => TripItem(
    title ?? this.title,
    note ?? this.note,
    slot ?? this.slot,
    practice: practice,
    guide: guide,
    done: done ?? this.done,
    stop: stop,
    purchases: purchases ?? this.purchases,
  );
  Map<String, dynamic> toJson() => {
    'title': title,
    'note': note,
    'slot': slot,
    'practice': practice,
    'guide': guide,
    'done': done,
    if (stop != null) 'stop': stop!.toJson(),
    if (purchases.isNotEmpty) 'purchases': purchases,
  };
  factory TripItem.fromJson(Map<String, dynamic> m) => TripItem(
    m['title'],
    m['note'],
    m['slot'],
    practice: m['practice'],
    guide: m['guide'] ?? '',
    done: m['done'],
    stop: m['stop'] == null ? null : CityPlace(m['stop']),
    purchases: Map<String, bool>.from(m['purchases'] ?? {}),
  );
}

class TripDay {
  final String city;
  final List<TripItem> items;
  TripDay(this.city, this.items);
  Map<String, dynamic> toJson() => {
    'city': city,
    'items': items.map((x) => x.toJson()).toList(),
  };
  factory TripDay.fromJson(Map<String, dynamic> m) =>
      TripDay(m['city'], [for (final i in m['items']) TripItem.fromJson(i)]);
}

const beforeTravel = [
  TripItem(
    'Check travel documents and bookings',
    'Keep copies of your passport, travel authorization, accommodation and transport details available offline. Check official requirements for your travel dates.',
    'Before booking',
  ),
  TripItem(
    'Map your route to the Meeqat',
    'Confirm the applicable Meeqat with your group. If flying directly towards Makkah for Umrah, plan for the crossing before landing. If visiting Madinah first, prepare for ihram on the later journey to Makkah.',
    'Before leaving',
  ),
  TripItem(
    'Pack for ihram and the journey',
    'Set aside your ihram clothing, comfortable footwear, regular medicines and a charged phone. Keep essentials in your hand luggage.',
    'Before leaving',
  ),
  TripItem(
    'Review the rites and your duas',
    'Read through the seven guide steps. Write down any personal questions to discuss with a trusted scholar and people you would like to remember in dua.',
    'Before leaving',
  ),
  TripItem(
    'Agree on a meeting point',
    'Save the hotel address and contact details. Agree where to meet if your group gets separated.',
    'Before leaving',
  ),
];

class TripPlan {
  final DateTime start;
  final List<TripDay>
  days; // First entry is preparation, before the dated trip.
  TripPlan(this.start, this.days);
  String encode() => jsonEncode({
    'version': 1,
    'start': start.toIso8601String(),
    'days': days.map((d) => d.toJson()).toList(),
  });
  factory TripPlan.decode(String s) {
    final m = jsonDecode(s);
    if (m['version'] != 1 || (m['days'] as List).length < 2) {
      throw const FormatException('Invalid trip');
    }
    return TripPlan(DateTime.parse(m['start']), [
      for (final day in m['days']) TripDay.fromJson(day),
    ]);
  }
  static DateTime calendarDate(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);
  DateTime dateFor(int day) => start.add(Duration(days: day - 1));
  int initialDay(DateTime now) {
    final saudi = now.toUtc().add(const Duration(hours: 3));
    return (calendarDate(saudi).difference(start).inDays + 1).clamp(
      0,
      days.length - 1,
    );
  }

  factory TripPlan.build(
    DateTime start,
    int makkah,
    int madinah, {
    required bool madinahFirst,
  }) {
    if (makkah < 1 || madinah < 0 || makkah + madinah > 366) {
      throw ArgumentError(
        'Choose 1 to 366 trip days, including a day in Makkah.',
      );
    }
    final cities = [for (var i = 0; i < makkah; i++) 'Makkah'];
    cities.insertAll(
      madinahFirst ? 0 : cities.length,
      List.filled(madinah, 'Madinah'),
    );
    final days = [
      TripDay('Before travel', [...beforeTravel]),
    ];
    final seen = <String, int>{};
    for (final (i, city) in cities.indexed) {
      final visit = seen[city] ?? 0;
      seen[city] = visit + 1;
      final items = <TripItem>[];
      if (visit == 0) {
        if (city == 'Makkah') {
          items.add(
            TripItem(
              i == 0
                  ? 'Prepare for your inbound Meeqat'
                  : 'Travel from Madinah to Makkah',
              i == 0
                  ? 'Prepare before your route reaches the Meeqat. Follow your group’s guidance on where to enter ihram.'
                  : 'Allow time for Dhul Hulayfah on the usual road route. Confirm the crossing with your operator and enter ihram by the applicable Meeqat.',
              'On the way',
            ),
          );
          items.add(
            const TripItem(
              'Perform your Umrah',
              'Follow the Guide from ihram through Tawaf, the prayer after Tawaf, Sa‘i and cutting the hair. Fit the arrival arrangements around your journey.',
              'On arrival',
              guide: 'rites',
            ),
          );
        } else {
          items.add(
            TripItem(
              i == 0 ? 'Arrive in Madinah' : 'Travel to Madinah',
              'Allow time for transport and check-in. Save your hotel location and choose a meeting point before you head out.',
              'On arrival',
            ),
          );
          items.add(
            const TripItem(
              'Visit the Prophet’s Mosque',
              'Join a congregational prayer when convenient. Follow the visitor flow when offering salam. Check Nusuk if you would like to arrange a Rawdah visit.',
              'After settling in',
              guide: 'rawdah',
            ),
          );
        }
        items.add(
          const TripItem(
            'Settle in and rest',
            'Make time for a meal and rest. Check local prayer times and agree on the next meeting point.',
            'Around your journey',
          ),
        );
      } else {
        final morning = city == 'Madinah' && visit == 1
            ? 'quba'
            : ['quran', 'duha', 'dhikr'][(visit - 1) % 3];
        final evening = city == 'Madinah'
            ? ['salawat', 'dua', 'forgive'][(visit - 1) % 3]
            : ['dua', 'dhikr', 'forgive'][(visit - 1) % 3];
        TripItem pick(String id, String slot) =>
            TripItem.amaal(practices.firstWhere((p) => p.id == id), slot);
        items.add(
          pick(city == 'Makkah' && visit == 1 ? 'tawaf' : morning, 'Morning'),
        );
        if (visit == 2) {
          items.add(
            TripItem(
              city == 'Madinah'
                  ? 'Plan an optional visit to Uhud'
                  : 'Explore Makkah’s historic sites',
              'Choose a site in the city guide. Check the route and set a return time around your prayers and transport.',
              'Between prayers',
              guide: 'ziyarah',
            ),
          );
        }
        items.add(
          visit.isEven
              ? pick(visit % 4 == 0 ? 'help' : 'charity', 'Afternoon')
              : const TripItem(
                  'Leave time between prayers',
                  'Return to your accommodation for a meal or rest. Check the local prayer timetable before going out again.',
                  'Midday',
                ),
        );
        items.add(pick(evening, 'Evening'));
      }
      if (i == cities.length - 1) {
        items.add(
          const TripItem(
            'Prepare for departure',
            'Confirm your pickup and luggage arrangements. Leave enough time to return to the hotel and reach your departure point.',
            'Before departure',
          ),
        );
      }
      days.add(TripDay(city, items));
    }
    return TripPlan(calendarDate(start), days);
  }
}
