import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/update_repository.dart';
import 'package_update_repository.dart';

UpdateRepository createUpdateRepository(Dio dio) =>
    PackageUpdateRepository(dio, cacheDirectory: getTemporaryDirectory);
