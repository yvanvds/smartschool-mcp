/// `plan_todo`, `mark_todo` and `trash_todo`, and the change of an own
/// to-do with `edit_planned_element` (#238), called over MCP on the real
/// server, session and library, against a fake Smartschool whose planner
/// makes, marks, changes and trashes an own to-do with the requests of
/// dartschool#267, and answers them in the shape of its captures, as the
/// live planner did (`test/support/fake_planner.dart`). Also how
/// `list_planner` and `read_planned_element` show a to-do and whether it is
/// done.
library;

import 'package:dart_mcp/client.dart';
import 'package:dio/dio.dart';
import 'package:smartschool_mcp/src/session.dart';
import 'package:smartschool_mcp/src/tools/edit_planned_element_tool.dart';
import 'package:smartschool_mcp/src/tools/list_planner_tool.dart';
import 'package:smartschool_mcp/src/tools/mark_todo_tool.dart';
import 'package:smartschool_mcp/src/tools/plan_todo_tool.dart';
import 'package:smartschool_mcp/src/tools/read_planned_element_tool.dart';
import 'package:smartschool_mcp/src/tools/trash_todo_tool.dart';
import 'package:test/test.dart';

import 'support/fake_smartschool.dart';
import 'support/mcp.dart';

const _api = '/planner/api/v1';

/// The create of a to-do (dartschool#267).
const _createPath = '$_api/planned-to-dos/';

/// The id the fake gives the [n]th element its writes make.
String _madeId(int n) => 'e0000000-0000-4000-9000-${'$n'.padLeft(12, '0')}';

/// The element id of the [n]th to-do the fake makes.
String _toDoId(int n) => 'planned-to-dos/4069/${_madeId(n)}';

/// The path of the write [action] (`resolve`, `rename`, `trash`, ...) of
/// the to-do [id] (its uuid).
String _path(String id, String action) =>
    '$_api/planned-to-dos/4069/$id/$action';

/// The body the web client sends to create a to-do (dartschool#267, as
/// tried live): no organisers, participants, courses, weblinks or
/// reservations, the web client's icon and colour.
Map<String, Object?> _createBody({
  String name = 'Rapportcommentaren nalezen',
  required Map<String, Object?> period,
  String publicInfo = '',
}) => {
  'organisers': <String, Object?>{},
  'participants': {
    'groups': <Object?>[],
    'users': <Object?>[],
    'userRoles': <Object?>[],
  },
  'courses': <Object?>[],
  'period': period,
  'name': name,
  'publicInfo': publicInfo,
  'icon': 'icon_fill_flag',
  'color': 'tangerine-500',
  'weblinks': <Object?>[],
  'reservations': <Object?>[],
};

/// Wednesday 20 January 2027 from 10:00 to 10:30, as a write sends it: the
/// web client's 30 minutes.
final _timed = {
  'dateTimeFrom': plannerTime(2027, 1, 20, 10),
  'dateTimeTo': plannerTime(2027, 1, 20, 10, 30),
  'wholeDay': false,
};

/// A to-do of the fake's own planner (or of [organisers]), on Wednesday 20
/// January 2027 from 10:00 to 10:30, done when [resolved].
FakePlannedElement _ownToDo({
  String id = 'e0000000-0000-4000-8000-0000000000d1',
  String name = 'Rapportcommentaren nalezen',
  bool resolved = false,
  List<FakePlannerUser> organisers = const [FakePlannerUser.me],
  Map<String, bool> capabilities = const {},
}) => FakePlannedElement(
  id: id,
  type: 'planned-to-dos',
  name: name,
  from: plannerTime(2027, 1, 20, 10),
  to: plannerTime(2027, 1, 20, 10, 30),
  organisers: organisers,
  resolved: resolved,
  publicInfo: '<p>Klas 5A</p>',
  capabilities: capabilities,
);

/// The to-do of [_ownToDo] in a few words, as the results name it.
const _summary =
    'to-do "Rapportcommentaren nalezen" on Wednesday 2027-01-20 10:00–10:30';

const _refused = 'The planner refused the change before it was sent';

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
        editPlannedElementTool(session),
        planTodoTool(session),
        markTodoTool(session),
        trashTodoTool(session),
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

  /// The to-do's named [name] in the own planner.
  List<FakePlannedElement> named(String name) => [
    for (final element in planner.calendars['user/$fakePlannerMe'] ?? const [])
      if (element.type == 'planned-to-dos' && element.name == name) element,
  ];

  /// The own planner on Wednesday 20 January 2027, only its to-do's.
  Future<String> ownToDos() => ok('list_planner', {
    'from': '2027-01-20',
    'until': '2027-01-20',
    'types': ['todos'],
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

    test('plan_todo and trash_todo as writes Claude Desktop asks approval '
        'for every time, not idempotent; mark_todo, which is undone by '
        'marking the other way, as a write it does not ask approval for, '
        'idempotent', () {
      for (final (name, destructive, idempotent) in [
        ('plan_todo', true, false),
        ('trash_todo', true, false),
        ('mark_todo', false, true),
        ('edit_planned_element', true, true),
      ]) {
        final annotations = tools[name]!.toolAnnotations!;
        expect(annotations.readOnlyHint, isFalse, reason: name);
        expect(annotations.destructiveHint, destructive, reason: name);
        expect(annotations.idempotentHint, idempotent, reason: name);
        expect(annotations.openWorldHint, isTrue, reason: name);
      }
    });

    test('with their arguments', () {
      final plan = tools['plan_todo']!.inputSchema;
      expect(plan.required, ['name', 'from']);
      expect(plan.properties!.keys, ['name', 'from', 'until', 'public_info']);
      final mark = tools['mark_todo']!.inputSchema;
      expect(mark.required, ['id', 'done']);
      expect(mark.properties!.keys, ['id', 'done']);
      expect(mark.properties!['done'], {
        'type': 'boolean',
        'description': contains('true marks the to-do as done'),
      });
      final trash = tools['trash_todo']!.inputSchema;
      expect(trash.required, ['id']);
      expect(trash.properties!.keys, ['id']);
    });

    test('tell Claude who can see a to-do; to get the user\'s explicit '
        'confirmation before a create or a trash, and to mark only what the '
        'user asked; and never to repeat a write that may have been made', () {
      for (final name in ['plan_todo', 'edit_planned_element']) {
        final description = tools[name]!.description!;
        for (final part in [
          'A to-do is the user\'s alone: no one else is in it, and no one is '
              'invited or notified.',
          'Unlike an appointment it has no privacy setting.',
          'Whether others who may see your planner in Smartschool',
          'was not checked: put nothing in it that they must not read.',
        ]) {
          expect(description, contains(part), reason: '$name: $part');
        }
      }
      for (final name in ['plan_todo', 'trash_todo']) {
        final description = tools[name]!.description!;
        for (final part in [
          'after the user has explicitly confirmed it',
          'do not call this tool again for it',
        ]) {
          expect(description, contains(part), reason: '$name: $part');
        }
      }
      final mark = tools['mark_todo']!.description!;
      expect(mark, contains('Marking can be undone'));
      expect(mark, contains('Do not mark to-do\'s the user did not ask about'));
      expect(
        tools['trash_todo']!.description,
        contains(
          'It can be restored from the planner\'s trash in Smartschool for '
          '30 days',
        ),
      );
      expect(
        tools['list_planner']!.description,
        contains('to-do, an own task (plan_todo), marked "(done)" when it is '),
      );
      expect(
        tools['read_planned_element']!.description,
        contains('for a to-do whether it is done and its one info'),
      );
    });
  });

  group('plan_todo', () {
    test('adds a to-do of 30 minutes to the own planner once, with the '
        'request of dartschool#267 (answered 201), and gives it as saved, '
        'not done, with its id', () async {
      final text = await ok('plan_todo', {
        'name': ' Rapportcommentaren nalezen ',
        'from': '2027-01-20 10:00',
        'public_info': 'Klas 5A & 5B',
      });

      expect(planner.writes, ['POST $_createPath']);
      expect(bodiesTo(_createPath), [
        _createBody(period: _timed, publicInfo: '<p>Klas 5A &amp; 5B</p>'),
      ]);
      expect(
        text,
        'Added the $_summary to your own planner, not done. No one else is in '
        'it, and no one was notified.\n'
        'The to-do has the id ${_toDoId(1)}: mark it as done with mark_todo, '
        'change its name or info with edit_planned_element, or move it to the '
        'trash with trash_todo.\n'
        'For a few seconds after a change list_planner can still show the old '
        'state; read_planned_element shows the new state at once.\n'
        '\n'
        'Planner element ${_toDoId(1)}\n'
        'Kind: to-do\n'
        'Name: Rapportcommentaren nalezen\n'
        'When: Wednesday 2027-01-20 10:00–10:30\n'
        'Organised by: Jan Peeters\n'
        'Done: no\n'
        '\n'
        'Info:\n'
        'Klas 5A & 5B',
      );
      expect(named('Rapportcommentaren nalezen'), hasLength(1));
      planner.requests.clear();
      expect(
        await ownToDos(),
        'Planner: your own planner (me), from Wednesday 2027-01-20 to '
        'Wednesday 2027-01-20 (only to-do\'s): 1 element (1 to-do).\n'
        'Wednesday 2027-01-20\n'
        '- 10:00–10:30 | to-do | Rapportcommentaren nalezen | id '
        '${_toDoId(1)}',
      );
      // The request of the library's getToDos, as the web client's to-do
      // column sends it (tried live, dartschool#267).
      expect(planner.calendarQueries.single['types'], 'planned-to-dos');
    });

    test(
      'takes until as its end, and a day as a whole day, from 00:00:00 '
      'of the first day to 23:59:59 of the last, which the planner keeps',
      () async {
        await ok('plan_todo', {
          'name': 'Rapportcommentaren nalezen',
          'from': '2027-01-20 10:00',
          'until': '2027-01-20 12:00',
        });
        final text = await ok('plan_todo', {
          'name': 'Punten ingeven',
          'from': '2027-01-20',
          'until': '2027-01-21',
          'public_info': 'Klas 5A\n\nKlas 5B',
        });

        expect(bodiesTo(_createPath), [
          _createBody(
            period: {
              'dateTimeFrom': plannerTime(2027, 1, 20, 10),
              'dateTimeTo': plannerTime(2027, 1, 20, 12),
              'wholeDay': false,
            },
          ),
          _createBody(
            name: 'Punten ingeven',
            period: {
              'dateTimeFrom': plannerTime(2027, 1, 20),
              'dateTimeTo': plannerTime(2027, 1, 21, 23, 59, 59),
              'wholeDay': true,
            },
            publicInfo: '<p>Klas 5A</p><p>Klas 5B</p>',
          ),
        ]);
        expect(
          text,
          startsWith(
            'Added the to-do "Punten ingeven" on Wednesday 2027-01-20 whole day '
            'until 2027-01-21 to your own planner, not done.',
          ),
        );
        expect(text, endsWith('\nInfo:\nKlas 5A\n\nKlas 5B'));
      },
    );

    test(
      'refuses arguments it cannot send, before asking Smartschool',
      () async {
        for (final (arguments, message) in [
          (
            {'name': ' ', 'from': '2027-01-20'},
            'name is empty: pass the name of the to-do. Nothing was sent.',
          ),
          (
            {'name': 'Punten', 'from': 'woensdag'},
            'from must be a date like 2024-03-15, or a date and time like '
                '2024-03-15 14:30; "woensdag" is not. Nothing was sent.',
          ),
          (
            {
              'name': 'Punten',
              'from': '2027-01-20 10:00',
              'until': '2027-01-20 09:00',
            },
            'until (2027-01-20 09:00) is not after from (2027-01-20 10:00): '
                'pass the start as from and the end as until. Nothing was '
                'sent.',
          ),
          (
            {'name': 'Punten', 'from': '2027-01-20', 'until': '2027-01-19'},
            'until (2027-01-19) is a day before from (2027-01-20): pass the '
                'first day as from and the last as until. Nothing was sent.',
          ),
          (
            {
              'name': 'Punten',
              'from': '2027-01-20',
              'until': '2027-01-20 10:30',
            },
            'from is a day (2027-01-20), for whole days, but until has a time',
          ),
        ]) {
          expect(
            await error('plan_todo', arguments),
            startsWith(message),
            reason: '$arguments',
          );
        }
        expect(server.requests, isEmpty);
      },
    );

    group('a create that the planner does not confirm is reported as maybe '
        'saved, with how to check it, and never sent again', () {
      test('the planner answers the create with an error', () async {
        planner.failing[_createPath] = 500;

        expect(
          await error('plan_todo', {
            'name': 'Rapportcommentaren nalezen',
            'from': '2027-01-20 10:00',
          }),
          'The to-do "Rapportcommentaren nalezen" on Wednesday 2027-01-20 '
          '10:00–10:30 may or may not have been saved: the change was sent, '
          'but the planner did not confirm it. Do not call plan_todo again '
          'for it: first list your own planner with list_planner (planner '
          'me, from 2027-01-20 until 2027-01-20, types todos): when the to-do '
          '"Rapportcommentaren nalezen" is there, it was saved, possibly only '
          'shown after a few seconds; when it is not, nothing was saved. Then '
          'tell the user what you found.',
        );
        expect(postsTo(_createPath), 1);
        expect(server.logins, 1);
      });

      test('the connection drops after the create went out', () async {
        planner.lostAnswers.add(_createPath);

        expect(
          await error('plan_todo', {
            'name': 'Rapportcommentaren nalezen',
            'from': '2027-01-20',
          }),
          startsWith(
            'The to-do "Rapportcommentaren nalezen" on Wednesday 2027-01-20 '
            '(whole day) may or may not have been saved',
          ),
        );
        expect(postsTo(_createPath), 1);
        // It was made: the check the result asks for finds it.
        expect(await ownToDos(), contains('Rapportcommentaren nalezen'));
      });
    });

    test('Smartschool refuses the session for the create, which the library '
        'does not send again: the session repeats the call, which makes the '
        'to-do once', () async {
      server.expireSessionBefore((request) => isPostTo(request, _createPath));

      expect(
        await ok('plan_todo', {
          'name': 'Rapportcommentaren nalezen',
          'from': '2027-01-20 10:00',
        }),
        startsWith('Added the $_summary to your own planner'),
      );
      expect(postsTo(_createPath), 2, reason: 'the refused one and the create');
      expect(planner.writes, ['POST $_createPath'], reason: 'made once');
      expect(server.logins, 2);
      expect(named('Rapportcommentaren nalezen'), hasLength(1));
    });
  });

  group('mark_todo', () {
    test('marks an own to-do as done and not done again with the requests of '
        'dartschool#267, without a body; a mark to the state it is in sends '
        'nothing', () async {
      final toDo = _ownToDo();
      planner.add(toDo, calendars: ['user/$fakePlannerMe']);
      final resolvePath = _path(toDo.id, 'resolve');
      final unresolvePath = _path(toDo.id, 'unresolve');

      final done = await ok('mark_todo', {'id': toDo.ref, 'done': true});
      expect(
        done,
        'Marked the $_summary as done.\n'
        'For a few seconds after a change list_planner can still show the old '
        'state; read_planned_element shows the new state at once.\n'
        '\n'
        'Planner element ${toDo.ref}\n'
        'Kind: to-do (done)\n'
        'Name: Rapportcommentaren nalezen\n'
        'When: Wednesday 2027-01-20 10:00–10:30\n'
        'Organised by: Jan Peeters\n'
        'Done: yes\n'
        '\n'
        'Info:\n'
        'Klas 5A',
      );
      expect(
        await ownToDos(),
        contains(
          '- 10:00–10:30 | to-do (done) | Rapportcommentaren nalezen | id '
          '${toDo.ref}',
        ),
      );
      expect(
        await ok('mark_todo', {'id': toDo.ref, 'done': true}),
        startsWith(
          'Nothing to change: the to-do (done) "Rapportcommentaren nalezen" '
          'on Wednesday 2027-01-20 10:00–10:30 is done already.\n\n',
        ),
      );
      expect(
        await ok('mark_todo', {'id': toDo.ref, 'done': false}),
        startsWith(
          'Marked the to-do (done) "Rapportcommentaren nalezen" on Wednesday '
          '2027-01-20 10:00–10:30 as not done.\n',
        ),
      );

      expect(planner.writes, ['POST $resolvePath', 'POST $unresolvePath']);
      expect(bodiesTo(resolvePath), [null]);
      expect(bodiesTo(unresolvePath), [null]);
      expect(
        await ok('read_planned_element', {'id': toDo.ref}),
        contains('Kind: to-do\nName: Rapportcommentaren nalezen\n'),
      );
    });

    test('refuses a lesson, an assignment, an appointment, an empty lesson '
        'hour and a malformed id, before asking Smartschool', () async {
      for (final (id, message) in [
        (
          fakeOwnLesson.ref,
          'id must be a to-do of your own planner, like '
              'planned-to-dos/4069/…; ${fakeOwnLesson.ref} is a lesson, not a '
              'to-do. Nothing was sent.',
        ),
        (
          fakeAssignment.ref,
          'id must be a to-do of your own planner, like '
              'planned-to-dos/4069/…; ${fakeAssignment.ref} is an assignment, '
              'not a to-do. Nothing was sent.',
        ),
        (
          fakeMeeting.ref,
          'id must be a to-do of your own planner, like '
              'planned-to-dos/4069/…; ${fakeMeeting.ref} is an appointment, '
              'not a to-do. Nothing was sent.',
        ),
        (
          fakeOwnSlot.ref,
          'id must be a to-do of your own planner, like '
              'planned-to-dos/4069/…; ${fakeOwnSlot.ref} is an empty lesson '
              'hour, not a to-do. Nothing was sent.',
        ),
        (
          'Rapportcommentaren nalezen',
          'id must be the id of a planner element as list_planner shows it',
        ),
      ]) {
        expect(
          await error('mark_todo', {'id': id, 'done': true}),
          startsWith(message),
          reason: id,
        );
      }
      expect(server.requests, isEmpty);
    });

    test('refuses a colleague\'s to-do, and one the planner does not let the '
        'user mark, without any write', () async {
      final colleagues = _ownToDo(
        id: 'e0000000-0000-4000-8000-0000000000d2',
        name: 'Verslag schrijven',
        organisers: const [fakeWim],
      );
      final locked = _ownToDo(
        id: 'e0000000-0000-4000-8000-0000000000d3',
        capabilities: const {'canUserResolve': false},
      );
      for (final toDo in [colleagues, locked]) {
        planner.add(toDo, calendars: ['user/$fakePlannerMe']);
      }

      expect(
        await error('mark_todo', {'id': colleagues.ref, 'done': true}),
        '$_refused: the to-do "Verslag schrijven" on Wednesday 2027-01-20 '
        '10:00–10:30 is not in your own planner: it is organised by Wim '
        'Willems. Only the elements of your own planner can be changed, as '
        'list_planner (planner me) shows them. Nothing was changed in the '
        'planner.',
      );
      expect(
        await error('mark_todo', {'id': locked.ref, 'done': true}),
        '$_refused: the planner does not let you mark the $_summary: its '
        'capability canUserResolve is not set. Nothing was changed in the '
        'planner.',
      );
      expect(planner.writes, isEmpty);
    });

    test('a mark that the planner does not confirm is reported as maybe '
        'saved, with how to check it', () async {
      final toDo = _ownToDo();
      planner.add(toDo, calendars: ['user/$fakePlannerMe']);
      planner.failing[_path(toDo.id, 'resolve')] = 500;

      expect(
        await error('mark_todo', {'id': toDo.ref, 'done': true}),
        'The mark of the $_summary as done may or may not have been saved: '
        'the change was sent, but the planner did not confirm it. Do not call '
        'mark_todo again for it: first read the to-do with '
        'read_planned_element (id ${toDo.ref}) and look at its Done line. '
        'Then tell the user what you found.',
      );
    });
  });

  group('edit_planned_element on an own to-do', () {
    test('renames it and changes its info with the requests of '
        'dartschool#267', () async {
      final toDo = _ownToDo();
      planner.add(toDo, calendars: ['user/$fakePlannerMe']);

      final text = await ok('edit_planned_element', {
        'id': toDo.ref,
        'name': 'Rapportcommentaren 5A nalezen',
        'public_info': 'Klas 5A en 5B',
      });

      expect(planner.writes, [
        'POST ${_path(toDo.id, 'rename')}',
        'POST ${_path(toDo.id, 'change-public-info')}',
      ]);
      expect(bodiesTo(_path(toDo.id, 'rename')), [
        {'newName': 'Rapportcommentaren 5A nalezen'},
      ]);
      expect(bodiesTo(_path(toDo.id, 'change-public-info')), [
        {'newInfo': '<p>Klas 5A en 5B</p>'},
      ]);
      expect(
        text,
        startsWith('Changed the name and the public info of the $_summary.\n'),
      );
      expect(
        text,
        endsWith(
          'Kind: to-do\n'
          'Name: Rapportcommentaren 5A nalezen\n'
          'When: Wednesday 2027-01-20 10:00–10:30\n'
          'Organised by: Jan Peeters\n'
          'Done: no\n'
          '\n'
          'Info:\n'
          'Klas 5A en 5B',
        ),
      );
    });

    test(
      'refuses what a to-do does not have, before asking Smartschool',
      () async {
        final toDo = _ownToDo().ref;
        for (final (arguments, message) in [
          (
            {'id': toDo, 'private_info': 'Notities'},
            'private_info is not for a to-do, which has no private info; $toDo '
                'is a to-do. Its one info is public_info. Nothing was sent.',
          ),
          (
            {'id': toDo, 'goals': <Object?>[]},
            'goals are for a lesson only; $toDo is a to-do, whose goals this '
                'server does not change. Nothing was sent.',
          ),
          (
            {
              'id': toDo,
              'from': '2027-01-21 10:00',
              'until': '2027-01-21 11:00',
            },
            'from, until, rooms and places are for an appointment only; $toDo '
                'is a to-do, whose time and rooms this server does not change. '
                'Nothing was sent.',
          ),
        ]) {
          expect(
            await error('edit_planned_element', arguments),
            message,
            reason: '$arguments',
          );
        }
        expect(server.requests, isEmpty);
      },
    );
  });

  group('trash_todo', () {
    test('moves an own to-do, also a done one, to the planner\'s trash once, '
        'with the request of dartschool#267: the own planner no longer has '
        'it', () async {
      final toDo = _ownToDo(resolved: true);
      planner.add(toDo, calendars: ['user/$fakePlannerMe']);
      final trashPath = _path(toDo.id, 'trash');

      expect(
        await ok('trash_todo', {'id': toDo.ref}),
        'Moved the to-do (done) "Rapportcommentaren nalezen" on Wednesday '
        '2027-01-20 10:00–10:30 to the planner\'s trash: the planner no '
        'longer has it, and it is gone from the to-do column of your '
        'planner.\n'
        'It can be restored from the planner\'s trash in Smartschool for 30 '
        'days; this tool cannot restore it.\n'
        'For a few seconds after a change list_planner can still show the old '
        'state; read_planned_element shows the new state at once.',
      );
      expect(planner.writes, ['POST $trashPath']);
      expect(bodiesTo(trashPath), [null]);
      expect(planner.trash, [toDo]);
      expect(
        await error('read_planned_element', {'id': toDo.ref}),
        startsWith('The planner has no element ${toDo.ref}'),
      );
      expect(
        await ownToDos(),
        'Planner: your own planner (me), from Wednesday 2027-01-20 to '
        'Wednesday 2027-01-20 (only to-do\'s): nothing planned.',
      );
    });

    test(
      'refuses a lesson, an assignment, an appointment and an empty '
      'lesson hour with what to use instead, before asking Smartschool',
      () async {
        for (final (id, message) in [
          (
            fakeOwnLesson.ref,
            'id must be a to-do of your own planner, like '
                'planned-to-dos/4069/…; ${fakeOwnLesson.ref} is a lesson, not a '
                'to-do: empty its lesson hour with clear_lesson. Nothing was '
                'sent.',
          ),
          (
            fakeAssignment.ref,
            '${fakeAssignment.ref} is an assignment, not a to-do: move it to '
                'the trash with trash_assignment. Nothing was sent.',
          ),
          (
            fakeMeeting.ref,
            '${fakeMeeting.ref} is an appointment, not a to-do: move it to the '
                'trash with trash_appointment. Nothing was sent.',
          ),
          (
            fakeOwnSlot.ref,
            '${fakeOwnSlot.ref} is an empty lesson hour, not a to-do. Nothing '
                'was sent.',
          ),
        ]) {
          expect(
            await error('trash_todo', {'id': id}),
            endsWith(message),
            reason: id,
          );
        }
        expect(server.requests, isEmpty);
      },
    );

    test('refuses a colleague\'s to-do without any write; a trash that the '
        'planner does not confirm is reported as maybe done, and never sent '
        'again', () async {
      final colleagues = _ownToDo(
        id: 'e0000000-0000-4000-8000-0000000000d2',
        name: 'Verslag schrijven',
        organisers: const [fakeWim],
      );
      final toDo = _ownToDo();
      for (final element in [colleagues, toDo]) {
        planner.add(element, calendars: ['user/$fakePlannerMe']);
      }
      final trashPath = _path(toDo.id, 'trash');
      planner.failing[trashPath] = 500;

      expect(
        await error('trash_todo', {'id': colleagues.ref}),
        startsWith(
          '$_refused: the to-do "Verslag schrijven" on Wednesday 2027-01-20 '
          '10:00–10:30 is not in your own planner: it is organised by Wim '
          'Willems.',
        ),
      );
      expect(planner.writes, isEmpty);

      expect(
        await error('trash_todo', {'id': toDo.ref}),
        'The $_summary may or may not have been moved to the trash: the '
        'change was sent, but the planner did not confirm it. Do not call '
        'trash_todo again for it: first read the to-do with '
        'read_planned_element (id ${toDo.ref}): when the planner no longer '
        'has it, it is in the trash; when it is still there, it was not '
        'moved. Then tell the user what you found.',
      );
      expect(postsTo(trashPath), 1);
      expect(planner.elements, contains(toDo.ref));
    });
  });

  group('list_planner and read_planned_element', () {
    test('list a to-do as its own kind among the other elements, done ones '
        'marked, and count them', () async {
      planner
        ..add(_ownToDo(resolved: true), calendars: ['user/$fakePlannerMe'])
        ..add(
          _ownToDo(id: 'e0000000-0000-4000-8000-0000000000d4', name: 'Punten'),
          calendars: ['user/$fakePlannerMe'],
        );

      final text = await ok('list_planner', {
        'from': '2027-01-20',
        'until': '2027-01-20',
      });

      expect(planner.calendarQueries.single, isNot(contains('types')));
      expect(
        text,
        'Planner: your own planner (me), from Wednesday 2027-01-20 to '
        'Wednesday 2027-01-20: 2 elements (2 to-do\'s).\n'
        'Wednesday 2027-01-20\n'
        '- 10:00–10:30 | to-do | Punten | id '
        'planned-to-dos/4069/e0000000-0000-4000-8000-0000000000d4\n'
        '- 10:00–10:30 | to-do (done) | Rapportcommentaren nalezen | id '
        'planned-to-dos/4069/e0000000-0000-4000-8000-0000000000d1',
      );
    });

    test('ask the planner for the to-do\'s with the other types it filters '
        'on', () async {
      planner.add(_ownToDo(), calendars: ['user/$fakePlannerMe']);

      final text = await ok('list_planner', {
        'from': '2026-10-05',
        'until': '2027-01-20',
        'types': ['lessons', 'todos'],
      });

      expect(
        planner.calendarQueries.single['types'],
        'planned-lessons,planned-to-dos',
      );
      expect(
        text.split('\n').first,
        'Planner: your own planner (me), from Monday 2026-10-05 to Wednesday '
        '2027-01-20 (only lessons, to-do\'s): 2 elements (1 lesson, 1 '
        'to-do).',
      );
    });

    test('read a to-do with whether it is done and its one info', () async {
      final toDo = _ownToDo(resolved: true);
      planner.add(toDo, calendars: ['user/$fakePlannerMe']);

      expect(
        await ok('read_planned_element', {'id': toDo.ref}),
        'Planner element ${toDo.ref}\n'
        'Kind: to-do (done)\n'
        'Name: Rapportcommentaren nalezen\n'
        'When: Wednesday 2027-01-20 10:00–10:30\n'
        'Organised by: Jan Peeters\n'
        'Done: yes\n'
        '\n'
        'Info:\n'
        'Klas 5A',
      );
    });
  });

  test('the flow of the issue: add a to-do, list it, mark it as done, change '
      'it with edit_planned_element, and move it to the trash', () async {
    final made = await ok('plan_todo', {
      'name': 'Rapportcommentaren nalezen',
      'from': '2027-01-20 10:00',
    });
    final id = _toDoId(1);
    expect(made, contains('The to-do has the id $id'));
    expect(
      await ownToDos(),
      contains('| to-do | Rapportcommentaren nalezen | id $id'),
    );
    expect(
      await ok('mark_todo', {'id': id, 'done': true}),
      startsWith('Marked the $_summary as done.\n'),
    );
    expect(
      await ownToDos(),
      contains('| to-do (done) | Rapportcommentaren nalezen | id $id'),
    );
    expect(
      await ok('edit_planned_element', {
        'id': id,
        'name': 'Rapportcommentaren 5A nalezen',
      }),
      startsWith(
        'Changed the name of the to-do (done) "Rapportcommentaren nalezen" on '
        'Wednesday 2027-01-20 10:00–10:30.\n',
      ),
    );
    expect(
      await ok('trash_todo', {'id': id}),
      startsWith(
        'Moved the to-do (done) "Rapportcommentaren 5A nalezen" on Wednesday '
        '2027-01-20 10:00–10:30 to the planner\'s trash',
      ),
    );
    expect(
      await ownToDos(),
      'Planner: your own planner (me), from Wednesday 2027-01-20 to '
      'Wednesday 2027-01-20 (only to-do\'s): nothing planned.',
    );
    expect(planner.writes, [
      'POST $_createPath',
      'POST ${_path(_madeId(1), 'resolve')}',
      'POST ${_path(_madeId(1), 'rename')}',
      'POST ${_path(_madeId(1), 'trash')}',
    ]);
  });
}
