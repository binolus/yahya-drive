import 'package:flutter_test/flutter_test.dart';
import 'package:telegrive/features/mount/data/dav_xml.dart';

void main() {
  test('davMultistatus formats creationdate without fractional seconds', () {
    final ts = DateTime.utc(2026, 11, 24, 13, 39, 6, 834, 532);
    final xml = davMultistatus([
      DavResource(
        href: '/tok/YahyaDrive/',
        name: 'YahyaDrive',
        collection: true,
        modified: ts,
        created: ts,
      ),
    ]);
    expect(xml, contains('<D:creationdate>2026-11-24T13:39:06Z</D:creationdate>'));
  });
}
