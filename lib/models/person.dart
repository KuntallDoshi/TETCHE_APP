import 'package:flutter/widgets.dart' show StringCharacters;

String firstInitial(String name) {
  final trimmed = name.trimLeft();
  return trimmed.isEmpty ? 'A.' : '${trimmed.characters.first.toUpperCase()}.';
}

class Person {
  const Person({
    required this.id,
    required this.name,
    required this.age,
    required this.distance,
    required this.tone,
    required this.x,
    required this.y,
    this.avatarUrl,
  });
  final String id;
  String get initials => firstInitial(name);
  final String name;
  final int age;
  final String distance;
  final int tone;
  final double x;
  final double y;
  final String? avatarUrl;
}

Person personById(String id) =>
    people.firstWhere((person) => person.id == id, orElse: () => people[4]);

const people = <Person>[
  Person(
    id: 'do',
    name: 'Dev Oberoi',
    age: 23,
    distance: '~600 m',
    tone: 5,
    x: .06,
    y: .16,
  ),
  Person(
    id: 'mj',
    name: 'Meera Joshi',
    age: 22,
    distance: '~450 m',
    tone: 4,
    x: .13,
    y: .38,
  ),
  Person(
    id: 'ir',
    name: 'Isha Rao',
    age: 20,
    distance: '~1 km',
    tone: 3,
    x: .01,
    y: .62,
  ),
  Person(
    id: 'an',
    name: 'Ananya Nair',
    age: 21,
    distance: '~80 m',
    tone: 2,
    x: .33,
    y: .64,
  ),
  Person(
    id: 'rk',
    name: 'Riya Kapoor',
    age: 22,
    distance: '~120 m',
    tone: 1,
    x: .63,
    y: .39,
  ),
  Person(
    id: 'ks',
    name: 'Kabir Shah',
    age: 24,
    distance: '~300 m',
    tone: 6,
    x: .82,
    y: .61,
  ),
  Person(
    id: 'sp',
    name: 'Sara Patel',
    age: 25,
    distance: '~900 m',
    tone: 7,
    x: .70,
    y: .84,
  ),
];
