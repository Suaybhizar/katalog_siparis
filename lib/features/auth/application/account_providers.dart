import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../data/api_account_repository.dart';
import '../data/fake_account_repository.dart';
import '../domain/account_repository.dart';

final accountRepositoryProvider = Provider<AccountRepository>((ref) =>
    Env.useFakeApi
        ? const FakeAccountRepository()
        : ApiAccountRepository(ref.watch(dioProvider)));
