import 'package:dart_mcp/server.dart';
import 'package:flutter_smartschool/flutter_smartschool.dart';

import '../planner/appointments.dart';
import '../planner/planner_access.dart';
import '../planner/planner_format.dart';
import '../planner/planner_writes.dart';
import '../session.dart';
import 'server_tool.dart';

/// `plan_appointment`: adds an appointment ("Afspraak", `planned-meetings`,
/// #237) to the user's own planner: anything that is not a lesson and has
/// no lesson hour, such as an exam supervision or a staff meeting, at hours
/// or over whole days, with an info, rooms and places, standard or private
/// (`PlannerService.planMeeting`, dartschool#266, #268).
///
/// Those who may see the user's planner see a standard appointment, so the
/// tool is marked destructive (for Claude Desktop to ask for approval before
/// every call). The library sends the create once, never again after
/// logging in again: a create the planner does not confirm is reported as
/// maybe saved ([plannerWriteNotConfirmed]), and Claude is told not to call
/// the tool again for it, as that could add the appointment twice.
ServerTool planAppointmentTool(SmartschoolSession session) => ServerTool(
  definition: Tool(
    name: 'plan_appointment',
    title: 'Add an appointment to the Smartschool planner',
    description:
        'Adds an appointment ("Afspraak") to the user\'s own Smartschool '
        'planner: anything that is not a lesson and has no lesson hour, such '
        'as an exam supervision, a waiting hour in the study room or a staff '
        'meeting, at hours (from and until a date and time) or over whole '
        'days (from and until a day). It is in the user\'s own planner only, '
        'without other participants. $appointmentVisibility Find a room '
        'with search_planners (by its name or number) and pass its planner '
        'id. Before calling this tool, show the user the day and the hours '
        '(or whole days), the name, the info, whether it is private, and the '
        'rooms and places, and only call this tool after the user has '
        'explicitly confirmed it. For several appointments, one confirmation '
        'of the full list is enough; then call this tool once per '
        'appointment. Write the info as plain text, with a blank line between '
        'paragraphs; HTML in it is not interpreted, it shows as text. The '
        'result gives the appointment as saved, with its id. To change its '
        'name, info, time, rooms or places, use edit_planned_element; to '
        'remove it, trash_appointment. If the result says the appointment may '
        'or may not have been saved, do not call this tool again for it, as '
        'that could add it twice: first list your own planner of that day '
        'with list_planner (types appointments) and tell the user. For '
        'requests like "zet toezicht examens op 18 januari van 13:40 tot '
        '15:20 in lokaal 612 in mijn planner".',
    inputSchema: Schema.object(
      properties: {
        'name': Schema.string(
          description: 'The name of the appointment, as the user confirmed it.',
          minLength: 1,
        ),
        'from': Schema.string(
          description:
              'The start, a date and time like 2027-01-18 13:40; or a day '
              'like 2027-01-18 for a whole day. Smartschool time (Belgium).',
          minLength: 1,
        ),
        'until': Schema.string(
          description:
              'The end, a date and time like 2027-01-18 15:20, when from has '
              'a time. For whole days, the last day, like 2027-01-19; '
              'default: the day of from.',
        ),
        'public_info': Schema.string(
          description:
              'The info of the appointment, as plain text: a blank line '
              'between paragraphs. An appointment has no pupils and no '
              'private info: whoever sees the appointment reads it. Default: '
              'none.',
        ),
        'private': Schema.bool(
          description:
              'true to hide the appointment from others who may see your '
              'planner ("Privé"). Default: false, a standard appointment.',
        ),
        'rooms': Schema.list(
          description:
              'Rooms of the school, each by its planner id as '
              'search_planners shows it, like location/4069_<id>. The '
              'appointment is then in the room\'s planner too. Default: none.',
          items: Schema.string(),
        ),
        'places': Schema.list(
          description:
              'Places that are not a room of the school (or that the user '
              'wants as a text), each a free text like Eetzaal 2, at most '
              '$maxPlaceLength characters. Default: none.',
          items: Schema.string(),
        ),
      },
      required: ['name', 'from'],
    ),
    annotations: ToolAnnotations(
      title: 'Add an appointment to the Smartschool planner',
      readOnlyHint: false,
      destructiveHint: true,
      idempotentHint: false,
      openWorldHint: true,
    ),
  ),
  handler: (request) => _plan(session, request.arguments ?? const {}),
);

Future<CallToolResult> _plan(
  SmartschoolSession session,
  Map<String, Object?> arguments,
) async {
  final name = (arguments['name'] as String? ?? '').trim();
  if (name.isEmpty) {
    throw const ToolError(
      'name is empty: pass the name of the appointment. Nothing was sent.',
    );
  }
  final period = ownPeriodArguments(arguments);
  final private = arguments['private'] == true;
  final rooms = roomsArgument(arguments['rooms']);
  final places = placesArgument(arguments['places']);
  final publicInfo = plainTextToHtml(arguments['public_info'] as String? ?? '');
  final what =
      'The ${private ? 'private ' : ''}appointment "$name" '
      '${formatOwnPeriod(period)}';

  try {
    final appointment = await withPlannerWrite(session, (planner) async {
      final locations = await appointmentLocations(
        planner,
        rooms: rooms,
        places: places,
      );
      return planner.planMeeting(
        name: name,
        from: period.from,
        to: period.until,
        wholeDay: period.wholeDay,
        publicInfo: publicInfo,
        private: private,
        locations: locations,
      );
    });
    final inRooms = elementRooms(appointment);
    return CallToolResult(
      content: [
        TextContent(
          text: [
            'Added the ${formatElementSummary(appointment)} to your own '
                'planner. ${private ? 'It is private: others who may see '
                          'your planner do not see it.' : 'Everyone who may see '
                          'your planner sees its name and info.'}'
                '${inRooms.isEmpty ? '' : ' It is in the planner of '
                          '${inRooms.length == 1 ? 'room' : 'rooms'} '
                          '${inRooms.join(', ')} too; no reservation was '
                          'made.'} No one was invited.',
            'The appointment has the id ${PlannedElementRef.of(appointment)}: '
                'change it with edit_planned_element, or move it to the '
                'trash with trash_appointment.',
            plannerListLagNote,
            '',
            formatElementDetail(appointment),
          ].join('\n'),
        ),
      ],
    );
  } on SmartschoolPlannerSaveUnconfirmedError catch (error) {
    final day = formatPlannerDate(period.from);
    final last = formatPlannerDate(period.until);
    return plannerWriteNotConfirmed(
      tool: 'plan_appointment',
      what: what,
      check:
          'list your own planner with list_planner (planner me, from $day '
          'until $last, types appointments): when the appointment "$name" '
          'is there, it was saved, possibly only shown after a few seconds; '
          'when it is not, nothing was saved',
      error: error,
    );
  }
}
