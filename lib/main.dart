import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/register_repository.dart';
import 'data/register_store.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // A device that will not give the app storage still opens the register and
  // still adds up; the home screen says nothing will be kept.
  RegisterRepository repository;
  try {
    repository = RegisterRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = RegisterRepository.unavailable();
  }
  final initial = await repository.load();
  runApp(WageRegisterApp(store: RegisterStore(repository, initial)));
}

class WageRegisterApp extends StatefulWidget {
  const WageRegisterApp({required this.store, super.key});

  final RegisterStore store;

  @override
  State<WageRegisterApp> createState() => _WageRegisterAppState();
}

class _WageRegisterAppState extends State<WageRegisterApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RegisterScope(
      notifier: widget.store,
      child: MaterialApp(
        title: 'Handloom Wage Register',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeScreen(),
      ),
    );
  }
}
