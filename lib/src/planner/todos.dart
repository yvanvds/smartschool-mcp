import 'package:flutter_smartschool/flutter_smartschool.dart';

import '../tools/server_tool.dart';
import '../uploads/local_files.dart';
import 'planner_access.dart';

// The user's own to-do's ("Eigen to-do" in the planner's `+` menu, the
// planner's `planned-to-dos`, #238): `addToDo`, `resolveToDo`,
// `unresolveToDo` and `trashToDo` of `PlannerService` (dartschool#267), and
// its `renameElement` and `changePublicInfo`. Shared by `plan_todo`,
// `mark_todo`, `trash_todo` and `edit_planned_element`.
//
// A to-do of the library's create is the user's alone: no organisers,
// participants, courses or calendars go out, and the planner makes the user
// its only organiser.

/// Who sees a to-do, for the descriptions of the tools that make or change
/// one: no one is in it, and it has no privacy of its own; whether others
/// who may see the user's planner see it was not tried (dartschool#267).
const todoVisibility =
    'A to-do is the user\'s alone: no one else is in it, and no one is '
    'invited or notified. Unlike an appointment it has no privacy setting. '
    'Whether others who may see your planner in Smartschool (which people '
    'that is depends on the school\'s settings) see a to-do, with its name '
    'and info, was not checked: put nothing in it that they must not read.';

/// [value], the argument [name] of a tool, as the id of a to-do as
/// `list_planner` prints it: `planned-to-dos/4069/<id>`.
///
/// Throws a [ToolError] that says what [value] is for anything else (a
/// lesson, an assignment, an appointment, an id that is not an element id),
/// so that it never goes into a request; with [trash], it names the tool
/// that moves such an element to the trash instead.
PlannedElementRef todoArgument(
  Object? value, {
  String name = 'id',
  bool trash = false,
}) {
  final id = PlannedElementRef.parse(value, name: name);
  if (id.type == PlannedElementType.toDo) return id;
  final what = switch (id.type) {
    PlannedElementType.lesson when trash =>
      'a lesson, not a to-do: empty its lesson hour with clear_lesson',
    PlannedElementType.lesson => 'a lesson, not a to-do',
    PlannedElementType.assignment when trash =>
      'an assignment, not a to-do: move it to the trash with '
          'trash_assignment',
    PlannedElementType.assignment => 'an assignment, not a to-do',
    PlannedElementType.meeting when trash =>
      'an appointment, not a to-do: move it to the trash with '
          'trash_appointment',
    PlannedElementType.meeting => 'an appointment, not a to-do',
    PlannedElementType.placeholder => 'an empty lesson hour, not a to-do',
    _ => 'a ${id.typeName}, not a to-do',
  };
  throw ToolError(
    '$name must be a to-do of your own planner, like '
    'planned-to-dos/4069/…; $id is $what. $nothingSent',
  );
}
