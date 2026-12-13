import 'package:flutter/material.dart';

import 'auth.dart';
import 'campus_find.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      title: 'CampusFind',
      debugShowCheckedModeBanner: false,
      home: CampusAuthGate(
        builder:
            (context, email, signOut) => CampusFind(
              apiBaseUrl: const String.fromEnvironment('CAMPUS_API'),
              accountEmail: email,
              onSignOut: signOut,
            ),
      ),
    ),
  );
}
