import 'package:dart_mcp/server.dart';
import 'package:flutter_smartschool/flutter_smartschool.dart';

import '../goals/goals.dart';
import '../log.dart';
import '../messages/message_filter.dart';
import '../problems.dart';
import '../session.dart';
import '../tools/server_tool.dart';
import '../uploads/local_files.dart';
import 'planner_access.dart';
import 'planner_format.dart';

// Changing the user's own planner, shared by the planner tools that write
// (`plan_lesson`, `plan_lesfiche`, `edit_planned_element`, `clear_lesson`,
// `plan_assignment`, `trash_assignment`, `plan_appointment`,
// `trash_appointment`, `plan_todo`, `mark_todo`, `trash_todo`): the info
// texts Claude writes, as HTML; the empty lesson hour a fill takes; the
// lesson hour, the classes and the type of a new assignment; the period of
// an element of the own planner that has no lesson hour (an appointment, a
// to-do); the fill of a lesson hour itself; the move of an own element to
// the planner's trash; and how a write the planner refused or did not
// confirm is reported.
//
// The library does the checks before each write (the element is the user's
// own and its capabilities allow the change, a lesson hour is still empty in
// the period it was read with, an assignment type is one of the school's),
// sends the fill of a lesson hour, the clear of a lesson, and the create and
// the trash of an assignment once, never again after logging in again, and
// throws a [SmartschoolPlannerSaveUnconfirmedError] when the planner's answer
// does not confirm a write that went out. That is why repeating a write's
// action, as [SmartschoolSession.run] does when Smartschool refused the
// session, cannot make a change twice: a refused session means the write was
// not carried out, the repeat reads the element again (a lesson hour that was
// filled meanwhile is gone), and an unconfirmed write is not a refused
// session, so it is not repeated.

/// What a write tool says after a change: the planner's list lags behind,
/// its detail does not (dartschool#84).
const plannerListLagNote =
    'For a few seconds after a change list_planner can still show the old '
    'state; read_planned_element shows the new state at once.';

/// [text], plain text that Claude writes for an info of the planner (what
/// pupils see, or the private info), as the simple HTML the planner's own
/// editor makes: one `<p>` per paragraph (a blank line between two), and
/// `<br />` for a single line break.
///
/// `&`, `<` and `>` are escaped, so HTML in [text] shows as text and never
/// becomes markup. Quotes are left as they are: they are not markup in text
/// content, and the planner keeps them as quotes (it answers `&quot;` and
/// `&#39;` as `"` and `'`, seen live). So the HTML is the info as the
/// planner keeps it. White space around a paragraph or a line is left out.
/// Text that is empty or white space only is `""`: no info.
String plainTextToHtml(String text) {
  final paragraphs = text
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split(RegExp(r'\n[ \t]*\n'));
  return [
    for (final paragraph in paragraphs)
      if (paragraph.trim() case final lines when lines.isNotEmpty)
        '<p>${lines.split('\n').map(_line).join('<br />')}</p>',
  ].join();
}

String _line(String line) => line
    .trim()
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

/// [value], the argument [name] of a tool, as the id of an empty lesson
/// hour as `list_planner` prints it: `planned-placeholders/4069/<id>`.
///
/// Throws a [ToolError] that says what to use instead for anything else (a
/// lesson, an assignment, an id that is not an element id), so that it
/// never goes into a request.
PlannedElementRef emptyHourArgument(Object? value, {String name = 'hour'}) {
  final hour = PlannedElementRef.parse(value, name: name);
  if (hour.type == PlannedElementType.placeholder) return hour;
  final what = switch (hour.type) {
    PlannedElementType.lesson =>
      'a lesson, not an empty lesson hour: change a lesson with '
          'edit_planned_element, or empty its hour first with clear_lesson',
    PlannedElementType.assignment => 'an assignment, not an empty lesson hour',
    _ => 'a ${hour.typeName}, not an empty lesson hour',
  };
  throw ToolError(
    '$name must be an empty lesson hour of your own planner, as list_planner '
    '(planner me) shows it, with an id like planned-placeholders/4069/…; '
    '$hour is $what. Nothing was sent.',
  );
}

/// [value], the argument [name] of a tool, as the id of a lesson hour as
/// `list_planner` prints it: an empty lesson hour
/// (`planned-placeholders/4069/<id>`) or a lesson
/// (`planned-lessons/4069/<id>`), which an assignment is planned in.
///
/// Throws a [ToolError] for anything else (an assignment, another kind of
/// element, an id that is not an element id), so that it never goes into a
/// request.
PlannedElementRef lessonHourArgument(Object? value, {String name = 'hour'}) {
  final hour = PlannedElementRef.parse(value, name: name);
  if (hour.type == PlannedElementType.placeholder ||
      hour.type == PlannedElementType.lesson) {
    return hour;
  }
  final what = hour.type == PlannedElementType.assignment
      ? 'an assignment'
      : 'a ${hour.typeName}';
  throw ToolError(
    '$name must be a lesson hour of your own planner, as list_planner '
    '(planner me) shows it: an empty lesson hour '
    '(planned-placeholders/4069/…) or a lesson (planned-lessons/4069/…); '
    '$hour is $what. Nothing was sent.',
  );
}

/// [value], the optional argument [name] of a tool: some of the classes of
/// a lesson hour, each by its name as `list_planner` shows it (`6A1`) or by
/// its planner id (`group/4069_2001`); null when it is absent. Without the
/// white space around an item, and without duplicates (ignoring case), in
/// the order given.
///
/// Throws a [ToolError] for an empty list, or an item that is not a text
/// with something in it, so that it never goes into a request.
/// [lessonHourClasses] matches the items with the hour's classes.
List<String>? lessonHourClassesArgument(
  Object? value, {
  String name = 'classes',
}) {
  if (value == null) return null;
  final items = value is List ? value : [value];
  final classes = <String>[];
  for (final item in items) {
    final text = item is String ? item.trim() : '';
    if (text.isEmpty) {
      throw ToolError(
        'each item of $name must be a class of the lesson hour, by its name '
        'as list_planner shows it (like 6A1) or its planner id (like '
        'group/4069_2001); ${item is String ? '"$item"' : '$item'} is not. '
        'Nothing was sent.',
      );
    }
    if (!classes.any((known) => known.toLowerCase() == text.toLowerCase())) {
      classes.add(text);
    }
  }
  if (classes.isEmpty) {
    throw ToolError(
      '$name is empty: name some of the classes of the lesson hour, or leave '
      '$name out for all of them. Nothing was sent.',
    );
  }
  return classes;
}

/// The classes of [hour], a lesson hour that an assignment is planned in:
/// all of them when [wanted] is null, else those that [wanted] names
/// ([lessonHourClassesArgument]), in that order. A class is named by its
/// name (ignoring case) or its planner id, `group/4069_2001` or `4069_2001`.
///
/// Throws a [ToolError] when [hour] has no classes, or when [wanted], the
/// argument [name], names a class that is not one of [hour]'s: an
/// assignment is only planned for the classes of its hour.
List<PlannerGroup> lessonHourClasses(
  PlannedElement hour,
  List<String>? wanted, {
  String name = 'classes',
}) {
  final classes = hour.participantGroups;
  if (classes.isEmpty) {
    throw ToolError(
      'The ${formatElementSummary(hour)} has no classes, so it cannot get an '
      'assignment: plan it in a lesson hour of the classes.',
    );
  }
  if (wanted == null) return classes;
  final chosen = <PlannerGroup>[];
  final others = <String>[];
  for (final item in wanted) {
    final text = item.toLowerCase();
    final match = classes
        .where(
          (group) =>
              group.name.trim().toLowerCase() == text ||
              group.id.toLowerCase() == text ||
              'group/${group.id}'.toLowerCase() == text,
        )
        .firstOrNull;
    if (match == null) {
      others.add('"$item"');
    } else if (!chosen.contains(match)) {
      chosen.add(match);
    }
  }
  if (others.isNotEmpty) {
    // The planner id as formatPlannerId writes it, without
    // PlannerCalendar's check of the id.
    final named = [
      for (final group in classes) '${group.name} (group/${group.id})',
    ];
    throw ToolError(
      '$name holds ${_and(others)}, which ${others.length == 1 ? 'is not a '
                'class' : 'are not classes'} of the '
      '${formatElementSummary(hour)}. Its classes are ${_and(named)}: name '
      'some of those, or leave $name out for all of them.',
    );
  }
  return chosen;
}

/// The assignment type of [types], the school's, that [value], the argument
/// [name] of a tool, names: by its abbreviation (`KO`), its name (`Kleine
/// Overhoring`) or both as the tools write them (`KO Kleine Overhoring`),
/// ignoring case and extra white space. An abbreviation is matched first,
/// then a name, then both.
///
/// Throws a [ToolError] that lists the school's types when [value] names
/// none of them, or more than one.
PlannerAssignmentType assignmentTypeArgument(
  Object? value,
  List<PlannerAssignmentType> types, {
  String name = 'type',
}) {
  String normal(String text) =>
      text.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  final wanted = value is String ? normal(value) : '';
  final schoolTypes = schoolAssignmentTypes(types);
  if (wanted.isNotEmpty) {
    for (final label in <String Function(PlannerAssignmentType type)>[
      (type) => type.abbreviation,
      (type) => type.name,
      formatAssignmentType,
    ]) {
      final matches = [
        for (final type in types)
          if (normal(label(type)) == wanted) type,
      ];
      if (matches.length == 1) return matches.single;
      if (matches.length > 1) {
        throw ToolError(
          '$name "$value" names ${matches.length} assignment types '
          '(${matches.map(formatAssignmentType).join(', ')}): pass its '
          'abbreviation and name together, as list_class_assignments lists '
          'it. $schoolTypes',
        );
      }
    }
  }
  throw ToolError(
    '$name ${value is String ? '"$value"' : '$value'} is not one of the '
    'school\'s assignment types: pass one by its abbreviation or its name. '
    '$schoolTypes',
  );
}

/// [types], the school's assignment types, in a sentence for an error about
/// a type: `The school's assignment types are GO Grote Overhoring, KO Kleine
/// Overhoring.`, or that the planner lists none.
String schoolAssignmentTypes(List<PlannerAssignmentType> types) => types.isEmpty
    ? 'The planner lists no assignment types for the school.'
    : 'The school\'s assignment types are '
          '${types.map(formatAssignmentType).join(', ')}.';

/// `a`, `a and b`, `a, b and c`.
String _and(List<String> items) => items.length < 2
    ? items.join()
    : '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';

/// The period of an element of the own planner that has no lesson hour,
/// such as an appointment (#237) or a to-do (#238), as the library's writes
/// take it: from [from] to [until] (its `to`), or the whole days from the
/// day of [from] to that of [until] when [wholeDay] is set.
typedef OwnPeriod = ({DateTime from, DateTime until, bool wholeDay});

final _dayOnly = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// The `from` and `until` arguments of a tool that plans or moves an
/// element of the own planner without a lesson hour (an appointment, #237;
/// a to-do, #238), as an [OwnPeriod], in the time of this PC
/// (Smartschool's):
/// - `from` a date and time like `2027-01-18 13:40`, and `until` one after
///   it: those hours. With [defaultLength], `until` may be left out: it is
///   then [defaultLength] after `from` (a to-do's 30 minutes, as the
///   planner's web client makes one).
/// - `from` a day like `2027-01-18`: whole days, from that day to the day
///   `until` (a day too, not before it), by default that of `from`.
///
/// Throws a [ToolError] that says what to fix for anything else, before
/// anything is sent: no `from`, a date that is not one, a day and a time
/// mixed, no `until` for hours (without [defaultLength]), or `until` not
/// after `from` (for whole days: a day before it).
OwnPeriod ownPeriodArguments(
  Map<String, Object?> arguments, {
  Duration? defaultLength,
}) {
  DateTime parse(String name, String text) {
    try {
      return parseDateArgument(name, text);
    } on ToolError catch (error) {
      throw ToolError('${error.message} $nothingSent');
    }
  }

  final fromText = switch (arguments['from']) {
    final String text => text.trim(),
    _ => '',
  };
  if (fromText.isEmpty) {
    throw ToolError(
      'from is missing: pass the start, like 2027-01-18 13:40, or a day like '
      '2027-01-18 for a whole day. $nothingSent',
    );
  }
  final untilText = switch (arguments['until']) {
    final String text => text.trim(),
    _ => '',
  };
  final from = parse('from', fromText);
  if (_dayOnly.hasMatch(fromText)) {
    if (untilText.isEmpty) return (from: from, until: from, wholeDay: true);
    if (!_dayOnly.hasMatch(untilText)) {
      parse('until', untilText);
      throw ToolError(
        'from is a day ($fromText), for whole days, but until has a time '
        '($untilText): pass a day as until too, for whole days to that day, '
        'or a date and time as both from and until, for those hours. '
        '$nothingSent',
      );
    }
    final until = parse('until', untilText);
    if (until.isBefore(from)) {
      throw ToolError(
        'until ($untilText) is a day before from ($fromText): pass the first '
        'day as from and the last as until. $nothingSent',
      );
    }
    return (from: from, until: until, wholeDay: true);
  }
  if (untilText.isEmpty && defaultLength != null) {
    return (from: from, until: from.add(defaultLength), wholeDay: false);
  }
  if (untilText.isEmpty) {
    throw ToolError(
      'until is missing: pass the end, like ${formatPlannerDate(from)} '
      '${formatPlannerClock(from.add(const Duration(hours: 1)))}, as a date '
      'and time as from is. For whole days, pass days as from and until, '
      'like ${formatPlannerDate(from)}. $nothingSent',
    );
  }
  if (_dayOnly.hasMatch(untilText)) {
    throw ToolError(
      'from has a time ($fromText), but until is a day ($untilText): pass a '
      'date and time as until too, for those hours, or a day as both from '
      'and until, for whole days. $nothingSent',
    );
  }
  final until = parse('until', untilText);
  if (!until.isAfter(from)) {
    throw ToolError(
      'until ($untilText) is not after from ($fromText): pass the start as '
      'from and the end as until. $nothingSent',
    );
  }
  return (from: from, until: until, wholeDay: false);
}

/// [period] in a few words, as [formatElementSummary] writes the time of an
/// element: `on Monday 2027-01-18 13:40–15:20`, `on Monday 2027-01-18 (whole
/// day)`, `from Monday 2027-01-18 to Tuesday 2027-01-19 (whole days)`, or
/// `from Monday 2027-01-18 13:40 to Tuesday 2027-01-19 09:00`.
String formatOwnPeriod(OwnPeriod period) {
  final (:from, :until, :wholeDay) = period;
  final sameDay = plannerDayOf(from) == plannerDayOf(until);
  if (wholeDay) {
    return sameDay
        ? 'on ${formatPlannerDay(from)} (whole day)'
        : 'from ${formatPlannerDay(from)} to ${formatPlannerDay(until)} '
              '(whole days)';
  }
  return sameDay
      ? 'on ${formatPlannerDay(from)} ${formatPlannerClock(from)}–'
            '${formatPlannerClock(until)}'
      : 'from ${formatPlannerDay(from)} ${formatPlannerClock(from)} to '
            '${formatPlannerDay(until)} ${formatPlannerClock(until)}';
}

/// Whether [element] is in [period] already, as the library compares a
/// period before it sends a change of it, and sends nothing when it is
/// (`PlannerService.rescheduleMeeting`): the same moments, or whole days
/// from the same first to the same last day, whatever their hours (the
/// planner keeps an appointment's whole day at its own hours, `08:00` to
/// `08:30` live).
bool isInOwnPeriod(PlannedElement element, OwnPeriod period) {
  final PlannerPeriod(:from, :to, :wholeDay) = element.period;
  if (period.wholeDay) {
    return wholeDay &&
        plannerDayOf(from) == plannerDayOf(period.from) &&
        plannerDayOf(to) == plannerDayOf(period.until);
  }
  return !wholeDay &&
      from.isAtSameMomentAs(period.from) &&
      to.isAtSameMomentAs(period.until);
}

/// Refuses [hour] unless it is in the user's own planner (the user is one of
/// its organisers): a class planner also shows colleagues' hours, and [plan]
/// (like `an assignment`) is only planned in an own hour. The library's
/// create of an assignment and plan of a lesson cluster do not check this,
/// as they take no hour.
Future<void> refuseUnlessOwnHour(
  PlannerService planner,
  PlannedElementDetail hour, {
  required String plan,
}) async {
  final me = (await planner.ownCalendar()).id;
  if (hour.organiserUsers.any((user) => user.id == me)) return;
  final organisers = [
    for (final user in hour.organiserUsers)
      if (user.name.trim().isNotEmpty) user.name.trim(),
  ];
  throw ToolError(
    'hour is not a lesson hour of your own planner: the '
    '${formatElementSummary(hour)} is organised by '
    '${organisers.isEmpty ? 'someone else' : organisers.join(', ')}. Plan '
    '$plan in one of your own lesson hours, as list_planner (planner '
    'me) shows them.',
  );
}

/// Runs the planner write [write] with [withPlanner], for a tool that
/// changes the planner.
///
/// A [ToolError] (the planner refused the change before it was sent, the
/// element is gone, the read before the write failed) says that nothing
/// was changed. A [SmartschoolPlannerSaveUnconfirmedError] is thrown as it
/// is: the change may or may not have been made
/// ([plannerWriteNotConfirmed]).
Future<T> withPlannerWrite<T>(
  SmartschoolSession session,
  Future<T> Function(PlannerService planner) write,
) async {
  try {
    return await withPlanner(session, write);
  } on ToolError catch (error) {
    throw ToolError('${error.message} $nothingChanged');
  }
}

/// What a write tool adds to an error that came before anything changed.
const nothingChanged = 'Nothing was changed in the planner.';

/// The result of a planner write that went out without the planner
/// confirming it ([error]): [what] (like `The lesson "Lussen" in the empty
/// lesson hour on …`) may or may not have been [done]. Claude must not call
/// [tool] again for it, but first [check] (like `read the hour with
/// read_planned_element`) and tell the user. [also] comes in between (like
/// what else the call did save).
CallToolResult plannerWriteNotConfirmed({
  required String tool,
  required String what,
  required String check,
  required SmartschoolPlannerSaveUnconfirmedError error,
  String done = 'saved',
  String? also,
}) {
  log(
    '$tool: the planner did not confirm a write, not retrying: '
    '${'$error'.replaceAll(RegExp(r'\s+'), ' ')}',
  );
  return CallToolResult(
    isError: true,
    content: [
      TextContent(
        text: [
          '$what may or may not have been $done: the change was sent, but '
              'the planner did not confirm it.',
          ?also,
          'Do not call $tool again for it: first $check. Then tell the user '
              'what you found.',
        ].join(' '),
      ),
    ],
  );
}

/// Moves the element [id] of the user's own planner, a [kind] (like
/// `assignment`), to the planner's trash with [trash] (such as
/// [PlannerService.trashAssignment], [PlannerService.trashMeeting] or
/// [PlannerService.trashToDo]), and returns the result of the tool [tool]:
/// what was moved, who no longer sees it ([gone], like `pupils no longer see
/// it`), and that it can be restored in Smartschool for 30 days. Shared by
/// `trash_assignment`, `trash_appointment` and `trash_todo`.
///
/// Reads the element first, for the result to name it. The library's trash
/// reads it again and refuses one that is not the user's own (or that the
/// planner does not let the user trash) before sending anything, sends the
/// trash once, and confirms it by reading the element again (the planner
/// answers `404`). A trash that the planner does not confirm is reported as
/// maybe done ([plannerWriteNotConfirmed]), with how to check it.
Future<CallToolResult> trashOwnElement(
  SmartschoolSession session, {
  required String tool,
  required PlannedElementRef id,
  required String kind,
  required Future<void> Function(
    PlannerService planner,
    PlannedElementDetail element,
  )
  trash,
  required String gone,
}) async {
  PlannedElementDetail? element;
  try {
    await withPlannerWrite(session, (planner) async {
      final read = element = await id.read(planner);
      await trash(planner, read);
    });
    return CallToolResult(
      content: [
        TextContent(
          text: [
            'Moved the ${formatElementSummary(element!)} to the planner\'s '
                'trash: the planner no longer has it, and $gone.',
            'It can be restored from the planner\'s trash in Smartschool for '
                '30 days; this tool cannot restore it.',
            plannerListLagNote,
          ].join('\n'),
        ),
      ],
    );
  } on SmartschoolPlannerSaveUnconfirmedError catch (error) {
    return plannerWriteNotConfirmed(
      tool: tool,
      what: element == null
          ? 'The $kind $id'
          : 'The ${formatElementSummary(element!)}',
      done: 'moved to the trash',
      check:
          'read the $kind with read_planned_element (id $id): when the '
          'planner no longer has it, it is in the trash; when it is still '
          'there, it was not moved',
      error: error,
    );
  }
}

/// Fills [hour], an empty lesson hour of the user's own planner
/// ([emptyHourArgument]), with [fill], and returns the result of the tool
/// [tool]: the lesson as saved, with its new id.
///
/// Reads the hour first (the library's fill takes the element as read, and
/// the result names the hour), then calls [fill] with it, such as
/// [PlannerService.planLesson] or [PlannerService.planLessonContent]; [what]
/// names what is planned (like `the lesson "Lussen"`). The library reads the hour again and refuses
/// one that is not the user's own or no longer empty, and sends the fill
/// once. A fill that the planner does not confirm is reported as maybe
/// saved ([plannerWriteNotConfirmed]), with how to check it.
///
/// [hour] can also be a lesson that [fill] replaces, such as with
/// [PlannerService.replaceWithLessonContent] (#190): the result then says
/// that its old content is gone. With [withGoals] the result names the
/// goals of the new lesson ([nameGoalsAfterWrite]), as a lesson planned from
/// a lesfiche has the lesfiche's. [savedWhat], when given, names what was
/// planned from the lesson as saved, in the result (like the lesfiche by
/// its name, which the lesson has, #206).
Future<CallToolResult> fillLessonHour(
  SmartschoolSession session, {
  required String tool,
  required PlannedElementRef hour,
  required String what,
  required Future<PlannedElementDetail> Function(
    PlannerService planner,
    PlannedElementDetail slot,
  )
  fill,
  bool withGoals = false,
  String Function(PlannedElementDetail lesson)? savedWhat,
}) async {
  final replaces = hour.type == PlannedElementType.lesson;
  PlannedElementDetail? slot;
  try {
    final lesson = await withPlannerWrite(session, (planner) async {
      final read = slot = await hour.read(planner);
      return fill(planner, read);
    });
    final goals = withGoals
        ? await nameGoalsAfterWrite(session, lesson.goals)
        : null;
    final saved = savedWhat?.call(lesson) ?? what;
    final classes = elementClasses(lesson);
    final pupils =
        'Pupils${classes.isEmpty ? '' : ' of $classes'} see its name and '
        'public info now.';
    return CallToolResult(
      content: [
        TextContent(
          text: [
            if (replaces)
              'Replaced the ${formatElementSummary(slot!)} with $saved: its '
                  'old name, info and goals are gone, and the new lesson '
                  'holds the content of $saved. $pupils'
            else
              'Planned $saved in the ${formatElementSummary(slot!)}. $pupils',
            if (replaces)
              'The lesson $hour no longer exists: the new lesson has the id '
                  '${PlannedElementRef.of(lesson)}.'
            else
              'The empty lesson hour $hour no longer exists: the lesson has '
                  'the id ${PlannedElementRef.of(lesson)}.',
            plannerListLagNote,
            '',
            formatElementDetail(lesson, goals: goals),
          ].join('\n'),
        ),
      ],
    );
  } on SmartschoolPlannerSaveUnconfirmedError catch (error) {
    final where = slot != null
        ? 'the ${formatElementSummary(slot!)}'
        : replaces
        ? 'the lesson $hour'
        : 'the empty lesson hour $hour';
    return plannerWriteNotConfirmed(
      tool: tool,
      what: '${_capitalised(what)} in $where',
      check: replaces
          ? 'read the lesson with read_planned_element (id $hour): when the '
                'planner no longer has it, it was replaced, and list_planner '
                '(planner me) shows the new lesson in its place, possibly '
                'only after a few seconds; when the lesson is still there, '
                'nothing was saved'
          : 'read the hour with read_planned_element (id $hour): when the '
                'planner no longer has it, the hour was filled, and '
                'list_planner (planner me) shows the lesson in its place, '
                'possibly only after a few seconds; when the hour is still '
                'empty, nothing was saved',
      error: error,
    );
  }
}

/// The goals [refs] of what a write just made (a lesson, by default, or a
/// lesfiche with [location] [GoalLocation.lessonContent]), named as
/// `read_planned_element` and `read_lesfiche` name them ([nameGoals]), in
/// a session action of its own: the write is never repeated for them.
/// Without goals it sends nothing ([noGoals]). When they cannot be named,
/// they are shown by their ids, with a note: the write itself was saved.
Future<NamedGoals> nameGoalsAfterWrite(
  SmartschoolSession session,
  List<LearningGoalRef>? refs, {
  GoalLocation location = GoalLocation.plannerLessonContent,
}) async {
  if (refs == null || refs.isEmpty) return noGoals;
  try {
    return await withPlannerClient(
      session,
      (client) => nameGoals(client, refs, location: location),
    );
  } on Object catch (error) {
    if (error is! ToolError && error is! SmartschoolProblem) rethrow;
    log('goals: naming the goals after a write failed: $error');
    return (
      refs: refs,
      curricula: const <Curriculum>[],
      error: const SmartschoolGoalError('naming the goals failed'),
    );
  }
}

String _capitalised(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';
