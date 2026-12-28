import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import 'repository.dart';

final repositoryProvider = Provider<Repository>(
  (ref) => Repository(ref.watch(apiClientProvider)),
);
