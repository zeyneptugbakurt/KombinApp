import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_options.dart'; // `flutterfire configure` komutu üretir
import 'screens/auth/login_screen.dart';
import 'screens/collections/collections_screen.dart';
import 'screens/feed/feed_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/saved/saved_screen.dart';
import 'screens/upload/upload_screen.dart';
import 'services/auth_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const KombinApp());
}

class KombinApp extends StatelessWidget {
  const KombinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kombin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: StreamBuilder<User?>(
        stream: AuthService().userChanges,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          return snap.data == null ? const LoginScreen() : const HomeShell();
        },
      ),
    );
  }
}

/// Alt menülü ana iskelet: Akış, Koleksiyonlar, (+) Yükle, Kaydedilenler, Profil.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // Sayfa sırası: 0 Akış, 1 Yükle, 2 Koleksiyonlar, 3 Profil, 4 Kaydedilenler
  int _index = 0;

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      const FeedScreen(),
      UploadScreen(onUploaded: () => _go(0)),
      const CollectionsScreen(),
      ProfileScreen(onGoUpload: () => _go(1)),
      const SavedScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: _BottomBar(index: _index, onTap: _go),
    );
  }
}

/// Beyaz, yuvarlak köşeli alt menü; ortada vurgulu "+" (Yükle) butonu.
class _BottomBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _BottomBar({required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Glass(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      opacity: 0.7,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(children: [
            _item(0, Icons.home_outlined, Icons.home_rounded, 'Akış'),
            _item(2, Icons.collections_bookmark_outlined,
                Icons.collections_bookmark, 'Koleksiyon'),
            Expanded(
              child: Center(
                child: Tooltip(
                  message: 'Kombin yükle',
                  child: GestureDetector(
                    onTap: () => onTap(1),
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: AppColors.blushDark,
                        shape: BoxShape.circle,
                        border: index == 1
                            ? Border.all(color: AppColors.blushSoft, width: 4)
                            : null,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.blushDark.withValues(alpha: 0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.add_rounded,
                          color: Colors.white, size: 30),
                    ),
                  ),
                ),
              ),
            ),
            _item(4, Icons.bookmark_border_rounded, Icons.bookmark_rounded,
                'Kaydedilen'),
            _item(3, Icons.person_outline_rounded, Icons.person_rounded,
                'Profil'),
          ]),
        ),
      ),
    );
  }

  Widget _item(int i, IconData icon, IconData selectedIcon, String label) {
    final selected = index == i;
    final color = selected ? AppColors.blushDark : AppColors.muted;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => onTap(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? selectedIcon : icon, color: color, size: 24),
            const SizedBox(height: 3),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    color: color,
                    fontWeight:
                        selected ? FontWeight.w700 : FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}
