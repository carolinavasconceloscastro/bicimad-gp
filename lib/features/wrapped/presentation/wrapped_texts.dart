import '../domain/wrapped_extras.dart';
import '../domain/wrapped_report.dart';

class WrappedAwardText {
  const WrappedAwardText({
    required this.title,
    required this.description,
    required this.emoji,
  });

  final String title;
  final String description;
  final String emoji;
}

WrappedAwardText wrappedAwardText(WrappedAward award) {
  final network = award.scope == WrappedAwardScope.network;
  return switch (award.id) {
    WrappedAwardId.districtChampion => WrappedAwardText(
      title: 'Campeón del barrio',
      description:
          'Tienes el mejor tiempo de tu red en más rutas de '
          '${award.detail ?? 'tu distrito'} que nadie.',
      emoji: '🏆',
    ),
    WrappedAwardId.nightOwl => const WrappedAwardText(
      title: 'Ave nocturna',
      description: 'Hiciste más viajes de noche (21:00 a 07:00) que de día.',
      emoji: '🦉',
    ),
    WrappedAwardId.climber => WrappedAwardText(
      title: 'Escalador',
      description: network
          ? 'Nadie en tu red ha subido más metros que tú.'
          : 'Has subido más de 1.000 metros de desnivel este año.',
      emoji: '⛰️',
    ),
    WrappedAwardId.explorer => const WrappedAwardText(
      title: 'Explorador',
      description: 'Has usado más estaciones distintas que nadie en tu red.',
      emoji: '🧭',
    ),
    WrappedAwardId.lightning => const WrappedAwardText(
      title: 'Rayo',
      description: 'La mejor velocidad media equivalente de tu red.',
      emoji: '⚡',
    ),
    WrappedAwardId.unstoppable => const WrappedAwardText(
      title: 'Imparable',
      description: 'Dos semanas o más seguidas cogiendo la bici cada día.',
      emoji: '🔥',
    ),
    WrappedAwardId.districtHopper => const WrappedAwardText(
      title: 'Trotabarrios',
      description: 'Has pasado por al menos 10 distritos de Madrid.',
      emoji: '🗺️',
    ),
    WrappedAwardId.earlyBird => const WrappedAwardText(
      title: 'Madrugador',
      description: 'Casi la mitad de tus viajes empiezan antes de las 9:00.',
      emoji: '🌅',
    ),
    WrappedAwardId.winterWarrior => const WrappedAwardText(
      title: 'Guerrero del invierno',
      description: 'Pedaleaste más en invierno que en verano.',
      emoji: '❄️',
    ),
    WrappedAwardId.creatureOfHabit => const WrappedAwardText(
      title: 'Rutinario',
      description: 'Más de la mitad de tus viajes son tu ruta de siempre.',
      emoji: '🔁',
    ),
    WrappedAwardId.loyalBike => const WrappedAwardText(
      title: 'Fiel a su bici',
      description: 'Has repetido la misma bici 5 veces o más.',
      emoji: '🚲',
    ),
    WrappedAwardId.zenRider => const WrappedAwardText(
      title: 'Paseante zen',
      description: 'Sin prisa: disfrutas del paseo más que nadie.',
      emoji: '🧘',
    ),
  };
}

String wrappedRankText(WrappedRank? rank) {
  if (rank == null) {
    return 'Sigue a más gente para compararte con tu red.';
  }
  if (rank.position == 1) {
    return 'Número 1 de las ${rank.total} personas de tu red.';
  }
  return 'Puesto ${rank.position} de ${rank.total} en tu red: '
      'más que el ${rank.beatsPercent} %.';
}

const _months = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

const _weekdays = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábados',
  'domingos',
];

String wrappedMonthName(int month) => _months[month - 1];

String wrappedWeekdayName(int weekday) => _weekdays[weekday - 1];

/// Straight-line distance from Puerta del Sol to Toledo, about 67 km.
const _toledoKm = 67.0;

String wrappedDistanceComparison(double meters) {
  final km = meters / 1000;
  if (km < _toledoKm) {
    final share = (km / _toledoKm * 100).round();
    return 'Llevas el $share % del camino de Sol a Toledo (en línea recta).';
  }
  final times = (km / _toledoKm).toStringAsFixed(1).replaceAll('.', ',');
  return 'Como ir de Sol a Toledo $times veces (en línea recta).';
}

String wrappedHours(int seconds) {
  final hours = seconds / 3600;
  if (hours < 1) {
    return '${(seconds / 60).round()} min';
  }
  return '${hours.toStringAsFixed(hours < 10 ? 1 : 0).replaceAll('.', ',')} h';
}

String wrappedKm(double meters) {
  final km = meters / 1000;
  return '${km.toStringAsFixed(km < 100 ? 1 : 0).replaceAll('.', ',')} km';
}

String wrappedTraitText(WrappedTrait trait) => switch (trait) {
  WrappedTrait.tripCount => 'el número de viajes',
  WrappedTrait.tripDistance => 'la distancia de cada viaje',
  WrappedTrait.tripDuration => 'lo que dura cada viaje',
  WrappedTrait.nightShare => 'cuánto pedaleáis de noche',
  WrappedTrait.climbing => 'las cuestas que subís',
  WrappedTrait.stationVariety => 'las ganas de probar estaciones',
  WrappedTrait.tripsPerDay => 'los viajes que hacéis cada día',
};

String wrappedSoulmateBody(WrappedSoulmate soulmate) {
  final traits = soulmate.sharedTraits.map(wrappedTraitText).toList();
  final joined = traits.length < 2
      ? traits.join()
      : '${traits.first} y ${traits.last}';
  return 'Es la persona de tu red que pedalea más como tú. '
      'Os parecéis sobre todo en $joined.';
}

/// A relatable comparison for the time spent riding.
String wrappedTimeComparison(int seconds) {
  final hours = seconds / 3600;
  if (hours >= 24) {
    final days = (hours / 24).toStringAsFixed(1).replaceAll('.', ',');
    return 'Eso son $days días enteros sin bajarte de la bici.';
  }
  // A feature film runs about two hours.
  final films = (hours / 2).floor();
  if (films >= 1) {
    return 'Te daba para ver $films ${films == 1 ? 'película' : 'películas'}.';
  }
  return 'Cada minuto sobre la bici cuenta.';
}

String wrappedArchetypeTitle(WrappedArchetype archetype) {
  final noun = switch (archetype.style) {
    WrappedRiderStyle.routine => 'Fiel a su ruta',
    WrappedRiderStyle.explorer => 'Explorador',
    WrappedRiderStyle.climber => 'Cabra montesa',
    WrappedRiderStyle.speedster => 'Cohete',
    WrappedRiderStyle.urban => 'Ciclista urbano',
  };
  final time = switch (archetype.time) {
    WrappedRiderTime.night => 'nocturno',
    WrappedRiderTime.early => 'madrugador',
    WrappedRiderTime.weekend => 'de fin de semana',
    WrappedRiderTime.weekday => 'de diario',
  };
  return '$noun $time';
}

String wrappedArchetypeBody(WrappedArchetype archetype) {
  final style = switch (archetype.style) {
    WrappedRiderStyle.routine =>
      'Tienes tu ruta y la bordas: más de la mitad de tus viajes son ese trayecto.',
    WrappedRiderStyle.explorer =>
      'Casi nunca repites: cada pocos viajes estrenas una estación.',
    WrappedRiderStyle.climber => 'Las cuestas de Madrid no te asustan.',
    WrappedRiderStyle.speedster =>
      'Vas rápido: tu velocidad media pasa de 15 km/h.',
    WrappedRiderStyle.urban => 'La bici es tu forma de moverte por la ciudad.',
  };
  final time = switch (archetype.time) {
    WrappedRiderTime.night => 'Y la noche es tuya.',
    WrappedRiderTime.early => 'Y madrugas más que nadie.',
    WrappedRiderTime.weekend => 'Sobre todo cuando llega el finde.',
    WrappedRiderTime.weekday => 'Sobre todo entre semana.',
  };
  return '$style $time';
}

String wrappedChallengeText(WrappedChallenge challenge) {
  final remaining = challenge.remaining;
  final what = switch (challenge.unit) {
    WrappedChallengeUnit.days =>
      '$remaining ${remaining == 1 ? 'día' : 'días'} más de racha',
    WrappedChallengeUnit.meters => '$remaining m más de desnivel',
    WrappedChallengeUnit.districts =>
      '$remaining ${remaining == 1 ? 'distrito' : 'distritos'} más',
    WrappedChallengeUnit.trips =>
      '$remaining ${remaining == 1 ? 'viaje' : 'viajes'} más con tu bici favorita',
  };
  final verb = remaining == 1 ? 'Te falta' : 'Te faltan';
  return '$verb $what para conseguirlo. ¿Lo logras el año que viene?';
}
