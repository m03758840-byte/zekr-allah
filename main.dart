import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';

const green = Color(0xFF103C32);
const gold = Color(0xFFD7B56D);
const dhikrList = <String>[
  'سُبْحَانَ اللَّهِ',
  'الْحَمْدُ لِلَّهِ',
  'اللَّهُ أَكْبَرُ',
  'لَا إِلَهَ إِلَّا اللَّهُ',
  'أَسْتَغْفِرُ اللَّهَ',
  'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّد',
  'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();
  runApp(const ZekrAllahApp());
}

class ZekrAllahApp extends StatelessWidget {
  const ZekrAllahApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'ذِكْر الله',
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: green, brightness: Brightness.light),
      scaffoldBackgroundColor: const Color(0xFFF7F6F0),
      fontFamily: 'Arial',
      appBarTheme: const AppBarTheme(backgroundColor: green, foregroundColor: Colors.white, centerTitle: true),
    ),
    home: const HomePage(),
  );
}

class ReminderService {
  static final plugin = FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    const settings = InitializationSettings(android: android, iOS: ios);
    await plugin.initialize(settings);
  }

  static Future<void> requestPermissions() async {
    await plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    await plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, badge: true, sound: true);
  }

  static Future<void> schedule({
    required bool enabled,
    required int intervalMinutes,
    required TimeOfDay start,
    required TimeOfDay end,
    required bool sound,
  }) async {
    await plugin.cancelAll();
    if (!enabled) return;
    final now = DateTime.now();
    final startMinute = start.hour * 60 + start.minute;
    final endMinute = end.hour * 60 + end.minute;
    if (startMinute == endMinute) return;

    // Schedule the next seven days locally. The app can refresh this schedule on launch.
    int id = 100;
    // Keep within the common iOS pending-notification limit (48 max at 30-minute intervals).
    for (int day = 0; day < 1; day++) {
      final date = DateTime(now.year, now.month, now.day).add(Duration(days: day));
      final startAt = date.add(Duration(minutes: startMinute));
      final endAt = date.add(Duration(minutes: endMinute <= startMinute ? endMinute + 1440 : endMinute));
      var next = startAt.isAfter(now) ? startAt : now.add(const Duration(minutes: 1));
      final first = startAt.isAfter(now) ? startAt : date.add(Duration(minutes: startMinute));
      if (first.isBefore(now)) {
        final elapsed = now.difference(first).inMinutes;
        final steps = (elapsed / intervalMinutes).ceil();
        next = first.add(Duration(minutes: steps * intervalMinutes));
      } else {
        next = first;
      }
      while (next.isBefore(endAt) && id < 1000) {
        if (next.isAfter(now)) {
          final message = dhikrList[(id - 100) % dhikrList.length];
          await plugin.zonedSchedule(
            id,
            'ذِكْر الله',
            message,
            tz.TZDateTime.from(next, tz.local),
            NotificationDetails(
              android: AndroidNotificationDetails(
                'zekr_reminders',
                'تذكيرات الذكر',
                channelDescription: 'تذكيرات دورية بذكر الله',
                importance: Importance.defaultImportance,
                priority: Priority.defaultPriority,
                playSound: sound,
              ),
              iOS: DarwinNotificationDetails(presentSound: sound),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        }
        next = next.add(Duration(minutes: intervalMinutes));
        id++;
      }
    }
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  int count = 0;
  int selectedDhikr = 0;
  int interval = 60;
  bool reminders = true;
  bool sound = true;
  TimeOfDay start = const TimeOfDay(hour: 7, minute: 0);
  TimeOfDay end = const TimeOfDay(hour: 22, minute: 0);
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
    ReminderService.initialize();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      count = p.getInt('count') ?? 0;
      selectedDhikr = p.getInt('selectedDhikr') ?? 0;
      interval = p.getInt('interval') ?? 60;
      reminders = p.getBool('reminders') ?? true;
      sound = p.getBool('sound') ?? true;
      start = TimeOfDay(hour: p.getInt('startHour') ?? 7, minute: p.getInt('startMinute') ?? 0);
      end = TimeOfDay(hour: p.getInt('endHour') ?? 22, minute: p.getInt('endMinute') ?? 0);
      loaded = true;
    });
    await _applySchedule();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('count', count);
    await p.setInt('selectedDhikr', selectedDhikr);
    await p.setInt('interval', interval);
    await p.setBool('reminders', reminders);
    await p.setBool('sound', sound);
    await p.setInt('startHour', start.hour);
    await p.setInt('startMinute', start.minute);
    await p.setInt('endHour', end.hour);
    await p.setInt('endMinute', end.minute);
  }

  Future<void> _applySchedule() async {
    if (!loaded) return;
    await ReminderService.requestPermissions();
    await ReminderService.schedule(enabled: reminders, intervalMinutes: interval, start: start, end: end, sound: sound);
  }

  Future<void> _chooseTime(bool isStart) async {
    final picked = await showTimePicker(context: context, initialTime: isStart ? start : end);
    if (picked == null) return;
    setState(() { if (isStart) { start = picked; } else { end = picked; } });
    await _save();
    await _applySchedule();
  }

  String _time(TimeOfDay t) => MaterialLocalizations.of(context).formatTimeOfDay(t);

  @override
  Widget build(BuildContext context) {
    final pages = [_home(), _tasbeeh(), _daily(), _settings()];
    return Scaffold(
      appBar: AppBar(
        title: const Column(children: [
          Text('ذِكْر الله', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22)),
          Text('رفيقك إلى الذكر والطمأنينة', style: TextStyle(fontSize: 11, color: Color(0xFFE8D8B5))),
        ]),
      ),
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.radio_button_checked), label: 'السبحة'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), label: 'الأذكار'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'الإعدادات'),
        ],
      ),
    );
  }

  Widget _home() => ListView(padding: const EdgeInsets.all(18), children: [
    Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [green, Color(0xFF1C5948)]), borderRadius: BorderRadius.circular(24)),
      child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('﴿ أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ ﴾', style: TextStyle(color: Colors.white, fontSize: 19, height: 1.8), textAlign: TextAlign.center),
        SizedBox(height: 10),
        Text('سورة الرعد · ٢٨', style: TextStyle(color: gold)),
      ]),
    ),
    const SizedBox(height: 18),
    const Text('ذِكر اليوم', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: green)),
    const SizedBox(height: 10),
    Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
      Text(dhikrList[selectedDhikr], textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, height: 1.8, color: green, fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      const Text('اجعل لسانك رطبًا بذكر الله', style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 14),
      FilledButton.icon(onPressed: () => setState(() => tab = 1), icon: const Icon(Icons.touch_app), label: const Text('ابدأ التسبيح')),
    ]))),
    const SizedBox(height: 14),
    Card(child: ListTile(leading: const Icon(Icons.notifications_active_outlined, color: green), title: const Text('التذكير بالذكر'), subtitle: Text(reminders ? 'كل ${interval == 30 ? 'نصف ساعة' : interval == 60 ? 'ساعة' : 'ساعتين'} · ${_time(start)} – ${_time(end)}' : 'متوقف'), trailing: Switch(value: reminders, onChanged: (v) async { setState(() => reminders = v); await _save(); await _applySchedule(); }))),
    const SizedBox(height: 18),
    const Center(child: Text('صناعة وتطوير محمد شاهين', style: TextStyle(color: Colors.black45, fontSize: 12))),
  ]);

  Widget _tasbeeh() => Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    const Text('السُّبْحَة الإلكترونية', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: green)),
    const SizedBox(height: 24),
    DropdownButton<int>(value: selectedDhikr, isExpanded: true, items: List.generate(dhikrList.length, (i) => DropdownMenuItem(value: i, child: Text(dhikrList[i], textDirection: TextDirection.rtl))), onChanged: (v) async { if (v != null) { setState(() { selectedDhikr = v; count = 0; }); await _save(); } }),
    const SizedBox(height: 22),
    Text('$count', style: const TextStyle(fontSize: 64, fontWeight: FontWeight.bold, color: green)),
    const SizedBox(height: 18),
    FilledButton(
      style: FilledButton.styleFrom(backgroundColor: green, fixedSize: const Size(190, 190), shape: const CircleBorder()),
      onPressed: () async { setState(() => count++); await _save(); },
      child: const Text('سَبِّحْ', style: TextStyle(fontSize: 28, color: Colors.white)),
    ),
    const SizedBox(height: 18),
    OutlinedButton.icon(onPressed: () async { setState(() => count = 0); await _save(); }, icon: const Icon(Icons.refresh), label: const Text('تصفير العداد')),
  ])));

  Widget _daily() => ListView(padding: const EdgeInsets.all(18), children: [
    const Text('أذكار مختارة', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: green)),
    const SizedBox(height: 8),
    const Text('يمكنك قراءة الأذكار دون اتصال بالإنترنت.', style: TextStyle(color: Colors.black54)),
    ...[
      ('أذكار الصباح', ['أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ', 'اللَّهُمَّ بِكَ أَصْبَحْنَا وَبِكَ أَمْسَيْنَا', 'رَضِيتُ بِاللَّهِ رَبًّا وَبِالإِسْلَامِ دِينًا وَبِمُحَمَّدٍ ﷺ نَبِيًّا']),
      ('أذكار المساء', ['أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ', 'اللَّهُمَّ بِكَ أَمْسَيْنَا وَبِكَ أَصْبَحْنَا', 'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ']),
      ('أذكار عامة', ['سُبْحَانَ اللَّهِ وَبِحَمْدِهِ', 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ', 'أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ']),
    ].map((section) => Card(child: ExpansionTile(title: Text(section.$1, style: const TextStyle(fontWeight: FontWeight.bold, color: green)), children: section.$2.map((z) => ListTile(title: Text(z, textAlign: TextAlign.right, style: const TextStyle(fontSize: 17, height: 1.7)), trailing: IconButton(icon: const Icon(Icons.copy), onPressed: () { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يمكنك تحديد الذكر ونسخه من جهازك.'))); }))).toList()))),
  ]);

  Widget _settings() => ListView(padding: const EdgeInsets.all(18), children: [
    const Text('إعدادات التذكير', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: green)),
    SwitchListTile(title: const Text('تفعيل التذكيرات'), subtitle: const Text('إشعارات دورية بذكر الله'), value: reminders, onChanged: (v) async { setState(() => reminders = v); await _save(); await _applySchedule(); }),
    const Divider(),
    const Text('الفترة بين كل تذكير', style: TextStyle(fontWeight: FontWeight.bold)),
    RadioListTile<int>(title: const Text('نصف ساعة'), value: 30, groupValue: interval, onChanged: (v) async { setState(() => interval = v!); await _save(); await _applySchedule(); }),
    RadioListTile<int>(title: const Text('ساعة'), value: 60, groupValue: interval, onChanged: (v) async { setState(() => interval = v!); await _save(); await _applySchedule(); }),
    RadioListTile<int>(title: const Text('ساعتان'), value: 120, groupValue: interval, onChanged: (v) async { setState(() => interval = v!); await _save(); await _applySchedule(); }),
    const Divider(),
    ListTile(title: const Text('بداية التذكير'), subtitle: Text(_time(start)), leading: const Icon(Icons.wb_sunny_outlined), trailing: const Icon(Icons.edit), onTap: () => _chooseTime(true)),
    ListTile(title: const Text('نهاية التذكير'), subtitle: Text(_time(end)), leading: const Icon(Icons.nights_stay_outlined), trailing: const Icon(Icons.edit), onTap: () => _chooseTime(false)),
    SwitchListTile(title: const Text('صوت خفيف'), subtitle: const Text('تشغيل صوت الإشعار عند توفر دعم النظام'), value: sound, onChanged: (v) async { setState(() => sound = v); await _save(); await _applySchedule(); }),
    const SizedBox(height: 16),
    const Card(child: Padding(padding: EdgeInsets.all(16), child: Column(children: [Text('ذِكْر الله', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: green)), SizedBox(height: 6), Text('صناعة وتطوير محمد شاهين', style: TextStyle(color: Colors.black54))]))),
  ]);
}
