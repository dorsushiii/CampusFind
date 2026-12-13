import 'package:flutter/material.dart';
import 'campus_find.dart';

void main() {
  runApp(
    const MaterialApp(
      title: 'CampusFind',
      debugShowCheckedModeBanner: false,
      home: CampusFind(apiBaseUrl: String.fromEnvironment('CAMPUS_API')),
    ),
  );
}
