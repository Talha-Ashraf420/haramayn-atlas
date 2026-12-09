import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'typography.dart';

typedef Dua = ({
  String occasion,
  String arabic,
  String reading,
  String meaning,
  String urdu,
  String source,
});
const dailyDuas = <Dua>[
  (
    occasion: 'On waking',
    arabic: 'الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ',
    reading:
        'Alḥamdu lillāhi alladhī aḥyānā baʿda mā amātanā wa ilayhi n-nushūr.',
    meaning: 'Praise belongs to Allah, who gave us life after sleep. To Him we will be raised.',
    urdu: 'تمام تعریف اللہ کے لیے ہے جس نے ہمیں موت کے بعد زندگی دی اور اسی کی طرف دوبارہ اٹھ کر جانا ہے۔',
    source: 'Sahih al-Bukhari 6324',
  ),
  (
    occasion: 'Leaving home',
    arabic: 'بِسْمِ اللَّهِ تَوَكَّلْتُ عَلَى اللَّهِ لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
    reading:
        'Bismillāh, tawakkaltu ʿalallāh, lā ḥawla wa lā quwwata illā billāh.',
    meaning: 'In Allah’s name, I place my trust in Allah. All strength and power come from Him.',
    urdu: 'اللہ کے نام سے، میں نے اللہ پر بھروسا کیا۔ طاقت اور قوت صرف اللہ کی مدد سے ہے۔',
    source: 'Sunan Abi Dawud 5095',
  ),
  (
    occasion: 'Entering the mosque',
    arabic: 'اللَّهُمَّ افْتَحْ لِي أَبْوَابَ رَحْمَتِكَ',
    reading: 'Allāhumma iftaḥ lī abwāba raḥmatik.',
    meaning: 'O Allah, open the doors of Your mercy for me.',
    urdu: 'اے اللہ! میرے لیے اپنی رحمت کے دروازے کھول دے۔',
    source: 'Sahih Muslim 713a',
  ),
  (
    occasion: 'After prayer',
    arabic: 'اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ',
    reading: 'Allāhumma anta s-salām, wa minka s-salām, tabārakta yā dhal-jalāli wal-ikrām.',
    meaning: 'O Allah, You are Peace and peace comes from You. Blessed are You, Lord of majesty and honour.',
    urdu: 'اے اللہ! تو سلامتی والا ہے اور سلامتی تجھ ہی سے ہے۔ اے عظمت اور بزرگی والے، تو بابرکت ہے۔',
    source: 'Sahih Muslim 591 · After seeking forgiveness three times',
  ),
  (
    occasion: 'Leaving the mosque',
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ مِنْ فَضْلِكَ',
    reading: 'Allāhumma innī asʾaluka min faḍlik.',
    meaning: 'O Allah, I ask You for Your bounty.',
    urdu: 'اے اللہ! میں تجھ سے تیرا فضل مانگتا ہوں۔',
    source: 'Sahih Muslim 713a',
  ),
  (
    occasion: 'Before sleep',
    arabic: 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا',
    reading: 'Bismika Allāhumma amūtu wa aḥyā.',
    meaning: 'In Your name, O Allah, I die and I live.',
    urdu: 'اے اللہ! تیرے نام سے میں مرتا ہوں اور جیتا ہوں۔',
    source: 'Sahih al-Bukhari 6324',
  ),
];

class DuaLibrary extends StatelessWidget {
  const DuaLibrary({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text('Masnoon duas', style: displayHeading),
          const SizedBox(height: 18),
          for (final (index, dua) in dailyDuas.indexed) ...[
            ExpansionTile(
              onExpansionChanged: (_) => HapticFeedback.selectionClick(),
              leading: Icon(
                const [
                  Icons.wb_twilight_outlined,
                  Icons.door_front_door_outlined,
                  Icons.mosque_outlined,
                  Icons.self_improvement,
                  Icons.exit_to_app,
                  Icons.bedtime_outlined,
                ][index],
                size: 21,
              ),
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(dua.occasion),
              childrenPadding: const EdgeInsets.fromLTRB(6, 0, 6, 20),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SelectableText(
                  dua.arabic,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontSize: 27,
                    height: 1.8,
                    color: Color(0xff171717),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  dua.reading,
                  style: const TextStyle(
                    fontStyle: FontStyle.italic,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 10),
                Text(dua.meaning),
                Text(
                  dua.urdu,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(fontSize: 17, height: 1.8),
                ),
                const SizedBox(height: 12),
                Text(dua.source, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            const Divider(height: 1),
          ],
        ],
      ),
    ),
  );
}
