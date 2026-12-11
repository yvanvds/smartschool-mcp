/// `plan_appointment` and `trash_appointment`, and the change of an own
/// appointment with `edit_planned_element` (#237), called over MCP on the
/// real server, session and library, against a fake Smartschool whose
/// planner serves dartschool's anonymised captures, and makes, changes and
/// trashes an own appointment with the requests of dartschool#266 and #268,
/// as the live planner did (`test/support/fake_planner.dart`). Also how
/// `list_planner` and `read_planned_element` show an appointment, its
/// privacy and its rooms and places (a text location, not a room).
library;

import 'package:dart_mcp/client.dart';
import 'package:dio/dio.dart';
import 'package:smartschool_mcp/src/session.dart';
import 'package:smartschool_mcp/src/tools/edit_planned_element_tool.dart';
import 'package:smartschool_mcp/src/tools/list_planner_tool.dart';
import 'package:smartschool_mcp/src/tools/plan_appointment_tool.dart';
import 'package:smartschool_mcp/src/tools/read_planned_element_tool.dart';
import 'package:smartschool_mcp/src/tools/search_planners_tool.dart';
import 'package:smartschool_mcp/src/tools/trash_appointment_tool.dart';
import 'package:test/test.dart';

import 'support/fake_smartschool.dart';
import 'support/mcp.dart';

const _api = '/planner/api/v1';

/// The create of an appointment (dartschool#266).
const _createPath = '$_api/planned-meetings/';

/// The id the fake gives the [n]th element its writes make.
String _madeId(int n) => 'e0000000-0000-4000-9000-${'$n'.padLeft(12, '0')}';

/// The element id of the [n]th appointment the fake makes.
String _appointmentId(int n) => 'planned-meetings/4069/${_madeId(n)}';

/// The path of the write [action] (`rename`, `reschedule`, `trash`, ...) of
/// the appointment [id] (its uuid).
String _path(String id, String action) =>
    '$_api/planned-meetings/4069/$id/$action';

/// [room] as the library sends a room it takes from an element (the
/// planner's own form of it, with the school's name), or, with [searched],
/// one found by the planner's search, which gives no school name
/// (`platformlName` is the web client's own spelling).
Map<String, Object?> _sentRoom(FakePlannerRoom room, {bool searched = false}) =>
    {
      'id': room.id,
      'platformId': 4069,
      'platformlName': searched ? '' : 'Springfield Academy',
      'type': 'mini-db-item',
    };

/// [text] as the library sends a place (a text location, dartschool#268).
Map<String, Object?> _sentPlace(String text) => {'text': text, 'type': 'text'};

/// The body the web client sends to create an appointment (dartschool#266,
/// as tried live): no organisers, participants, courses, repeats, weblinks
/// or reservations, the own planner as its only calendar, no extra
/// participants.
Map<String, Object?> _createBody({
  String name = 'Toezicht examens',
  required Map<String, Object?> period,
  String publicInfo = '',
  String privacy = 'standard',
  List<Map<String, Object?>> locations = const [],
}) => {
  'organisers': <String, Object?>{},
  'participants': {
    'groups': <Object?>[],
    'users': <Object?>[],
    'userRoles': <Object?>[],
  },
  'courses': <Object?>[],
  'period': period,
  'repeatOptions': <String, Object?>{},
  'name': name,
  'publicInfo': publicInfo,
  'icon': 'businesspeople2',
  'weblinks': <Object?>[],
  'locations': locations,
  'reservations': <Object?>[],
  'calendars': [
    {'type': 'user', 'userId': fakePlannerMe},
  ],
  'extraParticipants': {'users': <Object?>[]},
  'privacy': privacy,
};

/// Monday 18 January 2027 from 13:40 to 15:20, as a write sends it.
final _timed = {
  'dateTimeFrom': plannerTime(2027, 1, 18, 13, 40),
  'dateTimeTo': plannerTime(2027, 1, 18, 15, 20),
  'wholeDay': false,
};

/// An appointment of the fake's own planner, on Monday 18 January 2027 from
/// 13:40 to 15:20, in [rooms] and [places].
FakePlannedElement _ownAppointment({
  String id = 'e0000000-0000-4000-8000-0000000000c1',
  List<FakePlannerRoom> rooms = const [fakeRoom101],
  List<String> places = const [],
  String? privacy,
  Map<String, Object?> listExtra = const {},
}) => FakePlannedElement(
  id: id,
  type: 'planned-meetings',
  name: 'Toezicht examens',
  from: plannerTime(2027, 1, 18, 13, 40),
  to: plannerTime(2027, 1, 18, 15, 20),
  organisers: const [FakePlannerUser.me],
  rooms: rooms,
  places: places,
  privacy: privacy,
  publicInfo: '<p>Lokaal 612</p>',
  listExtra: listExtra,
);

const _who =
    'A standard appointment is seen, with its name and info, by everyone '
    'who may see your planner in Smartschool';

void main() {
  late FakeSmartschool server;
  late FakePlanner planner;
  late ServerConnection connection;

  setUp(() async {
    server = FakeSmartschool();
    planner = server.planner..loadCaptures();
    final session = SmartschoolSession(
      fakeExtensionSettings(),
      createClient: fakeClientFactory(server, await tempCache()),
    );
    addTearDown(session.close);
    DateTime now() => DateTime(2026, 10, 5, 9, 30);
    (connection, _) = await connect(
      tools: [
        listPlannerTool(session, now: now),
        readPlannedElementTool(session),
        searchPlannersTool(session),
        editPlannedElementTool(session),
        planAppointmentTool(session),
        trashAppointmentTool(session),
      ],
    );
  });

  Future<String> ok(String tool, Map<String, Object?> arguments) async {
    final (result, text) = await callTool(connection, tool, arguments);
    expect(result.isError, isNot(true), reason: text);
    return text;
  }

  Future<String> error(String tool, Map<String, Object?> arguments) async {
    final (result, text) = await callTool(connection, tool, arguments);
    expect(result.isError, isTrue, reason: text);
    return text;
  }

  /// The bodies of the POSTs to [path] that reached the planner.
  List<Object?> bodiesTo(String path) => [
    for (final request in planner.requests)
      if (request.method == 'POST' && request.path == path) request.data,
  ];

  /// How many POSTs to [path] reached the fake Smartschool, also those it
  /// refused because the session was not accepted.
  int postsTo(String path) =>
      server.requests.where((request) => request == 'POST $path').length;

  bool isPostTo(RequestOptions request, String path) =>
      request.method == 'POST' && request.uri.path == path;

  /// The appointments named [name] in the planner of [calendar].
  List<FakePlannedElement> named(String calendar, String name) => [
    for (final element in planner.calendars[calendar] ?? const [])
      if (element.type == 'planned-meetings' && element.name == name) element,
  ];

  /// The own planner on Monday 18 January 2027, only its appointments.
  Future<String> ownAppointments() => ok('list_planner', {
    'from': '2027-01-18',
    'until': '2027-01-18',
    'types': ['appointments'],
  });

  group('the tools are listed', () {
    late Map<String, Tool> tools;

    setUp(() async {
      tools = {
        for (final tool in (await connection.listTools(
          ListToolsRequest(),
        )).tools)
          tool.name: tool,
      };
    });

    test('as writes Claude Desktop asks approval for every time, not '
        'idempotent; edit_planned_element stays idempotent', () {
      for (final (name, idempotent) in [
        ('plan_appointment', false),
        ('trash_appointment', false),
        ('edit_planned_element', true),
      ]) {
        final annotations = tools[name]!.toolAnnotations!;
        expect(annotations.readOnlyHint, isFalse, reason: name);
        expect(annotations.destructiveHint, isTrue, reason: name);
        expect(annotations.idempotentHint, idempotent, reason: name);
        expect(annotations.openWorldHint, isTrue, reason: name);
      }
    });

    test('with their arguments', () {
      final plan = tools['plan_appointment']!.inputSchema;
      expect(plan.required, ['name', 'from']);
      expect(plan.properties!.keys, [
        'name',
        'from',
        'until',
        'public_info',
        'private',
        'rooms',
        'places',
      ]);
      expect(plan.properties!['private'], {
        'type': 'boolean',
        'description': contains('Default: false, a standard appointment'),
      });
      for (final name in ['rooms', 'places']) {
        expect((plan.properties![name]! as Map)['items'], {
          'type': 'string',
        }, reason: name);
      }
      final trash = tools['trash_appointment']!.inputSchema;
      expect(trash.required, ['id']);
      expect(trash.properties!.keys, ['id']);
    });

    test('tell Claude who sees an appointment, private or standard, and in '
        'a room\'s planner; to get the user\'s explicit confirmation; that '
        'only the own planner changes; and never to repeat a write that may '
        'have been made', () {
      for (final name in [
        'plan_appointment',
        'trash_appointment',
        'edit_planned_element',
      ]) {
        final description = tools[name]!.description!;
        for (final part in [
          'after the user has explicitly confirmed it',
          'do not call this tool again for it',
        ]) {
          expect(description, contains(part), reason: '$name: $part');
        }
      }
      for (final name in ['plan_appointment', 'edit_planned_element']) {
        final description = tools[name]!.description!;
        for (final part in [
          _who,
          'a private one (private) is hidden from them',
          'No one is invited or notified',
          'A room (rooms) also puts the appointment in that room\'s planner',
          'no reservation is made',
          'A place (places) is a free text',
        ]) {
          expect(description, contains(part), reason: '$name: $part');
        }
      }
      expect(
        tools['plan_appointment']!.description,
        contains('without other participants'),
      );
      expect(
        tools['trash_appointment']!.description,
        contains(
          'It can be restored from the planner\'s trash in Smartschool for '
          '30 days',
        ),
      );
    });
  });

  group('plan_appointment', () {
    test('adds a standard appointment at hours to the own planner once, '
        'with the request of dartschool#266 (answered 201), and gives it as '
        'saved with its id', () async {
      final text = await ok('plan_appointment', {
        'name': ' Toezicht examens ',
        'from': '2027-01-18 13:40',
        'until': '2027-01-18 15:20',
        'public_info': 'Lokaal 612\n\nNeem de examenlijsten mee & de pennen.',
      });

      expect(planner.writes, ['POST $_createPath']);
      expect(bodiesTo(_createPath), [
        _createBody(
          period: _timed,
          publicInfo:
              '<p>Lokaal 612</p><p>Neem de examenlijsten mee &amp; de '
              'pennen.</p>',
        ),
      ]);
      expect(
        text,
        'Added the appointment "Toezicht examens" on Monday 2027-01-18 '
        '13:40–15:20 to your own planner. Everyone who may see your planner '
        'sees its name and info. No one was invited.\n'
        'The appointment has the id ${_appointmentId(1)}: change it with '
        'edit_planned_element, or move it to the trash with '
        'trash_appointment.\n'
        'For a few seconds after a change list_planner can still show the old '
        'state; read_planned_element shows the new state at once.\n'
        '\n'
        'Planner element ${_appointmentId(1)}\n'
        'Kind: appointment\n'
        'Name: Toezicht examens\n'
        'When: Monday 2027-01-18 13:40–15:20\n'
        'Organised by: Jan Peeters\n'
        'Privacy: standard (everyone who can see the planners it is in sees '
        'it)\n'
        '\n'
        'Info:\n'
        'Lokaal 612\n'
        '\n'
        'Neem de examenlijsten mee & de pennen.',
      );
      expect(named('user/$fakePlannerMe', 'Toezicht examens'), hasLength(1));
      expect(
        await ownAppointments(),
        contains(
          '- 13:40–15:20 | appointment | Toezicht examens | id '
          '${_appointmentId(1)}',
        ),
      );
    });

    test(
      'adds a private appointment over whole days, in a room found with '
      'search_planners and at a place: the room\'s planner has it too',
      () async {
        expect(
          await ok('search_planners', {'query': '101'}),
          contains(fakeRoom101.planner),
        );
        planner.requests.clear();

        final text = await ok('plan_appointment', {
          'name': 'Toezicht examens',
          'from': '2027-01-18',
          'until': '2027-01-19',
          'private': true,
          'rooms': [fakeRoom101.planner, fakeRoom101.planner],
          'places': [' Eetzaal 2 ', 'Eetzaal 2'],
        });

        // The room is looked up by its planner id (it only reads), and sent
        // without the school's name, which the search does not give.
        expect(planner.writes, ['POST $_createPath']);
        expect(bodiesTo('$_api/quick-search/planner/start'), [
          {
            'users': <Object?>[],
            'groups': <Object?>[],
            'miniDbItems': ['4069_${fakeRoom101.id}'],
          },
        ]);
        expect(bodiesTo(_createPath), [
          _createBody(
            period: {
              'dateTimeFrom': plannerTime(2027, 1, 18),
              'dateTimeTo': plannerTime(2027, 1, 19, 23, 59, 59),
              'wholeDay': true,
            },
            privacy: 'private',
            locations: [
              _sentRoom(fakeRoom101, searched: true),
              _sentPlace('Eetzaal 2'),
            ],
          ),
        ]);
        expect(
          text,
          startsWith(
            'Added the appointment (private) "Toezicht examens" on Monday '
            '2027-01-18 whole day until 2027-01-19 to your own planner. It is '
            'private: others who may see your planner do not see it. It is in '
            'the planner of room 101 too; no reservation was made. No one was '
            'invited.\n',
          ),
        );
        expect(
          text,
          contains(
            'Room: 101 (${fakeRoom101.planner})\n'
            'Place: Eetzaal 2\n'
            'Privacy: private (hidden from others who can see the planners it '
            'is in)\n',
          ),
        );
        expect(named(fakeRoom101.planner, 'Toezicht examens'), hasLength(1));
        expect(
          await ok('list_planner', {
            'planner': fakeRoom101.planner,
            'from': '2027-01-18',
            'until': '2027-01-19',
          }),
          contains(
            '| appointment (private) | Toezicht examens | by Jan Peeters | room '
            '101, place Eetzaal 2 | id ${_appointmentId(1)}',
          ),
        );
      },
    );

    test('takes a day as a whole day, until by default the same day', () async {
      await ok('plan_appointment', {
        'name': 'Pedagogische studiedag',
        'from': '2027-01-18',
      });
      expect((bodiesTo(_createPath).single! as Map)['period'], {
        'dateTimeFrom': plannerTime(2027, 1, 18),
        'dateTimeTo': plannerTime(2027, 1, 18, 23, 59, 59),
        'wholeDay': true,
      });
    });

    test(
      'refuses arguments it cannot send, before asking Smartschool',
      () async {
        for (final (arguments, message) in [
          (
            {'name': ' ', 'from': '2027-01-18'},
            'name is empty: pass the name of the appointment. Nothing was '
                'sent.',
          ),
          (
            {'name': 'Toezicht', 'from': 'maandag'},
            'from must be a date like 2024-03-15, or a date and time like '
                '2024-03-15 14:30; "maandag" is not. Nothing was sent.',
          ),
          (
            {'name': 'Toezicht', 'from': '2027-01-18 13:40'},
            'until is missing: pass the end, like 2027-01-18 14:40, as a date '
                'and time as from is. For whole days, pass days as from and '
                'until, like 2027-01-18. Nothing was sent.',
          ),
          (
            {
              'name': 'Toezicht',
              'from': '2027-01-18 13:40',
              'until': '2027-01-18 13:40',
            },
            'until (2027-01-18 13:40) is not after from (2027-01-18 13:40): '
                'pass the start as from and the end as until. Nothing was '
                'sent.',
          ),
          (
            {'name': 'Toezicht', 'from': '2027-01-18', 'until': '2027-01-17'},
            'until (2027-01-17) is a day before from (2027-01-18): pass the '
                'first day as from and the last as until. Nothing was sent.',
          ),
          (
            {
              'name': 'Toezicht',
              'from': '2027-01-18',
              'until': '2027-01-18 15:20',
            },
            'from is a day (2027-01-18), for whole days, but until has a time '
                '(2027-01-18 15:20): pass a day as until too, for whole days to '
                'that day, or a date and time as both from and until, for '
                'those hours. Nothing was sent.',
          ),
          (
            {
              'name': 'Toezicht',
              'from': '2027-01-18 13:40',
              'until': '2027-01-18',
            },
            'from has a time (2027-01-18 13:40), but until is a day '
                '(2027-01-18): pass a date and time as until too, for those '
                'hours, or a day as both from and until, for whole days. '
                'Nothing was sent.',
          ),
          (
            {
              'name': 'Toezicht',
              'from': '2027-01-18',
              'rooms': ['lokaal 612'],
            },
            'each item of rooms must be the planner id of a room as '
                'search_planners shows it, like location/4069_<id> (search the '
                'room by its name or number first); "lokaal 612" is not. A '
                'place that is not a room of the school goes in places, as a '
                'free text. Nothing was sent.',
          ),
          (
            {
              'name': 'Toezicht',
              'from': '2027-01-18',
              'rooms': ['group/4069_2001'],
            },
            'each item of rooms must be the planner id of a room as '
                'search_planners shows it',
          ),
          (
            {
              'name': 'Toezicht',
              'from': '2027-01-18',
              'places': ['  '],
            },
            'each item of places must be a place as a text, like Eetzaal 2; '
                '"  " is not. Nothing was sent.',
          ),
          (
            {
              'name': 'Toezicht',
              'from': '2027-01-18',
              'places': ['x' * 256],
            },
            'a place holds at most 255 characters, and "${'x' * 256}" has 256. '
                'Nothing was sent.',
          ),
        ]) {
          expect(
            await error('plan_appointment', arguments),
            startsWith(message),
            reason: '$arguments',
          );
        }
        expect(server.requests, isEmpty);
      },
    );

    test('refuses a room the planner\'s lookup does not know, without any '
        'write', () async {
      const unknown = 'location/4069_10000000-0000-4000-8000-000000000999';
      expect(
        await error('plan_appointment', {
          'name': 'Toezicht examens',
          'from': '2027-01-18',
          'rooms': [unknown],
        }),
        'rooms holds $unknown, which the planner\'s search does not offer as '
        'a room: check it with search_planners, or pass the place as a free '
        'text in places. Nothing was changed in the planner.',
      );
      expect(planner.writes, isEmpty);
    });

    group('a create that the planner does not confirm is reported as maybe '
        'saved, with how to check it, and never sent again', () {
      test('the planner answers the create with an error', () async {
        planner.failing[_createPath] = 500;

        expect(
          await error('plan_appointment', {
            'name': 'Toezicht examens',
            'from': '2027-01-18 13:40',
            'until': '2027-01-18 15:20',
          }),
          'The appointment "Toezicht examens" on Monday 2027-01-18 '
          '13:40–15:20 may or may not have been saved: the change was sent, '
          'but the planner did not confirm it. Do not call plan_appointment '
          'again for it: first list your own planner with list_planner '
          '(planner me, from 2027-01-18 until 2027-01-18, types '
          'appointments): when the appointment "Toezicht examens" is there, '
          'it was saved, possibly only shown after a few seconds; when it is '
          'not, nothing was saved. Then tell the user what you found.',
        );
        expect(postsTo(_createPath), 1);
        expect(server.logins, 1);
      });

      test('the connection drops after the create went out', () async {
        planner.lostAnswers.add(_createPath);

        expect(
          await error('plan_appointment', {
            'name': 'Toezicht examens',
            'from': '2027-01-18',
            'private': true,
          }),
          startsWith(
            'The private appointment "Toezicht examens" on Monday 2027-01-18 '
            '(whole day) may or may not have been saved',
          ),
        );
        expect(postsTo(_createPath), 1);
        expect(server.logins, 1);
        // It was made: the check the result asks for finds it.
        expect(await ownAppointments(), contains('Toezicht examens'));
      });
    });

    test('Smartschool refuses the session for the create, which the library '
        'does not send again: the session repeats the call, which makes the '
        'appointment once', () async {
      server.expireSessionBefore((request) => isPostTo(request, _createPath));

      expect(
        await ok('plan_appointment', {
          'name': 'Toezicht examens',
          'from': '2027-01-18 13:40',
          'until': '2027-01-18 15:20',
        }),
        startsWith('Added the appointment "Toezicht examens" '),
      );
      expect(postsTo(_createPath), 2, reason: 'the refused one and the create');
      expect(planner.writes, ['POST $_createPath'], reason: 'made once');
      expect(server.logins, 2);
      expect(named('user/$fakePlannerMe', 'Toezicht examens'), hasLength(1));
    });

    test('never makes an appointment twice by itself: a second call makes a '
        'second one, which is why Claude is told not to repeat it', () async {
      for (var i = 0; i < 2; i++) {
        await ok('plan_appointment', {
          'name': 'Toezicht examens',
          'from': '2027-01-18 13:40',
          'until': '2027-01-18 15:20',
        });
      }
      expect(planner.writes, ['POST $_createPath', 'POST $_createPath']);
      expect(named('user/$fakePlannerMe', 'Toezicht examens'), hasLength(2));
    });
  });

  group('edit_planned_element on an own appointment', () {
    test('renames it and changes its info, time, rooms and places, in that '
        'order, with the requests of dartschool#266 and #268', () async {
      final appointment = _ownAppointment(places: const ['Sporthal']);
      planner.add(
        appointment,
        calendars: ['user/$fakePlannerMe', fakeRoom101.planner],
      );
      final id = appointment.id;

      final text = await ok('edit_planned_element', {
        'id': appointment.ref,
        'name': 'Toezicht examens 6A1',
        'public_info': 'Lokaal 613',
        'from': '2027-01-19 08:30',
        'until': '2027-01-19 10:10',
        'rooms': [fakeRoom101.planner, fakeRoom102.planner],
      });

      expect(planner.writes, [
        'POST ${_path(id, 'rename')}',
        'POST ${_path(id, 'change-public-info')}',
        'POST ${_path(id, 'reschedule')}',
        'POST ${_path(id, 'change-locations')}',
      ]);
      expect(bodiesTo(_path(id, 'reschedule')), [
        {
          'period': {
            'dateTimeFrom': plannerTime(2027, 1, 19, 8, 30),
            'dateTimeTo': plannerTime(2027, 1, 19, 10, 10),
            'wholeDay': false,
          },
        },
      ]);
      // The room it had as the planner gave it, the new one as the search
      // finds it, and the place it had, kept: places was not given.
      expect(bodiesTo(_path(id, 'change-locations')), [
        {
          'locations': [
            _sentRoom(fakeRoom101),
            _sentRoom(fakeRoom102, searched: true),
            _sentPlace('Sporthal'),
          ],
        },
      ]);
      expect(
        text,
        startsWith(
          'Changed the name, the public info, the time and the rooms and '
          'places of the appointment "Toezicht examens" on Monday 2027-01-18 '
          '13:40–15:20.\n',
        ),
      );
      expect(
        text,
        contains(
          'Name: Toezicht examens 6A1\n'
          'When: Tuesday 2027-01-19 08:30–10:10\n'
          'Organised by: Jan Peeters\n'
          'Rooms: 101 (${fakeRoom101.planner}), 102 '
          '(${fakeRoom102.planner})\n'
          'Place: Sporthal\n',
        ),
      );
      expect(text, endsWith('\nInfo:\nLokaal 613'));
      expect(named(fakeRoom102.planner, 'Toezicht examens 6A1'), hasLength(1));
    });

    test('replaces only the kind of locations given: places without rooms '
        'keeps the rooms; an empty list removes them, and the room\'s planner '
        'no longer has it', () async {
      final appointment = _ownAppointment(places: const ['Sporthal']);
      planner.add(
        appointment,
        calendars: ['user/$fakePlannerMe', fakeRoom101.planner],
      );
      final changePath = _path(appointment.id, 'change-locations');

      await ok('edit_planned_element', {
        'id': appointment.ref,
        'places': ['Eetzaal 2'],
      });
      await ok('edit_planned_element', {'id': appointment.ref, 'rooms': []});

      expect(bodiesTo(changePath), [
        {
          'locations': [_sentRoom(fakeRoom101), _sentPlace('Eetzaal 2')],
        },
        {
          'locations': [_sentPlace('Eetzaal 2')],
        },
      ]);
      expect(named(fakeRoom101.planner, 'Toezicht examens'), isEmpty);
      expect(
        await ownAppointments(),
        contains('| appointment | Toezicht examens | place Eetzaal 2 |'),
      );
    });

    test('moves it to whole days, and sends nothing when it is there '
        'already', () async {
      final appointment = _ownAppointment();
      planner.add(appointment, calendars: ['user/$fakePlannerMe']);
      final reschedulePath = _path(appointment.id, 'reschedule');
      final moved = {'id': appointment.ref, 'from': '2027-01-25'};

      expect(
        await ok('edit_planned_element', moved),
        contains('When: Monday 2027-01-25 whole day\n'),
      );
      expect(
        await ok('edit_planned_element', moved),
        startsWith(
          'Nothing to change: the appointment "Toezicht examens" on Monday '
          '2027-01-25 whole day already has what was given.',
        ),
      );
      expect(planner.writes, ['POST $reschedulePath']);
      expect(bodiesTo(reschedulePath), [
        {
          'period': {
            'dateTimeFrom': plannerTime(2027, 1, 25),
            'dateTimeTo': plannerTime(2027, 1, 25, 23, 59, 59),
            'wholeDay': true,
          },
        },
      ]);
    });

    test('refuses what an appointment does not have, and the time or rooms '
        'of a lesson, before asking Smartschool', () async {
      final appointment = _ownAppointment().ref;
      for (final (arguments, message) in [
        (
          {'id': appointment, 'private_info': 'Notities'},
          'private_info is not for an appointment, which has no private '
              'info; $appointment is an appointment. Its one info is '
              'public_info, which whoever sees the appointment reads. Nothing '
              'was sent.',
        ),
        (
          {'id': appointment, 'goals': <Object?>[]},
          'goals are for a lesson only; $appointment is an appointment, whose '
              'goals this server does not change. Nothing was sent.',
        ),
        (
          {'id': appointment, 'until': '2027-01-18 16:00'},
          'from is missing: pass the start, like 2027-01-18 13:40, or a day '
              'like 2027-01-18 for a whole day. Nothing was sent.',
        ),
        (
          {'id': fakeOwnLesson.ref, 'from': '2027-01-18'},
          'from, until, rooms and places are for an appointment only; '
              '${fakeOwnLesson.ref} is a lesson, whose time and rooms this '
              'server does not change. Nothing was sent.',
        ),
        (
          {
            'id': fakeOwnLesson.ref,
            'places': ['Sporthal'],
          },
          'from, until, rooms and places are for an appointment only',
        ),
      ]) {
        expect(
          await error('edit_planned_element', arguments),
          startsWith(message),
          reason: '$arguments',
        );
      }
      expect(server.requests, isEmpty);
    });

    test('refuses a colleague\'s appointment, one that reaches others and '
        'one that repeats, without any write', () async {
      final shared = _ownAppointment(
        id: 'e0000000-0000-4000-8000-0000000000c2',
        listExtra: {
          'extraParticipants': {
            'users': [fakeWim.toJson()],
          },
        },
      );
      final repeated = _ownAppointment(
        id: 'e0000000-0000-4000-8000-0000000000c3',
        listExtra: {
          'repeatOptions': {'frequency': 'weekly'},
        },
      );
      for (final element in [fakeMeeting, shared, repeated]) {
        planner.add(element, calendars: ['user/$fakePlannerMe']);
      }
      const lead = 'The planner refused the change before it was sent';
      const summary =
          'appointment "Toezicht examens" on Monday 2027-01-18 13:40–15:20';

      expect(
        await error('edit_planned_element', {
          'id': fakeMeeting.ref,
          'from': '2027-01-18',
        }),
        '$lead: the appointment "BKR 6A1" on Monday 2026-11-09 12:00–12:45 '
        'is not in your own planner: it is organised by Piet Peeters. Only '
        'the elements of your own planner can be changed, as list_planner '
        '(planner me) shows them. Nothing was changed in the planner.',
      );
      expect(
        await error('edit_planned_element', {
          'id': shared.ref,
          'rooms': <Object?>[],
        }),
        '$lead: the $summary reaches others than you, such as participants or '
        'other organisers, and this server does not change what reaches '
        'others. Change it in Smartschool itself. Nothing was changed in the '
        'planner.',
      );
      expect(
        await error('edit_planned_element', {
          'id': repeated.ref,
          'name': 'Toezicht',
        }),
        '$lead: the $summary repeats, and this server does not change a '
        'repeating appointment. Change it in Smartschool itself. Nothing was '
        'changed in the planner.',
      );
      expect(
        await error('trash_appointment', {'id': shared.ref}),
        startsWith('$lead: the $summary reaches others than you'),
      );
      expect(planner.writes, isEmpty);
    });
  });

  group('trash_appointment', () {
    test('moves an own appointment to the planner\'s trash once, with the '
        'request of dartschool#266: neither the own planner nor the room\'s '
        'has it any more', () async {
      final appointment = _ownAppointment();
      planner.add(
        appointment,
        calendars: ['user/$fakePlannerMe', fakeRoom101.planner],
      );
      final trashPath = _path(appointment.id, 'trash');

      expect(
        await ok('trash_appointment', {'id': appointment.ref}),
        'Moved the appointment "Toezicht examens" on Monday 2027-01-18 '
        '13:40–15:20 to the planner\'s trash: the planner no longer has it, '
        'and those who may see your planner, or the planner of its rooms, no '
        'longer see it.\n'
        'It can be restored from the planner\'s trash in Smartschool for 30 '
        'days; this tool cannot restore it.\n'
        'For a few seconds after a change list_planner can still show the old '
        'state; read_planned_element shows the new state at once.',
      );
      expect(planner.writes, ['POST $trashPath']);
      expect(bodiesTo(trashPath), [null]);
      expect(planner.trash, [appointment]);
      expect(named(fakeRoom101.planner, 'Toezicht examens'), isEmpty);
      expect(
        await error('read_planned_element', {'id': appointment.ref}),
        startsWith('The planner has no element ${appointment.ref}'),
      );
    });

    test('refuses a lesson, an assignment, an empty lesson hour and a '
        'malformed id, before asking Smartschool', () async {
      for (final (id, message) in [
        (
          fakeOwnLesson.ref,
          'id must be an appointment of your own planner, like '
              'planned-meetings/4069/…; ${fakeOwnLesson.ref} is a lesson, not '
              'an appointment: empty its lesson hour with clear_lesson. '
              'Nothing was sent.',
        ),
        (
          fakeAssignment.ref,
          'id must be an appointment of your own planner, like '
              'planned-meetings/4069/…; ${fakeAssignment.ref} is an '
              'assignment, not an appointment: move it to the trash with '
              'trash_assignment. Nothing was sent.',
        ),
        (
          fakeOwnSlot.ref,
          'id must be an appointment of your own planner, like '
              'planned-meetings/4069/…; ${fakeOwnSlot.ref} is an empty lesson '
              'hour, not an appointment. Nothing was sent.',
        ),
        (
          'Toezicht examens',
          'id must be the id of a planner element as list_planner shows it',
        ),
      ]) {
        expect(
          await error('trash_appointment', {'id': id}),
          startsWith(message),
          reason: id,
        );
      }
      expect(server.requests, isEmpty);
    });

    test('a trash that the planner does not confirm is reported as maybe '
        'done, and never sent again', () async {
      final appointment = _ownAppointment();
      planner.add(appointment, calendars: ['user/$fakePlannerMe']);
      final trashPath = _path(appointment.id, 'trash');
      planner.failing[trashPath] = 500;

      expect(
        await error('trash_appointment', {'id': appointment.ref}),
        'The appointment "Toezicht examens" on Monday 2027-01-18 13:40–15:20 '
        'may or may not have been moved to the trash: the change was sent, '
        'but the planner did not confirm it. Do not call trash_appointment '
        'again for it: first read the appointment with read_planned_element '
        '(id ${appointment.ref}): when the planner no longer has it, it is in '
        'the trash; when it is still there, it was not moved. Then tell the '
        'user what you found.',
      );
      expect(postsTo(trashPath), 1);
      expect(planner.elements, contains(appointment.ref));
    });
  });

  group('list_planner and read_planned_element', () {
    test('name a place as a place, not a room, and a private appointment as '
        'private; the room\'s planner is named after its room', () async {
      final appointment = _ownAppointment(
        places: const ['Sporthal'],
        privacy: 'private',
      );
      planner.add(
        appointment,
        calendars: ['user/$fakePlannerMe', fakeRoom101.planner],
      );
      const line =
          '- 13:40–15:20 | appointment (private) | Toezicht examens | room '
          '101, place Sporthal | id planned-meetings/4069/'
          'e0000000-0000-4000-8000-0000000000c1';

      expect(
        await ownAppointments(),
        'Planner: your own planner (me), from Monday 2027-01-18 to Monday '
        '2027-01-18 (only appointments): 1 element (1 appointment).\n'
        'Monday 2027-01-18\n'
        '$line',
      );
      // The room's planner, named after the element's room, though the
      // element has a place too, which has no planner.
      expect(
        await ok('list_planner', {
          'planner': fakeRoom101.planner,
          'from': '2027-01-18',
          'until': '2027-01-18',
        }),
        startsWith(
          'Planner: planner ${fakeRoom101.planner} (101), from Monday '
          '2027-01-18 to Monday 2027-01-18: 1 element (1 appointment).\n',
        ),
      );
      expect(
        await ok('read_planned_element', {'id': appointment.ref}),
        'Planner element ${appointment.ref}\n'
        'Kind: appointment (private)\n'
        'Name: Toezicht examens\n'
        'When: Monday 2027-01-18 13:40–15:20\n'
        'Organised by: Jan Peeters\n'
        'Room: 101 (${fakeRoom101.planner})\n'
        'Place: Sporthal\n'
        'Privacy: private (hidden from others who can see the planners it is '
        'in)\n'
        '\n'
        'Info:\n'
        'Lokaal 612',
      );
    });
  });

  test('the flow of the issue: find the room, add the appointment, list it, '
      'read it, change it with edit_planned_element, and move it to the '
      'trash', () async {
    expect(
      await ok('search_planners', {'query': '101'}),
      contains(fakeRoom101.planner),
    );
    final made = await ok('plan_appointment', {
      'name': 'Toezicht examens',
      'from': '2027-01-18 13:40',
      'until': '2027-01-18 15:20',
      'public_info': 'Lokaal 612',
      'rooms': [fakeRoom101.planner],
    });
    final id = _appointmentId(1);
    expect(made, contains('The appointment has the id $id'));
    expect(
      await ownAppointments(),
      contains('| appointment | Toezicht examens | room 101 | id $id'),
    );
    expect(
      await ok('read_planned_element', {'id': id}),
      contains('Room: 101 (${fakeRoom101.planner})\n'),
    );
    expect(
      await ok('edit_planned_element', {
        'id': id,
        'name': 'Toezicht examens 6A1',
        'from': '2027-01-18 13:40',
        'until': '2027-01-18 16:10',
        'places': ['Eetzaal 2'],
      }),
      startsWith(
        'Changed the name, the time and the rooms and places of the '
        'appointment "Toezicht examens" on Monday 2027-01-18 13:40–15:20.\n',
      ),
    );
    expect(
      await ok('trash_appointment', {'id': id}),
      startsWith(
        'Moved the appointment "Toezicht examens 6A1" on Monday 2027-01-18 '
        '13:40–16:10 to the planner\'s trash',
      ),
    );
    expect(
      await ownAppointments(),
      'Planner: your own planner (me), from Monday 2027-01-18 to Monday '
      '2027-01-18 (only appointments): nothing planned.',
    );
    expect(planner.writes, [
      'POST $_createPath',
      'POST ${_path(_madeId(1), 'rename')}',
      'POST ${_path(_madeId(1), 'reschedule')}',
      'POST ${_path(_madeId(1), 'change-locations')}',
      'POST ${_path(_madeId(1), 'trash')}',
    ]);
    expect(named(fakeRoom101.planner, 'Toezicht examens 6A1'), isEmpty);
  });
}
