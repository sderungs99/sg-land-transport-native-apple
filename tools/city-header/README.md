# City header exporter

`export.dart` turns the Flutter app's `images/city.flr` into the `CityArt.json` that `CityHeader` draws. It runs as a Flutter test because the Flare package needs Flutter's engine. From this folder:

```sh
flutter pub get
CITY_FLR=/path/to/sglandtransport/images/city.flr \
CITY_JSON=../../src/SGLandTransport/CityHeader/CityArt.json \
flutter test export.dart
```
