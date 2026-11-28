import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'environment.dart';
import 'stream_config.dart';

final environmentProvider = Provider<AppEnvironment>((_) => activeEnvironment);
final liveStreamUrlProvider = Provider<String>(
  (ref) => StreamEnvironmentConfig.forEnvironment(
    ref.watch(environmentProvider),
  ).liveHlsUrl,
);
