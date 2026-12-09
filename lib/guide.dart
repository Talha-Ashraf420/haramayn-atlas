typedef Recitation = ({
  String arabic,
  String reading,
  String meaning,
  String urdu,
});
typedef Stage = ({
  String name,
  String summary,
  String instruction,
  String urdu,
  String source,
  List<Recitation> prayers,
});

const stages = <Stage>[
  (
    name: 'Prepare for the journey',
    summary: 'Your route and ihram garments',
    instruction: 'Know which Meeqat applies to your route. Bathe if possible and prepare your clothing before reaching it. Men wear the two ihram cloths. Women wear modest clothing. If flying towards Jeddah for Umrah, prepare before boarding and follow the crew’s announcement.',
    urdu: 'روانگی سے پہلے اپنے راستے کی میقات معلوم کریں اور احرام کی تیاری کریں۔',
    source: 'Saudi Ministry of Hajj and Umrah · Ihram Guide, pp. 4–13',
    prayers: [],
  ),
  (
    name: 'Enter ihram',
    summary: 'Intention and Talbiyah',
    instruction: 'Intend Umrah in your heart by the applicable Meeqat or when aligned with it. Begin the Talbiyah and repeat it on the journey. Observe ihram restrictions, including perfume, cutting hair and nails, and sexual relations. This guide covers the ordinary journey. Ask your scholar about individual circumstances.',
    urdu: 'میقات پر یا اس کے برابر پہنچنے تک دل میں عمرے کی نیت کریں اور تلبیہ پڑھیں۔',
    source: 'Ministry of Hajj and Umrah · Rituals Guide; Sahih al-Bukhari 1549',
    prayers: [
      (
        arabic: 'لَبَّيْكَ اللَّهُمَّ عُمْرَةً',
        reading: 'Labbayka Allāhumma ʿumratan',
        meaning: 'Here I am, O Allah, for Umrah.',
        urdu: 'اے اللہ! میں عمرے کے لیے حاضر ہوں۔',
      ),
      (
        arabic: 'لَبَّيْكَ اللَّهُمَّ لَبَّيْكَ، لَبَّيْكَ لَا شَرِيكَ لَكَ لَبَّيْكَ، إِنَّ الْحَمْدَ وَالنِّعْمَةَ لَكَ وَالْمُلْكَ، لَا شَرِيكَ لَكَ',
        reading: 'Labbayka Allāhumma labbayk. Labbayka lā sharīka laka labbayk. Innal-ḥamda wan-niʿmata laka wal-mulk. Lā sharīka lak.',
        meaning: 'I answer Your call, O Allah. You have no partner. Praise, blessings and sovereignty are Yours.',
        urdu: 'اے اللہ! میں حاضر ہوں۔ تیرا کوئی شریک نہیں۔ تمام تعریف، نعمت اور بادشاہی تیری ہے۔',
      ),
    ],
  ),
  (
    name: 'Enter the mosque',
    summary: 'Arrival at Al-Masjid Al-Haram',
    instruction: 'Enter calmly, with your right foot, and ask Allah for His mercy. Prepare for Tawaf with wudu. Find the Black Stone starting line without pushing through the crowd.',
    urdu: 'مسجد میں دایاں پاؤں پہلے رکھیں، دعا پڑھیں اور طواف کے آغاز کی جگہ پہچانیں۔',
    source: 'Sahih Muslim 713a · Mosque-entry supplication',
    prayers: [
      (
        arabic: 'اللَّهُمَّ افْتَحْ لِي أَبْوَابَ رَحْمَتِكَ',
        reading: 'Allāhumma iftaḥ lī abwāba raḥmatik.',
        meaning: 'O Allah, open the doors of Your mercy for me.',
        urdu: 'اے اللہ! میرے لیے اپنی رحمت کے دروازے کھول دے۔',
      ),
    ],
  ),
  (
    name: 'Perform Tawaf',
    summary: 'Seven circuits around the Kaaba',
    instruction: 'Begin at the Black Stone line. Say Allahu akbar, pointing towards the Stone if you cannot reach it. Keep the Kaaba on your left and pass outside the Hijr enclosure. Each full return to the line completes one circuit. Make your own duas throughout. Between the Yemeni Corner and the Black Stone, recite the dua below.',
    urdu: 'کعبہ کو بائیں طرف رکھ کر حجرِ اسود کے سامنے سے سات چکر لگائیں۔ حطیم کے باہر سے گزریں۔',
    source: 'Sahih al-Bukhari 1613 · Sunan Abi Dawud 1892 · Qur’an 2:201',
    prayers: [
      (
        arabic: 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
        reading: 'Rabbanā ātinā fi d-dunyā ḥasanatan wa fi l-ākhirati ḥasanatan wa qinā ʿadhāba n-nār.',
        meaning: 'Our Lord, grant us good in this life and in the Hereafter, and protect us from the Fire.',
        urdu: 'اے ہمارے رب! ہمیں دنیا اور آخرت میں بھلائی دے اور آگ کے عذاب سے بچا۔',
      ),
    ],
  ),
  (
    name: 'Pray after Tawaf',
    summary: 'Two rak‘ahs and Zamzam',
    instruction: 'After the seventh circuit, move with the crowd. Men cover the right shoulder. Pray two rak‘ahs behind Maqam Ibrahim if feasible, or elsewhere in the mosque when crowded. Drink Zamzam and continue to Safa.',
    urdu: 'طواف کے بعد دو رکعت نماز ادا کریں۔ زمزم پئیں اور صفا کی جانب جائیں۔',
    source: 'Sahih Muslim 1218a · Nusuk Umrah Journey',
    prayers: [],
  ),
  (
    name: 'Walk between Safa and Marwah',
    summary: 'Seven one-way journeys',
    instruction: 'Start at Safa. On the first approach recite the words below from Qur’an 2:158 and “I begin with what Allah began with.” At the hills face the Qiblah, praise Allah and make dua. Walk to Marwah for leg one and back to Safa for leg two. Men who are able quicken their pace between the green markers. The seventh leg ends at Marwah.',
    urdu: 'صفا سے آغاز کریں۔ صفا سے مروہ تک ایک چکر ہے۔ ساتواں چکر مروہ پر ختم ہوتا ہے۔',
    source: 'Qur’an 2:158 · Sahih Muslim 1218a',
    prayers: [
      (
        arabic: 'إِنَّ الصَّفَا وَالْمَرْوَةَ مِنْ شَعَائِرِ اللَّهِ',
        reading: 'Inna ṣ-Ṣafā wal-Marwata min shaʿāʾirillāh.',
        meaning: 'Safa and Marwah are among the symbols of Allah.',
        urdu: 'بے شک صفا اور مروہ اللہ کی نشانیوں میں سے ہیں۔',
      ),
      (
        arabic: 'أَبْدَأُ بِمَا بَدَأَ اللَّهُ بِهِ',
        reading: 'Abdaʾu bimā badaʾa Allāhu bih.',
        meaning: 'I begin with what Allah began with.',
        urdu: 'میں اُس سے شروع کرتا ہوں جس سے اللہ نے شروع کیا۔',
      ),
    ],
  ),
  (
    name: 'Complete Umrah',
    summary: 'Shaving or shortening the hair',
    instruction: 'After Sa‘i, men shave or shorten their hair. Women trim about a fingertip’s length from the ends. This completes Umrah and releases the pilgrim from ihram. When leaving the mosque, ask Allah for His bounty.',
    urdu: 'سعی کے بعد مرد سر منڈوائیں یا بال چھوٹے کرائیں۔ خواتین بالوں کے سروں سے انگلی کے پور کے برابر کاٹیں۔',
    source: 'Nusuk Umrah Journey · Sahih Muslim 713a',
    prayers: [
      (
        arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ مِنْ فَضْلِكَ',
        reading: 'Allāhumma innī asʾaluka min faḍlik.',
        meaning: 'O Allah, I ask You for Your bounty.',
        urdu: 'اے اللہ! میں تجھ سے تیرا فضل مانگتا ہوں۔',
      ),
    ],
  ),
];
