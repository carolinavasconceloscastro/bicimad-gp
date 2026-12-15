import 'package:bicimad_social/features/engagement/domain/rematch.dart';
import 'package:bicimad_social/features/rankings/domain/head_to_head.dart';
import 'package:bicimad_social/features/rankings/domain/route_key.dart';
import 'package:flutter_test/flutter_test.dart';

HeadToHeadEntry e(String id, int mine, int theirs) => HeadToHeadEntry(
  routeKey: RouteKey(originStationId: id, destinationStationId: 'x'),
  originStationName: id,
  destinationStationName: 'x',
  currentDurationMilliseconds: mine,
  otherDurationMilliseconds: theirs,
);

void main() {
  test('propone la derrota mas ajustada', () {
    final rematch = easiestRematch([
      e('a', 60000, 70000), // victoria
      e('b', 80000, 50000), // derrota por 30 s
      e('c', 61000, 58000), // derrota por 3 s
    ]);
    expect(rematch?.routeKey.originStationId, 'c');
  });

  test('un empate es la revancha mas facil', () {
    final rematch = easiestRematch([
      e('b', 80000, 50000),
      e('d', 50000, 50000),
    ]);
    expect(rematch?.routeKey.originStationId, 'd');
  });

  test('si lo ganas todo no hay revancha', () {
    expect(easiestRematch([e('a', 60000, 70000)]), isNull);
  });
}
