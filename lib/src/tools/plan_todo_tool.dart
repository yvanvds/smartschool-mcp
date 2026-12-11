import 'package:dart_mcp/server.dart';
import 'package:flutter_smartschool/flutter_smartschool.dart';

import '../planner/planner_access.dart';
import '../planner/planner_format.dart';
import '../planner/planner_writes.dart';
import '../planner/todos.dart';
import '../session.dart';
import 'server_tool.dart';

/// `plan_todo`: adds a to-do ("Eigen to-do", `planned-to-dos`, #238) to the
/// user's own planner: a task for the user, shown in the planner's to-do
/// column on its day, at a time or for whole days, with an info
/// (`PlannerService.addToDo`, dartschool#267).
///
/// Whether others who may see the user's planner see a to-do was not tried,
/// so the tool is marked destructive (for Claude Desktop to ask for approval
/// before every call), as `plan_appointment` is. The library sends the
/// create once, never again after logging in again: a create the planner
/// does not confirm is reported as maybe saved ([plannerWriteNotConfirmed]),
/// and Claude is told not to call the tool again for it, as that could add
/// the to-do twice.
ServerTool planTodoTool(SmartschoolSession session) => ServerTool(
  definition: Tool(
    name: 'plan_todo',
    title: 'Add a to-do to the Smartschool planner',
    description:
        'Adds a to-do ("Eigen to-do") to the user\'s own Smartschool '
        'planner: a task for the user, such as reading through report '
        'comments or handing in grades, shown in the planner\'s to-do column '
        'on its day. A to-do always has a day: at a time (from a date and '
        'time; until its end, by default '
        '${PlannerService.defaultToDoDuration.inMinutes} minutes later) or '
        'for whole days (from a day, and until the last day, by default the '
        'same day). $todoVisibility Before calling this tool, show the user '
        'the day and time (or the whole days), the name and the info, and '
        'only call this tool after the user has explicitly confirmed it. For '
        'several to-do\'s, one confirmation of the full list is enough; then '
        'call this tool once per to-do. Write the info as plain text, with a '
        'blank line between paragraphs; HTML in it is not interpreted, it '
        'shows as text. The result gives the to-do as saved, not done, with '
        'its id. To mark it as done (or not done again), use mark_todo; to '
        'change its name or info, edit_planned_element; to remove it, '
        'trash_todo. Its day and time do not change afterwards. If the result '
        'says the to-do may or may not have been saved, do not call this '
        'tool again for it, as that could add it twice: first list your own '
        'planner of that day with list_planner (types todos) and tell the '
        'user. For requests like "zet rapportcommentaren nalezen op mijn '
        'to-do-lijst voor woensdag".',
    inputSchema: Schema.object(
      properties: {
        'name': Schema.string(
          description: 'The name of the to-do, as the user confirmed it.',
          minLength: 1,
        ),
        'from': Schema.string(
          description:
              'Its day and time, like 2027-01-20 10:00; or a day like '
              '2027-01-20 for a whole day. Smartschool time (Belgium).',
          minLength: 1,
        ),
        'until': Schema.string(
          description:
              'Its end, a date and time like 2027-01-20 10:30, when from has '
              'a time; default: '
              '${PlannerService.defaultToDoDuration.inMinutes} minutes after '
              'from. For whole days, the last day, like 2027-01-21; default: '
              'the day of from.',
        ),
        'public_info': Schema.string(
          description:
              'The info of the to-do, as plain text: a blank line between '
              'paragraphs. A to-do has no pupils and no private info. '
              'Default: none.',
        ),
      },
      required: ['name', 'from'],
    ),
    annotations: ToolAnnotations(
      title: 'Add a to-do to the Smartschool planner',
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
      'name is empty: pass the name of the to-do. Nothing was sent.',
    );
  }
  final period = ownPeriodArguments(
    arguments,
    defaultLength: PlannerService.defaultToDoDuration,
  );
  final publicInfo = plainTextToHtml(arguments['public_info'] as String? ?? '');

  try {
    final toDo = await withPlannerWrite(
      session,
      (planner) => planner.addToDo(
        name: name,
        from: period.from,
        to: period.until,
        wholeDay: period.wholeDay,
        publicInfo: publicInfo,
      ),
    );
    return CallToolResult(
      content: [
        TextContent(
          text: [
            'Added the ${formatElementSummary(toDo)} to your own planner, not '
                'done. No one else is in it, and no one was notified.',
            'The to-do has the id ${PlannedElementRef.of(toDo)}: mark it as '
                'done with mark_todo, change its name or info with '
                'edit_planned_element, or move it to the trash with '
                'trash_todo.',
            plannerListLagNote,
            '',
            formatElementDetail(toDo),
          ].join('\n'),
        ),
      ],
    );
  } on SmartschoolPlannerSaveUnconfirmedError catch (error) {
    final day = formatPlannerDate(period.from);
    final last = formatPlannerDate(period.until);
    return plannerWriteNotConfirmed(
      tool: 'plan_todo',
      what: 'The to-do "$name" ${formatOwnPeriod(period)}',
      check:
          'list your own planner with list_planner (planner me, from $day '
          'until $last, types todos): when the to-do "$name" is there, it '
          'was saved, possibly only shown after a few seconds; when it is '
          'not, nothing was saved',
      error: error,
    );
  }
}
