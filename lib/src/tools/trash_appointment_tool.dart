import 'package:dart_mcp/server.dart';

import '../planner/appointments.dart';
import '../planner/planner_writes.dart';
import '../session.dart';
import 'server_tool.dart';

/// `trash_appointment`: moves an appointment of the user's own planner
/// (#237) to the planner's trash, where it can be restored in Smartschool for
/// 30 days (`PlannerService.trashMeeting`, dartschool#266).
///
/// Those who may see the user's planner no longer see it, so the tool is
/// marked destructive (for Claude Desktop to ask for approval before every
/// call). The library refuses a colleague's appointment, one the planner
/// does not let the user trash, one that reaches others (participants,
/// other organisers, other calendars) and one that repeats before sending
/// anything; it sends the trash once, and confirms it by reading the
/// appointment again ([trashOwnElement]).
ServerTool trashAppointmentTool(SmartschoolSession session) => ServerTool(
  definition: Tool(
    name: 'trash_appointment',
    title: 'Move an appointment to the Smartschool planner\'s trash',
    description:
        'Moves an appointment of the user\'s own Smartschool planner to the '
        'planner\'s trash, by the id list_planner or plan_appointment gives. '
        'The planner no longer shows it, also not in the planner of its '
        'rooms. It can be restored from the planner\'s trash in Smartschool '
        'for 30 days; this tool cannot restore it. Only the user\'s own '
        'appointments can be moved to the trash: list_planner also shows '
        'appointments others planned with the user in them (such as a class '
        'council), and this tool refuses those, and an appointment with '
        'other participants or organisers, or that repeats: remove those in '
        'Smartschool itself. Before calling this tool, read the appointment '
        'with read_planned_element, show the user its date and time and its '
        'name, say that it can be restored from the planner\'s trash in '
        'Smartschool, and only call this tool after the user has explicitly '
        'confirmed it. If the result says the appointment may or may not '
        'have been moved to the trash, do not call this tool again for it: '
        'check it with read_planned_element and tell the user.',
    inputSchema: Schema.object(
      properties: {
        'id': Schema.string(
          description:
              'The id of an appointment of your own planner, as list_planner '
              'shows it, like planned-meetings/4069/….',
          minLength: 1,
        ),
      },
      required: ['id'],
    ),
    annotations: ToolAnnotations(
      title: 'Move an appointment to the Smartschool planner\'s trash',
      readOnlyHint: false,
      destructiveHint: true,
      idempotentHint: false,
      openWorldHint: true,
    ),
  ),
  handler: (request) {
    final id = appointmentArgument((request.arguments ?? const {})['id']);
    return trashOwnElement(
      session,
      tool: 'trash_appointment',
      id: id,
      kind: 'appointment',
      trash: (planner, appointment) => planner.trashMeeting(appointment),
      gone:
          'those who may see your planner, or the planner of its rooms, no '
          'longer see it',
    );
  },
);
