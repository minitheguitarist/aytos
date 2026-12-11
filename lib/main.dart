import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:latlong2/latlong.dart';
import 'admin_home.dart';
import 'geo.dart';
import 'store.dart';
import 'ui.dart';
import 'user_home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    // Veritabanı ve mahalle verisi aynı anda yüklenir.
    final (store, geo) = await (Store.open(), Geo.load()).wait;
    unawaited(
      store.syncNeighborhoods((lat, lon) => geo.mahalleAt(LatLng(lat, lon))),
    );
    runApp(AytosApp(store: store, geo: geo));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Yerel veritabanı açılamadı. Uygulamayı yeniden başlatın.',
            ),
          ),
        ),
      ),
    );
  }
}

class AytosApp extends StatelessWidget {
  final Store store;
  final Geo geo;
  const AytosApp({super.key, required this.store, required this.geo});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'aytos',
    locale: const Locale('tr'),
    supportedLocales: const [Locale('tr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: buildTheme(),
    home: AuthPage(store: store, geo: geo),
  );
}

String message(Object e) => e.toString().replaceFirst('Exception: ', '');
void notify(BuildContext context, Object e) {
  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message(e))));
  }
}

String newSession() =>
    '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
String dateText(Object? value) {
  final d = DateTime.parse(value as String).toLocal();
  return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String statusText(Object? s) => switch (s) {
  'accepted' => 'Yağ · onaylandı',
  'rejected' => 'Yağ değil · reddedildi',
  _ => 'Değerlendirme bekliyor',
};

class Notice extends StatelessWidget {
  final String text;
  const Notice(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.symmetric(vertical: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: C.a4,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(text, style: const TextStyle(fontSize: 12.5, color: C.ink2)),
  );
}

class AuthPage extends StatefulWidget {
  final Store store;
  final Geo geo;
  const AuthPage({super.key, required this.store, required this.geo});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final email = TextEditingController(),
      password = TextEditingController(),
      name = TextEditingController();
  bool registration = false, busy = false;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> submit({bool admin = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final user = admin
          ? await widget.store.login('admin@aytos.local', 'Aytos123!')
          : registration
          ? await widget.store.register(name.text, email.text, password.text)
          : await widget.store.login(email.text, password.text);
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      await Navigator.of(context).push(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 450),
          pageBuilder: (_, _, _) => user['role'] == 'admin'
              ? AdminHome(store: widget.store, geo: widget.geo, user: user)
              : UserHome(store: widget.store, geo: widget.geo, user: user),
          transitionsBuilder: (_, a, _, child) => FadeTransition(
            opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
            child: child,
          ),
        ),
      );
    } catch (e) {
      if (mounted) notify(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: h * .5,
            child: const SilkBackground(),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(26, 24, 26, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: h < 720 ? 28 : h * .14),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: .6, end: 1),
                          duration: reduceMotion(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 700),
                          curve: Curves.elasticOut,
                          builder: (_, s, child) =>
                              Transform.scale(scale: s, child: child),
                          child: Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x554A76DC),
                                  blurRadius: 24,
                                  offset: Offset(0, 10),
                                ),
                              ],
                            ),
                            // Logo: prototype/logo/5-a-harfi.svg
                            child: Image.asset(
                              'assets/logo.png',
                              width: 76,
                              height: 76,
                              cacheWidth: 228,
                              semanticLabel: 'aytos logosu',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'aytos',
                        style: TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.2,
                        ),
                      ),
                      const Text(
                        'Atık yağını doğru konteynıra götür, mahallene ve Yozgat’a katkı sağla.',
                        style: TextStyle(color: C.ink2, fontSize: 15),
                      ),
                      const SizedBox(height: 22),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              registration ? 'Hesap oluştur' : 'Hoş geldiniz',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (registration) ...[
                              TextField(
                                controller: name,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'Ad soyad',
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                          ],
                        ),
                      ),
                      TextField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(labelText: 'E-posta'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: password,
                        obscureText: true,
                        onSubmitted: (_) => submit(),
                        decoration: const InputDecoration(
                          labelText: 'Parola',
                          helperText: 'En az 8 karakter',
                        ),
                      ),
                      const SizedBox(height: 16),
                      GradientButton(
                        busy
                            ? 'Lütfen bekleyin…'
                            : registration
                            ? 'Kayıt ol'
                            : 'Giriş yap',
                        busy: busy,
                        onPressed: submit,
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () =>
                                  setState(() => registration = !registration),
                        child: Text(
                          registration ? 'Zaten hesabım var' : 'Hesap oluştur',
                        ),
                      ),
                      const SizedBox(height: 4),
                      GhostButton(
                        'Demo admin girişi',
                        icon: Icons.admin_panel_settings_outlined,
                        onPressed: busy ? null : () => submit(admin: true),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Prototip · Veriler yalnızca bu telefonda saklanır. Harita ve rota için internet gerekir.',
                        textAlign: TextAlign.center,
                        style: tiny,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
