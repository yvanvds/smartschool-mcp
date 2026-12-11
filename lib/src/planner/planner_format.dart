import 'package:flutter_smartschool/flutter_smartschool.dart';

import '../goals/goals.dart';
import '../messages/html_to_text.dart';
import 'planner_access.dart';

// How the planner tools write the planner: dates and times in the time of
// this PC (Belgium), one line per element, the days of a period, and the
// detail of one element.

/// Info text longer than this is cut off, with a note.
const maxPlannerInfoLength = 20000;

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// [time] as `2026-10-05`, in the time of this PC.
String formatPlannerDate(DateTime time) {
  final local = time.toLocal();
  return '${local.year}-${_two(local.month)}-${_two(local.day)}';
}

/// [time] as `10:20`, in the time of this PC.
String formatPlannerClock(DateTime time) {
  final local = time.toLocal();
  return '${_two(local.hour)}:${_two(local.minute)}';
}

/// [time] as `2026-10-05 10:20`, in the time of this PC.
String formatPlannerTime(DateTime time) =>
    '${formatPlannerDate(time)} ${formatPlannerClock(time)}';

/// The day of [time] as `Monday 2026-10-05`, in the time of this PC.
String formatPlannerDay(DateTime time) =>
    '${_weekdays[time.toLocal().weekday - 1]} ${formatPlannerDate(time)}';

/// The day [time] falls on in the time of this PC, at midnight.
DateTime plannerDayOf(DateTime time) {
  final local = time.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// The period from [from] to [until] as a tool names it: `from Monday
/// 2026-10-05 to Friday 2026-10-09`, with the time of an end that is not the
/// start ([from]) or the end ([until]) of its day: `from Monday 2026-10-05
/// 08:00 to Monday 2026-10-05 12:00`.
String formatPlannerPeriod(DateTime from, DateTime until) =>
    'from ${_moment(from, end: false)} to ${_moment(until, end: true)}';

/// [time] as the start ([end] false) or end of a period: the day when it is
/// the start or the end of that day, else the day and the time.
String _moment(DateTime time, {required bool end}) {
  final wholeDay = end
      ? time.hour == 23 && time.minute == 59
      : time.hour == 0 && time.minute == 0;
  return wholeDay
      ? formatPlannerDay(time)
      : '${formatPlannerDay(time)} ${formatPlannerClock(time)}';
}

/// [elements] in time order: by start, then end, then name and id, so that
/// the order does not depend on the planner's.
List<PlannedElement> sortedByTime(Iterable<PlannedElement> elements) =>
    elements.toList()..sort((a, b) {
      final byStart = a.period.from.compareTo(b.period.from);
      if (byStart != 0) return byStart;
      final byEnd = a.period.to.compareTo(b.period.to);
      if (byEnd != 0) return byEnd;
      final byName = (a.name ?? '').compareTo(b.name ?? '');
      return byName != 0 ? byName : a.id.compareTo(b.id);
    });

/// [elements] per day they start on ([plannerDayOf]), the days in date
/// order and the elements of a day in time order ([sortedByTime]). Days
/// without elements are not in the map.
Map<DateTime, List<PlannedElement>> elementsByDay(
  Iterable<PlannedElement> elements,
) {
  final days = <DateTime, List<PlannedElement>>{};
  for (final element in sortedByTime(elements)) {
    days.putIfAbsent(plannerDayOf(element.period.from), () => []).add(element);
  }
  return days;
}

/// When [element] takes place, on the day it starts: `10:20–11:10`,
/// `08:30 (deadline)` for an assignment, `whole day`; with the date it ends
/// when that is another day.
String formatElementTime(PlannedElement element) {
  final PlannerPeriod(:from, :to, :wholeDay, :deadline) = element.period;
  if (deadline) return '${formatPlannerClock(from)} (deadline)';
  if (wholeDay) {
    // A whole day can end at midnight of the next day.
    final last = to.isAfter(from)
        ? to.subtract(const Duration(seconds: 1))
        : to;
    return plannerDayOf(last) == plannerDayOf(from)
        ? 'whole day'
        : 'whole day until ${formatPlannerDate(last)}';
  }
  return plannerDayOf(from) == plannerDayOf(to)
      ? '${formatPlannerClock(from)}–${formatPlannerClock(to)}'
      : '${formatPlannerClock(from)} until ${formatPlannerTime(to)}';
}

/// What a planned element is, as the planner tools name it and count it:
/// the kinds they name, and [other] for every other type, also one the
/// library does not know.
enum PlannedElementKind {
  lesson('lesson', 'lessons', PlannedElementType.lesson),
  assignment('assignment', 'assignments', PlannedElementType.assignment),
  emptyLessonHour(
    'empty lesson hour',
    'empty lesson hours',
    PlannedElementType.placeholder,
  ),

  /// A lesson cluster of a year plan planned for classes over a period
  /// (`planned-lesson-clusters`, #196): whole days, linked to its cluster.
  lessonCluster(
    'planned lesson cluster',
    'planned lesson clusters',
    PlannedElementType.lessonCluster,
  ),

  /// A lesson hour of a planned lesson cluster (`planned-lesson-cluster-
  /// moments`, #196): in its period, the planner shows the lesson hours of
  /// its classes and course as these instead of empty lesson hours.
  lessonClusterMoment(
    'lesson cluster moment',
    'lesson cluster moments',
    PlannedElementType.lessonClusterMoment,
  ),

  /// An appointment (`planned-meetings`, "Afspraak" in the planner's `+`
  /// menu): an own one, such as `plan_appointment` adds (#237), or one that
  /// others plan with the user in it, such as a class council (seen live in
  /// #71). [formatElementKind] marks a private one.
  appointment('appointment', 'appointments', PlannedElementType.meeting),

  /// An own to-do (`planned-to-dos`, "Eigen to-do" in the planner's `+`
  /// menu), such as `plan_todo` adds (#238): a task of the user's, shown in
  /// the planner's to-do column on its day. [formatElementKind] marks a done
  /// one.
  toDo('to-do', "to-do's", PlannedElementType.toDo),

  /// A lesson-free day, such as a holiday (`planned-lesson-free-days`, seen
  /// live in #71). One element can run over several days: the autumn
  /// holiday was one element of a week.
  lessonFreeDay(
    'lesson-free day',
    'lesson-free days',
    PlannedElementType.lessonFreeDay,
  ),

  /// Every other type. A line names it by the planner's name for it
  /// ([formatElementKind]).
  other('other', 'other', null);

  const PlannedElementKind(this.singular, this.plural, this.type);

  final String singular;
  final String plural;

  /// The element type, or null for [other].
  final PlannedElementType? type;

  /// The kind of [element].
  static PlannedElementKind of(PlannedElement element) => values.firstWhere(
    (kind) => kind.type == element.type,
    orElse: () => other,
  );

  /// `1 appointment`, `2 appointments`.
  String count(int count) => '$count ${count == 1 ? singular : plural}';
}

/// What [element] is: `lesson`, `assignment KO Kleine Overhoring` (with its
/// type), `empty lesson hour`, `appointment` (`appointment (private)` for a
/// private one, [PlannedElement.isPrivate]), `to-do` (`to-do (done)` for a
/// done one, [PlannedElement.isResolved]), `lesson-free day`, or the
/// planner's name of any other type (`planned-school-activities`).
String formatElementKind(PlannedElement element) =>
    switch (PlannedElementKind.of(element)) {
      PlannedElementKind.assignment => [
        'assignment',
        if (element.assignmentType case final type?) formatAssignmentType(type),
      ].where((part) => part.isNotEmpty).join(' '),
      PlannedElementKind.appointment =>
        element.isPrivate ?? false ? 'appointment (private)' : 'appointment',
      PlannedElementKind.toDo =>
        element.isResolved ?? false ? 'to-do (done)' : 'to-do',
      PlannedElementKind.other => element.typeName,
      final kind => kind.singular,
    };

/// [type], an assignment type, as the planner shows it: its abbreviation and
/// name, `KO Kleine Overhoring`, or the one it has.
String formatAssignmentType(PlannerAssignmentType type) => [
  if (type.abbreviation.isNotEmpty) type.abbreviation,
  if (type.name.isNotEmpty) type.name,
].join(' ');

/// The name of [element], or null when it has none (an empty lesson hour).
String? elementName(PlannedElement element) {
  final name = element.name?.trim() ?? '';
  return name.isEmpty ? null : name;
}

/// The names of [items] that are not empty, joined with `, `.
String _names<T>(Iterable<T> items, String Function(T item) name) => [
  for (final item in items)
    if (name(item).trim() case final text when text.isNotEmpty) text,
].join(', ');

/// The courses of [element], joined: `wiskunde`.
String elementCourses(PlannedElement element) =>
    _names(element.courses, (course) => course.name);

/// The classes (and other groups) of [element], joined: `6A1, 6A2`.
String elementClasses(PlannedElement element) =>
    _names(element.participantGroups, (group) => group.name);

/// The people who organise [element], joined: `Piet Peeters`.
String elementOrganisers(PlannedElement element) =>
    _names(element.organiserUsers, (user) => user.name);

/// The rooms of [element], rooms of the school with a planner of their own
/// (not its places, [elementPlaces]), by their titles.
List<String> elementRooms(PlannedElement element) => [
  for (final location in element.locations)
    if (!location.isText && location.title.trim().isNotEmpty)
      location.title.trim(),
];

/// The places of [element]: its text locations ([PlannerLocation.isText],
/// dartschool#268), a free text the planner's location picker takes
/// instead of a room (such as `Sporthal`), which has no planner of its own.
List<String> elementPlaces(PlannedElement element) => [
  for (final location in element.locations)
    if (location.isText && location.title.trim().isNotEmpty)
      location.title.trim(),
];

/// Where [element] takes place: `room 101`, `rooms 101, 102`, `place
/// Sporthal`, `room 101, place Sporthal`, or null for none. A place is a
/// free text, not a room ([elementPlaces]).
String? elementLocations(PlannedElement element) {
  String named(String one, List<String> names) =>
      '${names.length == 1 ? one : '${one}s'} ${names.join(', ')}';
  final rooms = elementRooms(element);
  final places = elementPlaces(element);
  final parts = [
    if (rooms.isNotEmpty) named('room', rooms),
    if (places.isNotEmpty) named('place', places),
  ];
  return parts.isEmpty ? null : parts.join(', ');
}

/// One line describing [element]: time, kind, name, course, classes, by
/// whom (the organisers, leaving out [ownUserId]), rooms and places
/// ([elementLocations]) and id.
///
/// For example `10:20–11:10 | lesson | Erfelijkheid | biologie | 6A1, 6A2 |
/// by Wim Willems | room 103 | id planned-lessons/4069/e0000000-…`. An empty
/// lesson hour has no name.
String formatElementLine(PlannedElement element, {String? ownUserId}) {
  final organisers = _names(
    element.organiserUsers.where((user) => user.id != ownUserId),
    (user) => user.name,
  );
  return [
    formatElementTime(element),
    formatElementKind(element),
    ?elementName(element),
    if (momentClusters(element) case final clusters?)
      'of planned lesson cluster $clusters',
    if (elementCourses(element) case final courses when courses.isNotEmpty)
      courses,
    if (elementClasses(element) case final classes when classes.isNotEmpty)
      classes,
    if (organisers.isNotEmpty) 'by $organisers',
    ?elementLocations(element),
    'id ${PlannedElementRef.of(element)}',
  ].join(' | ');
}

/// [element] in a few words, for the result of a write: its kind and name,
/// its day and time, and its classes and course, like `lesson "Lussen" on
/// Friday 2026-11-20 11:10–12:00 (6A1, 6A2, informatica)` or `empty lesson
/// hour on Friday 2026-11-20 11:10–12:00 (6A1, 6A2, informatica)`.
String formatElementSummary(PlannedElement element) {
  final about = [
    elementClasses(element),
    elementCourses(element),
  ].where((part) => part.isNotEmpty).join(', ');
  final clusters = element.plannedLessonClusters ?? const [];
  return [
    formatElementKind(element),
    if (elementName(element) case final name?) '"$name"',
    if (element.type == PlannedElementType.lessonClusterMoment &&
        clusters.isNotEmpty)
      'of ${[for (final cluster in clusters) '"${elementName(cluster) ?? '(no name)'}"'].join(', ')}',
    if (element.type == PlannedElementType.lessonCluster)
      formatPlannerPeriod(element.period.from, element.period.to)
    else
      'on ${formatPlannerDay(element.period.from)} '
          '${formatElementTime(element)}',
    if (about.isNotEmpty) '($about)',
  ].join(' ');
}

/// The planned lesson clusters a lesson cluster moment [element] belongs
/// to ([PlannedElement.plannedLessonClusters], #196), each by its name and
/// id, like `Lussen (planned-lesson-clusters/4069/…)`, joined; null for an
/// element that names none.
String? momentClusters(PlannedElement element) {
  final clusters = element.plannedLessonClusters ?? const [];
  if (clusters.isEmpty) return null;
  return [
    for (final cluster in clusters)
      '${elementName(cluster) ?? '(no name)'} '
          '(${PlannedElementRef.of(cluster)})',
  ].join(', ');
}

/// One line describing [planned], a planned lesson cluster (#196), as
/// `list_planned_lesson_clusters` lists it: its name (that of its cluster),
/// its days, course, classes and id. For example `Lussen | from Monday
/// 2026-11-16 to Friday 2026-11-20 | informatica | 6A1 | id
/// planned-lesson-clusters/4069/…`.
String formatPlannedClusterLine(PlannedElement planned) => [
  elementName(planned) ?? '(no name)',
  formatPlannerPeriod(planned.period.from, planned.period.to),
  if (elementCourses(planned) case final courses when courses.isNotEmpty)
    courses,
  if (elementClasses(planned) case final classes when classes.isNotEmpty)
    classes,
  'id ${PlannedElementRef.of(planned)}',
].join(' | ');

/// The names of the lesfiches the planner planned of a planned lesson
/// cluster's content ([PlannedLessonCluster.plannedContent], the planner's
/// `plannedLessonClusterContent`), in their order (`position`); an entry
/// without a name is left out.
List<String> plannedClusterContent(PlannedLessonCluster planned) {
  final entries = [
    for (final (index, entry) in planned.plannedContent.indexed)
      if (entry case {'name': final String name} when name.trim().isNotEmpty)
        (
          position: switch (entry['position']) {
            final num position => position,
            _ => index,
          },
          name: name.trim(),
        ),
  ]..sort((a, b) => a.position.compareTo(b.position));
  return [for (final entry in entries) entry.name];
}

/// The name of [calendar] as the elements of it tell it: the class, the
/// person or the room the elements name with that calendar's id; null when
/// none does.
String? plannerName(
  PlannerCalendar calendar,
  Iterable<PlannedElement> elements,
) {
  for (final element in elements) {
    final name = switch (calendar.type) {
      PlannerCalendarType.group => [
        ...element.participantGroups,
        ...element.organiserGroups,
      ].where((group) => group.id == calendar.id).firstOrNull?.name,
      PlannerCalendarType.user => [
        ...element.organiserUsers,
        ...element.participantUsers,
      ].where((user) => user.id == calendar.id).firstOrNull?.name,
      // A place (a text location) has no planner: its calendar throws.
      PlannerCalendarType.location =>
        element.locations
            .where(
              (location) => !location.isText && location.calendar == calendar,
            )
            .firstOrNull
            ?.title,
    };
    if (name != null && name.trim().isNotEmpty) return name.trim();
  }
  return null;
}

/// [html], an info text of the planner, as plain text, like a message
/// body; cut off at [maxPlannerInfoLength] characters with a note.
String plannerInfoText(String html) {
  final text = htmlToText(html).trim();
  if (text.length <= maxPlannerInfoLength) return text;
  return '${text.substring(0, maxPlannerInfoLength).trimRight()}\n'
      '[Cut off: showing the first $maxPlannerInfoLength of ${text.length} '
      'characters.]';
}

/// Whether an element of [type] has one info, without pupils or a private
/// info: an appointment (dartschool#266), whose `info` follows its public
/// info, and a to-do (dartschool#267), which has only a public info.
/// [formatElementDetail] shows it as its `Info`, not as what pupils see.
bool hasSingleInfo(PlannedElementType type) =>
    type == PlannedElementType.meeting || type == PlannedElementType.toDo;

/// Whether [element], a to-do, is done ([PlannedElement.isResolved]), as
/// `read_planned_element` says it: `yes` or `no`; null for an element that
/// is not a to-do, or a to-do without a status.
String? formatToDoDone(PlannedElement element) =>
    element.type != PlannedElementType.toDo
    ? null
    : switch (element.isResolved) {
        true => 'yes',
        false => 'no',
        null => null,
      };

/// [element]'s privacy (an appointment's, [PlannedElement.isPrivate]), as
/// `read_planned_element` explains it; null for an element without one.
String? formatPlannerPrivacy(PlannedElement element) =>
    switch (element.isPrivate) {
      true => 'private (hidden from others who can see the planners it is in)',
      false => 'standard (everyone who can see the planners it is in sees it)',
      null => null,
    };

/// [detail] as text: what its list line says, one field per line (its
/// rooms and its places apart, [elementRooms] and [elementPlaces], the
/// privacy of an appointment, [formatPlannerPrivacy], and whether a to-do is
/// done, [formatToDoDone]), then its labels, its attachments and weblinks
/// (one line each, with when pupils see it: [formatPlannerVisibility]), with
/// [goals] its learning goals as the goal selector names them
/// ([formatNamedGoals], #186: `Goals: none` only for a lesson), and its
/// public and private info as plain text (an appointment and a to-do their
/// one info, [hasSingleInfo]).
///
/// What `read_planned_element` answers (with [goals]), and what the planner
/// writes give back (without: they do not name them).
String formatElementDetail(PlannedElementDetail detail, {NamedGoals? goals}) {
  final placeholder = detail.type == PlannedElementType.placeholder;
  final assignment = detail.type == PlannedElementType.assignment;
  final moment = detail.type == PlannedElementType.lessonClusterMoment;
  final rooms = [
    for (final location in detail.locations)
      if (!location.isText) _roomWithPlanner(location),
  ];
  final places = elementPlaces(detail);
  final plannedClusters = detail.plannedLessonClusters ?? const [];
  final organisers = elementOrganisers(detail);
  final people = _names(detail.participantUsers, (user) => user.name);
  final labels = _names(
    detail.labels ?? const <PlannerLabel>[],
    (label) => label.text,
  );
  String visible(String text, PlannerVisibility? visibility) =>
      visibility == null
      ? text
      : '$text | visible to pupils: '
            '${formatPlannerVisibility(visibility, detail)}';
  final attachments = [
    for (final attachment in detail.attachments ?? const <PlannerAttachment>[])
      if (attachment.name.trim() case final name when name.isNotEmpty)
        visible(name, attachment.visibility),
  ];
  final weblinks = [
    for (final weblink in detail.weblinks ?? const <PlannerWeblink>[])
      if (_weblink(weblink) case final text when text.isNotEmpty)
        visible(text, weblink.visibility),
  ];
  String info(String html) {
    final text = plannerInfoText(html);
    return text.isEmpty ? '(none)' : text;
  }

  return [
    'Planner element ${PlannedElementRef.of(detail)}',
    'Kind: ${formatElementKind(detail)}',
    if (!placeholder && !(moment && elementName(detail) == null))
      'Name: ${elementName(detail) ?? '(no name)'}',
    if (detail.type == PlannedElementType.lessonCluster)
      'When: ${formatPlannerPeriod(detail.period.from, detail.period.to)}'
    else
      'When: ${formatPlannerDay(detail.period.from)} '
          '${formatElementTime(detail)}',
    if (elementCourses(detail) case final courses when courses.isNotEmpty)
      'Course: $courses',
    if (elementClasses(detail) case final classes when classes.isNotEmpty)
      'Classes: $classes',
    if (people.isNotEmpty) 'People: $people',
    if (organisers.isNotEmpty) 'Organised by: $organisers',
    if (rooms.isNotEmpty)
      '${rooms.length == 1 ? 'Room' : 'Rooms'}: ${rooms.join(', ')}',
    if (places.isNotEmpty)
      '${places.length == 1 ? 'Place' : 'Places'}: ${places.join(', ')}',
    if (formatPlannerPrivacy(detail) case final privacy?) 'Privacy: $privacy',
    if (formatToDoDone(detail) case final done?) 'Done: $done',
    if (assignment) ...[
      if (detail.visibleFrom case final visible?)
        'Visible to pupils from: ${formatPlannerTime(visible)}',
      if (detail.isAnnounced case final announced?)
        'Announced: ${announced ? 'yes' : 'no'}',
      if (detail.resolvedStatus case final status?) 'Status: $status',
    ],
    if (detail case PlannedLessonCluster(
      :final lessonCluster,
      :final isCrossCurricular,
    )) ...[
      if (lessonCluster != null)
        'Planned from: the lesson cluster ${lessonCluster.id} of the year '
            'plan ${lessonCluster.teachingAssignment.id} (read_year_plan '
            'shows it, with year_plan and cluster these ids); it stays '
            'linked to it',
      if (isCrossCurricular) 'Across courses: yes',
      if (plannedClusterContent(detail) case final content
          when content.isNotEmpty) ...[
        'Lesfiches planned, in order:',
        for (final (index, name) in content.indexed) '${index + 1}. $name',
      ],
    ],
    if (plannedClusters.isNotEmpty) ...[
      'Moment of the planned lesson ${plannedClusters.length == 1 ? 'cluster' : 'clusters'}:',
      for (final cluster in plannedClusters)
        '- ${formatPlannedClusterLine(cluster)}',
    ],
    if (labels.isNotEmpty) 'Labels: $labels',
    if (attachments.isNotEmpty) ...[
      'Attachments:',
      for (final attachment in attachments) '- $attachment',
    ],
    if (weblinks.isNotEmpty) ...[
      'Weblinks:',
      for (final weblink in weblinks) '- $weblink',
    ],
    if (goals != null &&
        (goals.refs.isNotEmpty || detail.type == PlannedElementType.lesson))
      ...formatNamedGoals(goals),
    if (hasSingleInfo(detail.type)) ...[
      '',
      'Info:',
      info(detail.publicInfo),
    ] else if (!placeholder) ...[
      '',
      'Public info (what pupils see):',
      info(detail.publicInfo),
      '',
      'Private info (hidden from pupils, but colleagues who can read this '
          'element see it too):',
      info(detail.privateInfo),
    ],
  ].join('\n');
}

/// [room], a room of an element, as `read_planned_element` names it: its
/// title and its planner id, which `list_planner` and an appointment's
/// `rooms` take, like `101 (location/4069_<id>)`; by its title only when
/// its id makes no planner id.
String _roomWithPlanner(PlannerLocation room) {
  final title = room.title.trim().isEmpty ? '(no name)' : room.title.trim();
  try {
    return '$title (${formatPlannerId(room.calendar)})';
  } on ArgumentError {
    return title;
  }
}

/// When pupils see an attachment or a weblink of [element] ([visibility]),
/// counted from [element] itself: `always`, `never`, `from the start of the
/// lesson`, `from the end of the lesson`, `from 3 days after the end of the
/// lesson` (`the assignment` for an assignment); an option the library does
/// not know by the planner's name for it.
String formatPlannerVisibility(
  PlannerVisibility visibility,
  PlannedElement element,
) {
  final of = switch (element.type) {
    PlannedElementType.lesson => 'the lesson',
    PlannedElementType.assignment => 'the assignment',
    _ => 'the element',
  };
  final days = visibility.daysAfterEnd;
  return switch (visibility.option) {
    PlannerVisibilityOption.always => 'always',
    PlannerVisibilityOption.never => 'never',
    PlannerVisibilityOption.atStart => 'from the start of $of',
    PlannerVisibilityOption.atEnd => 'from the end of $of',
    PlannerVisibilityOption.daysAfterEnd => switch (days) {
      null => 'some days after the end of $of (the planner gave no number)',
      1 => 'from 1 day after the end of $of',
      _ => 'from $days days after the end of $of',
    },
    PlannerVisibilityOption.other =>
      'as the planner\'s option "${visibility.optionName}"'
          '${days == null ? '' : ' with $days days'}, which this server does '
          'not know',
  };
}

/// [weblink] as `name (url)`, or the one of the two it has; empty when it
/// has neither.
String _weblink(PlannerWeblink weblink) {
  final name = weblink.name.trim();
  final url = weblink.url.trim();
  if (name.isEmpty || url.isEmpty) return '$name$url';
  return '$name ($url)';
}
