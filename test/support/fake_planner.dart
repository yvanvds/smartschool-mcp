import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_smartschool/flutter_smartschool.dart'
    show PlannerService;

import 'fake_download.dart';
import 'fake_goals.dart';
import 'fake_uploads.dart';

/// The planner user id of the fake's own account: the `authenticatedUser.id`
/// of the fake's pages ([fakeDisplayName] in `fake_smartschool.dart`).
const fakePlannerMe = '12_345_0';

const _api = '/planner/api/v1';

/// Where the school's assignment types are read: the lesson-content API.
const fakeAssignmentTypesPath =
    '/lesson-content/api/v1/assignments/applicable-assignment-types';

/// Where the user's lesfiches are read: the Lesfiches module's list, with
/// the slash at the end, as the library asks for it.
const fakeLesfichesPath = '/lesson-content/api/v1/lesson-content/';

const _lessonContentApi = '/lesson-content/api/v1';

/// Where the detail of [lesfiche] is read (dartschool#129):
/// `lessons/{id}` or `assignments/{id}`, by its kind.
String fakeLesficheDetailPath(FakeLesfiche lesfiche) =>
    '$_lessonContentApi/${lesfiche.type}/${lesfiche.id}';

/// Where the attachment [attachment] of [lesfiche] is downloaded
/// (dartschool#129).
String fakeLesficheDownloadPath(
  FakeLesfiche lesfiche,
  FakeLesficheAttachment attachment,
) =>
    '${fakeLesficheDetailPath(lesfiche)}/attachments/${attachment.id}/'
    'download';

/// Where a new lesfiche of the kind [type] (`lessons`, `assignments`) is
/// made (dartschool#129): `POST lessons/` or `assignments/`, with the slash.
String fakeLesficheCreatePath([String type = 'lessons']) =>
    '$_lessonContentApi/$type/';

/// Where lesfiches are moved to the module's trash (dartschool#129): one
/// `POST lesson-content/trash/bulk` for all of them.
const fakeLesficheTrashPath = '$_lessonContentApi/lesson-content/trash/bulk';

/// Where the lesfiches in the module's trash are read (dartschool#227).
const fakeLesficheTrashedPath = '$_lessonContentApi/lesson-content/trashed';

/// Where lesfiches are taken out of the module's trash (dartschool#227): one
/// `POST lesson-content/restore/bulk` for all of them.
const fakeLesficheRestorePath =
    '$_lessonContentApi/lesson-content/restore/bulk';

/// Where lesfiches are copied in the own library (dartschool#227): one
/// `POST lesson-content/duplicate/bulk` for all of them.
const fakeLesficheDuplicatePath =
    '$_lessonContentApi/lesson-content/duplicate/bulk';

/// When the fake's lesfiches went to the trash, as the module writes it
/// (`dateStateChanged` of the trash), unless [FakePlanner.lesficheTrashDates]
/// says otherwise.
const fakeLesficheTrashDate = '2026-11-01 09:30:00';

/// A lesfiche of [lesfiche] as a bulk write of the module keys its answer:
/// the lesfiche as sent, as a JSON object in a string (seen live,
/// dartschool#227).
String fakeLesficheRefKey(FakeLesfiche lesfiche) =>
    jsonEncode({'id': lesfiche.id, 'type': lesfiche.type, 'platformId': 4069});

/// Smartschool's labels module (dartschool#228), which keeps the labels of
/// lesfiches.
const fakeLabelsApi = '/labels/api/v1';

/// Where the school's labels for the Lesfiches module are read.
const fakeSchoolLabelsPath =
    '$fakeLabelsApi/locations/lesson_content/platform-labels';

/// Where the own labels of the fake's account are read, and a new one made.
const fakeOwnLabelsPath = '$fakeLabelsApi/user-labels/$fakePlannerMe';

/// A stable part of a label id for [text]: twelve hex digits from its
/// characters, so that a lesfiche, the labels module and a test give the
/// label of a text the same id.
String _labelKey(String text) => text.codeUnits
    .fold<int>(7, (hash, unit) => (hash * 31 + unit) & 0xffffffffffff)
    .toRadixString(16)
    .padLeft(12, '0');

/// The id of the school label [text], as the labels module gives it: the
/// platform id and a UUID.
String fakeSchoolLabelId(String text) =>
    '4069_d0000000-0000-4000-8000-${_labelKey(text)}';

/// The id of the own label [text] of [owner], as the labels module gives
/// it: the owner's whole user id and a UUID.
String fakeOwnLabelId(String text, {String owner = fakePlannerMe}) =>
    '${owner}_d0000000-0000-4000-8100-${_labelKey(text)}';

/// A label of the labels module (dartschool#228): a school label for the
/// Lesfiches module, or an own label of the fake's account.
class FakeLabel {
  const FakeLabel(this.text, {this.color = 'steel', this.isVisible = true});

  final String text;
  final String color;
  final bool isVisible;

  /// As `GET .../platform-labels` gives a school label.
  Map<String, Object?> schoolJson() => {
    'identifier': fakeSchoolLabelId(text),
    'id': fakeSchoolLabelId(text),
    'type': 'platform',
    'text': text,
    'color': color,
    'isVisible': isVisible,
    'platformId': 4069,
    'locations': ['lesson_content', 'planner'],
  };

  /// As `GET user-labels/{userId}` gives an own label.
  Map<String, Object?> ownJson() => {
    'identifier': fakeOwnLabelId(text),
    'id': fakeOwnLabelId(text),
    'type': 'user',
    'text': text,
    'color': color,
    'isVisible': isVisible,
    'userId': fakePlannerMe,
  };
}

/// The id the fake gives the [n]th lesfiche its creates make.
String fakeNewLesficheId(int n) =>
    'b0000000-0000-4000-9000-${'$n'.padLeft(12, '0')}';

/// Where the school's course list is read: by the library's session check,
/// which takes the platform id from its first course, and by the Lesfiches
/// module's service, which names the courses of the lesfiches after it
/// (dartschool#101).
const fakeCourseListPath = '/course-list/api/v1/courses';

/// The moment [year]-[month]-[day] [hour]:[minute]:[second] in the time of
/// this PC, written as the planner writes a date and time: ISO 8601 with the
/// offset (`2026-10-05T10:20:00+02:00` in Belgium in October,
/// `2026-11-20T11:10:00+01:00` in November).
///
/// The elements of the captures are written so, so that a test reads the
/// same clock times on any PC, in CI (UTC) too; on a PC in Belgium they are
/// the captures' own times. A test of the offsets themselves writes them out.
String plannerTime(
  int year,
  int month,
  int day, [
  int hour = 0,
  int minute = 0,
  int second = 0,
]) => PlannerService.formatDateTime(
  DateTime(year, month, day, hour, minute, second),
);

/// A user as the planner names one: an organiser or a participant.
class FakePlannerUser {
  const FakePlannerUser(this.id, this.name, this.nameLastFirst);

  /// The fake's own account.
  static const me = FakePlannerUser(
    fakePlannerMe,
    'Jan Peeters',
    'Peeters Jan',
  );

  /// The planner user id, `{platformId}_{userId}_{coaccount}`.
  final String id;
  final String name;
  final String nameLastFirst;

  Map<String, Object?> toJson() => {
    'id': id,
    'pictureHash': 'initials_XX',
    'pictureUrl':
        'https://userpicture20.smartschool.be/User/Userimage/hashimage/hash/'
        'initials_XX/plain/1/res/128',
    'description': {'startingWithFirstName': '', 'startingWithLastName': ''},
    'name': {
      'startingWithFirstName': name,
      'startingWithLastName': nameLastFirst,
    },
    'sort': nameLastFirst.toLowerCase().replaceAll(' ', '-'),
    'deleted': false,
  };
}

/// A class as the planner names one.
class FakePlannerGroup {
  const FakePlannerGroup(this.id, this.name);

  /// The planner group id, `{platformId}_{groupId}`.
  final String id;
  final String name;

  Map<String, Object?> toJson() => {
    'identifier': id,
    'id': id,
    'platformId': int.parse(id.split('_').first),
    'name': name,
    'type': 'K',
    'icon': 'briefcase',
    'sort': name,
  };
}

/// A course as the planner names one.
class FakePlannerCourse {
  const FakePlannerCourse(this.id, this.name, [this.codes = const []]);

  final String id;
  final String name;
  final List<String> codes;

  Map<String, Object?> toJson() => {
    'id': id,
    'platformId': 4069,
    'name': name,
    'scheduleCodes': codes,
    'icon': 'schoolbord',
    'courseCluster': null,
    'isVisible': true,
  };
}

/// A room as the planner names one; its planner is `location/4069_<id>`.
class FakePlannerRoom {
  const FakePlannerRoom(this.id, this.title);

  final String id;
  final String title;

  /// The planner id of the room, as `search_planners` prints it.
  String get planner => 'location/4069_$id';

  Map<String, Object?> toJson() => {
    'id': id,
    'platformId': 4069,
    'platformName': 'Springfield Academy',
    'number': '',
    'title': title,
    'icon': '',
    'type': 'mini-db-item',
    'selectable': true,
  };
}

/// An assignment type, such as `KO Kleine Overhoring`: the six types of
/// dartschool's capture of a school's types
/// (`test/planner_workload_test.dart` there), in [school].
class FakeAssignmentType {
  const FakeAssignmentType(this.id, this.name, this.abbreviation);

  static const go = FakeAssignmentType(
    'a0000000-0000-4000-8000-000000000002',
    'Grote Overhoring',
    'GO',
  );
  static const gt = FakeAssignmentType(
    'a0000000-0000-4000-8000-000000000003',
    'Grote Taak',
    'GT',
  );
  static const ko = FakeAssignmentType(
    'a0000000-0000-4000-8000-000000000001',
    'Kleine Overhoring',
    'KO',
  );
  static const kt = FakeAssignmentType(
    'a0000000-0000-4000-8000-000000000004',
    'Kleine Taak',
    'KT',
  );
  static const mb = FakeAssignmentType(
    'a0000000-0000-4000-8000-000000000005',
    'Meebrengen',
    'MB',
  );
  static const v = FakeAssignmentType(
    'a0000000-0000-4000-8000-000000000006',
    'Voorbereiding',
    'V',
  );

  /// The school's types, in the order the planner gave them.
  static const school = [go, gt, ko, kt, mb, v];

  final String id;
  final String name;
  final String abbreviation;

  /// The type as a planned element names it.
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'abbreviation': abbreviation,
    'isVisible': true,
    'defaultTiming': 'deadline',
    'weight': 0,
  };

  /// The type as the list of the school's types and a workload setting name
  /// it: with its platform.
  Map<String, Object?> schoolJson() => {
    'id': id,
    'platformId': 4069,
    'name': name,
    'abbreviation': abbreviation,
    'isVisible': true,
    'defaultTiming': 'deadline',
    'weight': 0,
  };
}

/// The workload setting of a class: the limit the school set for it, in the
/// shape of dartschool's capture of the workload schedule.
class FakeWorkloadSetting {
  const FakeWorkloadSetting(
    this.id,
    this.name, {
    required this.limit,
    this.period = 'day',
    this.type = 'soft',
  });

  /// The setting of every class at the school seen live: no limit (`-1`).
  static const noLimit = FakeWorkloadSetting(
    'b0000000-0000-4000-8000-000000000001',
    'Geen limiet',
    limit: -1,
  );

  final String id;
  final String name;
  final num limit;
  final String period;
  final String type;

  Map<String, Object?> toJson(List<FakeAssignmentType> allowed) => {
    'id': id,
    'platformId': 4069,
    'color': 'aqua-500',
    'name': name,
    'limit': {'value': limit, 'period': period, 'type': type},
    'allowedAssignmentTypes': [for (final type in allowed) type.schoolJson()],
  };
}

/// An element of the fake planner, which it serves in the calendars it was
/// added to (the list form) and on its own (the detail).
///
/// The JSON has the shape of dartschool's anonymised captures of the live
/// planner (`test/planner_service_test.dart` there): a list element, and a
/// detail that adds the info texts, labels, attachments and weblinks, and
/// for an assignment its visibility and announcement. [from] and [to] are
/// written as the planner writes them, with the school's offset
/// (`2026-10-05T10:20:00+02:00`).
class FakePlannedElement {
  FakePlannedElement({
    required this.id,
    required this.type,
    required this.from,
    required this.to,
    this.name,
    this.platformId = 4069,
    this.wholeDay = false,
    this.deadline = false,
    this.organisers = const [],
    this.groups = const [],
    this.users = const [],
    this.courses = const [],
    this.rooms = const [],
    this.places = const [],
    this.privacy,
    this.resolved = false,
    this.assignmentType,
    this.publicInfo = '',
    this.privateInfo = '',
    this.labels = const [],
    this.attachments = const [],
    this.weblinks = const [],
    this.visibleFrom,
    this.isAnnounced,
    this.hasLinkedEvaluation = false,
    this.capabilities = const {},
    this.userRoles = const [],
    this.goals = const [],
    this.listExtra = const {},
    this.detailExtra = const {},
  });

  final String id;

  /// Fields the list form and the detail add, such as the planned lesson
  /// clusters of a lesson cluster moment (`plannedLessonClusters`, #196).
  final Map<String, Object?> listExtra;

  /// Fields only the detail adds, such as the link of a planned lesson
  /// cluster to its cluster (`lessonClusterId`, #196).
  final Map<String, Object?> detailExtra;

  /// The learning goals it stores (`goals`, dartschool#226), each
  /// `{id, leerplanId, type}` ([fakeGoalRef]).
  final List<Map<String, String>> goals;

  /// The planner's name of the type (`planned-lessons`).
  final String type;
  final int platformId;
  final String? name;
  final String from;
  final String to;
  final bool wholeDay;
  final bool deadline;
  final List<FakePlannerUser> organisers;
  final List<FakePlannerGroup> groups;
  final List<FakePlannerUser> users;
  final List<FakePlannerCourse> courses;
  final List<FakePlannerRoom> rooms;

  /// The text locations (#237, dartschool#268): free texts such as
  /// `Sporthal`, which the planner gives before the rooms, each as
  /// `{"type":"text","text","platformId","platformName"}`.
  final List<String> places;

  /// The privacy of an appointment (`standard` or `private`); null for one
  /// gives `standard`. Only an appointment has one.
  final String? privacy;

  /// Whether a to-do is done (`resolvedStatus` `resolved`, dartschool#267);
  /// only a to-do's JSON carries it.
  final bool resolved;
  final FakeAssignmentType? assignmentType;

  /// HTML, as the planner keeps it.
  final String publicInfo;
  final String privateInfo;

  /// The texts of the labels.
  final List<String> labels;

  /// The names of the attachments.
  final List<String> attachments;

  /// The weblinks: name and address.
  final List<(String, String)> weblinks;
  final String? visibleFrom;
  final bool? isAnnounced;

  /// Whether a Skore evaluation is linked to the assignment.
  final bool hasLinkedEvaluation;

  /// Capabilities that differ from what the planner gives an element of
  /// this type ([capabilityJson]), such as `{'canUserReplace': false}`.
  final Map<String, bool> capabilities;

  /// The participant roles (`participants.userRoles`), which the timetable
  /// slots seen live never had (dartschool#87): any shape, made up.
  final List<Object?> userRoles;

  /// The element id as the planner tools print it.
  String get ref => '$type/$platformId/$id';

  bool get _isAssignment => type == 'planned-assignments';

  /// Whether it is an appointment (`planned-meetings`, #237).
  bool get _isMeeting => type == 'planned-meetings';

  /// Whether it is an own to-do (`planned-to-dos`, #238).
  bool get _isToDo => type == 'planned-to-dos';

  /// Whether the fake's own account organises it.
  bool get isOwn => organisers.any((user) => user.id == fakePlannerMe);

  /// What the planner lets the fake's own account do with the element, as
  /// dartschool's captures of #87 and #89 show it: everything the type
  /// allows for an element of its own (an empty lesson hour can be filled,
  /// not renamed; a lesson in a lesson hour can be edited and cleared, not
  /// trashed or deleted; an assignment can be trashed), nothing for a
  /// colleague's; then [capabilities].
  Map<String, Object?> capabilityJson() => {
    ...switch (type) {
      'planned-placeholders' => {
        'canUserTrash': false,
        'canUserDelete': false,
        'canUserEdit': isOwn,
        'canUserReplace': isOwn,
        'canUserRename': false,
      },
      'planned-lessons' => {
        'canUserTrash': false,
        'canUserDelete': false,
        'canUserEdit': isOwn,
        'canUserChangePrivateInfo': isOwn,
        'canUserChangePublicInfo': isOwn,
        'canUserReplace': isOwn,
        'canUserRename': isOwn,
        'canUserChangeGoals': isOwn,
        'canUserSaveInSourceModule': isOwn,
      },
      'planned-assignments' => {
        'canUserTrash': isOwn,
        'canUserDelete': isOwn,
        'canUserEdit': isOwn,
        'canUserChangePrivateInfo': isOwn,
        'canUserChangePublicInfo': isOwn,
        'canUserRename': isOwn,
      },
      'planned-lesson-clusters' => {
        'canUserTrash': isOwn,
        'canUserEdit': isOwn,
      },
      'planned-lesson-cluster-moments' => {'canUserTrash': false},
      // As dartschool's captures of an own appointment (#266, #268).
      'planned-meetings' => {
        'canUserTrash': isOwn,
        'canUserDelete': isOwn,
        'canUserEdit': isOwn,
        'canUserChangePublicInfo': isOwn,
        'canUserReplace': false,
        'canUserReschedule': isOwn,
        'canUserChangeLocations': isOwn,
        'canUserChangePrivacy': isOwn,
        'canUserRename': isOwn,
        'canUserChangeIcon': isOwn,
      },
      // As dartschool's captures of an own to-do (#267): the list does not
      // give canUserRename, the detail does.
      'planned-to-dos' => {
        'canUserTrash': isOwn,
        'canUserDelete': isOwn,
        'canUserEdit': isOwn,
        'canUserChangePublicInfo': isOwn,
        'canUserReplace': false,
        'canUserReschedule': isOwn,
        'canUserPin': isOwn,
        'canUserResolve': isOwn,
        'canUserChangeUserColor': true,
      },
      _ => {'canUserEdit': isOwn},
    },
    ...capabilities,
    'canUserSeeProperties': {'id': true, 'name': true},
  };

  /// This element with the [name], [publicInfo], [privateInfo], [goals],
  /// period ([from], [to], [wholeDay]), [rooms] and [places] given changed,
  /// as an edit of the planner leaves it.
  FakePlannedElement withChanges({
    String? name,
    String? publicInfo,
    String? privateInfo,
    List<Map<String, String>>? goals,
    String? from,
    String? to,
    bool? wholeDay,
    List<FakePlannerRoom>? rooms,
    List<String>? places,
    bool? resolved,
  }) => FakePlannedElement(
    id: id,
    type: type,
    from: from ?? this.from,
    to: to ?? this.to,
    name: name ?? this.name,
    platformId: platformId,
    wholeDay: wholeDay ?? this.wholeDay,
    deadline: deadline,
    organisers: organisers,
    groups: groups,
    users: users,
    courses: courses,
    rooms: rooms ?? this.rooms,
    places: places ?? this.places,
    privacy: privacy,
    resolved: resolved ?? this.resolved,
    assignmentType: assignmentType,
    publicInfo: publicInfo ?? this.publicInfo,
    privateInfo: privateInfo ?? this.privateInfo,
    labels: labels,
    attachments: attachments,
    weblinks: weblinks,
    visibleFrom: visibleFrom,
    isAnnounced: isAnnounced,
    hasLinkedEvaluation: hasLinkedEvaluation,
    capabilities: capabilities,
    userRoles: userRoles,
    goals: goals ?? this.goals,
    listExtra: listExtra,
    detailExtra: detailExtra,
  );

  /// A new element of [type] with the id [id] in this element's lesson
  /// hour: its period, organisers, classes, course and rooms, as the planner
  /// makes a lesson of an empty lesson hour and the other way round.
  FakePlannedElement inSameHour({
    required String id,
    required String type,
    String? name,
    String publicInfo = '',
    String privateInfo = '',
    List<String> labels = const [],
    List<Map<String, String>> goals = const [],
    Map<String, Object?> listExtra = const {},
  }) => FakePlannedElement(
    id: id,
    type: type,
    from: from,
    to: to,
    name: name,
    listExtra: listExtra,
    platformId: platformId,
    wholeDay: wholeDay,
    organisers: organisers,
    groups: groups,
    users: users,
    courses: courses,
    rooms: rooms,
    publicInfo: publicInfo,
    privateInfo: privateInfo,
    labels: labels,
    goals: goals,
  );

  bool overlaps(DateTime start, DateTime end) =>
      !DateTime.parse(from).isAfter(end) && !DateTime.parse(to).isBefore(start);

  Map<String, Object?> listJson() => _isToDo
      ? _toDoJson(detail: false)
      : {
          'id': id,
          'platformId': platformId,
          'name': ?name,
          if (assignmentType case final type?) 'assignmentType': type.toJson(),
          'period': {
            'dateTimeFrom': from,
            'dateTimeTo': to,
            'wholeDay': wholeDay,
            'deadline': deadline,
          },
          'organisers': {
            'users': [for (final user in organisers) user.toJson()],
            'groups': <Object?>[],
          },
          'participants': {
            'users': [for (final user in users) user.toJson()],
            'groups': [for (final group in groups) group.toJson()],
            'userRoles': userRoles,
            'groupFilters': {
              'filters': <Object?>[],
              'additionalUsers': <Object?>[],
            },
          },
          'plannedElementType': type,
          'isParticipant': false,
          'capabilities': capabilityJson(),
          'onlineSession': null,
          if (_isAssignment) 'resolvedStatus': 'unresolved',
          if (name != null)
            'icon': switch (type) {
              'planned-assignments' => 'flags_red_yellow',
              'planned-meetings' => 'businesspeople2',
              _ => 'document_observation',
            },
          // What dartschool's captures of an own appointment add (#266, #268):
          // the calendars of its organisers, no one else, no repeats.
          if (_isMeeting) ...{
            'privacy': privacy ?? 'standard',
            'calendars': [
              for (final user in organisers)
                {'type': 'user', 'userId': user.id, 'color': 'violet-200'},
            ],
            'extraOrganisers': {
              'users': [for (final user in organisers) user.toJson()],
            },
            'extraParticipants': {'users': <Object?>[]},
            'inviteStatuses': <Object?>[],
            'repeatOptions': null,
            'reservations': <Object?>[],
          },
          'courses': [for (final course in courses) course.toJson()],
          // The text locations first, as the planner answers them (#268).
          'locations': [
            for (final place in places)
              {
                'type': 'text',
                'text': place,
                'platformId': 4069,
                'platformName': 'Springfield Academy',
              },
            for (final room in rooms) room.toJson(),
          ],
          'sort': '${from.replaceAll(RegExp(r'\D'), '').substring(0, 14)}_$id',
          'unconfirmed': false,
          'pinned': false,
          'color': 'aqua-200',
          ...listExtra,
        };

  /// A to-do in the shape of dartschool's captures (#267): the list form
  /// ([detail] false) and the detail, which adds its public info (a to-do
  /// has no other), its weblinks, attachments, reservations and reminders,
  /// and the capability to rename it. A to-do has no participants, courses,
  /// locations, calendars or privacy; its user is its only organiser.
  Map<String, Object?> _toDoJson({required bool detail}) => {
    'id': id,
    'platformId': platformId,
    if (detail) 'linkedPlannedElement': null,
    'name': ?name,
    'icon': 'icon_fill_flag',
    'color': 'tangerine-500',
    if (detail) 'publicInfo': publicInfo,
    'period': {
      'dateTimeFrom': from,
      'dateTimeTo': to,
      'wholeDay': wholeDay,
      'deadline': false,
    },
    'organisers': {
      'users': [for (final user in organisers) user.toJson()],
      'groups': <Object?>[],
    },
    if (detail) ...{
      'attachments': <Object?>[],
      'weblinks': <Object?>[],
      'reservations': <Object?>[],
    },
    'capabilities': {
      ...capabilityJson(),
      if (detail) ...{
        'canUserRename': isOwn,
        'canUserChangeIcon': isOwn,
        'canUserLinkToDo': false,
      } else
        'canUserRestoreFromTrash': false,
      ...capabilities,
    },
    'plannedElementType': type,
    'resolvedStatus': resolved ? 'resolved' : 'unresolved',
    'sort':
        '${from.replaceAll(RegExp(r'\D'), '').substring(0, 14)}_2__'
        '${name ?? ''}',
    'unconfirmed': false,
    'pinned': false,
    if (detail) 'reminders': <Object?>[],
    ...listExtra,
    if (detail) ...detailExtra,
  };

  Map<String, Object?> detailJson() => _isToDo
      ? _toDoJson(detail: true)
      : {
          ...listJson(),
          // An appointment's info follows its public info, and it has no private
          // info (dartschool#266).
          'info': _isMeeting ? publicInfo : privateInfo,
          if (!_isMeeting) 'privateInfo': privateInfo,
          'publicInfo': publicInfo,
          'miniDBItems': <Object?>[],
          'labels': [
            for (final (index, text) in labels.indexed)
              {
                'identifier': '4069_d0000000-0000-4000-8000-00000000000$index',
                'type': 'platform',
                'text': text,
                'color': 'aqua',
                'isVisible': true,
                'id': '4069_d0000000-0000-4000-8000-00000000000$index',
              },
          ],
          // The shape dartschool saw live for yvanvds/dartschool#98: the file
          // name is `fileName`, not `name`.
          'attachments': [
            for (final (index, name) in attachments.indexed)
              {
                'id': 'f0000000-0000-4000-8000-00000000003$index',
                'fileName': name,
                'fileSize': 48213,
                'mimeType': 'application/pdf',
                'visibility': {'option': 'always', 'daysAfterEnd': null},
              },
          ],
          'weblinks': [
            for (final (index, (name, url)) in weblinks.indexed)
              {
                'id': 'e0000000-0000-4000-8000-00000000002$index',
                'name': name,
                'url': url,
                'icon': 'earth',
                'visibility': {'option': 'always', 'daysAfterEnd': null},
              },
          ],
          'courseLinks': <Object?>[],
          'goals': goals,
          'reminders': <Object?>[],
          if (_isAssignment) ...{
            'uploadFolder': null,
            'isAnnounced': isAnnounced ?? false,
            'visibility': {'afterDate': ?visibleFrom},
            'hasLinkedEvaluation': hasLinkedEvaluation,
            'linkedEvaluation': null,
            'dateCreated': visibleFrom ?? from,
          },
          ...detailExtra,
        };
}

/// When pupils see a weblink or an attachment of a lesfiche, as the module
/// writes it (dartschool#129): `{option, daysAfterEnd}`.
Map<String, Object?> _visibilityJson(String option, int? daysAfterEnd) => {
  'option': option,
  'daysAfterEnd': daysAfterEnd,
};

/// A weblink of a lesfiche, in the shape of dartschool's trimmed capture of
/// the detail (`test/lesson_content_write_test.dart` there, #129).
class FakeLesficheWeblink {
  const FakeLesficheWeblink({
    required this.id,
    required this.name,
    required this.url,
    this.icon = 'earth',
    this.option = 'always',
    this.daysAfterEnd,
  });

  final String id;
  final String name;
  final String url;
  final String icon;

  /// When pupils see it: `always`, `never`, `at-start`, `at-end` or
  /// `days-after-end` (with [daysAfterEnd]), or any other text.
  final String option;
  final int? daysAfterEnd;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'url': url,
    'icon': icon,
    'visibility': _visibilityJson(option, daysAfterEnd),
  };
}

/// An attachment of a lesfiche, in the shape of dartschool's trimmed
/// capture of the detail (#129), with the [content] the fake serves at its
/// download path ([fakeLesficheDownloadPath]).
class FakeLesficheAttachment {
  const FakeLesficheAttachment({
    required this.id,
    required this.fileName,
    this.content = const [],
    this.fileSize,
    this.mimeType = 'text/plain',
    this.option = 'always',
    this.daysAfterEnd,
  });

  final String id;
  final String fileName;

  /// What the download gives.
  final List<int> content;

  /// The size the detail gives; the size of [content] by default.
  final int? fileSize;
  final String? mimeType;

  /// When pupils see it, as [FakeLesficheWeblink.option].
  final String option;
  final int? daysAfterEnd;

  Map<String, Object?> toJson() => {
    'id': id,
    'fileName': fileName,
    'fileSize': fileSize ?? content.length,
    'mimeType': mimeType,
    'visibility': _visibilityJson(option, daysAfterEnd),
  };
}

/// A lesfiche of the Lesfiches module (lesson content), which the fake
/// lists at [fakeLesfichesPath], whose detail it serves at
/// [fakeLesficheDetailPath] with its attachments at
/// [fakeLesficheDownloadPath], and which the planner plans into an empty
/// lesson hour.
///
/// The JSON has the shape of dartschool's anonymised capture of the live
/// list (`test/lesson_content_service_test.dart` there, #88): dates without
/// an offset, courses by id only, the school's labels (`platform`) and the
/// user's own (`user`); the detail ([detailJson]) that of its trimmed
/// capture of `GET lessons/{id}` (`test/lesson_content_write_test.dart`,
/// #129): no dates, the private info (also as `info`), and the weblinks and
/// attachments with their visibility.
class FakeLesfiche {
  const FakeLesfiche({
    required this.id,
    required this.name,
    this.type = 'lessons',
    this.icon = 'document_observation',
    this.publicInfo = '',
    this.privateInfo = '',
    this.isVisible = true,
    this.owner = fakePlannerMe,
    this.lastChanged = '2025-09-12 12:24:59',
    this.courses = const [],
    this.labels = const [],
    this.ownLabels = const [],
    this.assignmentType,
    this.weblinks = const [],
    this.attachments = const [],
    this.partnerWeblinks = 0,
    this.goals = const [],
  });

  final String id;
  final String name;

  /// The learning goals it stores (`goals`, dartschool#223), each
  /// `{id, leerplanId, type}` ([fakeGoalRef]); only in the detail.
  final List<Map<String, String>> goals;

  /// The module's name of the kind: `lessons` or `assignments`.
  final String type;
  final String? icon;

  /// HTML, as the module keeps it.
  final String publicInfo;

  /// HTML, as the module keeps it; only in the detail.
  final String privateInfo;
  final bool isVisible;

  /// The whole user id of the owner.
  final String owner;

  /// When it was last changed, as the module writes it: `2025-09-12
  /// 12:24:59`, without an offset.
  final String lastChanged;
  final List<FakePlannerCourse> courses;

  /// The texts of the school's labels, such as `JAAR 6`.
  final List<String> labels;

  /// The texts of the user's own labels.
  final List<String> ownLabels;
  final FakeAssignmentType? assignmentType;
  final List<FakeLesficheWeblink> weblinks;
  final List<FakeLesficheAttachment> attachments;

  /// How many weblinks of publishers it has (made-up ones, without fields:
  /// the server only counts them).
  final int partnerWeblinks;

  /// This lesfiche with the fields given changed, as a write of the module
  /// leaves it (dartschool#129).
  FakeLesfiche withChanges({
    String? name,
    String? icon,
    String? publicInfo,
    String? privateInfo,
    bool? isVisible,
    List<FakePlannerCourse>? courses,
    List<FakeLesficheWeblink>? weblinks,
    List<FakeLesficheAttachment>? attachments,
    List<Map<String, String>>? goals,
    List<String>? labels,
    List<String>? ownLabels,
  }) => FakeLesfiche(
    id: id,
    name: name ?? this.name,
    type: type,
    icon: icon ?? this.icon,
    publicInfo: publicInfo ?? this.publicInfo,
    privateInfo: privateInfo ?? this.privateInfo,
    isVisible: isVisible ?? this.isVisible,
    owner: owner,
    lastChanged: lastChanged,
    courses: courses ?? this.courses,
    labels: labels ?? this.labels,
    ownLabels: ownLabels ?? this.ownLabels,
    assignmentType: assignmentType,
    weblinks: weblinks ?? this.weblinks,
    attachments: attachments ?? this.attachments,
    partnerWeblinks: partnerWeblinks,
    goals: goals ?? this.goals,
  );

  /// The lesfiche as the list gives it; [stateChanged] is its
  /// `dateStateChanged` (when it went to the trash, in the trash's list),
  /// [lastChanged] by default.
  Map<String, Object?> toJson({String? stateChanged}) => {
    'id': id,
    'platformId': 4069,
    if (assignmentType case final type?) 'assignmentType': type.schoolJson(),
    'name': name,
    'icon': ?icon,
    'publicInfo': publicInfo,
    'isVisible': isVisible,
    'owner': owner,
    'dateStateChanged': stateChanged ?? lastChanged,
    'dateLastChanged': lastChanged,
    'courses': [
      for (final course in courses) {'platformId': 4069, 'id': course.id},
    ],
    'labels': [
      for (final text in labels)
        {
          'identifier': fakeSchoolLabelId(text),
          'type': 'platform',
          'text': text,
          'color': 'aqua',
          'isVisible': true,
          'id': fakeSchoolLabelId(text),
          'platformId': 4069,
          'ssId': 4069,
          'locations': ['lesson_content', 'planner'],
        },
      for (final text in ownLabels)
        {
          'identifier': fakeOwnLabelId(text, owner: owner),
          'type': 'user',
          'text': text,
          'color': 'steel',
          'isVisible': true,
          'id': fakeOwnLabelId(text, owner: owner),
          'userId': owner,
        },
    ],
    'weblinks': [for (final weblink in weblinks) weblink.toJson()],
    'partnerWeblinks': [
      for (var i = 0; i < partnerWeblinks; i++) <String, Object?>{},
    ],
    'attachments': [for (final attachment in attachments) attachment.toJson()],
    'deeplinks': <Object?>[],
    'capabilities': {
      'canUserSeeDetails': true,
      'canUserEdit': true,
      'canUserTrash': true,
      'canUserTrashAsAdmin': false,
    },
    'type': type,
  };

  /// The detail of the lesfiche, as `GET lessons/{id}` (or
  /// `assignments/{id}`) gives it: without dates, with the private info
  /// (also as `info`), the goals, the upload folder and the mini-database
  /// items, and the capabilities of the detail.
  Map<String, Object?> detailJson() => {
    for (final MapEntry(:key, :value) in toJson().entries)
      if (key != 'dateStateChanged' && key != 'dateLastChanged') key: value,
    'info': privateInfo,
    'privateInfo': privateInfo,
    'goals': goals,
    'uploadFolder': null,
    'miniDBItems': <Object?>[],
    'capabilities': {
      'canUserSeeUploadFolderInfo': false,
      'canUserCreateUploadFolder': false,
      'canUserSeeDetails': true,
      'canUserEdit': true,
      'canUserTrash': true,
      'canUserTrashAsAdmin': false,
      if (type == 'assignments') 'canUserChangeAssignmentTypeAsAdmin': false,
    },
  };
}

/// A hit of the planner's search, in the shape of dartschool's anonymised
/// captures of `POST quick-search/planner/search`; the lookup of
/// `POST quick-search/planner/start` names a calendar in the same shape
/// (dartschool's `test/planner_calendar_test.dart`).
class FakePlannerHit {
  FakePlannerHit.group(String id, this.name, {String description = ''})
    : json = {
        'identifier': {'id': id, 'type': 'group'},
        'title': [
          {'part': name, 'isHighlighted': false},
        ],
        'description': <Object?>[],
        'graphic': {'type': 'icon', 'value': 'briefcase'},
        'origin': {
          'groupIdentifier': id,
          'name': name,
          'description': description,
        },
      };

  /// A person: [listedAs] is the title of the search list, last name first,
  /// for a pupil with the class (`Janssens Lotte • 6A1`). [deleted] is a
  /// user the planner counts as deleted (`state.deleted.isDeleted`), whom
  /// the search leaves out and the lookup names all the same.
  FakePlannerHit.user(
    FakePlannerUser user, {
    String? listedAs,
    String description = '',
    bool deleted = false,
  }) : name = user.name,
       json = {
         'identifier': {'id': user.id, 'type': 'user'},
         'title': [
           {'part': listedAs ?? user.nameLastFirst, 'isHighlighted': false},
         ],
         'description': <Object?>[],
         'graphic': {'type': 'image', 'value': 'https://example.invalid/48'},
         'state': {
           'deleted': {'isDeleted': deleted, 'deletedLabel': ''},
         },
         'origin': {
           'userIdentifier': user.id,
           'name': user.name,
           'nameReverse': user.nameLastFirst,
           'description': description,
         },
       };

  FakePlannerHit.room(FakePlannerRoom room)
    : name = room.title,
      json = {
        'identifier': {'id': '4069_${room.id}', 'type': 'mini-db-2'},
        'title': [
          {'part': room.title, 'isHighlighted': true},
        ],
        'description': [
          {'part': 'Locatie', 'isHighlighted': false},
        ],
        'graphic': {'type': 'icon', 'value': 'location_ic_action'},
        'origin': {
          'itemId': room.id,
          'name': room.title,
          'breadCrumbs': ['Locatie'],
          'modules': ['location'],
        },
      };

  /// A hit of a kind the library cannot map to a planner (made up in
  /// dartschool's tests too: none was seen live).
  FakePlannerHit.other(String id, String type, this.name)
    : json = {
        'identifier': {'id': id, 'type': type},
        'title': [
          {'part': name, 'isHighlighted': true},
        ],
        'description': <Object?>[],
        'graphic': {'type': 'icon', 'value': type},
        'origin': {'name': name},
      };

  final String name;
  final Map<String, Object?> json;

  /// Whether the planner counts the hit as deleted.
  bool get deleted =>
      ((json['state'] as Map?)?['deleted'] as Map?)?['isDeleted'] == true;
}

/// The planner module of a fake Smartschool: the elements of the calendars
/// of users, classes and rooms, the detail of each element, the search and
/// the lookup, and the workload view of classes with the school's
/// assignment types.
///
/// It serves:
/// - `GET /planner/api/v1/planned-elements/{user|group|location}/{id}` with
///   `from`, `to` and an optional `types`: the elements added to that
///   calendar that overlap the period, of those types. A calendar without
///   elements is answered as an empty one (`[]`) when it was added
///   ([addCalendar]), when the lookup names it, or when it is a room, as
///   the live planner answers a room it does not have; a person or class
///   it does not know otherwise with `500`, as the live planner answers a
///   user or class id it does not have (dartschool#127, in the shape of
///   dartschool's capture). A group that the planner has but its search
///   does not offer, which the live planner answered with an empty list, is
///   one added with [addCalendar] that the lookup does not name;
/// - `GET /planner/api/v1/{plannedElementType}/{platformId}/{id}`: the
///   detail, or the planner's `404` for an element it does not have;
/// - `POST /planner/api/v1/quick-search/planner/search`: the [hits] whose
///   name or title holds the search string, ignoring case, but a deleted
///   user, as the planner leaves those out when it is not asked for them;
/// - `POST /planner/api/v1/quick-search/planner/start` with the calendar
///   ids in `users`, `groups` and `miniDbItems` (a room): the lookup of
///   dartschool#127, in the shape of dartschool's captures
///   (`test/planner_calendar_test.dart` there). Its `selection` names each
///   id the fake knows: the hit of [hits] with that id (a deleted user
///   too), or else the person, class or room of [users], [classes] or
///   [rooms], as the search would show it; the fake's own account as the
///   planner names it, `%quicksearch.me%`. An id it does not know is left
///   out, as the planner leaves out what it does not offer;
/// - `POST /planner/api/v1/workload/planned-elements` with `from` and `to`
///   and the `groups`: the assignments of those classes that overlap the
///   period, once each, in the order they were added (not by date, like
///   the planner's);
/// - `POST /planner/api/v1/workload/schedule` with `from` and `to` and the
///   `groups`: for every day of the period (in the time of this PC), the
///   workload of each class: its [workloadWeights] (0 by default) and its
///   [workloadSettings] ([FakeWorkloadSetting.noLimit] by default);
/// - `GET` [fakeAssignmentTypesPath]: the [assignmentTypes];
/// - `GET` [fakeLesfichesPath]: the [lesfiches], in the order added;
/// - `GET` [fakeLesficheDetailPath] (dartschool#129, `lessons/{id}` or
///   `assignments/{id}`): the detail of the lesfiche of that kind with that
///   id ([FakeLesfiche.detailJson]); `404` with the module's bare problem for
///   an id it does not have of that kind, as live (also a lesson's id asked
///   for as an assignment);
/// - `GET` [fakeLesficheDownloadPath] (dartschool#129): the content of the
///   attachment, as a download ([fakeDownload]) with its file name; `404`
///   for an attachment it does not have (made up);
/// - `GET` [fakeCourseListPath], through [courseListAnswer]: the
///   [courseList].
///
/// The workload calls answer `400` for a class the fake does not know (one
/// of no element or calendar).
///
/// And the writes of dartschool#87, which change what it serves as the live
/// planner did (the request bodies are recorded as sent, for the tests to
/// compare with dartschool's):
/// - `POST /planner/api/v1/planned-placeholders/{platformId}/{id}/replace/planned-lessons/blanco`:
///   fills the empty lesson hour as [fillSlot] does, and answers with the
///   lesson;
/// - `POST /planner/api/v1/planned-placeholders/{platformId}/{id}/replace/planned-lessons`
///   (dartschool#88, its `sourceId` a lesfiche id): fills the empty lesson
///   hour with a lesson named after the lesfiche, with its labels and its
///   public info, as the live planner did (it took the name, the labels and
///   the empty info of the lesfiche tried), and answers with the lesson; a
///   lesfiche it does not have is answered with `400` (made up: the library
///   refuses one before sending); the lesson takes the lesfiche's private
///   info and goals too, as live (dartschool#224, #226);
/// - `POST /planner/api/v1/planned-lessons/replace/planned-lessons/{platformId}/{id}`
///   (dartschool#224): the lesson becomes a new lesson of the lesfiche
///   `sourceId` ([_replaceWithLesfiche]); `POST
///   /planner/api/v1/planned-elements/replace-with-lesson-content` plans
///   the lesfiche into several hours at once ([_planIntoSeveral],
///   [bulkExceptions]);
/// - `POST /planner/api/v1/planned-lessons/{platformId}/{id}/save-in-source-module`
///   (dartschool#225): adds a lesson lesfiche of the lesson
///   ([_saveAsLesfiche]);
/// - `POST /planner/api/v1/{plannedElementType}/{platformId}/{id}/rename`
///   (`newName`), `.../change-public-info` and `.../change-private-info`
///   (`newInfo`), and `.../change-goals` (`goals`, dartschool#226, stored
///   as sent): changes the element, and answers with it;
/// - `POST /planner/api/v1/planned-elements/clear` (`type`, `elementId`,
///   `elementPlatformId`): clears the lesson as [clearLesson] does, and
///   answers with the empty lesson hour;
/// - `POST /planner/api/v1/planned-assignments/blanco` (dartschool#89, with
///   `waitForRefresh=true`): makes the assignment of the body, organised by
///   its organisers, for its classes, of its course and rooms (each one the
///   fake knows), of one of the [assignmentTypes], due at its period's start
///   (`deadline`), with its name, info and icon, visible to pupils from
///   [createdAt] and not announced; adds it to the planners of its classes,
///   organisers and rooms, and answers `201` with it, as the live planner
///   did. A body without an icon is answered with `400`, as live (nothing is
///   made); so is one with something the fake does not know (made up);
/// - `POST /planner/api/v1/{plannedElementType}/{platformId}/{id}/trash`
///   (dartschool#89, no body): moves the element to the planner's [trash],
///   as [trashElement] does, and answers `200` with `[]`, as live; its
///   detail is then `404`;
/// - `POST /planner/api/v1/planned-to-dos/` (dartschool#267): makes an own
///   to-do in the own planner ([_createToDo]); `POST
///   .../planned-to-dos/{platformId}/{id}/resolve` and `.../unresolve` (no
///   body) mark it as done and not done ([_resolve]).
///
/// And the writes of the Lesfiches module of dartschool#129, as dartschool's
/// captures show them (`test/lesson_content_write_test.dart` there), of a
/// lesfiche of [lesfiches] at `lessons/{id}` or `assignments/{id}`:
/// - `POST lessons/` or `assignments/`: the create ([_createLesfiche]);
/// - `POST .../rename` (`newName`; an empty one gets a bare `400`, as live),
///   `.../change-icon` (`newIcon`), `.../change-public-info`
///   (`newPublicInfo`), `.../change-private-info` (`newPrivateInfo`),
///   `.../change-courses` (`newCourses`, each `{platformId, id}`, stored as
///   sent, also a course the course list does not have, as live),
///   `.../change-goals` (`newGoals`, dartschool#223, stored as sent, also a
///   goal no curriculum has, as live), `.../change-labels` (`newLabels`,
///   dartschool#228, each as `LessonContentLabel.toWire` gives it, stored
///   by its text; one without its `userId` or `platformId` gets a bare
///   `500`, as live), `.../mark-as-visible` and `.../mark-as-invisible`:
///   change the lesfiche,
///   and answer `200` with the whole lesfiche;
/// - `POST .../weblinks` (`newName`, `newIcon`, `newUrl`, `newVisibility`;
///   an address without `http(s)://` gets a bare `400`, as live) adds a
///   weblink, and `POST .../weblinks/{id}` changes one: both answer `200`
///   with the weblink only;
/// - `POST .../attachments` (`randomDir`) adds the files of that upload
///   directory, each with the visibility `always` whatever was asked (the
///   module ignores the `visibilityOptions` sent, as live), and answers
///   with the whole lesfiche; `POST .../attachments/{id}/change-visibility`
///   (`newVisibility`) sets the visibility of an attachment, and answers
///   with the whole lesfiche;
/// - `DELETE .../weblinks/{id}` and `.../attachments/{id}` remove it, and
///   answer `204`;
/// - `POST` [fakeLesficheTrashPath] (`lessonContent`, each `{id, type,
///   platformId}`): moves the lesfiches to the module's trash
///   ([trashedLesfiches]), and answers `200` with `{"exceptions":[]}`; one
///   in the trash already gets a bare `500`, as live
///   ([_trashLesfiches]);
/// - `GET` [fakeLesficheTrashedPath]: the lesfiches of [trashedLesfiches],
///   in the shape of the list, each with when it went there
///   ([lesficheTrashDates]) as its `dateStateChanged` (dartschool#227);
/// - `POST` [fakeLesficheRestorePath] (the body of the trash): takes the
///   lesfiches out of the trash ([_restoreLesfiches]);
/// - `POST` [fakeLesficheDuplicatePath] (the body of the trash): copies the
///   lesfiches in the own library ([_duplicateLesfiches]).
///
/// And Smartschool's labels module of dartschool#228 at [fakeLabelsApi]:
/// the school's labels ([schoolLabels]) and the own ones ([ownLabels]), and
/// the create of an own label ([_labelsAnswer]).
///
/// A write of a lesfiche the fake does not have, or of one in
/// [trashedLesfiches] (whose detail is still served, as live), is answered
/// with `404`; so is one of a weblink or an attachment the lesfiche does
/// not have.
///
/// A write of an element the fake does not have is answered with `404`.
/// The fake does not check whose element it changes: the library does that
/// before it sends a write, and the tests check that none is sent for a
/// colleague's.
///
/// Every planner request is recorded in [requests]. [failing] answers a
/// path with another status instead (a write is then not carried out);
/// [lostAnswers] carries the write to a path out, but drops the connection
/// before the answer.
class FakePlanner {
  FakePlanner({FakeUploads? uploads}) : uploads = uploads ?? FakeUploads();

  /// Smartschool's upload step, whose directories the create of a lesfiche
  /// takes its attachments from (`randomDir`).
  final FakeUploads uploads;

  /// The elements of each calendar, by `user/{id}`, `group/{id}` or
  /// `location/{id}`.
  final Map<String, List<FakePlannedElement>> calendars = {};

  /// Every element, by [FakePlannedElement.ref].
  final Map<String, FakePlannedElement> elements = {};

  /// What the search finds (but a deleted user) and the lookup names.
  final List<FakePlannerHit> hits = [];

  /// The classes the fake knows, by id: those of the elements and of the
  /// class calendars.
  final Map<String, FakePlannerGroup> classes = {};

  /// The courses the fake knows, by id: those of the elements added.
  final Map<String, FakePlannerCourse> courses = {};

  /// The rooms the fake knows, by id: those of the elements added.
  final Map<String, FakePlannerRoom> rooms = {};

  /// The people the fake knows, by planner user id: the fake's own account
  /// and the organisers of the elements added.
  final Map<String, FakePlannerUser> users = {
    fakePlannerMe: FakePlannerUser.me,
  };

  /// The elements moved to the planner's trash, in order.
  final List<FakePlannedElement> trash = [];

  /// The lesson cluster of a year plan with the id [clusterId] (in lower
  /// case), as the Lesfiches module has it: its name, its year plan's id
  /// and the names of its lesfiches in order; null when it has none. Set by
  /// [FakeYearPlans], whose clusters a plan of a lesson cluster takes.
  ({String name, String yearPlanId, List<String> lesfiches})? Function(
    String clusterId,
  )?
  lessonClusterOf;

  /// The lesson cluster moments a planned lesson cluster made, by the ref
  /// of the planned cluster: each moment with the empty lesson hour it took
  /// the place of, which its trash gives back.
  final Map<String, List<(FakePlannedElement, FakePlannedElement)>> _moments =
      {};

  /// When the planner makes an assignment, as it writes it: pupils see the
  /// assignment from then. The moment of dartschool's capture of the create
  /// (#89) by default.
  String createdAt = plannerTime(2026, 10, 2, 16, 30);

  /// The school's assignment types.
  final List<FakeAssignmentType> assignmentTypes = [];

  /// The user's lesfiches in the Lesfiches module.
  final List<FakeLesfiche> lesfiches = [];

  /// The school's labels for the Lesfiches module, in the labels module
  /// (dartschool#228): those of the lesfiches of the captures.
  final List<FakeLabel> schoolLabels = [
    const FakeLabel('JAAR 6', color: 'aqua'),
    const FakeLabel('TRIMESTER 1', color: 'yellow'),
    const FakeLabel('TRIMESTER 2', color: 'yellow'),
  ];

  /// The own labels of the fake's account, in the labels module; a create
  /// of one adds it at the end.
  final List<FakeLabel> ownLabels = [const FakeLabel('Lussen')];

  /// The ids of the lesfiches of [lesfiches] that are in the module's trash,
  /// in lower case: the list ([fakeLesfichesPath]) leaves them out, their
  /// detail is still served, and their writes are answered with `404`, as
  /// live (dartschool#129).
  final Set<String> trashedLesfiches = {};

  /// The exceptions the module answers a move of these lesfiches to the
  /// trash with, by lesfiche id in lower case: the move answers `200` with
  /// them in its `exceptions`, keyed by the lesfiche as sent (as the
  /// restore's, seen live), and leaves these lesfiches where they are (not
  /// seen live for a move).
  final Map<String, Map<String, Object?>> lesficheTrashExceptions = {};

  /// Exceptions that a move to the trash or a restore answers in a list,
  /// keyed by no lesfiche (made up, in the shape of dartschool's test of
  /// #235): the write is carried out as without them, and the answer has
  /// this list as its `exceptions` instead. A test sets these or the
  /// exceptions keyed by a lesfiche, not both.
  final List<Map<String, Object?>> lesficheBulkListExceptions = [];

  /// Lesfiches, by id in lower case, whose copy a duplicate makes but
  /// leaves out of its answer, without an exception for them either (made
  /// up: an answer that names a lesfiche neither way, dartschool#235).
  final Set<String> lesficheDuplicateUnanswered = {};

  /// When the lesfiches of [trashedLesfiches] went to the trash, by id in
  /// lower case, as the module writes it; [fakeLesficheTrashDate] for one
  /// not in it.
  final Map<String, String> lesficheTrashDates = {};

  /// The exceptions the module answers a restore of these lesfiches with,
  /// by lesfiche id in lower case: the restore answers `200` with them in
  /// its `exceptions`, keyed as sent, and leaves these lesfiches in the
  /// trash (made up; the module's own for a lesfiche not in the trash is a
  /// `404`, which the fake gives too).
  final Map<String, Map<String, Object?>> lesficheRestoreExceptions = {};

  /// The school's course list: [fakeSchoolCourses] by default, every course
  /// of the captures, as the live list holds all the school's courses
  /// (dartschool#101). The session check reads the platform id from its
  /// first course, so a test leaves that one in place.
  final List<FakePlannerCourse> courseList = [...fakeSchoolCourses];

  /// The workload setting of a class, by class id; the others have
  /// [FakeWorkloadSetting.noLimit].
  final Map<String, FakeWorkloadSetting> workloadSettings = {};

  /// The planner's workload figure (`weight`) of a class on a day, by class
  /// id and day (`2026-10-05`); 0 when not set.
  final Map<(String, String), num> workloadWeights = {};

  /// The planner requests, in order.
  final List<
    ({String method, String path, Map<String, String> query, Object? data})
  >
  requests = [];

  /// Paths answered with this status (and an answer the planner might give)
  /// instead.
  final Map<String, int> failing = {};

  /// Exceptions the plan of a lesfiche into several hours
  /// (`planned-elements/replace-with-lesson-content`) gives instead of
  /// planning a target, by its ref (`planned-placeholders/4069/<id>`), as
  /// the planner gives them (made up: none was seen live).
  final Map<String, Object?> bulkExceptions = {};

  /// Paths of writes that are carried out, after which the connection drops
  /// before the answer arrives.
  final Set<String> lostAnswers = {};

  /// Called with every planner request once it is recorded, before it is
  /// answered: a test changes what the planner serves there, as a change
  /// in Smartschool itself between two requests of a tool.
  void Function(String method, String path)? beforeAnswer;

  /// How many elements the writes made, for their ids.
  int _made = 0;

  /// How many lesfiches the creates made, for their ids
  /// ([fakeNewLesficheId]).
  int _madeLesfiches = 0;

  /// How many weblinks and attachments the creates made, for their ids.
  int _madeParts = 0;

  /// The planner and Lesfiches requests that change something, as `POST
  /// path` or `DELETE path`, in order.
  List<String> get writes => [
    for (final request in requests)
      if ((request.method == 'POST' || request.method == 'DELETE') &&
          _isWrite(request.path))
        '${request.method} ${request.path}',
  ];

  static bool _isWrite(String path) =>
      !path.startsWith('$_api/quick-search/') &&
      !path.startsWith('$_api/workload/') &&
      // The list of the planned lesson clusters only reads (#196).
      path != '$_api/planned-lesson-clusters/list';

  /// Fills the empty lesson hour [ref] (`planned-placeholders/4069/<id>`)
  /// with a lesson named [name], as the planner does: the hour is gone under
  /// its id, and a lesson with a new id takes its place, in its period, with
  /// its organisers, classes, course and rooms, in every calendar it was
  /// in. Returns the lesson, or null when the fake has no such hour.
  FakePlannedElement? fillSlot(
    String ref, {
    required String name,
    String publicInfo = '',
    String privateInfo = '',
    List<String> labels = const [],
    List<Map<String, String>> goals = const [],
  }) {
    final slot = elements[ref];
    if (slot == null || slot.type != 'planned-placeholders') return null;
    final lesson = slot.inSameHour(
      id: _newId('4000'),
      type: 'planned-lessons',
      name: name,
      publicInfo: publicInfo,
      privateInfo: privateInfo,
      labels: labels,
      goals: goals,
    );
    _replace(slot, lesson);
    return lesson;
  }

  /// Clears the lesson [ref] (`planned-lessons/4069/<id>`), as the planner
  /// does: the lesson is gone, and an empty lesson hour with a new id takes
  /// its place. Returns the hour, or null when the fake has no such lesson.
  FakePlannedElement? clearLesson(String ref) {
    final lesson = elements[ref];
    if (lesson == null || lesson.type != 'planned-lessons') return null;
    final slot = lesson.inSameHour(
      id: _newId('5000'),
      type: 'planned-placeholders',
    );
    _replace(lesson, slot);
    return slot;
  }

  /// Moves the element [ref] (`planned-assignments/4069/<id>`) to the
  /// planner's [trash], as the planner does: it is gone from every planner,
  /// and its detail is `404`. Returns the element, or null when the fake has
  /// no such element.
  FakePlannedElement? trashElement(String ref) {
    final element = elements.remove(ref);
    if (element == null) return null;
    for (final listed in calendars.values) {
      listed.remove(element);
    }
    trash.add(element);
    return element;
  }

  /// A new element id, with [version] as its third part (`4000` for a
  /// lesson or an assignment, `5000` for an empty lesson hour, as in the
  /// captures).
  String _newId(String version) =>
      'e0000000-0000-$version-9000-${(++_made).toString().padLeft(12, '0')}';

  /// Puts [replacement] in the place of [element]: in [elements] and in
  /// every calendar.
  void _replace(FakePlannedElement element, FakePlannedElement replacement) {
    elements.remove(element.ref);
    elements[replacement.ref] = replacement;
    for (final listed in calendars.values) {
      final index = listed.indexOf(element);
      if (index >= 0) listed[index] = replacement;
    }
  }

  /// Adds [element] to each of [calendars] (such as `group/4069_2001`), and
  /// makes its detail readable.
  void add(FakePlannedElement element, {required List<String> calendars}) {
    elements[element.ref] = element;
    for (final group in element.groups) {
      classes.putIfAbsent(group.id, () => group);
    }
    for (final course in element.courses) {
      courses.putIfAbsent(course.id, () => course);
    }
    for (final room in element.rooms) {
      rooms.putIfAbsent(room.id, () => room);
    }
    for (final user in element.organisers) {
      users.putIfAbsent(user.id, () => user);
    }
    for (final calendar in calendars) {
      this.calendars.putIfAbsent(calendar, () => []).add(element);
    }
  }

  /// Makes [calendar] known, without elements.
  void addCalendar(String calendar) =>
      calendars.putIfAbsent(calendar, () => []);

  /// Makes class [group] and its calendar known, without elements.
  void addClass(FakePlannerGroup group) {
    classes.putIfAbsent(group.id, () => group);
    addCalendar('group/${group.id}');
  }

  /// The `from`, `to` and `types` of the calendar requests, in order.
  List<Map<String, String>> get calendarQueries => [
    for (final request in requests)
      if (request.path.startsWith('$_api/planned-elements/')) request.query,
  ];

  /// The answer to [options], or null for a request that is not the
  /// planner's or the Lesfiches module's. A download stops sending when
  /// [cancelled] completes.
  ResponseBody? respond(RequestOptions options, {Future<void>? cancelled}) {
    final path = options.uri.path;
    final lesficheRoute = _lesficheRoute(path);
    if (!path.startsWith('$_api/') &&
        path != fakeAssignmentTypesPath &&
        path != fakeLesfichesPath &&
        path != fakeLesficheTrashPath &&
        path != fakeLesficheTrashedPath &&
        path != fakeLesficheRestorePath &&
        path != fakeLesficheDuplicatePath &&
        !path.startsWith('$fakeLabelsApi/') &&
        lesficheRoute == null) {
      return null;
    }
    requests.add((
      method: options.method,
      path: path,
      query: options.uri.queryParameters,
      data: options.data,
    ));
    beforeAnswer?.call(options.method, path);
    if (failing[path] case final status?) {
      return _json(
        '{"status":$status,"title":"Error","detail":"","type":""}',
        status: status,
      );
    }
    if (path == fakeAssignmentTypesPath) {
      if (options.method != 'GET') return null;
      return _json(
        jsonEncode([for (final type in assignmentTypes) type.schoolJson()]),
      );
    }
    if (path == fakeLesfichesPath) {
      if (options.method != 'GET') return null;
      return _json(
        jsonEncode([
          for (final lesfiche in lesfiches)
            if (!trashedLesfiches.contains(lesfiche.id.toLowerCase()))
              lesfiche.toJson(),
        ]),
      );
    }
    if (path.startsWith('$fakeLabelsApi/')) {
      final answer = _labelsAnswer(options.method, path, options.data);
      if (answer != null &&
          options.method == 'POST' &&
          lostAnswers.contains(path)) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'Connection reset by peer',
        );
      }
      return answer;
    }
    if (path == fakeLesficheTrashedPath) {
      if (options.method != 'GET') return null;
      return _json(
        jsonEncode([
          for (final lesfiche in lesfiches)
            if (trashedLesfiches.contains(lesfiche.id.toLowerCase()))
              lesfiche.toJson(
                stateChanged:
                    lesficheTrashDates[lesfiche.id.toLowerCase()] ??
                    fakeLesficheTrashDate,
              ),
        ]),
      );
    }
    if (path == fakeLesficheTrashPath ||
        path == fakeLesficheRestorePath ||
        path == fakeLesficheDuplicatePath) {
      if (options.method != 'POST') return null;
      final answer = switch (path) {
        fakeLesficheTrashPath => _trashLesfiches(options.data),
        fakeLesficheRestorePath => _restoreLesfiches(options.data),
        _ => _duplicateLesfiches(options.data),
      };
      if (lostAnswers.contains(path)) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'Connection reset by peer',
        );
      }
      return answer;
    }
    if (lesficheRoute != null) {
      if (options.method == 'GET') {
        return _lesficheAnswer(lesficheRoute, cancelled);
      }
      final answer = switch (lesficheRoute) {
        [final type, ''] when options.method == 'POST' => _createLesfiche(
          type,
          options.data,
        ),
        [_, _, _, ...] => _lesficheWrite(
          options.method,
          lesficheRoute,
          options.data,
        ),
        _ => null,
      };
      if (answer != null && lostAnswers.contains(path)) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'Connection reset by peer',
        );
      }
      return answer;
    }
    final route = path.substring(_api.length + 1).split('/');
    if (options.method == 'POST') {
      final answer = switch (route) {
        ['quick-search', 'planner', 'search'] => _search(options.data),
        ['quick-search', 'planner', 'start'] => _lookup(options.data),
        ['workload', 'planned-elements'] => _workloadAssignments(
          options.uri.queryParameters,
          options.data,
        ),
        ['workload', 'schedule'] => _workloadSchedule(
          options.uri.queryParameters,
          options.data,
        ),
        [
          'planned-placeholders',
          final platform,
          final id,
          'replace',
          'planned-lessons',
          'blanco',
        ] =>
          _fill(
            'planned-placeholders/$platform/${Uri.decodeComponent(id)}',
            options.data,
          ),
        [
          'planned-placeholders',
          final platform,
          final id,
          'replace',
          'planned-lessons',
        ] =>
          _fillWithLesfiche(
            'planned-placeholders/$platform/${Uri.decodeComponent(id)}',
            options.data,
          ),
        ['planned-elements', 'clear'] => _clear(options.data),
        ['planned-elements', 'replace-with-lesson-content'] => _planIntoSeveral(
          options.data,
        ),
        [
          'planned-lessons',
          'replace',
          'planned-lessons',
          final platform,
          final id,
        ] =>
          _replaceWithLesfiche(
            'planned-lessons/$platform/${Uri.decodeComponent(id)}',
            options.data,
          ),
        [
          'planned-lessons',
          final platform,
          final id,
          'save-in-source-module',
        ] =>
          _saveAsLesfiche(
            'planned-lessons/$platform/${Uri.decodeComponent(id)}',
            options.data,
          ),
        ['planned-assignments', 'blanco'] => _createAssignment(options.data),
        ['planned-lesson-clusters', ''] => _planCluster(options.data),
        ['planned-meetings', ''] => _createMeeting(options.data),
        ['planned-to-dos', ''] => _createToDo(options.data),
        [
          final type,
          final platform,
          final id,
          final action && ('resolve' || 'unresolve'),
        ] =>
          _resolve(
            '$type/$platform/${Uri.decodeComponent(id)}',
            action,
            options.data,
          ),
        [final type, final platform, final id, 'reschedule'] => _reschedule(
          '$type/$platform/${Uri.decodeComponent(id)}',
          options.data,
        ),
        [final type, final platform, final id, 'change-locations'] =>
          _changeLocations(
            '$type/$platform/${Uri.decodeComponent(id)}',
            options.data,
          ),
        ['planned-lesson-clusters', 'list'] => _listClusters(options.data),
        [final type, final platform, final id, 'trash'] => _trash(
          '$type/$platform/${Uri.decodeComponent(id)}',
        ),
        [
          final type,
          final platform,
          final id,
          final action &&
              ('rename' ||
                  'change-public-info' ||
                  'change-private-info' ||
                  'change-goals'),
        ] =>
          _edit(
            '$type/$platform/${Uri.decodeComponent(id)}',
            action,
            options.data,
          ),
        _ => null,
      };
      if (answer != null && lostAnswers.contains(path)) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'Connection reset by peer',
        );
      }
      return answer;
    }
    if (options.method != 'GET') return null;
    if (route case ['planned-elements', final kind, final id]) {
      return _calendar(
        '$kind/${Uri.decodeComponent(id)}',
        options.uri.queryParameters,
      );
    }
    if (route case [final type, final platform, final id]) {
      final element = elements['$type/$platform/${Uri.decodeComponent(id)}'];
      if (element == null) {
        return _json(
          '{"status":404,"title":"Not Found","detail":"","type":""}',
          status: 404,
        );
      }
      return _json(jsonEncode(element.detailJson()));
    }
    return null;
  }

  ResponseBody _notFound() => _json(
    '{"status":404,"title":"Not Found","detail":"","type":""}',
    status: 404,
  );

  /// The parts of [path] after the Lesfiches module's API when it is the
  /// detail of a lesfiche, the download of an attachment
  /// (`lessons/{id}`, `assignments/{id}/attachments/{id}/download`), the
  /// create of a lesfiche (`lessons/`, as `['lessons', '']`) or a write of
  /// one (`lessons/{id}/rename`, `lessons/{id}/weblinks/{id}`, ...), each
  /// decoded; null for any other path.
  static List<String>? _lesficheRoute(String path) {
    if (!path.startsWith('$_lessonContentApi/')) return null;
    final route = [
      for (final part
          in path.substring(_lessonContentApi.length + 1).split('/'))
        Uri.decodeComponent(part),
    ];
    return switch (route) {
      ['lessons' || 'assignments', _, ...] => route,
      _ => null,
    };
  }

  /// The lesfiche of the kind [type] (`lessons`, `assignments`) with [id],
  /// or null when the fake has none.
  FakeLesfiche? _lesficheOf(String type, String id) => lesfiches
      .where(
        (lesfiche) =>
            lesfiche.type == type &&
            lesfiche.id.toLowerCase() == id.toLowerCase(),
      )
      .firstOrNull;

  /// The answer to a GET of a lesfiche's detail or of the download of an
  /// attachment ([route], from [_lesficheRoute]).
  ResponseBody? _lesficheAnswer(List<String> route, Future<void>? cancelled) {
    final isDownload =
        route.length == 5 &&
        route[2] == 'attachments' &&
        route[4] == 'download';
    if (route.length != 2 && !isDownload) return null;
    final lesfiche = _lesficheOf(route[0], route[1]);
    if (lesfiche == null) return _notFound();
    if (route.length == 2) return _json(jsonEncode(lesfiche.detailJson()));
    final attachment = lesfiche.attachments
        .where(
          (attachment) => attachment.id.toLowerCase() == route[3].toLowerCase(),
        )
        .firstOrNull;
    if (attachment == null) return _notFound();
    return fakeDownload(
      Uint8List.fromList(attachment.content),
      name: attachment.fileName,
      cancelled: cancelled,
    );
  }

  /// Makes a lesfiche of the kind [type] (`lessons`, `assignments`) from
  /// the create's body [data], as the module does (dartschool#129): a body
  /// without every field the web client sends (the module answers a body
  /// with only a name so), or an assignment without a type of the school's,
  /// gets a bare `400`; a course is stored as sent, also one the course list
  /// does not have; the attachments are the files of the upload directory
  /// `randomDir`, each with the visibility `visibilityOptions` gives its
  /// name. Answers `201` with `{"id"}` only, and adds the lesfiche to
  /// [lesfiches] at the end, with the id [fakeNewLesficheId].
  ResponseBody _createLesfiche(String type, Object? data) {
    final body = data is Map ? data : const <Object?, Object?>{};
    const lists = [
      'courses',
      'goals',
      'labels',
      'weblinks',
      'partnerWeblinks',
      'miniDBItems',
      'deeplinks',
    ];
    final name = body['name'];
    final icon = body['icon'];
    final publicInfo = body['publicInfo'];
    final privateInfo = body['privateInfo'];
    final visibilityOptions = body['visibilityOptions'];
    final randomDir = body['randomDir'];
    if (name is! String ||
        name.isEmpty ||
        icon is! String ||
        icon.isEmpty ||
        publicInfo is! String ||
        privateInfo is! String ||
        lists.any((key) => body[key] is! List) ||
        !body.containsKey('randomDir') ||
        !body.containsKey('previousLessonContent') ||
        visibilityOptions is! Map ||
        (type == 'assignments') != body.containsKey('assignmentType')) {
      return _badRequest();
    }
    if (!_labelsComplete(body['labels'] as List)) return _serverError();
    FakeAssignmentType? assignmentType;
    if (type == 'assignments') {
      final typeId = '${body['assignmentType']}'.toLowerCase();
      assignmentType = assignmentTypes
          .where((known) => known.id.toLowerCase() == typeId)
          .firstOrNull;
      if (assignmentType == null) return _badRequest();
    }
    Map<Object?, Object?>? visibilityOf(String fileName) =>
        visibilityOptions[fileName] as Map<Object?, Object?>?;
    final files = randomDir == null
        ? const <FakeUploadedFile>[]
        : uploads.directories[randomDir] ?? const <FakeUploadedFile>[];
    final lesfiche = FakeLesfiche(
      id: fakeNewLesficheId(++_madeLesfiches),
      name: name,
      type: type,
      icon: icon,
      publicInfo: publicInfo,
      privateInfo: privateInfo,
      lastChanged: '2026-10-05 19:12:37',
      courses: [
        for (final course in (body['courses'] as List).cast<Map>())
          courseList.where((known) => known.id == course['id']).firstOrNull ??
              FakePlannerCourse('${course['id']}', ''),
      ],
      assignmentType: assignmentType,
      goals: _storedGoals(body['goals']),
      labels: _storedLabels(body['labels'], 'platform'),
      ownLabels: _storedLabels(body['labels'], 'user'),
      weblinks: [
        for (final weblink in (body['weblinks'] as List).cast<Map>())
          FakeLesficheWeblink(
            id: _newPartId('e'),
            name: weblink['name'] as String,
            url: weblink['url'] as String,
            icon: weblink['icon'] as String,
            option: (weblink['visibility'] as Map)['option'] as String,
            daysAfterEnd:
                (weblink['visibility'] as Map)['daysAfterEnd'] as int?,
          ),
      ],
      attachments: [
        for (final file in files)
          FakeLesficheAttachment(
            id: _newPartId('f'),
            fileName: file.name,
            fileSize: file.size,
            mimeType: file.name.endsWith('.txt')
                ? 'text/plain'
                : 'application/octet-stream',
            option: visibilityOf(file.name)?['option'] as String? ?? 'always',
            daysAfterEnd: visibilityOf(file.name)?['daysAfterEnd'] as int?,
          ),
      ],
    );
    lesfiches.add(lesfiche);
    return _json(jsonEncode({'id': lesfiche.id}), status: 201);
  }

  /// The labels module (dartschool#228): `GET` [fakeSchoolLabelsPath]
  /// ([schoolLabels]) and [fakeOwnLabelsPath] ([ownLabels]); `POST`
  /// [fakeOwnLabelsPath] (`{text, color, isVisible}`) makes an own label and
  /// answers `201` with it, as live. A text one of the own labels has
  /// (ignoring case) gets `400` with `languageCode` `name.already.used`, one
  /// of more than 50 characters a bare `400` (both seen live). The module
  /// answers `GET platform-labels` with its web app (seen live); the fake
  /// answers what it does not know with `404`.
  ResponseBody? _labelsAnswer(String method, String path, Object? data) {
    if (method == 'GET' && path == fakeSchoolLabelsPath) {
      return _json(
        jsonEncode([for (final label in schoolLabels) label.schoolJson()]),
      );
    }
    if (path == fakeOwnLabelsPath) {
      if (method == 'GET') {
        return _json(
          jsonEncode([for (final label in ownLabels) label.ownJson()]),
        );
      }
      if (method != 'POST') return null;
      final body = data is Map ? data : const <Object?, Object?>{};
      final text = body['text'];
      final color = body['color'];
      if (text is! String || text.trim().isEmpty || color is! String) {
        return _badRequest();
      }
      if (text.length > 50) return _badRequest();
      if (ownLabels.any(
        (label) => label.text.toLowerCase() == text.toLowerCase(),
      )) {
        return _json(
          jsonEncode({
            'status': 400,
            'title': 'Bad Request',
            'languageCode': 'name.already.used',
          }),
          status: 400,
        );
      }
      final label = FakeLabel(text, color: color);
      ownLabels.add(label);
      return _json(jsonEncode(label.ownJson()), status: 201);
    }
    return _notFound();
  }

  /// The texts of the labels of the kind [type] (`platform`, `user`) in a
  /// label write's body [labels] (each as `LessonContentLabel.toWire` gives
  /// it), as the module stores them.
  static List<String> _storedLabels(Object? labels, String type) => [
    for (final label in (labels as List).cast<Map>())
      if (label['type'] == type) label['text'] as String,
  ];

  /// Whether every label of a label write's body [labels] has what the
  /// module needs: the module answers an own label without its `userId`,
  /// and a school label without its `platformId`, with a bare `500` (seen
  /// live, dartschool#228).
  static bool _labelsComplete(List<Object?> labels) => labels.every(
    (label) =>
        label is Map &&
        label['id'] is String &&
        label['text'] is String &&
        switch (label['type']) {
          'platform' => label['platformId'] != null,
          'user' => label['userId'] is String,
          _ => false,
        },
  );

  /// The goals of a goal write's body [goals] (each `{id, goalId,
  /// leerplanId, type}`) as the module and the planner store them: `{id,
  /// leerplanId, type}`, any id, also one no curriculum has (as live).
  static List<Map<String, String>> _storedGoals(Object? goals) => [
    for (final goal in (goals as List).cast<Map>())
      fakeGoalRef(
        goal['id'] as String,
        goal['leerplanId'] as String,
        goal['type'] as String,
      ),
  ];

  /// A new id for a weblink or an attachment, with [prefix] `e` for a
  /// weblink and `f` for an attachment: the creates and the writes of
  /// lesfiches count them together.
  String _newPartId(String prefix) =>
      '${prefix}1000000-0000-4000-9000-${'${++_madeParts}'.padLeft(12, '0')}';

  /// Carries out the write [route] of a lesfiche (`[type, id, ...]`, from
  /// [_lesficheRoute]) with [method] and the body [data], as the module does
  /// (see the class doc); null for a write the module does not have.
  ResponseBody? _lesficheWrite(
    String method,
    List<String> route,
    Object? data,
  ) {
    final [type, id, ...rest] = route;
    final index = lesfiches.indexWhere(
      (lesfiche) =>
          lesfiche.type == type &&
          lesfiche.id.toLowerCase() == id.toLowerCase(),
    );
    if (index < 0 || trashedLesfiches.contains(id.toLowerCase())) {
      return _notFound();
    }
    final lesfiche = lesfiches[index];
    final body = data is Map ? data : const <Object?, Object?>{};
    String? text(String key) => switch (body[key]) {
      final String text => text,
      _ => null,
    };
    ResponseBody changed(FakeLesfiche changed) {
      lesfiches[index] = changed;
      return _json(jsonEncode(changed.detailJson()));
    }

    int indexOf(List<String> ids, String wanted) =>
        ids.indexWhere((id) => id.toLowerCase() == wanted.toLowerCase());
    final weblinkIds = [for (final weblink in lesfiche.weblinks) weblink.id];
    final attachmentIds = [
      for (final attachment in lesfiche.attachments) attachment.id,
    ];

    switch ((method, rest)) {
      case ('POST', ['rename']):
        final name = text('newName');
        if (name == null || name.trim().isEmpty) return _badRequest();
        return changed(lesfiche.withChanges(name: name));
      case ('POST', ['change-icon']):
        final icon = text('newIcon');
        if (icon == null || icon.isEmpty) return _badRequest();
        return changed(lesfiche.withChanges(icon: icon));
      case ('POST', ['change-public-info']):
        final info = text('newPublicInfo');
        if (info == null) return _badRequest();
        return changed(lesfiche.withChanges(publicInfo: info));
      case ('POST', ['change-private-info']):
        final info = text('newPrivateInfo');
        if (info == null) return _badRequest();
        return changed(lesfiche.withChanges(privateInfo: info));
      case ('POST', ['change-goals']):
        final goals = body['newGoals'];
        if (goals is! List) return _badRequest();
        return changed(lesfiche.withChanges(goals: _storedGoals(goals)));
      case ('POST', ['change-labels']):
        final labels = body['newLabels'];
        if (labels is! List) return _badRequest();
        if (!_labelsComplete(labels)) return _serverError();
        return changed(
          lesfiche.withChanges(
            labels: _storedLabels(labels, 'platform'),
            ownLabels: _storedLabels(labels, 'user'),
          ),
        );
      case ('POST', ['change-courses']):
        final courses = body['newCourses'];
        if (courses is! List) return _badRequest();
        return changed(
          lesfiche.withChanges(
            courses: [
              for (final course in courses.cast<Map>())
                courseList
                        .where((known) => known.id == course['id'])
                        .firstOrNull ??
                    FakePlannerCourse('${course['id']}', ''),
            ],
          ),
        );
      case (
        'POST',
        [final action && ('mark-as-visible' || 'mark-as-invisible')],
      ):
        return changed(
          lesfiche.withChanges(isVisible: action == 'mark-as-visible'),
        );
      case ('POST', ['weblinks']):
        final weblink = _weblinkOf(body, _newPartId('e'));
        if (weblink == null) return _badRequest();
        lesfiches[index] = lesfiche.withChanges(
          weblinks: [...lesfiche.weblinks, weblink],
        );
        return _json(jsonEncode(weblink.toJson()));
      case ('POST', ['weblinks', final weblinkId]):
        final at = indexOf(weblinkIds, weblinkId);
        if (at < 0) return _notFound();
        final weblink = _weblinkOf(body, weblinkIds[at]);
        if (weblink == null) return _badRequest();
        lesfiches[index] = lesfiche.withChanges(
          weblinks: [...lesfiche.weblinks]..[at] = weblink,
        );
        return _json(jsonEncode(weblink.toJson()));
      case ('DELETE', ['weblinks', final weblinkId]):
        final at = indexOf(weblinkIds, weblinkId);
        if (at < 0) return _notFound();
        lesfiches[index] = lesfiche.withChanges(
          weblinks: [...lesfiche.weblinks]..removeAt(at),
        );
        return ResponseBody.fromString('', 204);
      case ('POST', ['attachments']):
        final files = uploads.directories[body['randomDir']];
        if (files == null) return _badRequest();
        return changed(
          lesfiche.withChanges(
            attachments: [
              ...lesfiche.attachments,
              for (final file in files)
                FakeLesficheAttachment(
                  id: _newPartId('f'),
                  fileName: file.name,
                  fileSize: file.size,
                  mimeType: file.name.endsWith('.txt')
                      ? 'text/plain'
                      : 'application/octet-stream',
                ),
            ],
          ),
        );
      case ('POST', ['attachments', final attachmentId, 'change-visibility']):
        final at = indexOf(attachmentIds, attachmentId);
        if (at < 0) return _notFound();
        final visibility = body['newVisibility'];
        if (visibility is! Map || visibility['option'] is! String) {
          return _badRequest();
        }
        final old = lesfiche.attachments[at];
        return changed(
          lesfiche.withChanges(
            attachments: [...lesfiche.attachments]
              ..[at] = FakeLesficheAttachment(
                id: old.id,
                fileName: old.fileName,
                content: old.content,
                fileSize: old.fileSize,
                mimeType: old.mimeType,
                option: visibility['option'] as String,
                daysAfterEnd: visibility['daysAfterEnd'] as int?,
              ),
          ),
        );
      case ('DELETE', ['attachments', final attachmentId]):
        final at = indexOf(attachmentIds, attachmentId);
        if (at < 0) return _notFound();
        lesfiches[index] = lesfiche.withChanges(
          attachments: [...lesfiche.attachments]..removeAt(at),
        );
        return ResponseBody.fromString('', 204);
    }
    return null;
  }

  /// Moves the lesfiches of the body [data] of a move to the trash
  /// (`lessonContent`, each `{id, type, platformId}`, as the web client
  /// sends it) to the module's trash ([trashedLesfiches]), as the module
  /// does (dartschool#129), and answers `200` with `{"exceptions":[]}`.
  ///
  /// A lesfiche that is in the trash already gets a bare `500`, as live,
  /// and so does one the fake does not have of that kind (made up); then
  /// none is moved. A lesfiche of [lesficheTrashExceptions] stays where it
  /// is, and the answer has its exception in `exceptions`, keyed by the
  /// lesfiche as sent; the others are moved. With
  /// [lesficheBulkListExceptions], those are the answer's `exceptions`. A
  /// body without the list, or with an item without its id, kind or
  /// platform, gets a bare `400` (made up).
  ResponseBody _trashLesfiches(Object? data) {
    final items = _bulkItems(data);
    if (items == null) return _badRequest();
    if (items.any(
      (item) =>
          trashedLesfiches.contains(item.id.toLowerCase()) ||
          _lesficheOf(item.type, item.id) == null,
    )) {
      return _json(
        '{"status":500,"title":"Internal Server Error","detail":"",'
        '"type":""}',
        status: 500,
      );
    }
    final exceptions = <String, Object?>{};
    for (final item in items) {
      if (lesficheTrashExceptions[item.id.toLowerCase()] case final error?) {
        exceptions[item.key] = error;
      } else {
        trashedLesfiches.add(item.id.toLowerCase());
      }
    }
    return _bulkExceptionsAnswer(exceptions);
  }

  /// The answer `200` of a move to the trash or a restore with the
  /// [exceptions] keyed by a lesfiche, or [lesficheBulkListExceptions] when
  /// there are any.
  ResponseBody _bulkExceptionsAnswer(Map<String, Object?> exceptions) => _json(
    jsonEncode({
      'exceptions': lesficheBulkListExceptions.isNotEmpty
          ? lesficheBulkListExceptions
          : exceptions.isEmpty
          ? <Object?>[]
          : exceptions,
    }),
  );

  /// The lesfiches the body [data] of a bulk write names (`lessonContent`,
  /// each `{id, type, platformId}`, as the web client sends it), each with
  /// the key the module gives it in its answer; null for a body without
  /// the list, or with an item without its id, kind or platform.
  List<({String id, String type, String key})>? _bulkItems(Object? data) {
    final list = data is Map ? data['lessonContent'] : null;
    if (list is! List ||
        list.isEmpty ||
        list.any(
          (item) =>
              item is! Map ||
              item['id'] is! String ||
              item['type'] is! String ||
              item['platformId'] is! int,
        )) {
      return null;
    }
    return [
      for (final item in list.cast<Map<Object?, Object?>>())
        (
          id: item['id']! as String,
          type: item['type']! as String,
          key: jsonEncode({
            'id': item['id'],
            'type': item['type'],
            'platformId': item['platformId'],
          }),
        ),
    ];
  }

  /// Takes the lesfiches of the body [data] of a restore (the body of the
  /// trash) out of the module's trash ([trashedLesfiches]), as the module
  /// does (dartschool#227), and answers `200` with `{"exceptions":[]}`.
  ///
  /// A lesfiche that is not in the trash (also one the fake does not have)
  /// gets an exception with the status `404`, keyed by the lesfiche as
  /// sent, as live; so does one of [lesficheRestoreExceptions], with its
  /// exception, and it stays in the trash; the others are restored. With
  /// [lesficheBulkListExceptions], those are the answer's `exceptions`. A
  /// body without the list gets a bare `400` (made up).
  ResponseBody _restoreLesfiches(Object? data) {
    final items = _bulkItems(data);
    if (items == null) return _badRequest();
    final exceptions = <String, Object?>{};
    for (final item in items) {
      final id = item.id.toLowerCase();
      if (_lesficheOf(item.type, item.id) == null ||
          !trashedLesfiches.contains(id)) {
        exceptions[item.key] = {
          'status': 404,
          'title': 'Not Found',
          'detail': '',
          'type': '',
        };
      } else if (lesficheRestoreExceptions[id] case final error?) {
        exceptions[item.key] = error;
      } else {
        trashedLesfiches.remove(id);
        lesficheTrashDates.remove(id);
      }
    }
    return _bulkExceptionsAnswer(exceptions);
  }

  /// Copies the lesfiches of the body [data] of a duplicate (the body of
  /// the trash) in the own library, as the module does (dartschool#227):
  /// each copy is added to [lesfiches] at the end, with the id
  /// [fakeNewLesficheId], the name with " - kopie" behind it, and the icon,
  /// info, visibility, courses, labels, goals, attachments and weblinks
  /// (each weblink with a new id) of the lesfiche. Answers `200` with
  /// `{"lessonContent": {...}, "exceptions": ...}`, both keyed by the
  /// lesfiche as sent, each copy as its detail.
  ///
  /// A lesfiche in the trash (also one the fake does not have, made up)
  /// gets an exception with the status `403` and no copy, as live. One of
  /// [lesficheDuplicateUnanswered] is copied, but the answer names neither
  /// its copy nor an exception. A body without the list gets a bare `400`
  /// (made up).
  ResponseBody _duplicateLesfiches(Object? data) {
    final items = _bulkItems(data);
    if (items == null) return _badRequest();
    final copies = <String, Object?>{};
    final exceptions = <String, Object?>{};
    for (final item in items) {
      final lesfiche = _lesficheOf(item.type, item.id);
      if (lesfiche == null ||
          trashedLesfiches.contains(item.id.toLowerCase())) {
        exceptions[item.key] = {
          'status': 403,
          'title': 'Forbidden',
          'detail': '',
          'type': '',
        };
        continue;
      }
      final copy = FakeLesfiche(
        id: fakeNewLesficheId(++_madeLesfiches),
        name: '${lesfiche.name} - kopie',
        type: lesfiche.type,
        icon: lesfiche.icon,
        publicInfo: lesfiche.publicInfo,
        privateInfo: lesfiche.privateInfo,
        isVisible: lesfiche.isVisible,
        owner: lesfiche.owner,
        lastChanged: '2026-11-01 10:15:00',
        courses: lesfiche.courses,
        labels: lesfiche.labels,
        ownLabels: lesfiche.ownLabels,
        assignmentType: lesfiche.assignmentType,
        weblinks: [
          for (final weblink in lesfiche.weblinks)
            FakeLesficheWeblink(
              id: _newPartId('e'),
              name: weblink.name,
              url: weblink.url,
              icon: weblink.icon,
              option: weblink.option,
              daysAfterEnd: weblink.daysAfterEnd,
            ),
        ],
        attachments: lesfiche.attachments,
        partnerWeblinks: lesfiche.partnerWeblinks,
        goals: lesfiche.goals,
      );
      lesfiches.add(copy);
      if (!lesficheDuplicateUnanswered.contains(item.id.toLowerCase())) {
        copies[item.key] = copy.detailJson();
      }
    }
    return _json(
      jsonEncode({
        'lessonContent': copies.isEmpty ? <Object?>[] : copies,
        'exceptions': exceptions.isEmpty ? <Object?>[] : exceptions,
      }),
    );
  }

  /// The weblink with [id] of the body [body] of a weblink write
  /// (`newName`, `newIcon`, `newUrl`, `newVisibility`), or null when the
  /// module answers it with a bare `400`: a value missing, or an address
  /// without `http://` or `https://` (as live).
  static FakeLesficheWeblink? _weblinkOf(
    Map<Object?, Object?> body,
    String id,
  ) {
    final name = body['newName'];
    final icon = body['newIcon'];
    final url = body['newUrl'];
    final visibility = body['newVisibility'];
    if (name is! String ||
        name.trim().isEmpty ||
        icon is! String ||
        icon.isEmpty ||
        url is! String ||
        !RegExp('^https?://', caseSensitive: false).hasMatch(url) ||
        visibility is! Map ||
        visibility['option'] is! String) {
      return null;
    }
    return FakeLesficheWeblink(
      id: id,
      name: name,
      url: url,
      icon: icon,
      option: visibility['option'] as String,
      daysAfterEnd: visibility['daysAfterEnd'] as int?,
    );
  }

  ResponseBody _fill(String ref, Object? data) {
    final body = data as Map;
    final lesson = fillSlot(
      ref,
      name: body['name'] as String,
      publicInfo: body['publicInfo'] as String,
      privateInfo: body['privateInfo'] as String,
    );
    if (lesson == null) return _notFound();
    return _json(jsonEncode(lesson.detailJson()));
  }

  ResponseBody _fillWithLesfiche(String ref, Object? data) {
    final sourceId = ((data as Map)['sourceId'] as String).toLowerCase();
    final lesfiche = lesfiches
        .where((lesfiche) => lesfiche.id.toLowerCase() == sourceId)
        .firstOrNull;
    if (lesfiche == null) return _badRequest();
    final lesson = fillSlot(
      ref,
      name: lesfiche.name,
      publicInfo: lesfiche.publicInfo,
      privateInfo: lesfiche.privateInfo,
      labels: [...lesfiche.labels, ...lesfiche.ownLabels],
      goals: lesfiche.goals,
    );
    if (lesson == null) return _notFound();
    return _json(jsonEncode(lesson.detailJson()));
  }

  /// The lesfiche with the id [sourceId] (ignoring case), or null.
  FakeLesfiche? _lesficheById(Object? sourceId) {
    final id = '$sourceId'.toLowerCase();
    return lesfiches
        .where((lesfiche) => lesfiche.id.toLowerCase() == id)
        .firstOrNull;
  }

  /// Makes a lesson of [lesfiche] in the place of [element], an empty
  /// lesson hour or a lesson, as the planner does (dartschool#224): a new
  /// lesson with a new id, named after the lesfiche, with its info, labels
  /// and goals; the old content of a lesson is gone. Returns the lesson.
  FakePlannedElement _lessonOf(
    FakePlannedElement element,
    FakeLesfiche lesfiche,
  ) {
    final lesson = element.inSameHour(
      id: _newId('4000'),
      type: 'planned-lessons',
      name: lesfiche.name,
      publicInfo: lesfiche.publicInfo,
      privateInfo: lesfiche.privateInfo,
      labels: [...lesfiche.labels, ...lesfiche.ownLabels],
      goals: lesfiche.goals,
    );
    _replace(element, lesson);
    return lesson;
  }

  /// `POST planned-lessons/replace/planned-lessons/{platformId}/{id}`
  /// (dartschool#224): the lesson [ref] becomes a lesson of the lesfiche
  /// `sourceId`, answered `201` with it, as live.
  ResponseBody _replaceWithLesfiche(String ref, Object? data) {
    final lesfiche = _lesficheById((data as Map)['sourceId']);
    if (lesfiche == null) return _badRequest();
    final lesson = elements[ref];
    if (lesson == null || lesson.type != 'planned-lessons') return _notFound();
    return _json(
      jsonEncode(_lessonOf(lesson, lesfiche).detailJson()),
      status: 201,
    );
  }

  /// `POST planned-elements/replace-with-lesson-content` (dartschool#224):
  /// plans the lesfiche `sourceId` into each of the `plannedElements`, but
  /// those of [bulkExceptions] and those the fake does not have, which get
  /// an exception by `{platformId}_{id}`; answered with the short lessons
  /// (`id`, `platformId`, `plannedElementType`, `name`) and the
  /// `exceptions`: an empty list when there are none, as live.
  ResponseBody _planIntoSeveral(Object? data) {
    final body = data as Map;
    final lesfiche = _lesficheById(body['sourceId']);
    final targets = body['plannedElements'];
    if (lesfiche == null ||
        body['sourceType'] != 'lesson' ||
        targets is! List) {
      return _badRequest();
    }
    final planned = <Map<String, Object?>>[];
    final exceptions = <String, Object?>{};
    for (final target in targets.cast<Map>()) {
      final ref =
          '${target['plannedElementType']}/${target['platformId']}/'
          '${target['plannedElementId']}';
      final element = elements[ref];
      final key = '${target['platformId']}_${target['plannedElementId']}';
      if (bulkExceptions[ref] case final exception?) {
        exceptions[key] = exception;
      } else if (element == null) {
        exceptions[key] = {'message': 'Not found'};
      } else {
        final lesson = _lessonOf(element, lesfiche);
        planned.add({
          'id': lesson.id,
          'platformId': lesson.platformId,
          'plannedElementType': lesson.type,
          'name': lesson.name,
        });
      }
    }
    return _json(
      jsonEncode({
        'plannedElements': planned,
        'exceptions': exceptions.isEmpty ? <Object?>[] : exceptions,
      }),
    );
  }

  /// `POST planned-lessons/{platformId}/{id}/save-in-source-module`
  /// (`newName`, dartschool#225): adds a lesson lesfiche named `newName` to
  /// [lesfiches], with the lesson's info, course, labels and goals and the
  /// id [fakeNewLesficheId], and answers `200` with `{}`, as live. The
  /// lesson stays as it is.
  ResponseBody _saveAsLesfiche(String ref, Object? data) {
    final lesson = elements[ref];
    final name = (data as Map)['newName'];
    if (lesson == null) return _notFound();
    if (name is! String || name.trim().isEmpty) return _badRequest();
    lesfiches.add(
      FakeLesfiche(
        id: fakeNewLesficheId(++_madeLesfiches),
        name: name,
        icon: 'document_observation',
        publicInfo: lesson.publicInfo,
        privateInfo: lesson.privateInfo,
        lastChanged: '2026-11-01 10:00:00',
        courses: lesson.courses,
        goals: lesson.goals,
      ),
    );
    return _json('{}');
  }

  ResponseBody _clear(Object? data) {
    final body = data as Map;
    final slot = clearLesson(
      '${body['type']}/${body['elementPlatformId']}/${body['elementId']}',
    );
    if (slot == null) return _notFound();
    return _json(jsonEncode(slot.detailJson()));
  }

  ResponseBody _createAssignment(Object? data) {
    final body = data as Map;
    T? known<T>(Map<String, T> registry, Object? id) =>
        id is String ? registry[id] : null;
    final organisers = [
      for (final id in (body['organisers'] as Map)['users'] as List)
        known(users, id),
    ];
    final groups = [
      for (final id in (body['participants'] as Map)['groups'] as List)
        known(classes, id),
    ];
    final courses = [
      for (final course in body['courses'] as List)
        known(this.courses, (course as Map)['id']),
    ];
    final rooms = [
      for (final location in body['locations'] as List)
        known(this.rooms, (location as Map)['id']),
    ];
    final typeId = '${body['assignmentType']}'.toLowerCase();
    final type = assignmentTypes
        .where((type) => type.id.toLowerCase() == typeId)
        .firstOrNull;
    final period = body['period'] as Map;
    final icon = body['icon'];
    final name = body['name'];
    if (icon is! String ||
        icon.isEmpty ||
        name is! String ||
        organisers.isEmpty ||
        organisers.contains(null) ||
        groups.isEmpty ||
        groups.contains(null) ||
        courses.contains(null) ||
        rooms.contains(null) ||
        type == null ||
        period['deadline'] != true) {
      return _badRequest();
    }
    final assignment = FakePlannedElement(
      id: _newId('4000'),
      type: 'planned-assignments',
      name: name,
      from: period['dateTimeFrom'] as String,
      to: period['dateTimeTo'] as String,
      deadline: true,
      organisers: organisers.nonNulls.toList(),
      groups: groups.nonNulls.toList(),
      courses: courses.nonNulls.toList(),
      rooms: rooms.nonNulls.toList(),
      assignmentType: type,
      publicInfo: body['publicInfo'] as String,
      privateInfo: body['privateInfo'] as String,
      visibleFrom: createdAt,
      isAnnounced: false,
    );
    add(
      assignment,
      calendars: {
        for (final group in assignment.groups) 'group/${group.id}',
        for (final user in assignment.organisers) 'user/${user.id}',
        for (final room in assignment.rooms) room.planner,
      }.toList(),
    );
    return _json(jsonEncode(assignment.detailJson()), status: 201);
  }

  /// The room of the fake with the id [id] (any case): one of an element
  /// added, or one the search finds (a hit of [FakePlannerHit.room]); null
  /// for one the fake does not know.
  FakePlannerRoom? _room(Object? id) {
    if (id is! String) return null;
    final key = id.toLowerCase();
    for (final room in rooms.values) {
      if (room.id.toLowerCase() == key) return room;
    }
    for (final hit in hits) {
      final origin = hit.json['origin'] as Map;
      final identifier = hit.json['identifier'] as Map;
      if (identifier['type'] == 'mini-db-2' &&
          '${origin['itemId']}'.toLowerCase() == key) {
        return FakePlannerRoom(origin['itemId'] as String, hit.name);
      }
    }
    return null;
  }

  /// The rooms and places of [locations], the `locations` of a write of an
  /// appointment, as the library sends them (#268): a room as `{"id",
  /// "platformId", "platformlName", "type": "mini-db-item"}` (the planner's
  /// web client's spelling), a place as `{"text", "type": "text"}`. Null
  /// for anything else, or a room the fake does not know, which the fake
  /// answers with `400` (made up).
  (List<FakePlannerRoom>, List<String>)? _locations(Object? locations) {
    if (locations is! List) return null;
    final rooms = <FakePlannerRoom>[];
    final places = <String>[];
    for (final location in locations) {
      if (location is! Map) return null;
      final keys = location.keys.toSet();
      if (location['type'] == 'text') {
        final text = location['text'];
        if (keys.length != 2 ||
            text is! String ||
            text.trim().isEmpty ||
            text.length > 255) {
          return null;
        }
        places.add(text);
        continue;
      }
      final room = _room(location['id']);
      if (location['type'] != 'mini-db-item' ||
          !keys.containsAll(['id', 'platformId', 'platformlName']) ||
          keys.length != 4 ||
          location['platformId'] != 4069 ||
          location['platformlName'] is! String ||
          room == null) {
        return null;
      }
      rooms.add(room);
    }
    return (rooms, places);
  }

  /// The period of a write of an appointment, `{"dateTimeFrom",
  /// "dateTimeTo", "wholeDay"}`, as the planner keeps it: a whole day at its
  /// own hours, `08:00` on the first day to `08:30` on the last, as live
  /// (dartschool#266). Null for another shape, or an end not after the
  /// start.
  ({String from, String to, bool wholeDay})? _meetingPeriod(Object? period) {
    if (period is! Map ||
        period.keys.toSet().difference({
          'dateTimeFrom',
          'dateTimeTo',
          'wholeDay',
        }).isNotEmpty) {
      return null;
    }
    final fromText = period['dateTimeFrom'];
    final toText = period['dateTimeTo'];
    final wholeDay = period['wholeDay'];
    if (fromText is! String || toText is! String || wholeDay is! bool) {
      return null;
    }
    final from = DateTime.tryParse(fromText)?.toLocal();
    final to = DateTime.tryParse(toText)?.toLocal();
    if (from == null || to == null || !to.isAfter(from)) return null;
    if (!wholeDay) return (from: fromText, to: toText, wholeDay: false);
    return (
      from: plannerTime(from.year, from.month, from.day, 8),
      to: plannerTime(to.year, to.month, to.day, 8, 30),
      wholeDay: true,
    );
  }

  /// The create of an own appointment (`POST planned-meetings/`, #237),
  /// as the planner made it live (dartschool#266, #268): the body exactly
  /// as the library sends it, else `400` (made up); the appointment of the
  /// fake's own account, in its own planner and in that of each room, the
  /// whole day at the planner's own hours; `201` with it.
  ResponseBody _createMeeting(Object? data) {
    if (data is! Map) return _badRequest();
    const keys = {
      'organisers',
      'participants',
      'courses',
      'period',
      'repeatOptions',
      'name',
      'publicInfo',
      'icon',
      'weblinks',
      'locations',
      'reservations',
      'calendars',
      'extraParticipants',
      'privacy',
    };
    bool isEmpty(Object? value) =>
        (value is Map && value.isEmpty) || (value is List && value.isEmpty);
    final participants = data['participants'];
    final calendars = data['calendars'];
    final extraParticipants = data['extraParticipants'];
    final period = _meetingPeriod(data['period']);
    final locations = _locations(data['locations']);
    final name = data['name'];
    final icon = data['icon'];
    final publicInfo = data['publicInfo'];
    final privacy = data['privacy'];
    if (data.keys.toSet().length != keys.length ||
        !data.keys.toSet().containsAll(keys) ||
        !isEmpty(data['organisers']) ||
        participants is! Map ||
        participants.length != 3 ||
        ![
          'groups',
          'users',
          'userRoles',
        ].every((key) => isEmpty(participants[key])) ||
        !isEmpty(data['courses']) ||
        !isEmpty(data['repeatOptions']) ||
        !isEmpty(data['weblinks']) ||
        !isEmpty(data['reservations']) ||
        calendars is! List ||
        calendars.length != 1 ||
        calendars.single is! Map ||
        (calendars.single as Map)['type'] != 'user' ||
        (calendars.single as Map)['userId'] != fakePlannerMe ||
        extraParticipants is! Map ||
        extraParticipants.length != 1 ||
        !isEmpty(extraParticipants['users']) ||
        period == null ||
        locations == null ||
        name is! String ||
        name.trim().isEmpty ||
        icon is! String ||
        icon.isEmpty ||
        publicInfo is! String ||
        (privacy != 'standard' && privacy != 'private')) {
      return _badRequest();
    }
    final (rooms, places) = locations;
    final appointment = FakePlannedElement(
      id: _newId('4000'),
      type: 'planned-meetings',
      name: name,
      from: period.from,
      to: period.to,
      wholeDay: period.wholeDay,
      organisers: const [FakePlannerUser.me],
      rooms: rooms,
      places: places,
      privacy: privacy as String,
      publicInfo: publicInfo,
    );
    add(
      appointment,
      calendars: [
        'user/$fakePlannerMe',
        for (final room in rooms) room.planner,
      ],
    );
    return _json(jsonEncode(appointment.detailJson()), status: 201);
  }

  /// The move of the appointment [ref] to another period (`POST
  /// .../reschedule` with `{"period": ...}`, dartschool#266): `200` with it,
  /// the whole day at the planner's own hours; `400` for another body (made
  /// up).
  ResponseBody _reschedule(String ref, Object? data) {
    final element = elements[ref];
    if (element == null) return _notFound();
    if (data is! Map || data.length != 1) return _badRequest();
    final period = _meetingPeriod(data['period']);
    if (period == null) return _badRequest();
    final changed = element.withChanges(
      from: period.from,
      to: period.to,
      wholeDay: period.wholeDay,
    );
    _replace(element, changed);
    return _json(jsonEncode(changed.detailJson()));
  }

  /// The change of the locations of the appointment [ref] (`POST
  /// .../change-locations` with `{"locations": [...]}`, dartschool#268):
  /// `200` with it, in the planner of each of its rooms and no longer in
  /// that of a room taken away, as live; `400` for another body or a room
  /// the fake does not know (made up).
  ResponseBody _changeLocations(String ref, Object? data) {
    final element = elements[ref];
    if (element == null) return _notFound();
    if (data is! Map || data.length != 1) return _badRequest();
    final locations = _locations(data['locations']);
    if (locations == null) return _badRequest();
    final (rooms, places) = locations;
    final changed = element.withChanges(rooms: rooms, places: places);
    _replace(element, changed);
    for (final room in element.rooms) {
      if (!rooms.any((kept) => kept.id == room.id)) {
        calendars[room.planner]?.remove(changed);
      }
    }
    for (final room in rooms) {
      final listed = calendars.putIfAbsent(room.planner, () => []);
      if (!listed.contains(changed)) listed.add(changed);
    }
    return _json(jsonEncode(changed.detailJson()));
  }

  /// The create of an own to-do (`POST planned-to-dos/`, #238), as the
  /// planner made it live (dartschool#267): the body exactly as the library
  /// sends it, else `400` (made up); the to-do of the fake's own account, in
  /// its own planner, in the period as sent (a whole day from `00:00:00` of
  /// the first day to `23:59:59` of the last, which the planner keeps), not
  /// done; `201` with it.
  ResponseBody _createToDo(Object? data) {
    if (data is! Map) return _badRequest();
    const keys = {
      'organisers',
      'participants',
      'courses',
      'period',
      'name',
      'publicInfo',
      'icon',
      'color',
      'weblinks',
      'reservations',
    };
    bool isEmpty(Object? value) =>
        (value is Map && value.isEmpty) || (value is List && value.isEmpty);
    final participants = data['participants'];
    final period = data['period'];
    final name = data['name'];
    final icon = data['icon'];
    final color = data['color'];
    final publicInfo = data['publicInfo'];
    if (data.keys.toSet().length != keys.length ||
        !data.keys.toSet().containsAll(keys) ||
        !isEmpty(data['organisers']) ||
        participants is! Map ||
        participants.length != 3 ||
        ![
          'groups',
          'users',
          'userRoles',
        ].every((key) => isEmpty(participants[key])) ||
        !isEmpty(data['courses']) ||
        !isEmpty(data['weblinks']) ||
        !isEmpty(data['reservations']) ||
        period is! Map ||
        period.length != 3 ||
        name is! String ||
        name.trim().isEmpty ||
        icon is! String ||
        icon.isEmpty ||
        color is! String ||
        !RegExp(r'^[A-Za-z]+-\d+$').hasMatch(color) ||
        publicInfo is! String) {
      return _badRequest();
    }
    final fromText = period['dateTimeFrom'];
    final toText = period['dateTimeTo'];
    final wholeDay = period['wholeDay'];
    if (fromText is! String || toText is! String || wholeDay is! bool) {
      return _badRequest();
    }
    final from = DateTime.tryParse(fromText);
    final to = DateTime.tryParse(toText);
    if (from == null || to == null || !to.isAfter(from)) return _badRequest();
    final toDo = FakePlannedElement(
      id: _newId('4000'),
      type: 'planned-to-dos',
      name: name,
      from: fromText,
      to: toText,
      wholeDay: wholeDay,
      organisers: const [FakePlannerUser.me],
      publicInfo: publicInfo,
    );
    add(toDo, calendars: ['user/$fakePlannerMe']);
    return _json(jsonEncode(toDo.detailJson()), status: 201);
  }

  /// The mark of the to-do [ref] as done ([action] `resolve`) or not done
  /// (`unresolve`), without a body (dartschool#267): `200` with it, also
  /// when it is in that state already, as live; `400` for a body or an
  /// element that is not a to-do (made up).
  ResponseBody _resolve(String ref, String action, Object? data) {
    final element = elements[ref];
    if (element == null) return _notFound();
    if (data != null || !element._isToDo) return _badRequest();
    final changed = element.withChanges(resolved: action == 'resolve');
    _replace(element, changed);
    return _json(jsonEncode(changed.detailJson()));
  }

  ResponseBody _trash(String ref) {
    if (trashElement(ref) == null) return _notFound();
    for (final (moment, slot)
        in _moments.remove(ref) ??
            const <(FakePlannedElement, FakePlannedElement)>[]) {
      _replace(moment, slot);
    }
    return _json('[]');
  }

  /// The planned lesson clusters of the fake, the short form of each, as
  /// the planner lists them: without the info, the content or the link to
  /// the cluster (#196).
  Iterable<FakePlannedElement> get plannedClusters => elements.values.where(
    (element) => element.type == 'planned-lesson-clusters',
  );

  /// The planned lesson clusters of the cluster [clusterId], in the short
  /// form: what the Lesfiches module lists under the cluster.
  List<Map<String, Object?>> plannedClustersOf(String clusterId) => [
    for (final planned in plannedClusters)
      if ('${planned.detailExtra['lessonClusterId']}'.toLowerCase() ==
          clusterId.toLowerCase())
        planned.listJson(),
  ];

  /// Plans a lesson cluster as the planner does (#196, the body of
  /// dartschool's `planLessonCluster`): a whole-day planned cluster of the
  /// fake's own account for the classes and courses of the body, linked to
  /// the cluster ([lessonClusterOf]); the empty lesson hours of the own
  /// planner of those classes and courses in its days become lesson cluster
  /// moments. A body without the fields the web client sends, or with a
  /// class or course the fake does not know, gets a `400`; a cluster the
  /// Lesfiches module does not have a `404`.
  ResponseBody _planCluster(Object? data) {
    final body = data is Map ? data : const <Object?, Object?>{};
    final period = body['period'];
    final participants = body['participants'];
    final clusterId = body['lessonClusterId'];
    final day = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
    if (clusterId is! String ||
        body['lessonClusterPlatformId'] is! int ||
        period is! Map ||
        period['wholeDay'] != true ||
        participants is! Map ||
        body['isCrossCurricular'] != false ||
        body['courses'] is! List) {
      return _badRequest();
    }
    final first = day.firstMatch('${period['dateTimeFrom']}');
    final last = day.firstMatch('${period['dateTimeTo']}');
    final groups = [
      for (final id in participants['groups'] as List) classes[id],
    ];
    final courseList = [
      for (final course in (body['courses'] as List).cast<Map>())
        if (course['platformId'] is String) courses[course['id']],
    ];
    if (first == null ||
        last == null ||
        groups.isEmpty ||
        groups.contains(null) ||
        courseList.length != (body['courses'] as List).length ||
        courseList.contains(null)) {
      return _badRequest();
    }
    final cluster = lessonClusterOf?.call(clusterId);
    if (cluster == null) return _notFound();
    int part(RegExpMatch match, int group) => int.parse(match.group(group)!);
    final planned = FakePlannedElement(
      id: _newId('4000'),
      type: 'planned-lesson-clusters',
      name: cluster.name,
      from: plannerTime(part(first, 1), part(first, 2), part(first, 3)),
      to: plannerTime(part(last, 1), part(last, 2), part(last, 3), 23, 59, 59),
      wholeDay: true,
      organisers: [FakePlannerUser.me],
      groups: groups.nonNulls.toList(),
      courses: courseList.nonNulls.toList(),
      listExtra: const {'isCrossCurricular': false, 'isVisible': true},
      detailExtra: {
        'lessonClusterId': clusterId,
        'lessonClusterPlatformId': 4069,
        'teachingAssignmentId': cluster.yearPlanId,
        'teachingAssignmentPlatformId': 4069,
        'plannedLessonClusterContent': [
          for (final (index, name) in cluster.lesfiches.indexed)
            {
              'position': index,
              'id': _newId('7000'),
              'platformId': 4069,
              'name': name,
              'plannedElementType': 'planned-lesson-cluster-lessons',
            },
        ],
      },
    );
    add(planned, calendars: const []);
    final start = DateTime.parse(planned.from);
    final end = DateTime.parse(planned.to);
    final groupIds = {for (final group in planned.groups) group.id};
    final courseIds = {for (final course in planned.courses) course.id};
    final made = <(FakePlannedElement, FakePlannedElement)>[];
    for (final slot in [...?calendars['user/$fakePlannerMe']]) {
      if (slot.type != 'planned-placeholders' ||
          !slot.isOwn ||
          !slot.overlaps(start, end) ||
          !slot.groups.any((group) => groupIds.contains(group.id)) ||
          !slot.courses.any((course) => courseIds.contains(course.id))) {
        continue;
      }
      final moment = slot.inSameHour(
        id: _newId('6000'),
        type: 'planned-lesson-cluster-moments',
        listExtra: {
          'plannedLessonClusters': [planned.listJson()],
        },
      );
      _replace(slot, moment);
      made.add((moment, slot));
    }
    _moments[planned.ref] = made;
    return _json(jsonEncode(planned.detailJson()), status: 201);
  }

  /// The planned lesson clusters of the fake's own account in the days of
  /// the body (`{id, type, period}`), in the short form; a body for another
  /// user gets a `400`.
  ResponseBody _listClusters(Object? data) {
    final body = data is Map ? data : const <Object?, Object?>{};
    final period = body['period'];
    if (body['id'] != fakePlannerMe ||
        body['type'] != 'user' ||
        period is! Map) {
      return _badRequest();
    }
    final from = DateTime.parse('${period['dateTimeFrom']}');
    final to = DateTime.parse('${period['dateTimeTo']}T23:59:59');
    return _json(
      jsonEncode([
        for (final planned in plannedClusters)
          if (planned.isOwn && planned.overlaps(from, to)) planned.listJson(),
      ]),
    );
  }

  ResponseBody _edit(String ref, String action, Object? data) {
    final element = elements[ref];
    if (element == null) return _notFound();
    final body = data as Map;
    final changed = switch (action) {
      'rename' => element.withChanges(name: body['newName'] as String),
      'change-public-info' => element.withChanges(
        publicInfo: body['newInfo'] as String,
      ),
      'change-goals' => element.withChanges(goals: _storedGoals(body['goals'])),
      _ => element.withChanges(privateInfo: body['newInfo'] as String),
    };
    _replace(element, changed);
    return _json(jsonEncode(changed.detailJson()));
  }

  /// The classes of a workload request, or null when the fake does not know
  /// one of them.
  List<FakePlannerGroup>? _workloadClasses(Object? data) {
    final groups = <FakePlannerGroup>[];
    for (final id in (data as Map)['groups'] as List) {
      final group = classes[id];
      if (group == null) return null;
      groups.add(group);
    }
    return groups;
  }

  /// The answer to `GET` [fakeCourseListPath]: the [courseList], each
  /// course in the shape of a planner course, as the live list gave them
  /// (dartschool#101); or the status of [failing] for that path.
  ///
  /// The fake Smartschool answers every request to the path with it, also
  /// the library's session check, which comes before anything else. So a
  /// read of the course list is not in [requests] (the fake Smartschool's
  /// own requests have it), and a test sets [failing] for the path only
  /// once the session is open.
  ResponseBody courseListAnswer() {
    if (failing[fakeCourseListPath] case final status?) {
      return _json(
        '{"status":$status,"title":"Error","detail":"","type":""}',
        status: status,
      );
    }
    return _json(
      jsonEncode([for (final course in courseList) course.toJson()]),
    );
  }

  ResponseBody _serverError() => _json(
    '{"status":500,"title":"Internal Server Error","detail":"","type":""}',
    status: 500,
  );

  ResponseBody _badRequest() => _json(
    '{"status":400,"title":"Bad Request","detail":"","type":""}',
    status: 400,
  );

  ResponseBody _workloadAssignments(Map<String, String> query, Object? data) {
    final groups = _workloadClasses(data);
    if (groups == null) return _badRequest();
    final ids = {for (final group in groups) group.id};
    final from = DateTime.parse(query['from']!);
    final to = DateTime.parse(query['to']!);
    return _json(
      jsonEncode([
        for (final element in elements.values)
          if (element._isAssignment &&
              element.overlaps(from, to) &&
              element.groups.any((group) => ids.contains(group.id)))
            element.listJson(),
      ]),
    );
  }

  ResponseBody _workloadSchedule(Map<String, String> query, Object? data) {
    final groups = _workloadClasses(data);
    if (groups == null) return _badRequest();
    final from = DateTime.parse(query['from']!).toLocal();
    final to = DateTime.parse(query['to']!).toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final schedule = <String, Object?>{};
    for (
      var day = DateTime(from.year, from.month, from.day);
      !day.isAfter(to);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      final date = '${day.year}-${two(day.month)}-${two(day.day)}';
      schedule[date] = [
        for (final group in groups)
          {
            'group': group.toJson(),
            'weight': workloadWeights[(group.id, date)] ?? 0,
            'concurrentWeight': 0,
            'workloadSetting':
                (workloadSettings[group.id] ?? FakeWorkloadSetting.noLimit)
                    .toJson(assignmentTypes),
          },
      ];
    }
    return _json(jsonEncode({'schedule': schedule}));
  }

  ResponseBody _calendar(String calendar, Map<String, String> query) {
    final listed = calendars[calendar];
    if (listed == null && _hasNoPlanner(calendar)) {
      return _json(
        '{"status":500,"title":"Internal Server Error","detail":"","type":""}',
        status: 500,
      );
    }
    final from = DateTime.parse(query['from']!);
    final to = DateTime.parse(query['to']!);
    final types = query['types']?.split(',').toSet();
    return _json(
      jsonEncode([
        for (final element in listed ?? const <FakePlannedElement>[])
          if (element.overlaps(from, to) &&
              (types == null || types.contains(element.type)))
            element.listJson(),
      ]),
    );
  }

  /// Whether [calendar] (`user/{id}`, `group/{id}`), one without elements
  /// added, is a person or class the planner does not have: one that the
  /// lookup does not name either ([_named]). A room is never one: the live
  /// planner answers a room it does not have with an empty list.
  bool _hasNoPlanner(String calendar) {
    final slash = calendar.indexOf('/');
    final id = calendar.substring(slash + 1);
    return switch (calendar.substring(0, slash)) {
      'user' => _named('users', id) == null,
      'group' => _named('groups', id) == null,
      _ => false,
    };
  }

  ResponseBody _search(Object? data) {
    final text = ((data as Map)['searchString'] as String).toLowerCase();
    // The names, first or last name first: the class a pupil's title ends
    // in is not searched (the captured search for 6A found only classes).
    bool matches(FakePlannerHit hit) => [
      hit.name,
      ?(hit.json['origin'] as Map)['nameReverse'] as String?,
    ].any((name) => name.toLowerCase().contains(text));

    return _json(
      jsonEncode([
        for (final hit in hits)
          if (!hit.deleted && matches(hit)) hit.json,
      ]),
    );
  }

  /// The fake's own account as the lookup names it: with a key of the
  /// planner's web client texts, as in dartschool's capture.
  static final _ownHit = FakePlannerHit.user(
    const FakePlannerUser(fakePlannerMe, _ownName, _ownName),
  );

  static const _ownName = '%quicksearch.me%';

  ResponseBody _lookup(Object? data) {
    final body = data as Map;
    return _json(
      jsonEncode({
        'selection': [
          for (final list in ['users', 'groups', 'miniDbItems'])
            for (final id in body[list] as List) ?_named(list, id as String),
        ],
        // The rest of the answer, as the planner always sends it: the own
        // account as the search's suggestion, no favourites, and its option
        // and setting.
        'suggestions': [_ownHit.json],
        'favourites': <Object?>[],
        'searchOptions': [
          {
            'id': 'include-deleted',
            'isDefaultSelected': false,
            'extraData': <String, Object?>{},
          },
        ],
        'settings': [
          {
            'id': 'debounce-values',
            'extraData': {'cutOffPoint': 1, 'before': 1000, 'after': 200},
          },
        ],
      }),
    );
  }

  /// What the lookup names for [id], asked for in [list] (`users`, `groups`
  /// or `miniDbItems`); null for an id the fake does not know.
  Map<String, Object?>? _named(String list, String id) {
    if (list == 'users' && id == fakePlannerMe) return _ownHit.json;
    final type = switch (list) {
      'users' => 'user',
      'groups' => 'group',
      _ => 'mini-db-2',
    };
    for (final hit in hits) {
      final identifier = hit.json['identifier'] as Map;
      if (identifier['id'] == id && identifier['type'] == type) {
        return hit.json;
      }
    }
    return switch (list) {
      'users' => switch (users[id]) {
        final user? => FakePlannerHit.user(user).json,
        null => null,
      },
      'groups' => switch (classes[id]) {
        final group? => FakePlannerHit.group(group.id, group.name).json,
        null => null,
      },
      _ => [
        for (final room in rooms.values)
          if ('4069_${room.id}' == id) FakePlannerHit.room(room).json,
      ].firstOrNull,
    };
  }

  ResponseBody _json(String body, {int status = 200}) =>
      ResponseBody.fromString(
        body,
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
}

// ---------------------------------------------------------------------------
// The planner of dartschool's captures
// ---------------------------------------------------------------------------

/// Class 6A1, whose planner is `group/4069_2001`.
const fake6A1 = FakePlannerGroup('4069_2001', '6A1');
const fake6A2 = FakePlannerGroup('4069_2002', '6A2');
const fake6B1 = FakePlannerGroup('4069_2003', '6B1');

/// Colleagues; Piet Peeters's planner is `user/4069_1002_0`.
const fakePiet = FakePlannerUser('4069_1002_0', 'Piet Peeters', 'Peeters Piet');
const fakeWim = FakePlannerUser('4069_1003_0', 'Wim Willems', 'Willems Wim');

const fakeRoom101 = FakePlannerRoom(
  '10000000-0000-4000-8000-000000000101',
  '101',
);
const fakeRoom102 = FakePlannerRoom(
  '10000000-0000-4000-8000-000000000102',
  '102',
);
const fakeRoom103 = FakePlannerRoom(
  '10000000-0000-4000-8000-000000000103',
  '103',
);

const _wiskunde = FakePlannerCourse(
  'c0000000-0000-4000-8000-000000000001',
  'wiskunde',
  ['WISKU'],
);
const _biologie = FakePlannerCourse(
  'c0000000-0000-4000-8000-000000000002',
  'biologie',
  ['BIOLO'],
);
const _nederlands = FakePlannerCourse(
  'c0000000-0000-4000-8000-000000000003',
  'Nederlands',
  ['NEDER'],
);
const _lo = FakePlannerCourse(
  'c0000000-0000-4000-8000-000000000004',
  'lichamelijke opvoeding',
  ['LO'],
);
const fakeInformatica = FakePlannerCourse(
  'c0000000-0000-4000-8000-000000000005',
  'informatica',
  ['INFO'],
);

/// The elements of dartschool's capture of one week of class 6A1 (Monday
/// 2026-10-05 to Friday 2026-10-09; see [plannerTime] for the times): a
/// colleague's empty lesson
/// hour in two rooms, a colleague's lesson with info, a colleague's
/// assignment, a lesson without a room, and an element of a type the
/// library does not know.
final fakeSlot = FakePlannedElement(
  id: 'e0000000-0000-5000-8000-000000000001',
  type: 'planned-placeholders',
  from: plannerTime(2026, 10, 5, 14, 40),
  to: plannerTime(2026, 10, 5, 15, 30),
  organisers: [fakePiet],
  groups: [fake6A1, fake6B1],
  courses: [_wiskunde],
  rooms: [fakeRoom101, fakeRoom102],
);
final fakeLesson = FakePlannedElement(
  id: 'e0000000-0000-4000-8000-000000000002',
  type: 'planned-lessons',
  name: 'Erfelijkheid',
  from: plannerTime(2026, 10, 9, 14, 40),
  to: plannerTime(2026, 10, 9, 15, 30),
  organisers: [fakeWim],
  groups: [fake6A1, fake6A2],
  courses: [_biologie],
  rooms: [fakeRoom103],
  publicInfo: r'<p>Lees hoofdstuk 4</p>',
  privateInfo: r'<p><strong>Opmerkingen</strong><br />Boek meebrengen</p>',
  labels: ['JAAR 6', 'TRIMESTER 1'],
  attachments: ['hoofdstuk4.pdf'],
  weblinks: [('Opdracht', 'https://example.com/opdracht')],
);
final fakeAssignment = FakePlannedElement(
  id: 'e0000000-0000-4000-8000-000000000003',
  type: 'planned-assignments',
  name: 'Test: hoofdstuk 3',
  from: plannerTime(2026, 10, 6, 8, 30),
  to: plannerTime(2026, 10, 6, 9, 20),
  deadline: true,
  organisers: [fakePiet],
  groups: [fake6A1],
  courses: [_nederlands],
  rooms: [fakeRoom102],
  assignmentType: FakeAssignmentType.ko,
  visibleFrom: plannerTime(2026, 9, 26, 10, 50),
);
final fakeGymLesson = FakePlannedElement(
  id: 'e0000000-0000-4000-8000-000000000004',
  type: 'planned-lessons',
  name: 'Volleybal: de opslag',
  from: plannerTime(2026, 10, 7, 10, 20),
  to: plannerTime(2026, 10, 7, 11, 10),
  organisers: [fakeWim],
  groups: [fake6A1],
  courses: [_lo],
);
final fakeExcursion = FakePlannedElement(
  id: 'e0000000-0000-4000-8000-000000000005',
  type: 'planned-excursions',
  name: 'Uitstap naar Brussel',
  from: plannerTime(2026, 10, 8, 0, 0),
  to: plannerTime(2026, 10, 8, 23, 59, 59),
  wholeDay: true,
  organisers: [fakePiet],
  groups: [fake6A1],
);

/// An empty lesson hour of the fake's own planner in November, as in
/// dartschool's capture of an own slot (winter time in Belgium, `+01:00`).
final fakeOwnSlot = FakePlannedElement(
  id: 'e0000000-0000-5000-8000-000000000006',
  type: 'planned-placeholders',
  from: plannerTime(2026, 11, 20, 11, 10),
  to: plannerTime(2026, 11, 20, 12, 0),
  organisers: [FakePlannerUser.me],
  groups: [fake6A1, fake6A2],
  courses: [fakeInformatica],
  rooms: [fakeRoom101],
);

/// A lesson of the fake's own planner in October (summer time in Belgium,
/// `+02:00`).
final fakeOwnLesson = FakePlannedElement(
  id: 'e0000000-0000-4000-8000-000000000007',
  type: 'planned-lessons',
  name: 'Lussen: for en while',
  from: plannerTime(2026, 10, 5, 10, 20),
  to: plannerTime(2026, 10, 5, 11, 10),
  organisers: [FakePlannerUser.me],
  groups: [fake6A1, fake6A2],
  courses: [fakeInformatica],
  rooms: [fakeRoom101],
  publicInfo: '<p>Breng je laptop mee.</p>',
);

// ---------------------------------------------------------------------------
// Types seen live that the captures do not have
// ---------------------------------------------------------------------------

/// The meeting room of the live meeting of #71.
const fakeMeetingRoom = FakePlannerRoom(
  '10000000-0000-4000-8000-000000000201',
  'vergaderzaal',
);

/// Everyone at the school: the group of the live lesson-free day of #71.
const fakeEveryone = FakePlannerGroup('4069_1000', 'Iedereen');

/// A meeting (`planned-meetings`) in the shape of the live listing of #71,
/// anonymised: a class council (`BKR`) of 45 minutes, organised by a
/// colleague, in the meeting room, without classes or a course.
final fakeMeeting = FakePlannedElement(
  id: 'e0000000-0000-4000-8000-0000000000b1',
  type: 'planned-meetings',
  name: 'BKR 6A1',
  from: plannerTime(2026, 11, 9, 12, 0),
  to: plannerTime(2026, 11, 9, 12, 45),
  organisers: [fakePiet],
  rooms: [fakeMeetingRoom],
);

/// A lesson-free day (`planned-lesson-free-days`) in the shape of the live
/// listing of #71: the autumn holiday, one whole-day element from Monday
/// 2026-11-02 to Sunday 2026-11-08, for everyone, without an organiser (its
/// live line named none).
final fakeLessonFreeDay = FakePlannedElement(
  id: 'e0000000-0000-4000-8000-0000000000b2',
  type: 'planned-lesson-free-days',
  name: 'Herfstvakantie',
  from: plannerTime(2026, 11, 2),
  to: plannerTime(2026, 11, 8, 23, 59, 59),
  wholeDay: true,
  groups: [fakeEveryone],
);

/// The captures, served by [FakePlanner.loadCaptures].
extension FakePlannerCaptures on FakePlanner {
  /// Serves dartschool's captures: the week of 6A1 in its class planner,
  /// the colleagues' elements in their own planners, the own lesson and
  /// empty lesson hour in the own planner (`user/12_345_0`), every element
  /// with a room in that room's planner, and the search hits of the
  /// captures (the classes 6A1 and 6A2, three people called Janssens, the
  /// room 101, and a hit of a kind without a planner).
  void loadCaptures() {
    for (final element in [
      fakeSlot,
      fakeLesson,
      fakeAssignment,
      fakeGymLesson,
      fakeExcursion,
      fakeOwnLesson,
      fakeOwnSlot,
    ]) {
      add(
        element,
        calendars: {
          for (final group in element.groups) 'group/${group.id}',
          for (final user in element.organisers) 'user/${user.id}',
          for (final room in element.rooms) room.planner,
        }.toList(),
      );
    }
    addCalendar('user/$fakePlannerMe');
    hits.addAll([
      FakePlannerHit.group('4069_2001', '6A1', description: '6 Latijn 1'),
      FakePlannerHit.group('4069_2002', '6A2', description: '6 Latijn 2'),
      FakePlannerHit.user(
        const FakePlannerUser('4069_1001_0', 'Jan Janssens', 'Janssens Jan'),
      ),
      FakePlannerHit.user(
        const FakePlannerUser(
          '4069_3001_0',
          'Lotte Janssens',
          'Janssens Lotte',
        ),
        listedAs: 'Janssens Lotte • 6A1',
      ),
      FakePlannerHit.user(
        const FakePlannerUser('4069_1004_1', 'ELS JANSSENS', 'JANSSENS ELS'),
        description: 'Interimaris van Piet Peeters',
      ),
      FakePlannerHit.room(fakeRoom101),
      FakePlannerHit.other('4069_77', 'partner', 'Bibliotheek Springfield'),
    ]);
  }
}

// ---------------------------------------------------------------------------
// The workload view of dartschool's captures
// ---------------------------------------------------------------------------

const fake6C1 = FakePlannerGroup('4069_2004', '6C1');
const fake6C2 = FakePlannerGroup('4069_2005', '6C2');
const fake6D1 = FakePlannerGroup('4069_2006', '6D1');
const fake6D2 = FakePlannerGroup('4069_2007', '6D2');

/// A colleague who plans two assignments in the same hour.
const fakeAn = FakePlannerUser('4069_1005_0', 'An Claes', 'Claes An');

const fakeRoom104 = FakePlannerRoom(
  '10000000-0000-4000-8000-000000000104',
  '104',
);
const fakeRoom105 = FakePlannerRoom(
  '10000000-0000-4000-8000-000000000105',
  '105',
);

const _chemie = FakePlannerCourse(
  'c0000000-0000-4000-8000-000000000006',
  'chemie',
  ['CHEMI'],
);
const _economie = FakePlannerCourse(
  'c0000000-0000-4000-8000-000000000007',
  'economie',
  ['ECONO'],
);

/// The school's courses: every course of the captures, in the school's
/// course list ([FakePlanner.courseList]) by default.
const fakeSchoolCourses = [
  _wiskunde,
  _biologie,
  _nederlands,
  _lo,
  fakeInformatica,
  _chemie,
  _economie,
];

/// The assignments of dartschool's capture of the workload view of class
/// 6A1 in the week of 2026-10-05 (`test/planner_workload_test.dart` there),
/// besides [fakeAssignment] (its KO on Tuesday): on Monday a GO of six
/// classes, and an MB and a KO of one colleague in the same hour.
final fakeChemistryTest = FakePlannedElement(
  id: 'e0000000-0000-4000-8000-000000000012',
  type: 'planned-assignments',
  name: 'Toets: atoombouw',
  from: plannerTime(2026, 10, 5, 12, 50),
  to: plannerTime(2026, 10, 5, 13, 40),
  deadline: true,
  organisers: [fakeWim],
  groups: [fake6A1, fake6A2, fake6D2, fake6D1, fake6C2, fake6C1],
  courses: [_chemie],
  rooms: [fakeRoom104],
  assignmentType: FakeAssignmentType.go,
);
final fakeBringCalculator = FakePlannedElement(
  id: 'e0000000-0000-4000-8000-000000000013',
  type: 'planned-assignments',
  name: 'Rekenmachine meebrengen',
  from: plannerTime(2026, 10, 5, 9, 20),
  to: plannerTime(2026, 10, 5, 10, 10),
  deadline: true,
  organisers: [fakeAn],
  groups: [fake6A1, fake6A2],
  courses: [_economie],
  rooms: [fakeRoom105],
  assignmentType: FakeAssignmentType.mb,
);
final fakeBudgetTest = FakePlannedElement(
  id: 'e0000000-0000-4000-8000-000000000014',
  type: 'planned-assignments',
  name: 'Test: begroting',
  from: plannerTime(2026, 10, 5, 9, 20),
  to: plannerTime(2026, 10, 5, 10, 10),
  deadline: true,
  organisers: [fakeAn],
  groups: [fake6A1, fake6A2],
  courses: [_economie],
  rooms: [fakeRoom105],
  assignmentType: FakeAssignmentType.ko,
);

/// The workload view of the captures, served by
/// [FakePlannerWorkloadCaptures.loadWorkloadCaptures].
extension FakePlannerWorkloadCaptures on FakePlanner {
  /// Serves, on top of [FakePlannerCaptures.loadCaptures], dartschool's
  /// captures of the workload view: the school's six assignment types, and
  /// the assignments of 6A1 in the week of 2026-10-05 besides
  /// [fakeAssignment] ([fakeChemistryTest], [fakeBringCalculator],
  /// [fakeBudgetTest]), in the calendars of their classes, organisers and
  /// rooms. Every class has the setting `Geen limiet` and weight 0, as at
  /// the school seen live.
  void loadWorkloadCaptures() {
    assignmentTypes.addAll(FakeAssignmentType.school);
    for (final element in [
      fakeChemistryTest,
      fakeBringCalculator,
      fakeBudgetTest,
    ]) {
      add(
        element,
        calendars: {
          for (final group in element.groups) 'group/${group.id}',
          for (final user in element.organisers) 'user/${user.id}',
          for (final room in element.rooms) room.planner,
        }.toList(),
      );
    }
  }
}

// ---------------------------------------------------------------------------
// The Lesfiches module of dartschool's capture
// ---------------------------------------------------------------------------

/// The three lesfiches of dartschool's trimmed capture of the live
/// Lesfiches list (#88), owned by the fake's own account: a hidden lesson
/// lesfiche with the school's labels `JAAR 6` and `TRIMESTER 1` and no info.
final fakeLesficheLussen = FakeLesfiche(
  id: 'b0000000-0000-4000-8000-000000000001',
  name: 'Herhaling: lussen',
  isVisible: false,
  lastChanged: '2026-09-07 19:51:25',
  courses: [fakeInformatica],
  labels: ['JAAR 6', 'TRIMESTER 1'],
);

/// A visible assignment lesfiche (`KT Kleine Taak`) with public info and an
/// own label.
final fakeLesficheGame = FakeLesfiche(
  id: 'b0000000-0000-4000-8000-000000000002',
  name: 'Taak: een eigen spel',
  type: 'assignments',
  icon: 'flags_red_yellow',
  publicInfo: '<p>Dien je taak in via de digitale klas.</p>',
  lastChanged: '2025-09-05 11:30:28',
  courses: [fakeInformatica],
  ownLabels: ['Lussen'],
  assignmentType: FakeAssignmentType.kt,
);

/// A visible lesson lesfiche of two courses, without labels, with public
/// info and a (made-up) attachment.
final fakeLesficheFuncties = FakeLesfiche(
  id: 'b0000000-0000-4000-8000-000000000003',
  name: 'Functies',
  publicInfo: '<p>Hoofdstuk 4</p>',
  courses: [fakeInformatica, _chemie],
  attachments: [
    FakeLesficheAttachment(
      id: 'f0000000-0000-4000-8000-000000000040',
      fileName: 'hoofdstuk4.pdf',
      mimeType: 'application/pdf',
    ),
  ],
);

/// The lesson lesfiche of dartschool's trimmed capture of the detail of a
/// lesfiche (`test/lesson_content_write_test.dart` there, #129): public and
/// private info, the course informatica, a weblink that pupils see from the
/// end of the lesson, and a text file as an attachment that they never see.
final fakeLesficheDetailLesson = FakeLesfiche(
  id: 'b0000000-0000-4000-8000-000000000011',
  name: 'Lussen',
  publicInfo: '<p>Hoofdstuk 3</p>',
  privateInfo: '<p>Voor mij</p>',
  lastChanged: '2026-10-05 19:12:37',
  courses: [fakeInformatica],
  weblinks: [
    const FakeLesficheWeblink(
      id: 'e0000000-0000-4000-8000-000000000021',
      name: 'Oefeningen',
      url: 'https://example.com/oefeningen',
      option: 'at-end',
    ),
  ],
  attachments: [
    FakeLesficheAttachment(
      id: 'f0000000-0000-4000-8000-000000000031',
      fileName: 'lussen.txt',
      content: utf8.encode('dartschool test\n'),
      option: 'never',
    ),
  ],
);

/// The assignment lesfiche of the same capture (#129): the lesson's
/// content, of the school's type `KT Kleine Taak`, read at
/// `assignments/{id}`.
final fakeLesficheDetailAssignment = FakeLesfiche(
  id: 'b0000000-0000-4000-8000-000000000012',
  name: 'Lussen',
  type: 'assignments',
  publicInfo: '<p>Hoofdstuk 3</p>',
  privateInfo: '<p>Voor mij</p>',
  lastChanged: '2026-10-05 19:12:37',
  courses: [fakeInformatica],
  assignmentType: FakeAssignmentType.kt,
  weblinks: fakeLesficheDetailLesson.weblinks,
  attachments: fakeLesficheDetailLesson.attachments,
);

/// The Lesfiches module of the capture, served by
/// [FakePlannerLesficheCaptures.loadLesfiches].
extension FakePlannerLesficheCaptures on FakePlanner {
  /// Serves dartschool's capture of the Lesfiches list: [fakeLesficheLussen],
  /// [fakeLesficheGame] and [fakeLesficheFuncties], in that order.
  void loadLesfiches() => lesfiches.addAll([
    fakeLesficheLussen,
    fakeLesficheGame,
    fakeLesficheFuncties,
  ]);

  /// Serves the lesfiches of dartschool's capture of the detail (#129),
  /// after those there are: [fakeLesficheDetailLesson] and
  /// [fakeLesficheDetailAssignment].
  void loadLesficheDetails() => lesfiches.addAll([
    fakeLesficheDetailLesson,
    fakeLesficheDetailAssignment,
  ]);
}
