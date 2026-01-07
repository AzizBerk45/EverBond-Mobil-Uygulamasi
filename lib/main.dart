import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:latlong2/latlong.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ntp/ntp.dart';
import 'package:geolocator/geolocator.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:open_file/open_file.dart';
import 'package:local_auth/local_auth.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();

  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);


  await ThemeManager.loadTheme();
  await AuthManager.init();

  TimeManager.syncTime().catchError((e) {
    debugPrint("Zaman senkronizasyon hatası: $e");
  });

  runApp(const EverBondApp());
}

class AuthManager {
  static final ValueNotifier<bool> isBiometricEnabled = ValueNotifier(false);
  static const String _key = 'biometric_enabled';
  static final LocalAuthentication auth = LocalAuthentication();

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    isBiometricEnabled.value = prefs.getBool(_key) ?? false;
  }

  static Future<void> setBiometric(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
    isBiometricEnabled.value = value;
  }

  static Future<bool> authenticate() async {
    try {
      final bool canAuth = await auth.canCheckBiometrics || await auth.isDeviceSupported();
      if (!canAuth) return false;

      return await auth.authenticate(
        localizedReason: 'Giriş yapmak için kimliğinizi doğrulayın',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
          useErrorDialogs: true,
        ),
      );
    } catch (e) {
      debugPrint("Auth Error: $e");
      return false;
    }
  }
}

class TimeManager {
  static Duration _offset = Duration.zero;

  static Future<void> syncTime() async {
    try {
      DateTime networkTime =
      await NTP.now().timeout(const Duration(seconds: 3));
      _offset = networkTime.difference(DateTime.now());
    } catch (e) {
      _offset = Duration.zero;
    }
  }

  static DateTime get now => DateTime.now().add(_offset);
}

class ThemeManager {
  static final ValueNotifier<ThemeMode> themeNotifier =
  ValueNotifier(ThemeMode.system);

  static Future<void> saveTheme(ThemeMode mode) async {
    themeNotifier.value = mode;
    final prefs = await SharedPreferences.getInstance();
    int themeIndex = 0;
    if (mode == ThemeMode.light) {
      themeIndex = 1;
    }
    if (mode == ThemeMode.dark) {
      themeIndex = 2;
    }
    await prefs.setInt('theme_mode', themeIndex);
  }

  static Future<void> loadTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final int? savedTheme = prefs.getInt('theme_mode');
      if (savedTheme == null) {
        return;
      }
      if (savedTheme == 1) {
        themeNotifier.value = ThemeMode.light;
      } else if (savedTheme == 2) {
        themeNotifier.value = ThemeMode.dark;
      } else {
        themeNotifier.value = ThemeMode.system;
      }
    } catch (e) {
      debugPrint("Tema yükleme hatası: $e");
    }
  }
}

class AppColors {
  static const primary = Color(0xFF6C63FF);
  static const secondary = Color(0xFF03DAC6);
  static const darkBackground = Color(0xFF121212);
  static const darkSurface = Color(0xFF1E1E1E);
  static const lightBackground = Color(0xFFF5F5F5);
  static const lightSurface = Color(0xFFFFFFFF);
}

class CategoryModel {
  final String name;
  final Color color;
  final IconData icon;

  CategoryModel(this.name, this.color, this.icon);
}

final List<CategoryModel> appCategories = [
  CategoryModel('Tümü', Colors.transparent, Icons.all_inclusive),
  CategoryModel('Genel', const Color(0xFF6C63FF), Icons.push_pin),
  CategoryModel('Özel', Colors.redAccent, Icons.favorite),
  CategoryModel('Eğlence', Colors.orangeAccent, Icons.celebration),
  CategoryModel('Doğa', Colors.green, Icons.forest),
  CategoryModel('İş/Okul', Colors.blueAccent, Icons.work),
  CategoryModel('Aile', Colors.pinkAccent, Icons.family_restroom),
];

class Memory {
  final String id;
  String title;
  String description;
  final LatLng position;
  DateTime date;
  String? imagePath;
  String? audioPath;
  final String? videoPath;
  int colorValue;

  Memory(this.id, this.title, this.description, this.position, this.date,
      {this.imagePath, this.audioPath, this.videoPath, this.colorValue = 0xFF6C63FF});

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'latitude': position.latitude,
      'longitude': position.longitude,
      'date': date.toIso8601String(),
      'imagePath': imagePath,
      'audioPath': audioPath,
      'colorValue': colorValue,
    };
  }

  factory Memory.fromJson(Map<String, dynamic> json) {
    return Memory(
      json['id'],
      json['title'],
      json['description'],
      LatLng(json['latitude'], json['longitude']),
      DateTime.parse(json['date']),
      imagePath: json['imagePath'],
      audioPath: json['audioPath'],
      colorValue: json['colorValue'] ?? 0xFF6C63FF,
    );
  }
}

class LegacyMessage {
  final String id;
  final String recipient;
  final String message;
  final DateTime? unlockDate;
  final String? imagePath;
  final String? audioPath;
  final String? videoPath;

  bool get isLocked =>
      unlockDate != null && TimeManager.now.isBefore(unlockDate!);

  LegacyMessage(this.id, this.recipient, this.message, this.unlockDate,
      {this.imagePath, this.audioPath, this.videoPath});

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'recipient': recipient,
      'message': message,
      'unlockDate': unlockDate?.toIso8601String(),
      'imagePath': imagePath,
      'audioPath': audioPath,
      'videoPath': videoPath,
    };
  }

  factory LegacyMessage.fromJson(Map<String, dynamic> json) {
    return LegacyMessage(
      json['id'],
      json['recipient'],
      json['message'],
      json['unlockDate'] != null ? DateTime.parse(json['unlockDate']) : null,
      imagePath: json['imagePath'],
      audioPath: json['audioPath'],
      videoPath: json['videoPath'],
    );
  }
}
class EverBondApp extends StatelessWidget {
  const EverBondApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeManager.themeNotifier,
      builder: (context, currentMode, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'EverBond',
          theme: _buildLightTheme(),
          darkTheme: _buildDarkTheme(),
          themeMode: currentMode,
          home: const AuthGuard(),
        );
      },
    );
  }

  ThemeData _buildLightTheme() {
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.lightBackground,
      primaryColor: AppColors.primary,
      cardColor: AppColors.lightSurface,
      textTheme: GoogleFonts.latoTextTheme().copyWith(
        titleLarge: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.bold, color: Colors.black),
        titleMedium: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.bold, color: Colors.black87),
        bodyMedium: GoogleFonts.lato(color: Colors.black87),
        bodyLarge: GoogleFonts.lato(color: Colors.black87),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.lightSurface,
        foregroundColor: Colors.black,
        centerTitle: true,
        elevation: 0,
        titleTextStyle: GoogleFonts.playfairDisplay(
            color: Colors.black, fontSize: 22, fontWeight: FontWeight.bold),
      ),
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        secondary: AppColors.secondary,
        surface: AppColors.lightSurface,
      ),
    );
  }

  ThemeData _buildDarkTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      primaryColor: AppColors.primary,
      cardColor: AppColors.darkSurface,
      textTheme:
      GoogleFonts.latoTextTheme(ThemeData.dark().textTheme).copyWith(
        titleLarge: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.bold, color: Colors.white),
        titleMedium: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.bold, color: Colors.white70),
        bodyMedium: GoogleFonts.lato(color: Colors.white70),
        bodyLarge: GoogleFonts.lato(color: Colors.white70),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.darkSurface,
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        titleTextStyle: GoogleFonts.playfairDisplay(
            color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
      ),
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primary,
        secondary: AppColors.secondary,
        surface: AppColors.darkSurface,
      ),
    );
  }
}

class AuthGuard extends StatefulWidget {
  const AuthGuard({super.key});

  @override
  State<AuthGuard> createState() => _AuthGuardState();
}

class _AuthGuardState extends State<AuthGuard> with WidgetsBindingObserver {
  bool _isAuthenticated = false;
  bool _isLoading = true;

  bool _settingsLoaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FlutterNativeSplash.remove();
    _initialCheck();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_settingsLoaded) return;

    if (AuthManager.isBiometricEnabled.value) {
      if (state == AppLifecycleState.paused) {
        setState(() => _isAuthenticated = false);
      } else if (state == AppLifecycleState.resumed) {
        if (!_isAuthenticated) {
          _authenticateUser();
        }
      }
    }
  }

  Future<void> _initialCheck() async {
    final prefs = await SharedPreferences.getInstance();

    final bool isLockEnabled = prefs.getBool('use_biometrics') ?? false;

    AuthManager.isBiometricEnabled.value = isLockEnabled;

    _settingsLoaded = true;

    if (isLockEnabled) {
      if (mounted) {
        setState(() {
          _isAuthenticated = false;
          _isLoading = false;
        });
        _authenticateUser();
      }
    } else {
      if (mounted) {
        setState(() {
          _isAuthenticated = true;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _authenticateUser() async {
    if (!_settingsLoaded || !AuthManager.isBiometricEnabled.value) return;

    final bool success = await AuthManager.authenticate();
    if (mounted) {
      setState(() {
        _isAuthenticated = success;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_isAuthenticated) {
      return const MainScreen();
    } else {
      return Scaffold(
        backgroundColor: AppColors.lightBackground,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_outline, size: 80, color: AppColors.primary),
              const SizedBox(height: 20),
              const Text(
                  "EverBond Kilitli",
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black87)
              ),
              const SizedBox(height: 10),
              const Text(
                "Giriş yapmak için doğrulama gerekli",
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 30),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                ),
                onPressed: _authenticateUser,
                icon: const Icon(Icons.fingerprint, size: 28),
                label: const Text("Kilidi Aç", style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      );
    }
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  late PageController _pageController;

  List<Memory> _memories = [];
  final String memoriesKey = 'saved_memories_v2';

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
    _loadMemories();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadMemories() async {
    final prefs = await SharedPreferences.getInstance();
    final String? memoriesString = prefs.getString(memoriesKey);

    if (memoriesString != null) {
      List<dynamic> jsonList = jsonDecode(memoriesString);
      setState(() {
        _memories = jsonList.map((e) => Memory.fromJson(e)).toList();
      });
    } else {
      setState(() {
        _memories = [
          Memory(
              '1',
              'Galata Kulesi',
              'İlk buluşma noktamız.',
              const LatLng(41.0256, 28.9741),
              TimeManager.now.subtract(const Duration(days: 365))),
        ];
      });
    }
  }

  Future<void> _saveMemories() async {
    final prefs = await SharedPreferences.getInstance();
    String jsonString = jsonEncode(_memories.map((e) => e.toJson()).toList());
    await prefs.setString(memoriesKey, jsonString);
  }

  void _addMemory(Memory memory) {
    setState(() {
      _memories = List.from(_memories)..add(memory);
    });
    _saveMemories();
  }

  void _updateMemory(
      Memory oldMemory,
      String newTitle,
      String newDesc,
      DateTime newDate,
      String? newImagePath,
      String? newAudioPath,
      int newColorValue) {
    setState(() {
      int index = _memories.indexOf(oldMemory);
      if (index != -1) {
        oldMemory.title = newTitle;
        oldMemory.description = newDesc;
        oldMemory.date = newDate;
        oldMemory.imagePath = newImagePath;
        oldMemory.audioPath = newAudioPath;
        oldMemory.colorValue = newColorValue;
        _memories = List.from(_memories);
      }
    });
    _saveMemories();
  }

  void _deleteMemory(Memory memory) {
    setState(() {
      _memories = List.from(_memories)..removeWhere((m) => m.id == memory.id);
    });
    _saveMemories();
  }

  void _onPageChanged(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  void _onBottomNavTapped(int index) {
    setState(() {
      _currentIndex = index;
    });
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController,
        onPageChanged: _onPageChanged,
        physics: const BouncingScrollPhysics(),
        children: [
          const VaultPage(),

          MapPage(
            memories: _memories,
            onAddMemory: _addMemory,
            onUpdateMemory: _updateMemory,
            onDeleteMemory: _deleteMemory,
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onBottomNavTapped,
        backgroundColor: Theme.of(context).cardColor,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: Colors.grey,
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.lock_clock), label: 'Miras Kasası'),
          BottomNavigationBarItem(icon: Icon(Icons.map), label: 'Anı Haritası'),
        ],
      ),
    );
  }
}

class AudioPlayerWidget extends StatefulWidget {
  final String audioPath;
  const AudioPlayerWidget({super.key, required this.audioPath});

  @override
  State<AudioPlayerWidget> createState() => _AudioPlayerWidgetState();
}

class _AudioPlayerWidgetState extends State<AudioPlayerWidget> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool isPlaying = false;
  Timer? _waveformTimer;
  List<double> _barHeights = List.generate(30, (_) => 0.1);

  @override
  void dispose() {
    _audioPlayer.dispose();
    _waveformTimer?.cancel();
    super.dispose();
  }

  void _updateBars() {
    if (!mounted) return;
    setState(() {
      _barHeights = List.generate(30, (index) {
        double time = DateTime.now().millisecondsSinceEpoch / 400;
        double wave = sin(index * 0.5 + time) * 0.5 + 0.5;
        double noise = Random().nextDouble() * 0.3;
        return (wave * 0.5 + noise * 0.5).clamp(0.1, 1.0);
      });
    });
  }

  void _startWaveformAnimation() {
    _waveformTimer?.cancel();
    _waveformTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      _updateBars();
    });
  }

  void _stopWaveformAnimation() {
    _waveformTimer?.cancel();
    if (mounted) {
      setState(() {
        _barHeights = List.generate(30, (_) => 0.15 + Random().nextDouble() * 0.1);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.primary,
            radius: 20,
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: Icon(
                isPlaying ? Icons.pause : Icons.play_arrow,
                color: Colors.white,
                size: 24,
              ),
              onPressed: () async {
                try {
                  if (isPlaying) {
                    await _audioPlayer.pause();
                    _stopWaveformAnimation();
                    setState(() => isPlaying = false);
                  } else {
                    await _audioPlayer.play(DeviceFileSource(widget.audioPath));
                    _startWaveformAnimation();
                    setState(() => isPlaying = true);
                    _audioPlayer.onPlayerComplete.listen((event) {
                      if (mounted) {
                        _stopWaveformAnimation();
                        setState(() => isPlaying = false);
                      }
                    });
                  }
                } catch (e) {
                  if (!context.mounted) return;

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Oynatma hatası: $e')),
                  );
                }
              },
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: SizedBox(
              height: 40,
              child: CustomPaint(
                painter: VoiceWavePainter(
                  barHeights: _barHeights,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class VoiceWavePainter extends CustomPainter {
  final List<double> barHeights;
  final Color color;

  VoiceWavePainter({required this.barHeights, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final double totalWidth = size.width;
    final int count = barHeights.length;
    const double gap = 2.0;
    final double barWidth = (totalWidth - (gap * (count - 1))) / count;

    for (int i = 0; i < count; i++) {
      double heightRatio = barHeights[i];
      double barHeight = heightRatio * size.height;
      if (heightRatio < 0.1) barHeight = 5;

      final double top = (size.height - barHeight) / 2;
      final double left = i * (barWidth + gap);

      final RRect rRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, barWidth, barHeight),
        const Radius.circular(4),
      );

      paint.color = color.withValues(alpha: 0.5 + (heightRatio * 0.5));
      canvas.drawRRect(rRect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant VoiceWavePainter oldDelegate) => true;
}

class VaultPage extends StatefulWidget {
  const VaultPage({super.key});

  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> {
  List<LegacyMessage> messages = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      String? storedData = prefs.getString('saved_messages_v2');

      if (storedData == null) {
        debugPrint("V2 boş, eski kayıtlara bakılıyor...");
        storedData = prefs.getString('saved_messages');
      }
      storedData ??= prefs.getString('legacy_storage');

      if (storedData != null) {
        final List<dynamic> decoded = jsonDecode(storedData);

        if (decoded.isEmpty) {
          _loadSampleData();
        } else {
          setState(() {
            messages = decoded.map((e) => LegacyMessage.fromJson(e)).toList();
          });
        }
      } else {
        _loadSampleData();
      }

    } catch (e) {
      debugPrint("Veri kurtarma hatası: $e");
      _loadSampleData();
    }
  }

  void _loadSampleData() {
    setState(() {
      messages = [
        LegacyMessage(
          'ornek_1',
          'Kızım Zeynep',
          '18. Yaş Günü Hediyen 🎁 (Bu bir örnektir)',
          DateTime(2043, 1, 8),
        ),
        LegacyMessage(
          'ornek_2',
          'Eşime Not',
          'Seni seviyorum, bunu unutma.',
          null,
        ),
      ];
    });
    _saveData();
  }

  Future<void> _saveData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encodedData = jsonEncode(messages.map((e) => e.toJson()).toList());
      await prefs.setString('saved_messages_v2', encodedData);
    } catch (e) {
      debugPrint("Kaydetme hatası: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Miras Kasası'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const SettingsPage()));
            },
          ),
        ],
      ),
      body: messages.isEmpty
          ? const Center(
          child: Text('Henüz bir miras bırakılmadı.', style: TextStyle(color: Colors.grey)))
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: messages.length,
        itemBuilder: (context, index) {
          final msg = messages[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: Hero(
                tag: 'msg_img_${msg.id}',
                child: CircleAvatar(
                  backgroundColor: msg.isLocked ? Colors.grey : AppColors.secondary,

                  backgroundImage: (!msg.isLocked && msg.imagePath != null)
                      ? FileImage(File(msg.imagePath!)) as ImageProvider
                      : null,
                  // -----------------------------------

                  child: (msg.isLocked || msg.imagePath == null)
                      ? Icon(
                    msg.isLocked ? Icons.lock : Icons.message,
                    color: Colors.white,
                  )
                      : null,
                ),
              ),
              title: Text(msg.recipient, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                msg.isLocked
                    ? "Kilitli • ${DateFormat('dd.MM.yyyy').format(msg.unlockDate!)}"
                    : (msg.imagePath != null ? '📷 ' : '') +
                    (msg.audioPath != null ? '🎤 ' : '') +
                    msg.message,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () {
                if (msg.isLocked) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Bu mesaj kilitli!')),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => LegacyDetailPage(msg: msg),
                    ),
                  );
                }
              },
              onLongPress: () {
                if (!msg.isLocked) {
                  _showDeleteConfirmation(context, msg);
                }
              },
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddLegacyDialog(context),
        icon: const Icon(Icons.history_edu),
        label: const Text('Miras Bırak'),
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context, LegacyMessage msg) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silinsin mi?'),
        content: const Text('Bu mirası silmek istediğinize emin misiniz?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              setState(() {
                messages.remove(msg);
                _saveData();
              });
              Navigator.pop(ctx);
            },
            child: const Text('Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showAddLegacyDialog(BuildContext context) {
    final recipientController = TextEditingController();
    final messageController = TextEditingController();
    final AudioRecorder audioRecorder = AudioRecorder();

    DateTime selectedUnlockDate = DateTime.now().add(const Duration(days: 1));
    String? selectedImagePath;
    String? selectedVideoPath;
    String? selectedAudioPath;
    bool isLockEnabled = false;
    bool isRecording = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, dialogSetState) {
            return AlertDialog(
              backgroundColor: Theme.of(context).brightness == Brightness.dark
                  ? AppColors.darkSurface
                  : AppColors.lightSurface,
              title: const Text('Geleceğe Mesaj Bırak'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [

                    if (selectedImagePath != null)
                      Stack(
                        children: [
                          Container(
                            height: 200,
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 15),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
                              image: DecorationImage(
                                image: FileImage(File(selectedImagePath!)),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          // Silme Butonu
                          Positioned(
                            right: 5,
                            top: 5,
                            child: CircleAvatar(
                              backgroundColor: Colors.black54,
                              radius: 16,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.close, color: Colors.white, size: 18),
                                onPressed: () => dialogSetState(() => selectedImagePath = null),
                              ),
                            ),
                          )
                        ],
                      ),

                    if (selectedVideoPath != null)
                      Stack(
                        children: [
                          GestureDetector(
                            onTap: () {
                              OpenFile.open(selectedVideoPath!);
                            },
                            child: Container(
                              height: 150,
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 15),
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.deepPurple, width: 2),
                              ),
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.play_circle_fill, color: Colors.white, size: 50),
                                  SizedBox(height: 8),
                                  Text(
                                    "Önizleme için dokun",
                                    style: TextStyle(color: Colors.white70, fontSize: 12),
                                  )
                                ],
                              ),
                            ),
                          ),
                          // Silme Butonu
                          Positioned(
                            right: 5,
                            top: 5,
                            child: CircleAvatar(
                              backgroundColor: Colors.white24,
                              radius: 16,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.close, color: Colors.white, size: 18),
                                onPressed: () => dialogSetState(() => selectedVideoPath = null),
                              ),
                            ),
                          )
                        ],
                      ),

                    TextField(
                      controller: recipientController,
                      decoration: const InputDecoration(
                        labelText: 'Kime',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: messageController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Mesajınız',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.message),
                      ),
                    ),
                    const SizedBox(height: 10),

                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Zaman Kilidi', style: TextStyle(fontWeight: FontWeight.bold)),
                      value: isLockEnabled,
                      activeThumbColor: AppColors.secondary,
                      onChanged: (val) => dialogSetState(() => isLockEnabled = val),
                    ),
                    if (isLockEnabled)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today, color: AppColors.secondary),
                        label: Text(
                          "Açılma Tarihi: ${DateFormat('dd.MM.yyyy').format(selectedUnlockDate)}",
                          style: const TextStyle(color: AppColors.secondary),
                        ),
                        onPressed: () async {
                          final DateTime? picked = await showDatePicker(
                            context: context,
                            initialDate: selectedUnlockDate,
                            firstDate: DateTime.now(),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) dialogSetState(() => selectedUnlockDate = picked);
                        },
                      ),
                    const Divider(height: 30),

                    const Text("Medya Ekle", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _mediaButton(
                          icon: Icons.camera_alt,
                          label: "Fotoğraf",
                          color: Colors.blue,
                          onTap: () async {
                            final picker = ImagePicker();
                            final XFile? img = await picker.pickImage(source: ImageSource.gallery);
                            if (img != null) dialogSetState(() => selectedImagePath = img.path);
                          },
                        ),
                        _mediaButton(
                          icon: Icons.videocam,
                          label: "Video",
                          color: Colors.purple,
                          onTap: () async {
                            final picker = ImagePicker();
                            final XFile? vid = await picker.pickVideo(source: ImageSource.gallery);
                            if (vid != null) dialogSetState(() => selectedVideoPath = vid.path);
                          },
                        ),
                        _mediaButton(
                          icon: isRecording ? Icons.stop_circle : Icons.mic,
                          label: isRecording ? "Durdur" : "Ses",
                          color: isRecording ? Colors.red : Colors.orange,
                          onTap: () async {
                            if (isRecording) {
                              try {
                                final path = await audioRecorder.stop();
                                dialogSetState(() {
                                  isRecording = false;
                                  selectedAudioPath = path;
                                });
                              } catch (e) { debugPrint("$e"); }
                            } else {
                              showModalBottomSheet(
                                context: context,
                                builder: (BuildContext bc) {
                                  return Wrap(
                                    children: <Widget>[
                                      ListTile(
                                        leading: const Icon(Icons.mic, color: Colors.red),
                                        title: const Text('Yeni Ses Kaydet'),
                                        onTap: () async {
                                          Navigator.pop(bc);
                                          try {
                                            if (await audioRecorder.hasPermission()) {
                                              final dir = await getApplicationDocumentsDirectory();
                                              final path = '${dir.path}/legacy_rec_${DateTime.now().millisecondsSinceEpoch}.m4a';
                                              await audioRecorder.start(const RecordConfig(), path: path);
                                              dialogSetState(() => isRecording = true);
                                            }
                                          } catch (e) { debugPrint("$e"); }
                                        },
                                      ),
                                      ListTile(
                                        leading: const Icon(Icons.audio_file, color: Colors.teal),
                                        title: const Text('Dosyalardan Seç'),
                                        onTap: () async {
                                          Navigator.pop(bc);
                                          FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.audio);
                                          if (result != null) {
                                            dialogSetState(() {
                                              selectedAudioPath = result.files.single.path;
                                            });
                                          }
                                        },
                                      ),
                                    ],
                                  );
                                },
                              );
                            }
                          },
                        ),
                      ],
                    ),

                    if (selectedAudioPath != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 15),
                        child: Row(
                          children: [
                            Expanded(child: AudioPlayerWidget(audioPath: selectedAudioPath!)),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => dialogSetState(() => selectedAudioPath = null),
                            )
                          ],
                        ),
                      )
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  ),
                  onPressed: () {
                    final recipient = recipientController.text.trim();
                    final message = messageController.text.trim();

                    final bool hasContent = message.isNotEmpty ||
                        selectedImagePath != null ||
                        selectedVideoPath != null ||
                        selectedAudioPath != null;

                    if (recipient.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("Lütfen 'Kime' kısmını doldurun!"),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }

                    if (!hasContent) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("Lütfen bir mesaj yazın veya fotoğraf/video ekleyin!"),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }

                    final msg = LegacyMessage(
                      DateTime.now().toString(),
                      recipient,
                      message,
                      isLockEnabled ? selectedUnlockDate : null,
                      imagePath: selectedImagePath,
                      audioPath: selectedAudioPath,
                      videoPath: selectedVideoPath,
                    );

                    setState(() {
                      messages.add(msg);
                      _saveData();
                    });

                    Navigator.pop(ctx);
                  },
                  child: const Text('Kaydet'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _mediaButton({required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(50),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
              border: Border.all(color: color.withValues(alpha: 0.5)),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
        ),
        const SizedBox(height: 5),
        Text(label, style: TextStyle(fontSize: 12, color: color)),
      ],
    );
  }
}

class LegacyDetailPage extends StatelessWidget {
  final LegacyMessage msg;
  const LegacyDetailPage({super.key, required this.msg});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(msg.recipient),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            if (msg.imagePath != null)
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FullScreenImagePage(
                        imagePath: msg.imagePath!,
                        tag: 'msg_img_${msg.id}',
                      ),
                    ),
                  );
                },
                child: Hero(
                  tag: 'msg_img_${msg.id}',
                  child: SizedBox(
                    height: 300,
                    width: double.infinity,
                    child: Image.file(File(msg.imagePath!), fit: BoxFit.cover),
                  ),
                ),
              ),

            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(msg.message, style: const TextStyle(fontSize: 18)),
                  const SizedBox(height: 20),

                  if(msg.audioPath != null)
                    AudioPlayerWidget(audioPath: msg.audioPath!),

                  if(msg.videoPath != null)
                    ListTile(
                      leading: const Icon(Icons.play_circle_fill, size: 40, color: Colors.purple),
                      title: const Text("Video Ekli"),
                      subtitle: const Text("İzlemek için dokunun"),
                      onTap: () => OpenFile.open(msg.videoPath!),
                    )
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}

class FullScreenImagePage extends StatelessWidget {
  final String imagePath;
  final String tag;

  const FullScreenImagePage({super.key, required this.imagePath, required this.tag});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: Hero(
          tag: tag,
          child: InteractiveViewer(
            panEnabled: true,
            boundaryMargin: const EdgeInsets.all(20),
            minScale: 0.5,
            maxScale: 4.0,
            child: kIsWeb
                ? Image.network(imagePath)
                : Image.file(File(imagePath)),
          ),
        ),
      ),
    );
  }
}
class MapPage extends StatefulWidget {
  final List<Memory> memories;
  final Function(Memory) onAddMemory;
  final Function(Memory, String, String, DateTime, String?, String?, int)
  onUpdateMemory;
  final Function(Memory) onDeleteMemory;

  const MapPage({
    super.key,
    required this.memories,
    required this.onAddMemory,
    required this.onUpdateMemory,
    required this.onDeleteMemory,
  });

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage>
    with AutomaticKeepAliveClientMixin, TickerProviderStateMixin {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  List<Memory> _filteredMemories = [];
  bool _showResultsList = false;

  int? _selectedCategoryColor;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _filteredMemories = widget.memories;
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didUpdateWidget(MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.memories != oldWidget.memories) {
      _onSearchChanged();
    }
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _animatedMapMove(LatLng destLocation, double destZoom) {
    final latTween = Tween<double>(
      begin: _mapController.camera.center.latitude,
      end: destLocation.latitude,
    );
    final lngTween = Tween<double>(
      begin: _mapController.camera.center.longitude,
      end: destLocation.longitude,
    );
    final zoomTween = Tween<double>(
      begin: _mapController.camera.zoom,
      end: destZoom,
    );

    final controller = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    final Animation<double> animation = CurvedAnimation(
      parent: controller,
      curve: Curves.easeInOut,
    );

    controller.addListener(() {
      _mapController.move(
        LatLng(latTween.evaluate(animation), lngTween.evaluate(animation)),
        zoomTween.evaluate(animation),
      );
    });

    animation.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        controller.dispose();
      }
    });

    controller.forward();
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();

    setState(() {
      _filteredMemories = widget.memories.where((mem) {
        final matchesText = mem.title.toLowerCase().contains(query) ||
            mem.description.toLowerCase().contains(query);

        final matchesCategory = _selectedCategoryColor == null ||
            mem.colorValue == _selectedCategoryColor;

        return matchesText && matchesCategory;
      }).toList();

      _showResultsList = query.isNotEmpty && _filteredMemories.isNotEmpty;
    });
  }

  void _onCategorySelected(int? colorValue) {
    setState(() {
      if (_selectedCategoryColor == colorValue) {
        _selectedCategoryColor = null;
      } else {
        _selectedCategoryColor = colorValue;
      }
    });
    _onSearchChanged();
  }

  Future<void> _moveToCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Konum servisleri kapalı.')));
      }
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Konum izni reddedildi.')));
        }
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Konum izni kalıcı olarak engellendi.')));
      }
      return;
    }

    Position position = await Geolocator.getCurrentPosition();
    _animatedMapMove(LatLng(position.latitude, position.longitude), 15.0);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final topPadding = MediaQuery.of(context).padding.top + 10;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: const LatLng(41.0082, 28.9784),
            initialZoom: 13.0,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onLongPress: (tapPosition, point) =>
                _showEditOrAddDialog(context, point: point),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.everbond.app',
              tileBuilder: isDarkMode ? null : undefinedTileBuilder,
            ),
            if (isDarkMode)
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                tileBuilder: (context, widget, tile) {
                  return ColorFiltered(
                    colorFilter: const ColorFilter.matrix(<double>[
                      -1, 0, 0, 0, 255,
                      0, -1, 0, 0, 255,
                      0, 0, -1, 0, 255,
                      0, 0, 0, 1, 0,
                    ]),
                    child: widget,
                  );
                },
              ),
            MarkerClusterLayerWidget(
              options: MarkerClusterLayerOptions(
                maxClusterRadius: 45,
                size: const Size(40, 40),
                alignment: Alignment.center,
                padding: const EdgeInsets.all(50),
                maxZoom: 15,
                markers: _filteredMemories.map((mem) {
                  return Marker(
                    point: mem.position,
                    width: 80,
                    height: 80,
                    child: GestureDetector(
                      onTap: () => _showDetailDialog(context, mem),
                      child: Container(
                        color: Colors.transparent,
                        child: Icon(Icons.location_on,
                            color: Color(mem.colorValue), size: 45),
                      ),
                    ),
                  );
                }).toList(),
                builder: (context, markers) {
                  return Container(
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Center(
                      child: Text(
                        markers.length.toString(),
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        Positioned(
          top: topPadding,
          left: 20,
          right: 20,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Card(
                elevation: 4,
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: _showResultsList && _filteredMemories.isNotEmpty
                      ? const BorderRadius.vertical(top: Radius.circular(20))
                      : BorderRadius.circular(30),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Anı ara...',
                      border: InputBorder.none,
                      icon: const Icon(Icons.search, color: AppColors.primary),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          FocusScope.of(context).unfocus();
                        },
                      )
                          : null,
                    ),
                  ),
                ),
              ),
              if (_showResultsList && _filteredMemories.isNotEmpty)
                Container(
                  constraints: const BoxConstraints(maxHeight: 200),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(20)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ListView.separated(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    itemCount: _filteredMemories.length,
                    separatorBuilder: (context, index) =>
                    const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final mem = _filteredMemories[index];
                      return ListTile(
                        leading: Icon(Icons.location_on,
                            color: Color(mem.colorValue), size: 20),
                        title: Text(mem.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          setState(() {
                            _showResultsList = false;
                          });
                          _animatedMapMove(mem.position, 16.0);
                        },
                      );
                    },
                  ),
                ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: appCategories.map((cat) {
                    final bool isAllCategory = cat.color == Colors.transparent;
                    final int catColorValue =
                    isAllCategory ? 0 : cat.color.toARGB32();
                    final bool isSelected =
                        (!isAllCategory && _selectedCategoryColor == catColorValue) ||
                            (isAllCategory && _selectedCategoryColor == null);

                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: ActionChip(
                        avatar: Icon(cat.icon,
                            size: 16,
                            color: isSelected
                                ? Colors.white
                                : (isAllCategory ? Colors.grey : cat.color)),
                        label: Text(cat.name),
                        backgroundColor: isSelected
                            ? (isAllCategory ? Colors.grey[700] : cat.color)
                            : Theme.of(context).cardColor,
                        labelStyle: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : Theme.of(context).textTheme.bodyMedium?.color,
                            fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal),
                        elevation: 2,
                        pressElevation: 4,
                        onPressed: () {
                          if (isAllCategory) {
                            _onCategorySelected(null);
                          } else {
                            _onCategorySelected(cat.color.toARGB32());
                          }
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          bottom: 20,
          right: 20,
          child: FloatingActionButton(
            heroTag: "btnLocation",
            backgroundColor: Theme.of(context).cardColor,
            onPressed: _moveToCurrentLocation,
            child: const Icon(Icons.my_location, color: AppColors.primary),
          ),
        ),
      ],
    );
  }

  void _showDeleteConfirmation(BuildContext context, Memory mem) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Anı Siliniyor'),
        content: const Text('Bu anıyı silmek istediğinize emin misiniz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              widget.onDeleteMemory(mem);
              Navigator.pop(ctx);
            },
            child: const Text('Evet', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showEditOrAddDialog(BuildContext context,
      {LatLng? point, Memory? memoryToEdit}) {
    final bool isEditing = memoryToEdit != null;

    final titleController =
    TextEditingController(text: isEditing ? memoryToEdit.title : '');
    final noteController =
    TextEditingController(text: isEditing ? memoryToEdit.description : '');

    DateTime selectedDate = isEditing ? memoryToEdit.date : TimeManager.now;
    String? selectedImagePath = isEditing ? memoryToEdit.imagePath : null;
    String? selectedAudioPath = isEditing ? memoryToEdit.audioPath : null;
    String? selectedVideoPath = isEditing ? memoryToEdit.videoPath : null;

    int selectedColorValue =
    isEditing ? memoryToEdit.colorValue : AppColors.primary.toARGB32();

    bool isRecording = false;
    final AudioRecorder audioRecorder = AudioRecorder();

    final List<Color> availableColors = [
      const Color(0xFF6C63FF),
      Colors.redAccent,
      Colors.orangeAccent,
      Colors.green,
      Colors.blueAccent,
      Colors.pinkAccent,
    ];

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(isEditing ? 'Anıyı Düzenle' : 'Yeni Anı Ekle'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selectedImagePath != null)
                      Stack(
                        children: [
                          Container(
                            height: 150, width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              image: DecorationImage(
                                image: kIsWeb
                                    ? NetworkImage(selectedImagePath!)
                                    : FileImage(File(selectedImagePath!)) as ImageProvider,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0, top: 0,
                            child: IconButton(
                              icon: const Icon(Icons.close, color: Colors.red),
                              onPressed: () => setState(() => selectedImagePath = null),
                            ),
                          )
                        ],
                      ),

                    if (selectedVideoPath != null)
                      Stack(
                        children: [
                          GestureDetector(
                            onTap: () => OpenFile.open(selectedVideoPath!),
                            child: Container(
                              height: 150, width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 15),
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.deepPurple, width: 2),
                              ),
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.play_circle_fill, color: Colors.white, size: 50),
                                  Text("Önizleme", style: TextStyle(color: Colors.white70, fontSize: 12))
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            right: 5, top: 5,
                            child: CircleAvatar(
                              backgroundColor: Colors.white24, radius: 16,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.close, color: Colors.white, size: 18),
                                onPressed: () => setState(() => selectedVideoPath = null),
                              ),
                            ),
                          )
                        ],
                      ),

                    if (selectedAudioPath != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10.0),
                        child: Stack(
                          children: [
                            AudioPlayerWidget(audioPath: selectedAudioPath!),
                            Positioned(
                              right: 0, top: 0,
                              child: GestureDetector(
                                onTap: () => setState(() => selectedAudioPath = null),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                                  child: const Icon(Icons.close, size: 14, color: Colors.white),
                                ),
                              ),
                            )
                          ],
                        ),
                      ),

                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(labelText: 'Başlık'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteController,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Notunuz'),
                    ),

                    const SizedBox(height: 20),
                    const Text("Medya Ekle", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                    const SizedBox(height: 10),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _mediaButton(
                          icon: Icons.camera_alt, label: "Fotoğraf", color: Colors.blue,
                          onTap: () async {
                            final picker = ImagePicker();
                            final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                            if (image != null) setState(() => selectedImagePath = image.path);
                          },
                        ),

                        _mediaButton(
                          icon: Icons.videocam, label: "Video", color: Colors.purple,
                          onTap: () async {
                            final picker = ImagePicker();
                            final XFile? video = await picker.pickVideo(source: ImageSource.gallery);
                            if (video != null) setState(() => selectedVideoPath = video.path);
                          },
                        ),

                        _mediaButton(
                          icon: isRecording ? Icons.stop_circle : Icons.mic,
                          label: isRecording ? "Durdur" : "Ses",
                          color: isRecording ? Colors.red : Colors.orange,
                          onTap: () {
                            if (isRecording) {
                              audioRecorder.stop().then((path) {
                                setState(() { isRecording = false; selectedAudioPath = path; });
                              });
                            } else {
                              showModalBottomSheet(
                                  context: context,
                                  builder: (BuildContext bc) {
                                    return Wrap(
                                      children: <Widget>[
                                        ListTile(
                                          leading: const Icon(Icons.mic, color: Colors.red),
                                          title: const Text('Yeni Ses Kaydet'),
                                          onTap: () async {
                                            Navigator.pop(bc);
                                            if (await audioRecorder.hasPermission()) {
                                              final dir = await getApplicationDocumentsDirectory();
                                              final path = '${dir.path}/audio_mem_${DateTime.now().millisecondsSinceEpoch}.m4a';
                                              await audioRecorder.start(const RecordConfig(), path: path);
                                              setState(() => isRecording = true);
                                            }
                                          },
                                        ),
                                        ListTile(
                                          leading: const Icon(Icons.audio_file, color: Colors.blue),
                                          title: const Text('Dosyalardan Seç'),
                                          onTap: () async {
                                            Navigator.pop(bc);
                                            FilePickerResult? result = await FilePicker.platform.pickFiles(type: FileType.audio);
                                            if (result != null) setState(() => selectedAudioPath = result.files.single.path);
                                          },
                                        ),
                                      ],
                                    );
                                  }
                              );
                            }
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.secondary.withValues(alpha: 0.2),
                      ),
                      onPressed: () async {
                        final DateTime? picked = await showDatePicker(
                          context: context, initialDate: selectedDate,
                          firstDate: DateTime(1900), lastDate: DateTime(2100),
                        );
                        if (picked != null) setState(() => selectedDate = picked);
                      },
                      icon: const Icon(Icons.calendar_month, color: AppColors.secondary),
                      label: Text("Tarih: ${DateFormat('dd.MM.yyyy').format(selectedDate)}",
                          style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black)),
                    ),

                    const SizedBox(height: 15),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: availableColors.map((color) {
                        final bool isSelected = color.toARGB32() == selectedColorValue;
                        return GestureDetector(
                          onTap: () => setState(() => selectedColorValue = color.toARGB32()),
                          child: CircleAvatar(
                            backgroundColor: color, radius: 15,
                            child: isSelected ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
                ElevatedButton(
                  onPressed: () {
                    if (isEditing) {
                      widget.onUpdateMemory(
                          memoryToEdit,
                          titleController.text.isEmpty ? 'Adsız' : titleController.text,
                          noteController.text,
                          selectedDate,
                          selectedImagePath,
                          selectedAudioPath,
                          selectedColorValue);
                    } else {
                      if (point != null) {
                        widget.onAddMemory(Memory(
                            TimeManager.now.toString(),
                            titleController.text.isEmpty ? 'Adsız' : titleController.text,
                            noteController.text,
                            point,
                            selectedDate,
                            imagePath: selectedImagePath,
                            audioPath: selectedAudioPath,
                            videoPath: selectedVideoPath,
                            colorValue: selectedColorValue));
                      }
                    }
                    Navigator.pop(ctx);
                  },
                  child: Text(isEditing ? 'Güncelle' : 'Kaydet'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDetailDialog(BuildContext context, Memory mem) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Color(mem.colorValue).withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.location_on,
                        color: Color(mem.colorValue), size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      mem.title,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                "Eklendiği Tarih: ${DateFormat('dd.MM.yyyy').format(mem.date)}",
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const Divider(height: 20),

              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (mem.imagePath != null)
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FullScreenImagePage(
                                  imagePath: mem.imagePath!,
                                  tag: 'map_img_${mem.id}',
                                ),
                              ),
                            );
                          },
                          child: Hero(
                            tag: 'map_img_${mem.id}',
                            child: Container(
                              height: 200,
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                image: DecorationImage(
                                  image: kIsWeb
                                      ? NetworkImage(mem.imagePath!)
                                      : ResizeImage(FileImage(File(mem.imagePath!)), width: 400)
                                  as ImageProvider,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                        ),

                      Text(
                        mem.description,
                        style: const TextStyle(fontSize: 16),
                      ),

                      if (mem.audioPath != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10.0),
                          child: AudioPlayerWidget(audioPath: mem.audioPath!),
                        ),

                      if (mem.videoPath != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10.0),
                          child: ListTile(
                            tileColor: Colors.deepPurple.withValues(alpha: 0.1),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            leading: const Icon(Icons.play_circle_fill, size: 40, color: Colors.purple),
                            title: const Text("Video Ekli"),
                            subtitle: const Text("İzlemek için dokunun"),
                            onTap: () => OpenFile.open(mem.videoPath!),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Divider(),

              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildActionButton(
                      context,
                      icon: Icons.directions,
                      label: 'Git',
                      color: Colors.green,
                      onTap: () async {
                        final lat = mem.position.latitude;
                        final lng = mem.position.longitude;
                        final Uri googleMapsUrl = Uri.parse(
                            "https://www.google.com/maps/search/?api=1&query=$lat,$lng");

                        try {
                          if (!await launchUrl(googleMapsUrl,
                              mode: LaunchMode.externalApplication)) {
                            throw 'Harita başlatılamadı';
                          }
                        } catch (e) {
                          debugPrint("Harita hatası: $e");
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text("Harita uygulaması açılamadı.")));
                          }
                        }
                      },
                    ),
                    _buildActionButton(
                      context,
                      icon: Icons.edit,
                      label: 'Düzenle',
                      color: Colors.blue,
                      onTap: () {
                        Navigator.pop(ctx);
                        _showEditOrAddDialog(context, memoryToEdit: mem);
                      },
                    ),
                    _buildActionButton(
                      context,
                      icon: Icons.delete,
                      label: 'Sil',
                      color: Colors.red,
                      onTap: () {
                        Navigator.pop(ctx);
                        _showDeleteConfirmation(context, mem);
                      },
                    ),
                    _buildActionButton(
                      context,
                      icon: Icons.close,
                      label: 'Kapat',
                      color: Colors.grey,
                      onTap: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(BuildContext context,
      {required IconData icon,
        required String label,
        required Color color,
        required VoidCallback onTap}) {
    return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: color),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: color, fontSize: 12))
          ]),
        ));
  }

  Widget undefinedTileBuilder(
      BuildContext context, Widget tileWidget, TileImage tile) {
    return tileWidget;
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool isBiometricEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadBiometricSetting();
  }

  Future<void> _loadBiometricSetting() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      isBiometricEnabled = prefs.getBool('use_biometrics') ?? false;
    });
  }

  @override
  Widget build(BuildContext context) {
    const TextStyle commonTextStyle = TextStyle(fontSize: 16, fontWeight: FontWeight.normal);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ayarlar'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Uygulama Görünümü',
            style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Tema Modu', style: commonTextStyle),

                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: ThemeManager.themeNotifier,
                    builder: (context, currentMode, child) {
                      return DropdownButton<ThemeMode>(
                        value: currentMode,
                        underline: const SizedBox(),
                        icon: const Icon(Icons.arrow_drop_down, color: AppColors.secondary),

                        onChanged: (ThemeMode? newMode) {
                          if (newMode != null) {
                            ThemeManager.saveTheme(newMode);
                          }
                        },
                        items: const [
                          DropdownMenuItem(
                            value: ThemeMode.dark,
                            child: Text('Koyu', style: commonTextStyle),
                          ),
                          DropdownMenuItem(
                            value: ThemeMode.light,
                            child: Text('Açık', style: commonTextStyle),
                          ),
                          DropdownMenuItem(
                            value: ThemeMode.system,
                            child: Text('Cihaz', style: commonTextStyle),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          const Text(
            'Güvenlik',
            style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: SwitchListTile(
              title: const Text('Biyometrik Kilit', style: commonTextStyle),
              subtitle: const Text('Uygulama açılışında parmak izi sor', style: TextStyle(fontSize: 12, color: Colors.grey)),
              value: isBiometricEnabled,
              activeTrackColor: AppColors.secondary,
              activeThumbColor: Colors.white,
              onChanged: (bool value) async {
                setState(() {
                  isBiometricEnabled = value;
                });

                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('use_biometrics', value);

                if (value && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Biyometrik kilit aktif edildi.")),
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

Widget _mediaButton({required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
  return Column(
    children: [
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(50),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Icon(icon, color: color, size: 28),
        ),
      ),
      const SizedBox(height: 5),
      Text(label, style: TextStyle(fontSize: 12, color: color)),
    ],
  );
}
