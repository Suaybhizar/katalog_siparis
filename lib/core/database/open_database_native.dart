import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';

/// Uygulamanin ozel klasorunde, ayri bir isolate'te acilir (arayuz takilmaz).
QueryExecutor openAppDatabase() => LazyDatabase(() async {
      final folder = await getApplicationSupportDirectory();
      return NativeDatabase.createInBackground(
          File('${folder.path}/katalog_siparis.sqlite'));
    });
