// Runs the unmodified Flutter services on recorded DataMall responses with a fixed clock
// and writes what each screen would show, as JSON, for diffing against Swift.
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logger/logger.dart';
import 'package:lta_datamall_flutter/src/database/database.dart';
import 'package:lta_datamall_flutter/src/features/bus_arrivals/application/bus_arrivals_service.dart';
import 'package:lta_datamall_flutter/src/features/bus_arrivals/domain/bus_arrival_service_model.dart';
import 'package:lta_datamall_flutter/src/features/bus_routes/application/bus_routes_service.dart';
import 'package:lta_datamall_flutter/src/features/bus_services/data/bus_service_repository.dart';
import 'package:lta_datamall_flutter/src/features/bus_stops/application/bus_stops_service.dart';
import 'package:lta_datamall_flutter/src/features/bus_stops/data/bus_stops_repository.dart';
import 'package:lta_datamall_flutter/src/palette.dart';
import 'package:lta_datamall_flutter/src/third_party_providers/third_party_providers.dart';
import 'package:lta_datamall_flutter/src/user_location/location_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

final fixtures = Directory(Platform.environment['FIXTURES']!);
final outFile = File(Platform.environment['OUT']!);

Map<String, dynamic> load(String name) =>
    jsonDecode(File('${fixtures.path}/$name').readAsStringSync()) as Map<String, dynamic>;

class RecordedDio implements Dio {
  final cache = <String, Map<String, dynamic>>{};
  int requests = 0;
  @override
  Future<Response<T>> get<T>(String path,
      {Object? data, Map<String, dynamic>? queryParameters, Options? options,
       CancelToken? cancelToken, ProgressCallback? onReceiveProgress}) async {
    requests++;
    final name = path.split('/').last;
    Map<String, dynamic> body;
    if (name == 'BusArrival') {
      final service = queryParameters!['ServiceNo'];
      final stop = queryParameters['BusStopCode'];
      final full = load('arrivals/$stop.json');
      body = {...full, 'Services': [
        for (final s in full['Services'] as List)
          if (service == null || (s as Map)['ServiceNo'] == service) s]};
    } else {
      final all = cache[name] ??= load('$name.json');
      final skip = queryParameters![r'$skip'] as int;
      body = {...all, 'value': (all['value'] as List).skip(skip).take(500).toList()};
    }
    return Response<T>(requestOptions: RequestOptions(path: path), statusCode: 200, data: body as T);
  }
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}

class FixedLocation extends LocationService {
  FixedLocation(super.ref, this.position);
  final UserLocationModel position;
  @override
  Future<UserLocationModel> getCurrentPosition() async => position;
}

String load_(String? raw, String fallback) => raw ?? fallback;
String colour(String load) {
  final c = kBusLoadColors[load];
  if (c == kBusLoadColors['SDA']) return 'amber';
  if (c == kBusLoadColors['LDS']) return 'red';
  return 'green';
}

Map<String, Object?> card(BusArrivalServiceModel s) => {
  'service': s.serviceNo,
  'inService': s.inService,
  'destination': s.destinationName,
  'times': s.inService ? [for (final b in [s.nextBus, s.nextBus2, s.nextBus3]) b.getEstimatedArrival()] : null,
  'load': s.inService ? [for (final b in [s.nextBus, s.nextBus2, s.nextBus3])
    b.getEstimatedArrival() == 'n/a' ? null : colour(b.load ?? 'SEA')] : null,
};

void main() {
  test('dump', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final docs = Directory.systemTemp.createTempSync('dart-parity');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'), (_) async => docs.path);
    final plan = load('plan.json');
    final now = DateTime.parse(plan['now'] as String);

    Future<ProviderContainer> make(Map<String, Object> prefs, UserLocationModel pos) async {
      SharedPreferences.setMockInitialValues(prefs);
      return ProviderContainer(overrides: [
        dioProvider.overrideWithValue(RecordedDio()),
        loggerProvider.overrideWithValue(Logger(level: Level.off)),
        locationServiceProvider.overrideWith((ref) => FixedLocation(ref, pos)),
      ]);
    }
    UserLocationModel at(Object? p) => p == null ? UserLocationModel()
        : UserLocationModel(latitude: ((p as List)[0] as num).toDouble(), longitude: (p[1] as num).toDouble());

    final result = <String, Object?>{};
    await withClock(Clock.fixed(now), () async {
      final c = await make({}, UserLocationModel());
      final db = c.read(appDatabaseProvider);
      await db.getAllBusStops(); // triggers the import
      result['counts'] = {
        for (final t in ['table_bus_stops', 'table_bus_services', 'table_bus_routes'])
          t: (await db.customSelect('select count(*) n from $t').getSingle()).read<int>('n'),
      };
      result['arrivals'] = {
        for (final stop in plan['stops'] as List)
          stop as String: [for (final s in (await c.read(busArrivalsServiceProvider).getBusArrivals(stop)).services) card(s)],
      };
      result['nearby'] = [
        for (final p in plan['positions'] as List)
          [for (final s in await c.read(busStopsServiceProvider).getNearbyBusStops(
              latitude: at(p).latitude, longitude: at(p).longitude)) '${s.busStopCode} ${s.distanceInMeters}'],
      ];
      result['search'] = {
        for (final q in plan['searches'] as List)
          q as String: [for (final s in await c.read(busStopsRepositoryProvider).findBusStops(q)) s.busStopCode],
      };
      final details = <String, Object?>{};
      for (final d in plan['details'] as List) {
        final [service as String, stop as String, dest as String] = d as List;
        Object? info, route;
        try {
          final s = (await c.read(busServiceRepositoryProvider).getBusService(serviceNo: service, destinationCode: dest))[0];
          info = [s.busOperator, s.category, s.amPeakFreq, s.amOffpeakFreq, s.pmPeakFreq, s.pmOffpeakFreq];
        } on Object catch (e) { info = 'error: ${e.runtimeType}'; }
        try {
          route = [for (final r in await c.read(busRoutesServiceProvider).getBusRoute(serviceNo: service, busStopCode: stop, destinationCode: dest))
            r.isPreviousStops ? r.description : r.busStopCode];
        } on Object catch (e) { route = 'error: ${e.runtimeType}'; }
        details['$service/$stop/$dest'] = {'info': info, 'route': route};
      }
      result['details'] = details;

      final favourites = <Object?>[];
      for (final f in plan['favourites'] as List) {
        final m = f as Map<String, dynamic>;
        // reuse the imported database: only preferences and position differ
        SharedPreferences.setMockInitialValues({
          if (m['services'] != null) 'favouriteServiceNoKey': (m['services'] as List).cast<String>(),
          if (m['legacy'] != null) 'favouriteBusStopsKey': (m['legacy'] as List).cast<String>(),
        });
        final fc = ProviderContainer(overrides: [
          appDatabaseProvider.overrideWithValue(db),
          dioProvider.overrideWithValue(RecordedDio()),
          loggerProvider.overrideWithValue(Logger(level: Level.off)),
          locationServiceProvider.overrideWith((ref) => FixedLocation(ref, at(m['position']))),
        ]);
        final service = fc.read(busArrivalsServiceProvider);
        await service.handleLegacyFavorites();
        final stored = (await SharedPreferences.getInstance()).getStringList('favouriteServiceNoKey');
        final groups = await service.getFavoriteBusServices();
        favourites.add({
          'stored': stored,
          'groups': [for (final g in groups) {
            'stop': g.busStopValueModel.busStopCode,
            'distance': g.busStopValueModel.distanceInMeters,
            'services': [for (final s in g.services) card(s)],
          }],
        });
      }
      result['favourites'] = favourites;
    });
    outFile.writeAsStringSync(const JsonEncoder.withIndent(' ').convert(result));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
